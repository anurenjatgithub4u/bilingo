package com.dmonly.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.util.Calendar

/**
 * Streak reminders, at most one a day and only on a day with no learning
 * yet: an hour after the learner's usual time when the app knows it, at
 * 8 PM when the streak would end at midnight, again at 10 PM, the day after
 * a streak ended, and twice at most after a few days away.
 *
 * The app tells WordPrefs the selected subject's streak whenever it changes
 * (only a finished revision or lesson counts, never a word on unlock); this
 * reads it, so it works without Flutter running. Every message names real
 * numbers: the streak, or what is waiting in the revision.
 */
class StreakReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // One-shot alarm: set up the next first.
        schedule(context)
        val slot = intent.getIntExtra(EXTRA_SLOT, Calendar.getInstance().get(Calendar.HOUR_OF_DAY))
        val pending = goAsync()
        Background.execute {
            try {
                remind(context, slot)
            } finally {
                pending.finish()
            }
        }
    }

    private fun remind(context: Context, slot: Int) {
        if (!WordNotifier.hasPermission(context)) return
        val prefs = WordPrefs(context)
        val subject = prefs.streakSubject
        if (subject.isEmpty()) return
        val today = LocalDate.now()
        val sentKey = "$today:$slot"
        if (prefs.streakReminderSent == sentKey) return
        val last = try {
            if (prefs.streakLastDay.isEmpty()) null else LocalDate.parse(prefs.streakLastDay)
        } catch (e: Exception) {
            null
        }
        // Learned today: nothing to remind.
        if (last == today) return
        val days = prefs.streakDays
        val gap = if (last == null) Long.MAX_VALUE else ChronoUnit.DAYS.between(last, today)
        val waiting = try {
            WordNotifier.revisionSize(context)
        } catch (e: Exception) {
            0
        }
        val things = if (prefs.streakExam) "questions" else "words"
        val waitingText = when {
            waiting > 0 -> "$waiting $things are waiting, and ${minutes(waiting)} saves it."
            prefs.streakExam -> "10 questions, 3 minutes."
            else -> "One short lesson saves it."
        }
        val (title, text) = when {
            // Their usual time has passed with nothing learned yet.
            slot == habitSlot(prefs) && gap == 1L && days > 0 ->
                pick(today, HABIT_TITLES) to "Keep your $days-day $subject streak going. $waitingText"
            slot == habitSlot(prefs) -> return
            // Alive, and today is the last chance.
            gap == 1L && days > 0 && slot == EVENING && (days + 1) in MILESTONES ->
                "🏆 One more day to your ${days + 1}-day streak!" to
                    "Don't stop now. $waitingText"
            gap == 1L && days > 0 && slot == EVENING ->
                pick(today, EVENING_TITLES).replace("{days}", "$days")
                    .replace("{subject}", subject) to waitingText
            gap == 1L && days > 0 && slot == LATE ->
                "👻 The BiLingo ghost is getting worried…" to
                    "One quick revision keeps your $days-day $subject streak alive."
            // Ended yesterday: say so once, kindly.
            gap == 2L && slot == EVENING && days >= 2 ->
                "💔 Your $days-day streak ended" to
                    "Your $subject progress is still here, so start a new streak today."
            // A few days away: twice at most, three days apart.
            gap >= 3L && gap != Long.MAX_VALUE && slot == EVENING && prefs.comebacksSent < 2 &&
                daysSince(prefs.lastComebackDay, today) >= 3 -> {
                prefs.comebacksSent = prefs.comebacksSent + 1
                prefs.lastComebackDay = today.toString()
                "👻 We miss you!" to
                    "Your $subject ${if (prefs.streakExam) "practice" else "words"} " +
                    "${if (prefs.streakExam) "is" else "are"} starting to fade. 3 minutes brings ${if (prefs.streakExam) "it" else "them"} back."
            }
            else -> return
        }
        prefs.streakReminderSent = sentKey
        post(context, title, text, open = if (waiting > 0) WordNotifier.openRevisionIntent(context) else WordNotifier.openAppIntent(context))
    }

    /** One of [options], the same all day and different from day to day. */
    private fun pick(day: LocalDate, options: List<String>): String =
        options[(day.dayOfYear % options.size)]

    private fun minutes(n: Int): String {
        val m = ((n + 9) / 10 * 2).coerceAtLeast(2)
        return "$m minutes"
    }

    private fun daysSince(day: String, today: LocalDate): Long = try {
        if (day.isEmpty()) Long.MAX_VALUE else ChronoUnit.DAYS.between(LocalDate.parse(day), today)
    } catch (e: Exception) {
        Long.MAX_VALUE
    }

    private fun post(context: Context, title: String, text: String, open: PendingIntent) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Streak reminders", NotificationManager.IMPORTANCE_DEFAULT).apply {
                    description = "A nudge in the evening when your streak would end at midnight"
                },
            )
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val n = builder
            .setSmallIcon(R.drawable.ic_stat_word)
            .setLargeIcon(WordNotifier.badgeFor(context, "🔥", ORANGE))
            .setColor(ORANGE)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().setBigContentTitle(title).bigText(text))
            .setContentIntent(open)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(
                Notification.Action.Builder(null, "Start revision", open).build(),
            )
            .build()
        manager.notify(NOTIFICATION_ID, n)
    }

    companion object {
        private const val CHANNEL = "streak_reminders"
        private const val NOTIFICATION_ID = 1201
        private const val EXTRA_SLOT = "slot"
        private const val ORANGE = 0xFFFF7A1A.toInt()

        /** 8 PM: the streak would end at midnight. */
        const val EVENING = 20

        /** 10 PM: one more try. */
        const val LATE = 22

        private const val WINDOW_MS = 20 * 60_000L

        private val MILESTONES = setOf(3, 7, 14, 30, 50, 100, 150, 200, 365)

        private val HABIT_TITLES = listOf(
            "⏰ It's about your usual learning time",
            "👻 Boo! Your daily words are waiting",
            "📚 Three minutes now, then back to your day",
            "🎯 Same time as always?",
        )

        private val EVENING_TITLES = listOf(
            "🔥 Your {days}-day {subject} streak ends at midnight",
            "👻 The ghost is guarding your {days}-day streak… for now",
            "⌛ A few hours left for your {days}-day streak",
        )

        /**
         * The hour after the learner's usual time, when that comes before the
         * evening reminder; -1 when there is no such slot.
         */
        fun habitSlot(prefs: WordPrefs): Int {
            val hour = prefs.habitHour
            if (hour < 0) return -1
            val slot = hour + 1
            return if (slot in 8 until EVENING) slot else -1
        }

        /** Sets the next reminder: today's 8 PM or 10 PM, or tomorrow's 8 PM. */
        fun schedule(context: Context) {
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            val now = System.currentTimeMillis()
            var slot = EVENING
            val next = Calendar.getInstance()
            fun at(hour: Int) = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val evening = at(EVENING)
            val late = at(LATE)
            val habitHour = habitSlot(WordPrefs(context))
            val habit = if (habitHour >= 0) at(habitHour) else null
            when {
                habit != null && habit.timeInMillis > now -> {
                    next.timeInMillis = habit.timeInMillis
                    slot = habitHour
                }
                evening.timeInMillis > now -> next.timeInMillis = evening.timeInMillis
                late.timeInMillis > now -> {
                    next.timeInMillis = late.timeInMillis
                    slot = LATE
                }
                else -> {
                    // Tomorrow's first slot.
                    val first = habit ?: evening
                    if (habit != null) slot = habitHour
                    next.timeInMillis = first.apply { add(Calendar.DAY_OF_YEAR, 1) }.timeInMillis
                }
            }
            alarms.setWindow(
                AlarmManager.RTC,
                next.timeInMillis,
                WINDOW_MS,
                PendingIntent.getBroadcast(
                    context,
                    0,
                    Intent(context, StreakReceiver::class.java).putExtra(EXTRA_SLOT, slot),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            )
        }
    }
}
