package com.dmonly.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.util.Log
import org.json.JSONObject

/** Builds and posts the "word + meaning" local notification. */
object WordNotifier {
    private const val ARTICLES_ASSET = "german_articles.json"
    private const val PLURALS_ASSET = "german_plurals.json"

    /**
     * German words stored capitalised that aren't nouns, as they should be
     * written (the app's word cards use the same spellings).
     */
    private val GERMAN_DISPLAY = mapOf(
        "Verschlimmbessern" to "verschlimmbessern",
        "Hilfsbereit" to "hilfsbereit",
        "Aufwiedersehen" to "Auf Wiedersehen",
    )

    /**
     * v3: a short vibration, because several phones (Samsung among them)
     * only pop a notification up on screen when it makes a sound or vibrates;
     * a silent one goes straight into the shade.
     */
    private const val WORD_CHANNEL = "word_of_the_moment_v3"
    private const val SERVICE_CHANNEL = "word_service"
    const val WORD_NOTIFICATION_ID = 1001
    const val SERVICE_NOTIFICATION_ID = 1002
    private const val PATROL_CHANNEL = "scroll_patrol"
    private const val WARNING_NOTIFICATION_ID = 1003
    private const val ARREST_NOTIFICATION_ID = 1004
    private const val PATROL_RED = 0xFFE5484D.toInt()
    private const val SUMMARY_CHANNEL = "daily_recap"
    private const val DAILY_LIMIT_NOTIFICATION_ID = 1005
    private const val SUMMARY_NOTIFICATION_ID = 1006
    private const val VIOLET = 0xFF6E4CF5.toInt()
    private const val REVISION_NOTIFICATION_ID = 1007

    /** Screen-on within this window of the last word is ignored. */
    private const val SCREEN_ON_THROTTLE_MS = 30_000L

    /** An unlock within this window of the last word re-alerts that word instead of picking a new one. */
    private const val SAME_WORD_WINDOW_MS = 15_000L

