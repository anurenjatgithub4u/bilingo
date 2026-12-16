package com.dmonly.app

import android.content.Context

/** User settings, stored natively so the service can read them without Flutter running. */
class WordPrefs(context: Context) {
    private val prefs = context.applicationContext
        .getSharedPreferences("word_prefs", Context.MODE_PRIVATE)

    /**
     * Removes what belongs to the learner (words shown, revision, streak,
     * patrol record) and keeps the phone's settings. See Account in Flutter.
     */
    fun clearLearner() {
        val edit = prefs.edit()
        for (key in prefs.all.keys) if (key !in PHONE_SETTINGS) edit.remove(key)
        edit.apply()
    }

    var enabled: Boolean
        get() = prefs.getBoolean("enabled", false)
        set(v) = prefs.edit().putBoolean("enabled", v).apply()

    var onScreenOn: Boolean
        get() = prefs.getBoolean("on_screen_on", true)
        set(v) = prefs.edit().putBoolean("on_screen_on", v).apply()

    var onUnlock: Boolean
        get() = prefs.getBoolean("on_unlock", true)
        set(v) = prefs.edit().putBoolean("on_unlock", v).apply()

    /** Subset of [Languages.codes]. */
    var languages: Set<String>
        // Drops codes the app no longer ships from older settings.
        get() = (prefs.getStringSet("languages", null) ?: Languages.codes)
            .intersect(Languages.codes)
            .ifEmpty { Languages.codes }
        set(v) = prefs.edit().putStringSet("languages", v.toSet()).apply()

    /** Packages whose continuous use is timed; empty turns app tracking off. */
    var trackedApps: Set<String>
        get() = prefs.getStringSet("tracked_apps", null)?.toSet() ?: emptySet()
        set(v) = prefs.edit().putStringSet("tracked_apps", v.toSet()).apply()

    /** Minutes in a row in tracked apps before the "learn something new" nudge. */
    var limitMinutes: Int
        get() = prefs.getInt("limit_minutes", 5)
        set(v) = prefs.edit().putInt("limit_minutes", v).apply()

    /** A word on every 1st, 2nd or 3rd unlock. */
    var unlockEvery: Int
        get() = prefs.getInt("unlock_every", 2).coerceIn(1, 3)
        set(v) = prefs.edit().putInt("unlock_every", v.coerceIn(1, 3)).apply()

    /** New words a day from unlocks; 0 means no limit. */
    var dailyWordCap: Int
        get() = prefs.getInt("daily_word_cap", 30).coerceAtLeast(0)
        set(v) = prefs.edit().putInt("daily_word_cap", v.coerceAtLeast(0)).apply()

    /** Unlocks since the last one that was allowed to show something. */
    var unlocksSkipped: Int
        get() = prefs.getInt("unlocks_skipped", 0)
        set(v) = prefs.edit().putInt("unlocks_skipped", v).apply()

    /** When the last wake-up was handled, and what it showed ("skip", "word", "revision", "quiz"). */
    var lastWakeAt: Long
        get() = prefs.getLong("last_wake_at", 0L)
        set(v) = prefs.edit().putLong("last_wake_at", v).apply()

    var lastWakeKind: String
        get() = prefs.getString("last_wake_kind", "") ?: ""
        set(v) = prefs.edit().putString("last_wake_kind", v).apply()

    /** Ids of the words shown today, oldest first. */
    val todayWordIds: List<Long>
        get() {
            if (prefs.getString("today_words_date", null) != today()) return emptyList()
            val array = try {
                org.json.JSONArray(prefs.getString("today_words", "[]"))
            } catch (e: Exception) {
                org.json.JSONArray()
            }
            return (0 until array.length()).map { array.getLong(it) }
        }

    fun addTodayWord(id: Long) {
        val ids = todayWordIds.filter { it != id } + id
        prefs.edit()
            .putString("today_words_date", today())
            // A busy day with no limit still keeps only what a revision can use.
            .putString("today_words", org.json.JSONArray(ids.takeLast(MAX_TODAY_WORDS)).toString())
            .apply()
    }

    /** Exam questions shown today on unlock ("exam:index"), oldest first. */
    val todayExamKeys: List<String>
        get() {
            if (prefs.getString("today_exams_date", null) != today()) return emptyList()
            val array = try {
                org.json.JSONArray(prefs.getString("today_exams", "[]"))
            } catch (e: Exception) {
                org.json.JSONArray()
            }
            return (0 until array.length()).map { array.getString(it) }
        }

