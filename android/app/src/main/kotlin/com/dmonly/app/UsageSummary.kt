package com.dmonly.app

import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import java.util.Calendar
import java.util.concurrent.ConcurrentHashMap

/**
 * How long social, video and game apps were open, hour by hour, today and on
 * each of the last seven days, for the Your Time screen. Only durations from
 * Android's usage events; never what happened inside an app. Nothing leaves
 * the phone.
 *
 * Finished days never change, so they are read once a day and cached; later
 * calls only read today's events. App icons are cached too.
 */
object UsageSummary {
    private const val PAST_DAYS = 7
    private const val MAX_APPS = 12
    private const val HOURS = 24
    private const val HOUR_MS = 3_600_000L

    /**
     * Longest single stretch counted. A screen left on with an app open reports
     * no end, which would otherwise look like many hours of use.
     */
    const val MAX_STRETCH_MS = 3 * HOUR_MS

    private val SOCIAL = setOf(
        "com.instagram.android",
        "com.facebook.katana",
        "com.zhiliaoapp.musically",
        "com.ss.android.ugc.trill",
        "com.snapchat.android",
        "com.twitter.android",
        "com.reddit.frontpage",
        "in.mohalla.sharechat",
        "in.mohalla.video",
        "com.eterno.shortvideos",
        "com.pinterest",
    )
    private val VIDEO = setOf("com.google.android.youtube", "com.netflix.mediaclient")

    /** Package → "social", "video", "games" or "" (not counted); fixed per install. */
    private val categories = ConcurrentHashMap<String, String>()

    /** Package → small PNG icon, for the Your Time list. */
    private val icons = ConcurrentHashMap<String, ByteArray>()

    /** Cached finished days, valid while today starts at [pastKey]. */
    private var pastKey = 0L
    private var pastPerApp: Map<String, LongArray> = emptyMap()
    private var pastAnyUse = BooleanArray(0)

