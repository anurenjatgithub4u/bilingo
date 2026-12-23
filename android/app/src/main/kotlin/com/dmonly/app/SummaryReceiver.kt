package com.dmonly.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.util.Calendar

/**
 * The evening recap: once a day, around [HOUR] o'clock, one notification with
 * today's time in social, video and game apps and the app used most. Woken by
 * an inexact daily alarm, so it costs nothing in between; everything is
 * worked out on the phone.
 */
class SummaryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // One-shot alarm: set up tomorrow's first.
        schedule(context)
        val prefs = WordPrefs(context)
        if (!prefs.eveningSummary || prefs.summarySentToday) return
        if (!AppUsageTracker.hasUsageAccess(context)) return
        val totals = UsageSummary.todayTotals(context, prefs.trackedApps)
        val total = totals.values.sum()
        // A quiet day needs no recap.
        if (total < MIN_TOTAL_MS) return
        val (top, topMs) = totals.maxByOrNull { it.value }?.toPair() ?: return
        val label = try {
            val pm = context.packageManager
            pm.getApplicationLabel(pm.getApplicationInfo(top, 0)).toString()
        } catch (e: Exception) {
            return
        }
        val words = prefs.shownToday
        val wordsText = if (words > 0) " You saw $words new ${if (words == 1) "word" else "words"}." else ""
        val text = "${WordNotifier.duration(total)} on social, video and game apps today, " +
            "most on $label (${WordNotifier.duration(topMs)}).$wordsText"
        prefs.summarySentToday = true
        WordNotifier.onEveningSummary(context, text)
    }

    companion object {
        private const val HOUR = 21
        private const val MIN_TOTAL_MS = 10 * 60_000L
        private const val WINDOW_MS = 60 * 60_000L

        /**
         * Sets (or refreshes) the next recap: within an hour after [HOUR], so
         * Android can batch it with other work but it still lands in the evening.
         */
        fun schedule(context: Context) {
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            val next = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, HOUR)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_YEAR, 1)
            }
            alarms.setWindow(
                AlarmManager.RTC,
                next.timeInMillis,
                WINDOW_MS,
                PendingIntent.getBroadcast(
                    context,
                    0,
                    Intent(context, SummaryReceiver::class.java),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                ),
            )
        }
    }
}