    fun addTodayExam(key: String) {
        val keys = todayExamKeys.filter { it != key } + key
        prefs.edit()
            .putString("today_exams_date", today())
            .putString("today_exams", org.json.JSONArray(keys.takeLast(MAX_TODAY_WORDS)).toString())
            .apply()
    }

    /** Exam questions missed in a revision ("exam:index"); they come back until right. */
    var examMistakes: Set<String>
        get() = prefs.getStringSet("exam_mistakes", null)?.toSet() ?: emptySet()
        set(v) = prefs.edit().putStringSet("exam_mistakes", v.toSet()).apply()

    // ── The streak, as the app last told it (see StreakReceiver) ──

    /** Days in the selected subject's streak. */
    var streakDays: Int
        get() = prefs.getInt("app_streak_days", 0)
        set(v) = prefs.edit().putInt("app_streak_days", v).apply()

    /** "English", "UPSC": the selected subject. */
    var streakSubject: String
        get() = prefs.getString("app_streak_subject", "") ?: ""
        set(v) = prefs.edit().putString("app_streak_subject", v).apply()

    var streakExam: Boolean
        get() = prefs.getBoolean("app_streak_exam", false)
        set(v) = prefs.edit().putBoolean("app_streak_exam", v).apply()

    /** The last day (yyyy-MM-dd) that counted for the streak; empty for none. */
    var streakLastDay: String
        get() = prefs.getString("app_streak_last_day", "") ?: ""
        set(v) = prefs.edit().putString("app_streak_last_day", v).apply()

    /** The hour the learner usually learns at, as the app worked it out; -1 unknown. */
    var habitHour: Int
        get() = prefs.getInt("app_habit_hour", -1)
        set(v) = prefs.edit().putInt("app_habit_hour", v).apply()

    /** The last streak reminder sent, as "yyyy-MM-dd:slot". */
    var streakReminderSent: String
        get() = prefs.getString("streak_reminder_sent", "") ?: ""
        set(v) = prefs.edit().putString("streak_reminder_sent", v).apply()

    /** "We miss you" reminders since the learner last learned; they stop at 2. */
    var comebacksSent: Int
        get() = prefs.getInt("comebacks_sent", 0)
        set(v) = prefs.edit().putInt("comebacks_sent", v).apply()

    var lastComebackDay: String
        get() = prefs.getString("last_comeback_day", "") ?: ""
        set(v) = prefs.edit().putString("last_comeback_day", v).apply()

    /** Words in the revision waiting to be done today; 0 when none is waiting. */
    var revisionPending: Int
        get() = todayInt("revision_pending")
        set(v) = putTodayInt("revision_pending", v)

    /** The word count (10, 20, 30...) at which today's last revision was offered. */
    var checkpointAt: Int
        get() = todayInt("checkpoint_at")
        set(v) = putTodayInt("checkpoint_at", v)

    /** Revisions offered today and replaced by the next one without being done. */
    var revisionsIgnored: Int
        get() = todayInt("revisions_ignored")
        set(v) = putTodayInt("revisions_ignored", v)

    /** Counts allowed unlocks while revisions are being ignored; every third is a quiz. */
    var quizTick: Int
        get() = prefs.getInt("quiz_tick", 0)
        set(v) = prefs.edit().putInt("quiz_tick", v).apply()

    private fun todayInt(key: String): Int =
        if (prefs.getString("${key}_date", null) == today()) prefs.getInt(key, 0) else 0

    private fun putTodayInt(key: String, v: Int) =
        prefs.edit().putString("${key}_date", today()).putInt(key, v).apply()

    /** "police" (Scroll Patrol, the default) or "ghost"; set from the app. */
    var mascot: String
        get() = prefs.getString("mascot", "police") ?: "police"
        set(v) = prefs.edit().putString("mascot", v).apply()

    /**
     * Scroll Patrol arrests the app has not collected yet, as a JSON array of
     * {at, app, minutes}. Kept short so a long absence can't grow it forever.
     */
    fun recordArrest(app: String, minutes: Int, pkg: String) {
        val list = try {
            org.json.JSONArray(prefs.getString("arrests", "[]"))
        } catch (e: Exception) {
            org.json.JSONArray()
        }
        list.put(
            org.json.JSONObject()
                .put("at", System.currentTimeMillis())
                .put("app", app)
                .put("package", pkg)
                .put("minutes", minutes),
        )
        while (list.length() > MAX_ARRESTS) list.remove(0)
        prefs.edit().putString("arrests", list.toString()).apply()
    }

    /** Scroll Patrol warnings ever given, and how many the user stopped for. */
    val patrolWarnings: Int get() = prefs.getInt("patrol_warnings", 0)
    val patrolHeeded: Int get() = prefs.getInt("patrol_heeded", 0)