    fun hasPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true
        return context.checkSelfPermission("android.permission.POST_NOTIFICATIONS") ==
            PackageManager.PERMISSION_GRANTED
    }

    fun onScreenOn(context: Context) {
        val prefs = WordPrefs(context)
        if (System.currentTimeMillis() - prefs.lastShownAt < SCREEN_ON_THROTTLE_MS) {
            Log.d("BiLingo", "screen-on skipped: throttled")
            return
        }
        onWake(context)
    }

    /** A revision is offered after every this many words in a day. */
    const val CHECKPOINT_EVERY = 10

    /** The most words in one revision. */
    const val REVISION_MAX = 30

    /** Earlier mistakes included in a revision, at most. */
    private const val REVISION_MISTAKES = 10

    /** Revisions ignored before some unlocks turn into one-tap quizzes. */
    private const val QUIZ_AFTER_IGNORED = 2

    /** While revisions are ignored, every this many allowed unlocks is a quiz. */
    private const val QUIZ_EVERY = 3

    /**
     * One wake-up of the phone: decides whether it shows a new word, the
     * revision that is due, a quiz, or nothing (the user's "every 2nd unlock",
     * or today's word limit). Screen-on and the unlock that follows it are one
     * wake-up, so the second is not counted again.
     */
    private fun onWake(context: Context) {
        val prefs = WordPrefs(context)
        val now = System.currentTimeMillis()
        if (now - prefs.lastWakeAt < SAME_WORD_WINDOW_MS) {
            // Posted on the lock screen, where it may not have been seen.
            if (prefs.lastWakeKind == "revision") postRevision(context)
            return
        }
        prefs.lastWakeAt = now
        prefs.lastWakeKind = decide(context, prefs)
        Log.d("BiLingo", "wake: ${prefs.lastWakeKind}")
    }

    private fun decide(context: Context, prefs: WordPrefs): String {
        if (prefs.unlocksSkipped + 1 < prefs.unlockEvery) {
            prefs.unlocksSkipped = prefs.unlocksSkipped + 1
            return "skip"
        }
        prefs.unlocksSkipped = 0
        val shown = prefs.shownToday
        // 10, 20, 30... words today: this unlock offers the revision instead of a word.
        val mark = shown / CHECKPOINT_EVERY * CHECKPOINT_EVERY
        if (mark > 0 && mark > prefs.checkpointAt) {
            prefs.checkpointAt = mark
            if (offerRevision(context)) return "revision"
        }
        val cap = prefs.dailyWordCap
        if (cap > 0 && shown >= cap) return "skip"
        // Exam-only learners: a quick exam question instead of a word.
        if (prefs.unlockExams.isNotEmpty()) {
            return if (ExamNotifier.post(context)) "exam" else "skip"
        }
        if (prefs.revisionPending > 0 && prefs.revisionsIgnored >= QUIZ_AFTER_IGNORED) {
            prefs.quizTick = prefs.quizTick + 1
            if (prefs.quizTick % QUIZ_EVERY == 0 && postQuiz(context)) return "quiz"
        }
        return if (show(context) != null) "word" else "skip"
    }

    /**
     * What a revision covers: earlier mistakes first (they matter most), then
     * the latest of today's words, [REVISION_MAX] in all.
     */
    fun revisionWords(context: Context): List<Word> {
        val prefs = WordPrefs(context)
        val db = WordDatabase.get(context)
        val mistakes = db.mistakes(prefs.languages, REVISION_MISTAKES)
        val ids = mistakes.map { it.id }.toSet()
        val today = db.activeByIds(prefs.todayWordIds).filter { it.id !in ids }
        return today.takeLast(REVISION_MAX - mistakes.size) + mistakes
    }

    /** Offers today's revision; an earlier one still waiting counts as ignored. */
    private fun offerRevision(context: Context): Boolean {
        val prefs = WordPrefs(context)
        val size = revisionSize(context)
        if (size == 0) return false
        if (prefs.revisionPending > 0) prefs.revisionsIgnored = prefs.revisionsIgnored + 1
        prefs.revisionPending = size
        postRevision(context)
        return true
    }

    /** Questions in today's revision: exam questions for exam learners, else words. */
    fun revisionSize(context: Context): Int =
        if (WordPrefs(context).unlockExams.isNotEmpty()) ExamNotifier.revisionKeys(context).size
        else revisionWords(context).size

    /** Today's revision is done: no more reminders or quizzes until the next one. */
    fun revisionDone(context: Context) {
        val prefs = WordPrefs(context)
        prefs.revisionPending = 0
        prefs.revisionsIgnored = 0
        prefs.quizTick = 0
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(REVISION_NOTIFICATION_ID)
    }

    private fun postRevision(context: Context) {
        if (!hasPermission(context)) return
        val prefs = WordPrefs(context)
        val size = prefs.revisionPending
        if (size == 0) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureChannels(manager)
        val cap = prefs.dailyWordCap
        val final = cap > 0 && prefs.checkpointAt >= cap
        val exams = prefs.unlockExams.isNotEmpty()
        val things = if (exams) "questions" else "words"
        val title = if (final) "🏁 Final revision: $size $things"
        else "📝 Your revision is ready: $size $things"
        val minutes = (size + 9) / 10
        val text = "Test yourself on today's $things · about $minutes min"
        val start = Notification.Action.Builder(
            Icon.createWithResource(context, R.drawable.ic_stat_word),
            "Start revision",
            openRevision(context),
        ).build()
        val n = builder(context, WORD_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_word)
            .setLargeIcon(badge(context, "✓", VIOLET, surprised = false))
            .setColor(VIOLET)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(
                Notification.BigTextStyle()
                    .setBigContentTitle(title)
                    .bigText(
                        if (exams) "$text. Pick the right answer; mistakes come back until you get them."
                        else "$text. Pick the right meaning or word; mistakes come back until you get them.",
                    ),
            )
            .setContentIntent(openRevision(context))
            .setAutoCancel(true)
            .setOnlyAlertOnce(false)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .addAction(start)
            .build()
        manager.cancel(REVISION_NOTIFICATION_ID)
        manager.notify(REVISION_NOTIFICATION_ID, n)
    }

    /** The first sense of a meaning, short enough for a notification button. */
    private fun shortMeaning(meaning: String): String {
        val first = meaning.split(';', ',', '(').first().trim().ifEmpty { meaning.trim() }
        return if (first.length > 22) first.take(21).trimEnd() + "…" else first
    }

    /**
     * A one-tap quiz in the word notification: a word from the revision and
     * three meanings to pick from. The answer counts like one in the app.
     */
    private fun postQuiz(context: Context): Boolean {
        if (!hasPermission(context)) return false
        val word = revisionWords(context).randomOrNull() ?: return false
        val wrong = WordDatabase.get(context).others(word, 2)
        if (wrong.size < 2) return false
        val options = (wrong.map { it to false } + (word to true)).shuffled()
        val labels = options.map { shortMeaning(it.first.meaning) }
        // Two buttons that read the same would make the quiz unfair.
        if (labels.toSet().size < labels.size) return false
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureChannels(manager)
        val lang = Languages.byCode(word.lang)
        val headword = headword(context, word)
        val title = "Remember this? $headword"
        val b = builder(context, WORD_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_word)
            .setLargeIcon(badge(context, lang.badge, lang.color, surprised = true))
            .setColor(lang.color)
            .setContentTitle(title)
            .setContentText("Tap the right meaning")
            .setSubText("Quick revision · ${lang.label}")
            .setContentIntent(openRevision(context))
            .setAutoCancel(true)
            .setOnlyAlertOnce(false)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setTimeoutAfter(10 * 60 * 1000L)
        options.forEachIndexed { i, (_, correct) ->
            b.addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(context, R.drawable.ic_stat_word),
                    labels[i],
                    PendingIntent.getBroadcast(
                        context,
                        20 + i,
                        Intent(context, NextWordReceiver::class.java)
                            .setAction(NextWordReceiver.ACTION_QUIZ)
                            .putExtra(NextWordReceiver.EXTRA_WORD_ID, word.id)
                            .putExtra(NextWordReceiver.EXTRA_CORRECT, correct),
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                ).build(),
            )
        }
        manager.notify(WORD_NOTIFICATION_ID, b.build())
        return true
    }

    /** Records a quiz answer and turns the quiz into its result. */
    fun answerQuiz(context: Context, wordId: Long, correct: Boolean) {
        val db = WordDatabase.get(context)
        db.recordAnswer(wordId, correct)
        val word = db.activeByIds(listOf(wordId)).firstOrNull()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (word == null || !hasPermission(context)) {
            manager.cancel(WORD_NOTIFICATION_ID)
            return
        }
        val lang = Languages.byCode(word.lang)
        val title = if (correct) "✅ Right!" else "❌ Not quite"
        val text = "${headword(context, word)} = ${word.meaning}"
        val n = builder(context, WORD_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_word)
            .setLargeIcon(badge(context, lang.badge, lang.color, surprised = !correct))
            .setColor(lang.color)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().setBigContentTitle(title).bigText(text))
            .setSubText(if (correct) "Quick revision" else "It will come back in your revision")
            .setContentIntent(openRevision(context))
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setTimeoutAfter(60 * 1000L)
            .addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(context, R.drawable.ic_stat_word),
                    "Revise all",
                    openRevision(context),
                ).build(),
            )
            .build()
        manager.notify(WORD_NOTIFICATION_ID, n)
    }

    /**
     * Unlock is the moment the user actually sees the screen, so it always pops
     * the notification. If screen-on just showed a word (seconds ago, same wake-up)
     * that word is re-alerted rather than counted twice. Any other unlock gets a
     * new word, so quick successive unlocks never repeat one.
     */
    fun onUnlock(context: Context) {
        val prefs = WordPrefs(context)
        val last = prefs.lastWord
        if (prefs.onScreenOn && last != null &&
            System.currentTimeMillis() - prefs.lastShownAt < SAME_WORD_WINDOW_MS &&
            WordDatabase.get(context).isActive(last.id)
        ) {
            Log.d("BiLingo", "unlock: re-alerting '${last.word}'")
            // The screen-on copy was posted on the lock screen and already "seen";
            // an in-place update may not heads-up, so post it fresh.
            cancelWord(context)
            post(context, last)
        } else {
            onWake(context)
        }
    }

    /**
     * The user passed their limit in a tracked app: same word notification, but
     * headed with a nudge to stop scrolling and learn instead.
     */
    fun onScrollLimit(context: Context, app: String, minutes: Int, appTodayMs: Long) {
        val today = if (appTodayMs >= 60_000L) "  ·  ${duration(appTodayMs)} today" else ""
        learnNudge(
            context,
            "$minutes min on $app$today",
            "${perYear(appTodayMs)} Learn 3 words instead?".trim(),
        )
    }

    /**
     * A usage nudge that teaches: a word in language mode, an exam question in
     * exam mode, headed with [title] and [note]. False when nothing could show.
     */
    private fun learnNudge(context: Context, title: String, note: String): Boolean =
        if (WordPrefs(context).unlockExams.isNotEmpty()) {
            ExamNotifier.post(context, nudgeTitle = title, nudgeNote = note)
        } else {
            show(context, Nudge(title, note, usage = true)) != null
        }

    /** "1h 42m" or "15 min". */
    fun duration(ms: Long): String {
        val minutes = (ms / 60_000L).toInt()
        val h = minutes / 60
        val m = minutes % 60
        return when {
            h > 0 && m > 0 -> "${h}h ${m}m"
            h > 0 -> "${h}h"
            else -> "$minutes min"
        }
    }

    /** What today's pace adds up to in a year, e.g. "≈ 26 days a year at this pace." */
    private fun perYear(todayMs: Long): String {
        val hours = todayMs * 365.0 / 3_600_000.0
        return when {
            hours >= 48 -> "≈ ${Math.round(hours / 24)} days a year at this pace."
            hours >= 1 -> "≈ ${Math.round(hours)} hours a year at this pace."
            else -> ""
        }
    }

    /**
     * Scroll Patrol, step one: the limit is reached. Stopping within [grace]
     * minutes clears it; carrying on gets the learner arrested.
     */
    fun onScrollWarning(context: Context, app: String, minutes: Int, grace: Int, appTodayMs: Long = 0L) {
        val unit = if (minutes == 1) "minute" else "minutes"
        val today = if (appTodayMs >= 60_000L) " (${duration(appTodayMs)} today)" else ""
        // The warning is a word (or exam question) to learn, not just a telling-off.
        if (learnNudge(
                context,
                "⚠️ $minutes min on $app: time for a word break",
                "Stop within $grace min or you're under arrest",
            )
        ) return
        // Nothing to learn could show (no words left): the plain warning.
        postPatrol(
            context,
            WARNING_NOTIFICATION_ID,
            "\u26A0\uFE0F Time to stop scrolling!",
            "$minutes $unit on $app$today. Stop within $grace minutes or you're under arrest!",
            openApp(context, 7),
        )
    }

    /** Today's screen time reached [percent] (80 or 100) of the daily limit. */
    fun onDailyLimit(context: Context, percent: Int, usedMs: Long, limitMs: Long, app: String) {
        val title = if (percent >= 100) "Daily limit reached" else "80% of today's limit used"
        val text = "${duration(usedMs)} of ${duration(limitMs)} on social, video and game apps today. " +
            if (percent >= 100) "Time to put $app down?" else "Plan a break soon."
        postUsage(context, DAILY_LIMIT_NOTIFICATION_ID, PATROL_CHANNEL, title, text, PATROL_RED, snooze = percent < 100)
    }

    /** Removes the daily-limit alert (after a snooze). */
    fun cancelUsage(context: Context) {
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(DAILY_LIMIT_NOTIFICATION_ID)
    }

    /** The evening recap of today's screen time. */
    fun onEveningSummary(context: Context, text: String) {
        postUsage(context, SUMMARY_NOTIFICATION_ID, SUMMARY_CHANNEL, "Your day on the phone", text, VIOLET, snooze = false)
    }

    /**
     * A usage notification: hidden on the lock screen (only "Time for a break"
     * shows there), since which apps someone uses is private.
     */
    private fun postUsage(
        context: Context,
        id: Int,
        channel: String,
        title: String,
        text: String,
        color: Int,
        snooze: Boolean,
    ) {
        if (!hasPermission(context)) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureChannels(manager)
        val b = builder(context, channel)
            .setSmallIcon(R.drawable.ic_stat_word)
            .setLargeIcon(badge(context, "!", color, surprised = true))
            .setColor(color)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setContentIntent(openApp(context, 8))
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .addAction(Notification.Action.Builder(null, "Learn 3 words", openApp(context, 9)).build())
        if (snooze) b.addAction(snoozeAction(context))
        manager.notify(id, hideOnLockScreen(context, b, channel).build())
    }

    /** Lock-screen privacy: the full text only shows once unlocked. */
    private fun hideOnLockScreen(context: Context, full: Notification.Builder, channel: String): Notification.Builder =
        full
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setPublicVersion(
                builder(context, channel)
                    .setSmallIcon(R.drawable.ic_stat_word)
                    .setContentTitle("Time for a break")
                    .setContentText("Unlock to see more from BiLingo")
                    .build(),
            )

    private fun snoozeAction(context: Context): Notification.Action =
        Notification.Action.Builder(
            null,
            "Snooze 30 min",
            PendingIntent.getBroadcast(
                context,
                10,
                Intent(context, NextWordReceiver::class.java).setAction(NextWordReceiver.ACTION_SNOOZE),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            ),
        ).build()

    /** The learner stopped in time (or locked the phone): the warning goes. */
    fun cancelWarning(context: Context) {
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(WARNING_NOTIFICATION_ID)
    }

    /** Scroll Patrol, step two: still scrolling after the warning. */
    fun onArrest(context: Context, app: String, minutes: Int, pkg: String) {
        WordPrefs(context).recordArrest(app, minutes, pkg)
        cancelWarning(context)
        // Only the arrest stays: the word-break warning goes.
        cancelWord(context)
        postPatrol(
            context,
            ARREST_NOTIFICATION_ID,
            "\uD83D\uDEA8 You're under arrest!",
            "You kept scrolling $app after a warning ($minutes minutes). Open BiLingo to stand trial.",
            openArrest(context, Arrest(app, minutes)),
        )
    }

    private fun postPatrol(context: Context, id: Int, title: String, text: String, intent: PendingIntent) {
        if (!hasPermission(context)) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureChannels(manager)
        val notification = builder(context, PATROL_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_word)
            .setLargeIcon(badge(context, "!", PATROL_RED, surprised = true))
            .setColor(PATROL_RED)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setContentIntent(intent)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
        manager.notify(id, hideOnLockScreen(context, notification, PATROL_CHANNEL).build())
    }

    /** Headline and note that replace the usual title when posting a scroll nudge. */
    private class Nudge(val title: String, val note: String, val usage: Boolean = false)

    /** A Scroll Patrol arrest: tapping the notification opens the arrest screen. */
    private class Arrest(val app: String, val minutes: Int)

    /** Picks a new word, counts it, and posts it. Returns the word, or null if there was none to show. */
    fun show(context: Context): Word? = show(context, null)

    private fun show(context: Context, nudge: Nudge?): Word? {
        val prefs = WordPrefs(context)
        val word = WordDatabase.get(context).nextWord(prefs.languages, prefs.lastWord?.id ?: -1) ?: return null
        prefs.lastShownAt = System.currentTimeMillis()
        prefs.lastWord = word
        prefs.recordShown()
        prefs.addTodayWord(word.id)
        Log.d("BiLingo", "showing '${word.word}', permission=${hasPermission(context)}")
        post(context, word, nudge)
        return word
    }

    /** German noun -> der/die/das, from assets (same data as the app's word cards). */
    @Volatile private var germanArticles: Map<String, String>? = null

    private fun articles(context: Context): Map<String, String> =
        germanArticles ?: try {
            val json = JSONObject(
                context.assets.open(ARTICLES_ASSET).bufferedReader().use { it.readText() },
            )
            json.keys().asSequence().associateWith { json.getString(it) }
        } catch (e: Exception) {
            // Better a word without its article than no notification.
            Log.w("BiLingo", "no German articles", e)
            emptyMap()
        }.also { germanArticles = it }

    /** German noun -> plural ("" when it has none), from assets. */
    @Volatile private var germanPlurals: Map<String, String>? = null

    private fun plurals(context: Context): Map<String, String> =
        germanPlurals ?: try {
            val json = JSONObject(
                context.assets.open(PLURALS_ASSET).bufferedReader().use { it.readText() },
            )
            json.keys().asSequence().associateWith { json.getString(it) }
        } catch (e: Exception) {
            Log.w("BiLingo", "no German plurals", e)
            emptyMap()
        }.also { germanPlurals = it }

    /**
     * The word as a learner should see it: "die Gemeinschaft" for German
     * nouns, with the plural when there is one ("der Apfel · die Äpfel").
     */
    fun headword(context: Context, word: Word): String {
        if (word.lang != "de") return word.word
        val article = articles(context)[word.word]
            ?: return GERMAN_DISPLAY[word.word] ?: word.word
        val plural = plurals(context)[word.word].orEmpty()
        return if (plural.isEmpty()) "$article ${word.word}"
        else "$article ${word.word} \u00B7 die $plural"
    }

    private fun post(context: Context, word: Word, nudge: Nudge? = null) {
        if (!hasPermission(context)) return
        val prefs = WordPrefs(context)
        val malayalam = if (prefs.malayalam) MalayalamMeanings.of(context, word) else null
        val meaning = if (malayalam != null) "$malayalam  ·  ${word.meaning}" else word.meaning
        val longMeaning = if (malayalam != null) "$malayalam\n${word.meaning}" else word.meaning
        val db = WordDatabase.get(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureChannels(manager)

        val lang = Languages.byCode(word.lang)
        val color = lang.color
        val headword = headword(context, word)
        val language = lang.label
        val stats = db.stats()
        val learned = stats.learned[word.lang] ?: 0
        val available = stats.available[word.lang] ?: 0
        val streak = prefs.streak
        val streakText = if (streak > 0) "  ·  $streak-day streak" else ""
        // Collapsed view shows this as the sub text, so keep it short.
        val progress = "$language  ·  Word #${stats.totalShown}  ·  Today ${prefs.shownToday}"
        val summary = "Word #${stats.totalShown}  ·  Today ${prefs.shownToday}$streakText  ·  " +
            "$language $learned/$available learned"

        // Three buttons: Details opens the word screen; Known retires the word and
        // moves on; Turn off stops words on unlock. Next is kept for the usage nudge.
        val details = Notification.Action.Builder(
            Icon.createWithResource(context, R.drawable.ic_stat_word),
            "Details",
            openWord(context, word),
        ).build()
        // The thumbs-up just closes it; the word stays in today's revision.
        val known = action(context, 4, "👍", NextWordReceiver.ACTION_DISMISS, word)
        val next = action(context, 2, "Next word", NextWordReceiver.ACTION_NEXT, word)
        val turnOff = action(context, 6, "Turn off", NextWordReceiver.ACTION_TURN_OFF, word)

        val b = builder(context, WORD_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_word)
            .setLargeIcon(badge(context, lang.badge, color, surprised = nudge != null))
            .setColor(color)
            .setContentTitle(nudge?.title ?: headword)
            .setContentText(if (nudge != null) "$headword  ·  $meaning" else meaning)
            .setSubText(nudge?.note ?: progress)
            .setStyle(
                Notification.BigTextStyle()
                    .setBigContentTitle(nudge?.title ?: headword)
                    .bigText(if (nudge != null) "$headword\n$longMeaning" else longMeaning)
                    .setSummaryText(nudge?.note ?: summary)
            )
            .setContentIntent(openWord(context, word))
            .setAutoCancel(true)
            // Alert every time, even when replacing a word still in the shade.
            .setOnlyAlertOnce(false)
            // A reminder (not a "recommendation", which some phones keep
            // quiet in the shade) at high priority, so it pops up on screen.
            .setCategory(Notification.CATEGORY_REMINDER)
            .setTimeoutAfter(10 * 60 * 1000L)
        @Suppress("DEPRECATION")
        b.setPriority(Notification.PRIORITY_HIGH)
        if (Build.VERSION.SDK_INT < 26) {
            // Before channels: the same short buzz the channel has.
            @Suppress("DEPRECATION")
            b.setVibrate(longArrayOf(0, 40))
        }
        if (nudge?.usage == true) {
            // A usage nudge: learn now, or a break from nudges.
            b
                .addAction(Notification.Action.Builder(null, "Learn 3 words", openApp(context, 9)).build())
                .addAction(next)
                .addAction(snoozeAction(context))
        } else {
            b.addAction(details).addAction(known).addAction(turnOff)
        }
        // A plain word is fine on the lock screen; a nudge names an app, so it isn't.
        val notification = if (nudge != null) {
            hideOnLockScreen(context, b, WORD_CHANNEL).build()
        } else {
            b.setVisibility(Notification.VISIBILITY_PUBLIC).build()
        }
        // Same id: a new word replaces the previous one instead of stacking.
        manager.notify(WORD_NOTIFICATION_ID, notification)
    }

    /** Removes the word notification, e.g. when every word has been hidden or learned. */
    fun cancelWord(context: Context) {
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(WORD_NOTIFICATION_ID)
    }

    private fun action(context: Context, requestCode: Int, label: String, action: String, word: Word) =
        Notification.Action.Builder(
            Icon.createWithResource(context, R.drawable.ic_stat_word),
            label,
            PendingIntent.getBroadcast(
                context,
                requestCode,
                Intent(context, NextWordReceiver::class.java)
                    .setAction(action)
                    .putExtra(NextWordReceiver.EXTRA_WORD_ID, word.id),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            ),
        ).build()

    fun serviceNotification(context: Context): Notification {
        ensureChannels(context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
        return builder(context, SERVICE_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_word)
            .setContentTitle("Word reminders are on")
            .setContentText("Waiting for your next screen-on or unlock")
            .setContentIntent(openApp(context, 1))
            .setOngoing(true)
            .build()
    }

    /**
     * The notification's large icon: the ghost mascot on a pale circle, with a
     * small coloured language tag. Happy for a word; surprised for a scroll nudge.
     */
    private fun badge(context: Context, label: String, color: Int, surprised: Boolean, size: Int = 192): Bitmap {
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val s = size.toFloat()

        paint.color = Color.rgb(0xDD, 0xEF, 0xF5)
        canvas.drawCircle(s / 2, s / 2, s / 2, paint)

        // The rendered ghost has room around it; draw it a bit larger than the circle.
        val ghost = BitmapFactory.decodeResource(
            context.resources,
            if (surprised) R.drawable.ghost_surprised else R.drawable.ghost_happy,
        )
        canvas.save()
        canvas.clipPath(Path().apply { addCircle(s / 2, s / 2, s / 2, Path.Direction.CW) })
        canvas.drawBitmap(ghost, null, RectF(-s * 0.14f, -s * 0.12f, s * 1.14f, s * 1.16f), paint)
        canvas.restore()

        // Language tag, kept inside the circle so round crops don't cut it off.
        val cx = s * 0.74f
        val cy = s * 0.74f
        val r = s * 0.16f
        paint.color = Color.WHITE
        canvas.drawCircle(cx, cy, r + s * 0.02f, paint)
        paint.color = color
        canvas.drawCircle(cx, cy, r, paint)
        paint.color = Color.WHITE
        paint.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        paint.textSize = r * 0.95f
        paint.textAlign = Paint.Align.CENTER
        canvas.drawText(label, cx, cy - (paint.descent() + paint.ascent()) / 2f, paint)
        return bitmap
    }

    /** A notification on the word channel, for [ExamNotifier]. */
    fun wordBuilder(context: Context): Notification.Builder {
        ensureChannels(context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
        return builder(context, WORD_CHANNEL).setSmallIcon(R.drawable.ic_stat_word)
    }

    fun badgeFor(context: Context, label: String, color: Int): Bitmap =
        badge(context, label, color, surprised = false)

    fun openAppIntent(context: Context): PendingIntent = openApp(context, 9)

    fun openRevisionIntent(context: Context): PendingIntent = openRevision(context)

    private fun builder(context: Context, channel: String): Notification.Builder =
        if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, channel)
        else @Suppress("DEPRECATION") Notification.Builder(context)

    /** Opens the app on the word's detail screen. */
    private fun openWord(context: Context, word: Word): PendingIntent =
        PendingIntent.getActivity(
            context,
            3,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(MainActivity.EXTRA_WORD, word.word)
                .putExtra(MainActivity.EXTRA_MEANING, word.meaning)
                .putExtra(MainActivity.EXTRA_LANG, word.lang),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    /** Opens the app on the arrest screen. */
    private fun openArrest(context: Context, arrest: Arrest): PendingIntent =
        PendingIntent.getActivity(
            context,
            6,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(MainActivity.EXTRA_ARREST_APP, arrest.app)
                .putExtra(MainActivity.EXTRA_ARREST_MINUTES, arrest.minutes),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    /** Opens the app on the revision screen. */
    private fun openRevision(context: Context): PendingIntent =
        PendingIntent.getActivity(
            context,
            8,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(MainActivity.EXTRA_REVISION, true),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    private fun openApp(context: Context, requestCode: Int): PendingIntent =
        PendingIntent.getActivity(
            context,
            requestCode,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    private fun ensureChannels(manager: NotificationManager) {
        if (Build.VERSION.SDK_INT < 26) return
        // Importance cannot be raised on an existing channel, hence the v2 id.
        manager.deleteNotificationChannel("word_of_the_moment")
        manager.deleteNotificationChannel("word_of_the_moment_v2")
        manager.createNotificationChannel(
            NotificationChannel(WORD_CHANNEL, "Word on unlock", NotificationManager.IMPORTANCE_HIGH)
                .apply {
                    description = "A word and its meaning, popping up when you unlock your phone"
                    setSound(null, null)
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 40)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
        )
        manager.createNotificationChannel(
            NotificationChannel(PATROL_CHANNEL, "App Usage Warnings", NotificationManager.IMPORTANCE_HIGH)
                .apply { description = "A warning when you pass your scrolling limit, then an arrest if you keep going" }
        )
        manager.createNotificationChannel(
            NotificationChannel(SUMMARY_CHANNEL, "Daily recap", NotificationManager.IMPORTANCE_DEFAULT)
                .apply { description = "One short summary of your screen time each evening" }
        )
        manager.createNotificationChannel(
            NotificationChannel(SERVICE_CHANNEL, "Background listener", NotificationManager.IMPORTANCE_MIN)
                .apply { description = "Keeps the app listening for screen-on and unlock events" }
        )
    }
}
