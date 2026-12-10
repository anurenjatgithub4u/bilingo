package com.dmonly.app

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.SharedPreferences
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.Process
import android.util.Log

/**
 * Times how long the user stays in their chosen apps and, once they pass their
 * limit, nudges them. Runs only while the phone is unlocked, on its own
 * background thread, and checks adaptively:
 *
 *  - fast (1.5 s) only while an app is blocked, so the block screen is quick;
 *  - in a tracked app, it sleeps until the moment the next nudge is due;
 *  - anywhere else, every [IDLE_POLL_MS].
 *
 * Hopping between tracked apps keeps the stretch going; a short trip elsewhere
 * (under [AWAY_GRACE_MS], e.g. replying to a message) doesn't end it either.
 * Locking the phone does.
 *
 * It also keeps today's time per counted app (social, video, games and the
 * picked apps), for the time-spent nudge and the daily-limit alerts. All of it
 * stays on the phone.
 */
class AppUsageTracker(private val context: Context) {
    private val thread = HandlerThread("BiLingoTracker", Process.THREAD_PRIORITY_BACKGROUND).apply { start() }
    private val handler = Handler(thread.looper)
    private val usage = context.getSystemService(UsageStatsManager::class.java)
    private val prefs = WordPrefs(context)
    private val config = Config(context)

    private var running = false
    private var startedAt = 0L
    private var lastQuery = 0L
    private var foreground: String? = null
    private var foregroundSince = 0L

    /** When the current stretch in tracked apps began, or 0 when not in one. */
    private var sessionStart = 0L

    /** When the user left the tracked apps mid-stretch, or 0. */
    private var awayFrom = 0L

    /** When Scroll Patrol warned about this stretch, or 0 before a warning. */
    private var warnedAt = 0L

    /** Today's time per counted app, kept current while unlocked. */
    private var day = 0L
    private var today = HashMap<String, Long>()

    /** Time up to here is already in [today]. */
    private var accountedAt = 0L

    private var lastBlockedIntercept = 0L

    private val tick = object : Runnable {
        override fun run() {
            if (!running) return
            val delay = try {
                poll()
            } catch (e: Exception) {
                Log.w("BiLingo", "tracker poll failed", e)
                IDLE_POLL_MS
            }
            if (running) handler.postDelayed(this, delay)
        }
    }

    fun start() = handler.post {
        if (running) return@post
        val hasBlocked = config.hasActiveBlocks(System.currentTimeMillis())
        if ((config.tracked.isEmpty() && !hasBlocked) || !hasUsageAccess(context)) return@post
        val now = System.currentTimeMillis()
        running = true
        startedAt = now
        // Look back a little so an app already open at unlock is picked up.
        lastQuery = now - LOOKBACK_MS
        foreground = null
        foregroundSince = 0L
        sessionStart = 0L
        awayFrom = 0L
        // Today's totals are read once a day; after that only live time is added.
        val midnight = UsageSummary.dayStart()
        if (day != midnight) {
            today = UsageSummary.todayTotals(context, config.tracked)
            day = midnight
        }
        accountedAt = now
        handler.post(tick)
        Log.d("BiLingo", "tracker started")
    }

    /** Ends the tracker's thread when the service goes away. */
    fun release() {
        stop()
        thread.quitSafely()
    }

    fun stop() = handler.post {
        if (!running) return@post
        account(foreground, foregroundSince, System.currentTimeMillis())
        running = false
        handler.removeCallbacks(tick)
        sessionStart = 0L
        awayFrom = 0L
        // Locking the phone is stopping, so a pending warning is cleared.
        clearWarning()
        Log.d("BiLingo", "tracker stopped")
    }

    /** Adds [pkg]'s time between [from] and [to] to today's totals, once. */
    private fun account(pkg: String?, from: Long, to: Long) {
        val start = maxOf(from, accountedAt)
        if (to > accountedAt) accountedAt = to
        if (pkg == null || to <= start) return
        if (UsageSummary.category(context, pkg, config.tracked) == null) return
        today[pkg] = (today[pkg] ?: 0L) + minOf(to - start, UsageSummary.MAX_STRETCH_MS)
    }

    /** Checks the app in front and returns how long to wait before the next check. */
    private fun poll(): Long {
        val tracked = config.tracked
        val now = System.currentTimeMillis()
        if (!hasUsageAccess(context) || (tracked.isEmpty() && !config.hasActiveBlocks(now))) {
            stop()
            return IDLE_POLL_MS
        }
        val midnight = UsageSummary.dayStart()
        if (day != midnight) {
            // A new day: today's totals start again.
            day = midnight
            today = HashMap()
            accountedAt = maxOf(accountedAt, midnight)
        }

        // Overlap the window a bit: events can land with a slightly older timestamp.
        val events = usage.queryEvents(lastQuery - OVERLAP_MS, now)
        lastQuery = now
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            if (event.eventType == RESUMED && event.timeStamp >= foregroundSince &&
                event.packageName != foreground
            ) {
                account(foreground, foregroundSince, event.timeStamp)
                foreground = event.packageName
                foregroundSince = event.timeStamp
            }
        }
        account(foreground, foregroundSince, now)