    fun countWarning() = prefs.edit().putInt("patrol_warnings", patrolWarnings + 1).apply()
    fun countHeeded() = prefs.edit().putInt("patrol_heeded", patrolHeeded + 1).apply()

    /** Returns the uncollected arrests (JSON array text) and clears them. */
    fun takeArrests(): String {
        val json = prefs.getString("arrests", "[]") ?: "[]"
        prefs.edit().remove("arrests").apply()
        return json
    }

    var lastShownAt: Long
        get() = prefs.getLong("last_shown_at", 0L)
        set(v) = prefs.edit().putLong("last_shown_at", v).apply()

    /** The most recently shown word, so an unlock can re-alert it. */
    var lastWord: Word?
        get() {
            val word = prefs.getString("last_word", null) ?: return null
            val meaning = prefs.getString("last_meaning", null) ?: return null
            return Word(prefs.getLong("last_id", -1), prefs.getString("last_lang", "en") ?: "en", word, meaning)
        }
        set(v) {
            if (v == null) return
            prefs.edit().putString("last_word", v.word).putString("last_meaning", v.meaning)
                .putString("last_lang", v.lang).putLong("last_id", v.id).apply()
        }

    /** Words shown so far today (local date). Resets itself when the date changes. */
    val shownToday: Int
        get() = if (prefs.getString("today_date", null) == today()) prefs.getInt("today_count", 0) else 0

    fun recordShown() {
        val count = shownToday + 1
        val editor = prefs.edit().putString("today_date", today()).putInt("today_count", count)
        // A day with at least one word extends the streak; a missed day restarts it.
        val last = prefs.getString("streak_date", null)
        if (last != today()) {
            val yesterday = java.time.LocalDate.now().minusDays(1).toString()
            val streak = if (last == yesterday) prefs.getInt("streak", 0) + 1 else 1
            editor.putString("streak_date", today()).putInt("streak", streak)
        }
        editor.apply()
    }

    /** Consecutive days with a word shown, ending today or yesterday (0 once broken). */
    val streak: Int
        get() {
            val last = prefs.getString("streak_date", null) ?: return 0
            val yesterday = java.time.LocalDate.now().minusDays(1).toString()
            return if (last == today() || last == yesterday) prefs.getInt("streak", 0) else 0
        }

    private fun today(): String = java.time.LocalDate.now().toString()

    /** Active and scheduled blocked apps JSON. */
    var blockedAppsJson: String
        get() = prefs.getString("blocked_apps", "[]") ?: "[]"
        set(v) = prefs.edit().putString("blocked_apps", v).apply()