    private fun baseCategory(info: ApplicationInfo): String {
        val pkg = info.packageName
        if (pkg in SOCIAL) return "social"
        if (pkg in VIDEO) return "video"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            when (info.category) {
                ApplicationInfo.CATEGORY_SOCIAL -> return "social"
                ApplicationInfo.CATEGORY_VIDEO -> return "video"
                ApplicationInfo.CATEGORY_GAME -> return "games"
            }
        }
        @Suppress("DEPRECATION")
        if (info.flags and ApplicationInfo.FLAG_IS_GAME != 0) return "games"
        return ""
    }

    /**
     * "social", "video", "games", "other" (an app the user picked), or null for
     * an app that isn't counted towards screen time.
     */
    fun category(context: Context, pkg: String, tracked: Set<String>): String? {
        if (pkg == context.packageName) return null
        val base = categories.getOrPut(pkg) {
            try {
                baseCategory(context.packageManager.getApplicationInfo(pkg, 0))
            } catch (e: PackageManager.NameNotFoundException) {
                ""
            }
        }
        return base.ifEmpty { if (pkg in tracked) "other" else null }
    }

    /** Local midnight [daysAgo] days ago. */
    fun dayStart(daysAgo: Int = 0): Long = Calendar.getInstance().run {
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
        add(Calendar.DAY_OF_YEAR, -daysAgo)
        timeInMillis
    }

    /**
     * Walks usage events between [from] and [to], calling [segment] for each
     * stretch an app spent in front. Screen-off ends a stretch.
     */
    private fun walk(context: Context, from: Long, to: Long, segment: (String, Long, Long) -> Unit) {
        val usage = context.getSystemService(UsageStatsManager::class.java) ?: return
        val events = usage.queryEvents(from, to)
        val event = UsageEvents.Event()
        var current: String? = null
        var since = 0L
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            @Suppress("DEPRECATION")
            when (event.eventType) {
                UsageEvents.Event.MOVE_TO_FOREGROUND -> {
                    current?.let { segment(it, since, event.timeStamp) }
                    current = event.packageName
                    since = event.timeStamp
                }
                UsageEvents.Event.MOVE_TO_BACKGROUND -> if (current == event.packageName) {
                    segment(event.packageName, since, event.timeStamp)
                    current = null
                }
                UsageEvents.Event.SCREEN_NON_INTERACTIVE -> {
                    current?.let { segment(it, since, event.timeStamp) }
                    current = null
                }
            }
        }
        current?.let { segment(it, since, to) }
    }

    /**
     * Today's time in each counted app since midnight, for the tracker's
     * running totals. One read of today's events.
     */
    fun todayTotals(context: Context, tracked: Set<String>): HashMap<String, Long> {
        val totals = HashMap<String, Long>()
        if (!AppUsageTracker.hasUsageAccess(context)) return totals
        val start = dayStart()
        val now = System.currentTimeMillis()
        walk(context, start, now) { pkg, from, to ->
            if (category(context, pkg, tracked) == null) return@walk
            val ms = minOf(to, from + MAX_STRETCH_MS, now) - maxOf(from, start)
            if (ms > 0) totals[pkg] = (totals[pkg] ?: 0L) + ms
        }
        return totals
    }

    @Synchronized
    fun load(context: Context, iconPng: (android.graphics.drawable.Drawable) -> ByteArray): Map<String, Any> {
        if (!AppUsageTracker.hasUsageAccess(context)) return mapOf("granted" to false)

        // Oldest first; the last start is today's.
        val starts = LongArray(PAST_DAYS + 1) { dayStart(PAST_DAYS - it) }
        val todayStart = starts.last()
        val now = System.currentTimeMillis()
        val slots = starts.size * HOURS

        /** Splits one stretch across the hours and days it covers, up to [limit]. */
        fun add(perApp: HashMap<String, LongArray>, anyUse: BooleanArray, pkg: String, from: Long, to: Long, limit: Long) {
            val totals = perApp.getOrPut(pkg) { LongArray(slots) }
            val end = minOf(to, from + MAX_STRETCH_MS, limit)
            var t = maxOf(from, starts[0])
            while (t < end) {
                val day = starts.indexOfLast { it <= t }
                val nextDay = if (day + 1 < starts.size) starts[day + 1] else Long.MAX_VALUE
                val hour = ((t - starts[day]) / HOUR_MS).toInt().coerceAtMost(HOURS - 1)
                // The last hour runs to midnight, so a 25-hour day still adds up.
                val hourEnd = if (hour == HOURS - 1) nextDay else starts[day] + (hour + 1) * HOUR_MS
                val stop = minOf(end, hourEnd)
                totals[day * HOURS + hour] += stop - t
                anyUse[day] = true
                t = stop
            }
        }

        // Finished days: read once per day.
        if (pastKey != todayStart) {
            val past = HashMap<String, LongArray>()
            val any = BooleanArray(starts.size)
            walk(context, starts[0], todayStart) { pkg, from, to -> add(past, any, pkg, from, to, todayStart) }
            pastPerApp = past
            pastAnyUse = any
            pastKey = todayStart
        }
        val perApp = HashMap<String, LongArray>()
        for ((pkg, totals) in pastPerApp) perApp[pkg] = totals.copyOf()
        val anyUse = pastAnyUse.copyOf()
        walk(context, todayStart, now) { pkg, from, to -> add(perApp, anyUse, pkg, from, to, now) }

        val pm = context.packageManager
        val tracked = WordPrefs(context).trackedApps
        val hourly = LongArray(slots)
        val todayFrom = (starts.size - 1) * HOURS
        val apps = ArrayList<Pair<Long, Map<String, Any>>>()
        val totalsByCategory = HashMap<String, Long>()
        val appDays = ArrayList<Map<String, Any>>()
        for ((pkg, totals) in perApp) {
            val cat = category(context, pkg, tracked) ?: continue
            for (i in totals.indices) hourly[i] += totals[i]
            val label = try {
                pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
            } catch (e: PackageManager.NameNotFoundException) {
                pkg
            }
            appDays.add(
                mapOf(
                    "package" to pkg,
                    "label" to label,
                    "dayMs" to List(starts.size) { d ->
                        totals.copyOfRange(d * HOURS, (d + 1) * HOURS).sum()
                    },
                ),
            )
            var today = 0L
            for (i in todayFrom until slots) today += totals[i]
            if (today > 0) {
                totalsByCategory[cat] = (totalsByCategory[cat] ?: 0L) + today
                apps.add(today to mapOf("package" to pkg, "category" to cat, "todayMs" to today))
            }
        }
        // Labels and icons only for the apps shown; every app counts in the totals.
        val shown = apps.sortedByDescending { it.first }.take(MAX_APPS).mapNotNull { (_, app) ->
            val pkg = app["package"] as String
            val info = try {
                pm.getApplicationInfo(pkg, 0)
            } catch (e: PackageManager.NameNotFoundException) {
                return@mapNotNull null
            }
            val icon = icons.getOrPut(pkg) { iconPng(pm.getApplicationIcon(info)) }
            app + mapOf("label" to pm.getApplicationLabel(info).toString(), "icon" to icon)
        }
        return mapOf(
            "granted" to true,
            "apps" to shown,
            "categories" to totalsByCategory,
            "hourly" to hourly.toList(),
            "hasData" to anyUse.toList(),
            "appDays" to appDays,
        )
    }
}