        val app = foreground
        if (app != null && app != context.packageName && config.isBlocked(app, now)) {
            interceptBlockedApp(app, config.blockedUntil(app) - now)
            sessionStart = 0L
            awayFrom = 0L
            clearWarning()
            return FAST_POLL_MS
        }

        if (app != null && UsageSummary.category(context, app, tracked) != null) checkDailyLimit(app, now)

        if (app == null || app !in tracked) {
            if (sessionStart != 0L) {
                // Stepped out: the stretch only ends after a real break.
                if (awayFrom == 0L) awayFrom = maxOf(foregroundSince, sessionStart)
                if (now - awayFrom >= AWAY_GRACE_MS) {
                    sessionStart = 0L
                    awayFrom = 0L
                    // Left the tracked apps: stopped in time.
                    clearWarning()
                } else {
                    return nextDelay(now, awayFrom + AWAY_GRACE_MS)
                }
            }
            return nextDelay(now, null)
        }

        awayFrom = 0L
        if (sessionStart == 0L) sessionStart = maxOf(foregroundSince, startedAt)
        val minutes = config.limitMinutes
        val limitAt = sessionStart + minutes * 60_000L
        if (config.mascot == "police") return patrol(app, minutes, now, limitAt)
        if (now >= limitAt) {
            if (canNudge(now)) {
                Log.d("BiLingo", "limit reached: $minutes min in $app")
                prefs.lastUsageNudgeAt = now
                WordNotifier.onScrollLimit(context, appLabel(app), minutes, today[app] ?: 0L)
                // The next nudge waits for another full stretch.
                sessionStart = now
            } else {
                return nextDelay(now, now + IDLE_POLL_MS)
            }
        }
        return nextDelay(now, sessionStart + minutes * 60_000L)
    }

    /** Scroll Patrol: warn at the limit, arrest after [GRACE_MINUTES] more. */
    private fun patrol(app: String, minutes: Int, now: Long, limitAt: Long): Long {
        if (warnedAt == 0L) {
            if (now >= limitAt && canNudge(now)) {
                Log.d("BiLingo", "patrol warning: $minutes min in $app")
                warnedAt = now
                prefs.lastUsageNudgeAt = now
                prefs.countWarning()
                WordNotifier.onScrollWarning(context, appLabel(app), minutes, GRACE_MINUTES, today[app] ?: 0L)
            }
            return nextDelay(now, if (warnedAt == 0L) maxOf(limitAt, now + IDLE_POLL_MS) else warnedAt + GRACE_MINUTES * 60_000L)
        }
        val arrestAt = warnedAt + GRACE_MINUTES * 60_000L
        if (now >= arrestAt) {
            val total = ((now - sessionStart) / 60_000L).toInt()
            Log.d("BiLingo", "patrol arrest: $total min in $app")
            WordNotifier.onArrest(context, appLabel(app), total, app)
            warnedAt = 0L
            // The next warning waits for another full stretch.
            sessionStart = now
            return nextDelay(now, now + minutes * 60_000L)
        }
        return nextDelay(now, arrestAt)
    }

    /** Alerts once at 80% and once at 100% of today's limit, in a counted app. */
    private fun checkDailyLimit(app: String, now: Long) {
        val limitMs = config.dailyLimitMinutes * 60_000L
        if (limitMs <= 0) return
        val used = today.values.sum()
        val level = when {
            used >= limitMs -> 100
            used >= limitMs * 8 / 10 -> 80
            else -> return
        }
        if (level <= prefs.dailyAlertLevel || !canNudge(now, rateLimit = false)) return
        prefs.dailyAlertLevel = level
        prefs.lastUsageNudgeAt = now
        WordNotifier.onDailyLimit(context, level, used, limitMs, appLabel(app))
    }

    /**
     * Whether a usage nudge may show now: not snoozed, not in quiet hours, not
     * on a call, and not right after another one.
     */
    private fun canNudge(now: Long, rateLimit: Boolean = true): Boolean {
        if (now < prefs.snoozeUntil || prefs.inQuietHours()) return false
        if (rateLimit && now - prefs.lastUsageNudgeAt < MIN_NUDGE_GAP_MS) return false
        val audio = context.getSystemService(AudioManager::class.java)
        val mode = audio?.mode ?: AudioManager.MODE_NORMAL
        return mode != AudioManager.MODE_IN_CALL && mode != AudioManager.MODE_IN_COMMUNICATION
    }

    /** Waits until [dueAt] (the next thing that could happen), within sane bounds. */
    private fun nextDelay(now: Long, dueAt: Long?): Long {
        if (config.hasActiveBlocks(now)) return FAST_POLL_MS
        if (dueAt == null) return IDLE_POLL_MS
        return (dueAt - now).coerceIn(MIN_POLL_MS, MAX_POLL_MS)
    }

    /** [leftMs] is how long the block still runs; the block screen shows it. */
    private fun interceptBlockedApp(app: String, leftMs: Long) {
        val now = System.currentTimeMillis()
        if (now - lastBlockedIntercept < 1500L) return // debounce
        lastBlockedIntercept = now
        Log.d("BiLingo", "Intercepting blocked app: $app")

        // 1. Send the blocked app to the background with the Home screen.
        try {
            val homeIntent = android.content.Intent(android.content.Intent.ACTION_MAIN).apply {
                addCategory(android.content.Intent.CATEGORY_HOME)
                flags = android.content.Intent.FLAG_ACTIVITY_NEW_TASK
            }
            context.startActivity(homeIntent)
        } catch (_: Exception) {}

        // 2. Show the block screen (needs "Display over other apps").
        try {
            val blockIntent = android.content.Intent(context, BlockActivity::class.java).apply {
                putExtra(BlockActivity.EXTRA_APP_LABEL, appLabel(app))
                putExtra(BlockActivity.EXTRA_REMAINING, BlockActivity.remainingText(leftMs))
                flags = android.content.Intent.FLAG_ACTIVITY_NEW_TASK or android.content.Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            context.startActivity(blockIntent)
        } catch (_: Exception) {}
    }

    /** Stopped within the grace period: counted as a warning heeded. */
    private fun clearWarning() {
        if (warnedAt == 0L) return
        warnedAt = 0L
        prefs.countHeeded()
        WordNotifier.cancelWarning(context)
    }

    private fun appLabel(pkg: String): String = try {
        val pm = context.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
    } catch (e: Exception) {
        pkg
    }

    /**
     * Settings the tracker reads every check, kept in memory and refreshed only
     * when they change, instead of re-reading and re-parsing them each time.
     */
    private class Config(private val context: Context) : SharedPreferences.OnSharedPreferenceChangeListener {
        private val words = context.applicationContext.getSharedPreferences("word_prefs", Context.MODE_PRIVATE)
        private val flutter = context.applicationContext
            .getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

        @Volatile var tracked: Set<String> = emptySet()
        @Volatile var limitMinutes = 5
        @Volatile var mascot = "police"
        @Volatile var dailyLimitMinutes = WordPrefs.DEFAULT_DAILY_LIMIT

        /** Blocked package → when its block ends. */
        @Volatile private var blocks: Map<String, Long> = emptyMap()

        init {
            reload()
            // Listeners are held weakly; this object lives as long as the tracker.
            words.registerOnSharedPreferenceChangeListener(this)
            flutter.registerOnSharedPreferenceChangeListener(this)
        }

        fun reload() {
            val p = WordPrefs(context)
            tracked = p.trackedApps
            limitMinutes = p.limitMinutes
            mascot = p.mascot
            dailyLimitMinutes = WordPrefs.dailyLimitMinutes(context)
            val map = HashMap<String, Long>()
            for (b in p.getActiveBlockedApps()) {
                val pkg = b["packageName"] as? String ?: continue
                val end = (b["endTime"] as? Number)?.toLong() ?: continue
                map[pkg] = maxOf(end, map[pkg] ?: 0L)
            }
            blocks = map
        }

        fun hasActiveBlocks(now: Long) = blocks.values.any { it > now }

        fun isBlocked(pkg: String, now: Long) = (blocks[pkg] ?: 0L) > now

        /** When [pkg]'s block ends, or 0 when it has none. */
        fun blockedUntil(pkg: String) = blocks[pkg] ?: 0L

        override fun onSharedPreferenceChanged(sp: SharedPreferences?, key: String?) {
            // Word counters change all the time; only settings matter here.
            if (sp === words && key != null && key !in WATCHED) return
            reload()
        }

        companion object {
            private val WATCHED = setOf("tracked_apps", "limit_minutes", "mascot", "blocked_apps")
        }
    }

    companion object {
        /** Foreground event: ACTIVITY_RESUMED (API 29+) has the same value. */
        @Suppress("DEPRECATION")
        private val RESUMED =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) UsageEvents.Event.ACTIVITY_RESUMED
            else UsageEvents.Event.MOVE_TO_FOREGROUND

        private const val FAST_POLL_MS = 1_500L
        private const val IDLE_POLL_MS = 10_000L
        private const val MIN_POLL_MS = 3_000L
        private const val MAX_POLL_MS = 30_000L

        /** A trip out of the tracked apps shorter than this doesn't end a stretch. */
        private const val AWAY_GRACE_MS = 45_000L

        /** Usage nudges are at least this far apart. */
        private const val MIN_NUDGE_GAP_MS = 5 * 60_000L

        /** Minutes Scroll Patrol waits after the warning before an arrest. */
        const val GRACE_MINUTES = 5
        private const val LOOKBACK_MS = 5 * 60_000L
        private const val OVERLAP_MS = 2_000L

        /** Usage access is an app-op the user flips in Settings, not a runtime permission. */
        fun hasUsageAccess(context: Context): Boolean {
            val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= 29) {
                ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
            } else {
                @Suppress("DEPRECATION")
                ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
            }
            return mode == AppOpsManager.MODE_ALLOWED
        }
    }
}