    fun getActiveBlockedApps(): List<Map<String, Any>> {
        val raw = blockedAppsJson
        val result = mutableListOf<Map<String, Any>>()
        val now = System.currentTimeMillis()
        try {
            val array = org.json.JSONArray(raw)
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                val endTime = obj.optLong("endTime", 0L)
                val isActive = obj.optBoolean("isActive", true)
                if (isActive && endTime > now) {
                    val map = mutableMapOf<String, Any>()
                    val keys = obj.keys()
                    while (keys.hasNext()) {
                        val key = keys.next()
                        map[key] = obj.get(key)
                    }
                    result.add(map)
                }
            }
        } catch (_: Exception) {}
        return result
    }

    fun isAppBlocked(pkg: String): Boolean {
        val now = System.currentTimeMillis()
        try {
            val array = org.json.JSONArray(blockedAppsJson)
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                val p = obj.optString("packageName", "")
                val endTime = obj.optLong("endTime", 0L)
                val isActive = obj.optBoolean("isActive", true)
                if (p == pkg && isActive && endTime > now) {
                    return true
                }
            }
        } catch (_: Exception) {}
        return false
    }

    fun unblockApp(pkg: String) {
        try {
            val array = org.json.JSONArray(blockedAppsJson)
            val newArray = org.json.JSONArray()
            for (i in 0 until array.length()) {
                val obj = array.getJSONObject(i)
                if (obj.optString("packageName", "") != pkg) {
                    newArray.put(obj)
                }
            }
            blockedAppsJson = newArray.toString()
        } catch (_: Exception) {}
    }

    /** No usage nudges until this time (the notification's "Snooze 30 min"). */
    var snoozeUntil: Long
        get() = prefs.getLong("snooze_until", 0L)
        set(v) = prefs.edit().putLong("snooze_until", v).apply()

    /** No usage nudges from [QUIET_START] to [QUIET_END] o'clock. */
    var quietHours: Boolean
        get() = prefs.getBoolean("quiet_hours", false)
        set(v) = prefs.edit().putBoolean("quiet_hours", v).apply()

    /** English words also show their Malayalam meaning (assets/meanings_ml.json). */
    var malayalam: Boolean
        get() = prefs.getBoolean("meanings_ml", false)
        set(v) = prefs.edit().putBoolean("meanings_ml", v).apply()

    /** Exams whose questions show on unlock instead of words (exam-only learners). */
    var unlockExams: List<String>
        get() = prefs.getString("unlock_exams", "")!!.split(',').filter { it.isNotBlank() }
        set(v) = prefs.edit().putString("unlock_exams", v.joinToString(",")).apply()

    /** Kerala PSC unlock questions in Malayalam. */
    var pscMalayalam: Boolean
        get() = prefs.getBoolean("psc_malayalam", true)
        set(v) = prefs.edit().putBoolean("psc_malayalam", v).apply()

    /** Which of [unlockExams] asks next. */
    var examTurn: Int
        get() = prefs.getInt("exam_turn", 0)
        set(v) = prefs.edit().putInt("exam_turn", v).apply()

    /** How far through its questions [exam] is. */
    fun examCursor(exam: String): Int = prefs.getInt("exam_cursor_$exam", 0)

    fun setExamCursor(exam: String, value: Int) =
        prefs.edit().putInt("exam_cursor_$exam", value).apply()

    /** One short recap of the day's screen time in the evening. */
    var eveningSummary: Boolean
        get() = prefs.getBoolean("evening_summary", true)
        set(v) = prefs.edit().putBoolean("evening_summary", v).apply()

    /** Last usage nudge of any kind, so they never come in a burst. */
    var lastUsageNudgeAt: Long
        get() = prefs.getLong("last_usage_nudge_at", 0L)
        set(v) = prefs.edit().putLong("last_usage_nudge_at", v).apply()

    /** The highest daily-limit alert (0, 80 or 100 percent) already sent today. */
    var dailyAlertLevel: Int
        get() = if (prefs.getString("daily_alert_date", null) == today()) prefs.getInt("daily_alert_level", 0) else 0
        set(v) = prefs.edit().putString("daily_alert_date", today()).putInt("daily_alert_level", v).apply()

    /** Whether today's evening recap was already sent. */
    var summarySentToday: Boolean
        get() = prefs.getString("summary_date", null) == today()
        set(v) { if (v) prefs.edit().putString("summary_date", today()).apply() }

    fun inQuietHours(hour: Int = java.time.LocalTime.now().hour): Boolean =
        quietHours && (hour >= QUIET_START || hour < QUIET_END)

    companion object {
        private const val MAX_ARRESTS = 50

        /** Settings of the phone rather than of whoever learns on it. */
        private val PHONE_SETTINGS = setOf(
            "enabled", "on_screen_on", "on_unlock", "languages", "tracked_apps",
            "limit_minutes", "unlock_every", "daily_word_cap", "quiet_hours",
            "snooze_until", "evening_summary", "blocked_apps", "meanings_ml",
            "unlock_exams", "psc_malayalam", "mascot",
            "last_usage_nudge_at", "daily_alert_date", "daily_alert_level", "summary_date",
        )
        private const val MAX_TODAY_WORDS = 60
        const val QUIET_START = 22
        const val QUIET_END = 7

        /**
         * Today's screen-time limit in minutes, as the Your Time screen sets it
         * (Flutter keeps it in its own preferences): today's custom limit, else
         * the weekday schedule, else the default.
         */
        fun dailyLimitMinutes(context: Context): Int {
            val f = context.applicationContext
                .getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            fun int(key: String): Int? = when (val v = f.all["flutter.$key"]) {
                is Long -> v.toInt()
                is Int -> v
                else -> null
            }
            val today = java.time.LocalDate.now()
            if (f.getString("flutter.screen_time_today_custom_date", null) == today.toString()) {
                int("screen_time_today_custom_limit_minutes")?.let { return it }
            }
            if (f.getBoolean("flutter.screen_time_weekly_schedule_enabled", false)) {
                try {
                    val week = org.json.JSONObject(f.getString("flutter.screen_time_weekly_schedule", "{}") ?: "{}")
                    val key = today.dayOfWeek.value.toString()
                    if (week.has(key)) return week.getInt(key)
                } catch (_: Exception) {}
            }
            // Same fallback as the app: the onboarding estimate, then two hours.
            return int("screen_time_default_limit_minutes")
                ?: int("scroll_hours_estimate")?.takeIf { it > 0 }?.let { it * 60 }
                ?: DEFAULT_DAILY_LIMIT
        }

        const val DEFAULT_DAILY_LIMIT = 120
    }
}
