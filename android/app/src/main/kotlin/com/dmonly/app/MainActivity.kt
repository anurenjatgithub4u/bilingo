package com.dmonly.app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.media.AudioAttributes
import android.media.SoundPool
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.Locale

/** Flutter host plus the channel the home screen uses to control the word service. */
class MainActivity : FlutterActivity() {
    private var pendingPermission: MethodChannel.Result? = null
    private var channel: MethodChannel? = null

    /** Word from a tapped notification that Flutter has not picked up yet. */
    private var launchWord: Map<String, String>? = null

    /** Arrest from a tapped Scroll Patrol notification, likewise. */
    private var launchArrest: Map<String, Any>? = null

    /** Whether a tapped revision notification opened the app, likewise. */
    private var launchRevision = false

    /** Exam question from a tapped notification's Details, likewise. */
    private var launchExam: Map<String, String>? = null

    /** Says words aloud on the word screen; made on first use. */
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    /** Requests made while the voice starts up, each with the reply it owes. */
    private val pendingSpeech = mutableListOf<Pair<() -> Unit, MethodChannel.Result>>()

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // Opens (and on first run or an update, fills) the word database while
        // Flutter starts, instead of on the first call that needs it.
        val app = applicationContext
        Background.execute { WordDatabase.get(app).readableDatabase }
        super.onCreate(savedInstanceState)
        launchWord = wordFrom(intent)
        launchArrest = arrestFrom(intent)
        launchRevision = revisionFrom(intent)
        launchExam = examFrom(intent)
    }

    /**
     * Replies to [result] with what [work] returns, worked out on the
     * background thread: everything that reads or writes the word database.
     */
    private fun replyLater(result: MethodChannel.Result, work: () -> Any?) {
        Background.execute(work) { reply ->
            reply.fold(
                { result.success(it) },
                { result.error("failed", it.message, null) },
            )
        }
    }

    override fun onResume() {
        super.onResume()
        // Some OEMs (Realme/ColorOS) kill the listener in the background; opening
        // the app should bring it back without the user having to toggle anything.
        val prefs = WordPrefs(this)
        if (prefs.enabled || prefs.getActiveBlockedApps().isNotEmpty()) WordService.start(this)
    }

    override fun onDestroy() {
        tts?.shutdown()
        tts = null
        sounds?.release()
        sounds = null
        super.onDestroy()
    }

    /** Lesson sound effects, loaded once; played by name. */
    private var sounds: SoundPool? = null
    private val soundIds = mutableMapOf<String, Int>()

    private fun loadSounds(): SoundPool = sounds ?: SoundPool.Builder()
        .setMaxStreams(2)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .build()
        .also { pool ->
            sounds = pool
            // Named here so resource shrinking keeps the files.
            soundIds["correct"] = pool.load(this, R.raw.sfx_correct, 1)
            soundIds["wrong"] = pool.load(this, R.raw.sfx_wrong, 1)
            soundIds["combo"] = pool.load(this, R.raw.sfx_combo, 1)
            soundIds["complete"] = pool.load(this, R.raw.sfx_complete, 1)
        }

    private fun playSound(name: String) {
        val id = soundIds[name] ?: run {
            loadSounds()
            soundIds[name]
        } ?: return
        loadSounds().play(id, 0.8f, 0.8f, 1, 0, 1f)
    }

    /**
     * Speaks [text] in [lang] with the phone's own voice. Replies true once it
     * is speaking, false when no voice for the language is installed.
     */
    private fun speak(
        text: String,
        lang: String,
        slow: Boolean,
        result: MethodChannel.Result,
        retried: Boolean = false,
    ) {
        val say = say@{
            val engine = tts ?: return@say result.success(false)
            val locale = when (lang) {
                "de" -> Locale.GERMANY
                "hi" -> Locale("hi", "IN")
                "fr" -> Locale.FRANCE
                "es" -> Locale("es", "ES")
                "ja" -> Locale.JAPAN
                "ko" -> Locale.KOREA
                "ar" -> Locale("ar")
                else -> Locale.US
            }
            val ok = engine.setLanguage(locale) >= TextToSpeech.LANG_AVAILABLE
            if (!ok) {
                // The system restarts its speech service now and then, which
                // leaves this connection dead and every call failing: connect
                // afresh once before saying there is no voice.
                if (!retried) {
                    engine.shutdown()
                    tts = null
                    ttsReady = false
                    return@say speak(text, lang, slow, result, retried = true)
                }
                return@say result.success(false)
            }
            engine.setSpeechRate(if (slow) 0.6f else 0.9f)
            engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "word")
            result.success(true)
        }
        when {
            ttsReady -> say()
            // Still starting from an earlier request: wait for it rather than
            // reporting "no voice", which the app would believe for good.
            tts != null -> pendingSpeech.add(say to result)
            else -> {
                pendingSpeech.add(say to result)
                tts = TextToSpeech(this) { status ->
                    ttsReady = status == TextToSpeech.SUCCESS
                    runOnUiThread {
                        val waiting = pendingSpeech.toList()
                        pendingSpeech.clear()
                        if (ttsReady) {
                            // QUEUE_FLUSH: the latest request is the one heard.
                            waiting.forEach { (speakNow, _) -> speakNow() }
                        } else {
                            tts = null
                            waiting.forEach { (_, reply) -> reply.success(false) }
                        }
                    }
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        wordFrom(intent)?.let { channel?.invokeMethod("openWord", it) }
        arrestFrom(intent)?.let { channel?.invokeMethod("openArrest", it) }
        if (revisionFrom(intent)) channel?.invokeMethod("openRevision", mapOf("revision" to true))
        examFrom(intent)?.let { channel?.invokeMethod("openExamQuestion", it) }
    }

    /** Reads (and clears) the exam question extras, like [wordFrom]. */
    private fun examFrom(intent: Intent?): Map<String, String>? {
        val exam = intent?.getStringExtra(EXTRA_EXAM_QUESTION) ?: return null
        val out = mapOf(
            "exam" to exam,
            "prompt" to (intent.getStringExtra(EXTRA_EXAM_PROMPT) ?: ""),
            "answer" to (intent.getStringExtra(EXTRA_EXAM_ANSWER) ?: ""),
            "explanation" to (intent.getStringExtra(EXTRA_EXAM_EXPLANATION) ?: ""),
            "kind" to (intent.getStringExtra(EXTRA_EXAM_KIND) ?: ""),
        )
        for (key in listOf(
            EXTRA_EXAM_QUESTION, EXTRA_EXAM_PROMPT, EXTRA_EXAM_ANSWER, EXTRA_EXAM_EXPLANATION, EXTRA_EXAM_KIND,
        )) intent.removeExtra(key)
        return out
    }

    /** Reads (and clears) the revision extra, like [wordFrom]. */
    private fun revisionFrom(intent: Intent?): Boolean {
        if (intent?.getBooleanExtra(EXTRA_REVISION, false) != true) return false
        intent.removeExtra(EXTRA_REVISION)
        return true
    }

    /** A revision question: the word, its meaning, and wrong answers both ways. */
    private fun revisionItem(word: Word): Map<String, Any> {
        val others = WordDatabase.get(this).others(word, 3)
        return mapOf(
            "id" to word.id,
            "lang" to word.lang,
            "word" to WordNotifier.headword(this, word),
            "meaning" to word.meaning,
            "wrongMeanings" to others.map { it.meaning },
            "wrongWords" to others.map { WordNotifier.headword(this, it) },
        )
    }

    /** Reads (and clears) the arrest extras, like [wordFrom]. */
    private fun arrestFrom(intent: Intent?): Map<String, Any>? {
        val app = intent?.getStringExtra(EXTRA_ARREST_APP) ?: return null
        val minutes = intent.getIntExtra(EXTRA_ARREST_MINUTES, 0)
        intent.removeExtra(EXTRA_ARREST_APP)
        intent.removeExtra(EXTRA_ARREST_MINUTES)
        return mapOf("app" to app, "minutes" to minutes)
    }

    /** Reads (and clears) the word extras so a later relaunch from Recents does not reopen it. */
    private fun wordFrom(intent: Intent?): Map<String, String>? {
        val word = intent?.getStringExtra(EXTRA_WORD) ?: return null
        val meaning = intent.getStringExtra(EXTRA_MEANING) ?: return null
        val lang = intent.getStringExtra(EXTRA_LANG) ?: "en"
        intent.removeExtra(EXTRA_WORD)
        intent.removeExtra(EXTRA_MEANING)
        intent.removeExtra(EXTRA_LANG)
        return mapOf("word" to word, "meaning" to meaning, "lang" to lang)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel!!.setMethodCallHandler { call, result ->
            val prefs = WordPrefs(this)
            when (call.method) {
                "getState" -> replyLater(result) { state(prefs) }
                "resetLearner" -> replyLater(result) {
                    WordDatabase.get(this).clearLearner()
                    prefs.clearLearner()
                    WordNotifier.cancelWord(this)
                    null
                }
                "takeLaunchWord" -> {
                    result.success(launchWord)
                    launchWord = null
                }
                "takeLaunchArrest" -> {
                    result.success(launchArrest)
                    launchArrest = null
                }
                "takeLaunchExam" -> {
                    result.success(launchExam)
                    launchExam = null
                }
                "setStreak" -> {
                    prefs.streakDays = call.argument<Number>("days")?.toInt() ?: 0
                    prefs.streakSubject = call.argument<String>("subject") ?: ""
                    prefs.streakExam = call.argument<Boolean>("exam") == true
                    val last = call.argument<String>("lastDay") ?: ""
                    // Learning again ends the "we miss you" run.
                    if (last != prefs.streakLastDay) prefs.comebacksSent = 0
                    prefs.streakLastDay = last
                    prefs.habitHour = call.argument<Number>("habitHour")?.toInt() ?: -1
                    StreakReceiver.schedule(this)
                    result.success(null)
                }
                "takeLaunchRevision" -> {
                    result.success(launchRevision)
                    launchRevision = false
                }
                "revisionWords" -> replyLater(result) {
                    // Exam learners revise the questions they saw; others, words.
                    if (prefs.unlockExams.isNotEmpty()) ExamNotifier.revisionItems(this).shuffled()
                    else WordNotifier.revisionWords(this).shuffled().map { revisionItem(it) }
                }
                "revisionAnswer" -> {
                    val id = (call.argument<Number>("id"))?.toLong() ?: -1L
                    val correct = call.argument<Boolean>("correct") == true
                    replyLater(result) {
                        if (id >= 0) WordDatabase.get(this).recordAnswer(id, correct)
                        else ExamNotifier.recordRevisionAnswer(this, id, correct)
                        null
                    }
                }
                "revisionDone" -> {
                    WordNotifier.revisionDone(this)
                    replyLater(result) { state(prefs) }
                }
                "takeArrests" -> result.success(prefs.takeArrests())
                "patrolCounts" -> result.success(
                    mapOf("warnings" to prefs.patrolWarnings, "heeded" to prefs.patrolHeeded),
                )
                "getBlockedApps" -> result.success(prefs.getActiveBlockedApps())
                "setBlockedApps" -> {
                    val apps = call.argument<List<Map<String, Any>>>("apps") ?: emptyList()
                    val jsonArray = org.json.JSONArray()
                    for (item in apps) {
                        jsonArray.put(org.json.JSONObject(item))
                    }
                    prefs.blockedAppsJson = jsonArray.toString()
                    if (apps.isNotEmpty() && AppUsageTracker.hasUsageAccess(this)) {
                        WordService.start(this)
                    }
                    result.success(true)
                }
                "unblockApp" -> {
                    val pkg = call.argument<String>("package") ?: ""
                    prefs.unblockApp(pkg)
                    result.success(true)
                }
                "checkOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        result.success(Settings.canDrawOverlays(this))
                    } else {
                        result.success(true)
                    }
                }
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
                        try {
                            startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
                        } catch (_: Exception) {
                            startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
                        }
                    }
                    result.success(null)
                }
                    "setSettings" -> {
                        call.argument<Boolean>("enabled")?.let { prefs.enabled = it }
                        call.argument<Boolean>("onScreenOn")?.let { prefs.onScreenOn = it }
                        call.argument<Boolean>("onUnlock")?.let { prefs.onUnlock = it }
                        call.argument<List<String>>("languages")?.let { prefs.languages = it.toSet() }
                        call.argument<List<String>>("trackedApps")?.let { prefs.trackedApps = it.toSet() }
                        call.argument<Int>("limitMinutes")?.let { prefs.limitMinutes = it }
                        call.argument<String>("mascot")?.let { prefs.mascot = it }
                        call.argument<Boolean>("quietHours")?.let { prefs.quietHours = it }
                        call.argument<Boolean>("eveningSummary")?.let { prefs.eveningSummary = it }
                        call.argument<Boolean>("malayalam")?.let { prefs.malayalam = it }
                        call.argument<Int>("unlockEvery")?.let { prefs.unlockEvery = it }
                        call.argument<Int>("dailyWordCap")?.let { prefs.dailyWordCap = it }
                        call.argument<List<String>>("unlockExams")?.let { prefs.unlockExams = it }
                        call.argument<Boolean>("pscMalayalam")?.let { prefs.pscMalayalam = it }
                        if (prefs.enabled) WordService.start(this) else WordService.stop(this)
                        replyLater(result) { state(prefs) }
                    }
                    "requestNotificationPermission" -> requestNotificationPermission(result)
                    "showWordNow" -> replyLater(result) {
                        WordNotifier.show(this)
                            ?.let { mapOf("word" to it.word, "meaning" to it.meaning, "lang" to it.lang) }
                    }
                    "lookup" -> {
                        val query = call.argument<String>("query") ?: ""
                        replyLater(result) {
                            WordDatabase.get(this).search(query, prefs.languages)
                                .map { mapOf("word" to it.word, "meaning" to it.meaning, "lang" to it.lang) }
                        }
                    }
                    "setWordStatus" -> {
                        val lang = call.argument<String>("lang") ?: ""
                        val word = call.argument<String>("word") ?: ""
                        val status = call.argument<Int>("status") ?: WordDatabase.STATUS_ACTIVE
                        replyLater(result) {
                            WordDatabase.get(this).setStatus(lang, word, status)
                            state(prefs)
                        }
                    }
                    "wordsWithStatus" -> {
                        val status = call.argument<Int>("status") ?: 0
                        replyLater(result) {
                            WordDatabase.get(this).wordsWithStatus(status)
                                .map { mapOf("word" to it.word, "meaning" to it.meaning, "lang" to it.lang) }
                        }
                    }
                    "todayWords" -> replyLater(result) {
                        val midnight = java.time.LocalDate.now()
                            .atStartOfDay(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli()
                        WordDatabase.get(this).shownSince(midnight)
                            .map { mapOf("word" to it.word, "meaning" to it.meaning, "lang" to it.lang) }
                    }
                    "pathWords" -> {
                        val lang = call.argument<String>("lang") ?: "en"
                        val limit = call.argument<Int>("limit")
                        replyLater(result) {
                            val words = WordDatabase.get(this).pathWords(lang, limit)
                            // Flat lists rather than a map per word: 5,000 maps were
                            // slow to pass to Flutter and to unpack there.
                            val texts = ArrayList<String>(words.size * 2)
                            val levels = IntArray(words.size)
                            words.forEachIndexed { i, (w, level) ->
                                texts += w.word
                                texts += w.meaning
                                levels[i] = level
                            }
                            mapOf("lang" to lang, "words" to texts, "levels" to levels)
                        }
                    }
                    "wordsByKeys" -> {
                        val keys = call.argument<List<String>>("keys") ?: emptyList()
                        replyLater(result) {
                            WordDatabase.get(this).byKeys(keys).map { (w, level) ->
                                mapOf("word" to w.word, "meaning" to w.meaning, "lang" to w.lang, "level" to level)
                            }
                        }
                    }
                    "randomWord" -> replyLater(result) {
                        WordDatabase.get(this).peekWord(prefs.languages)
                            ?.let { mapOf("word" to it.word, "meaning" to it.meaning, "lang" to it.lang) }
                    }
                    "deviceMemory" -> {
                        val am = getSystemService(ACTIVITY_SERVICE) as android.app.ActivityManager
                        val info = android.app.ActivityManager.MemoryInfo().also { am.getMemoryInfo(it) }
                        result.success(
                            mapOf("lowRam" to am.isLowRamDevice, "totalMb" to (info.totalMem / (1024 * 1024)).toInt()),
                        )
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        requestIgnoreBatteryOptimizations()
                        result.success(null)
                    }
                    "appVersion" -> {
                        val info = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                        result.success(mapOf("name" to (info.versionName ?: ""), "code" to code.toInt()))
                    }
                    "openUrl" -> {
                        // A market:// link falls back to the web store when there is no Play Store.
                        val url = call.argument<String>("url") ?: ""
                        val fallback = call.argument<String>("fallback")
                        val opened = tryOpen(url) || (fallback != null && tryOpen(fallback))
                        result.success(opened)
                    }
                    "openAppSettings" -> {
                        startActivity(
                            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                        )
                        result.success(null)
                    }
                    "shareText" -> {
                        val send = Intent(Intent.ACTION_SEND)
                            .setType("text/plain")
                            .putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
                        startActivity(Intent.createChooser(send, null))
                        result.success(null)
                    }
                    "shareImage" -> {
                        val png = call.argument<ByteArray>("png")
                        if (png == null) {
                            result.error("bad_args", "png missing", null)
                        } else try {
                            val uri = ShareProvider.publish(this, png, "bilingo-word.png")
                            val send = Intent(Intent.ACTION_SEND)
                                .setType("image/png")
                                .putExtra(Intent.EXTRA_STREAM, uri)
                                .putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
                                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            // The clip carries the read grant through the chooser to the picked app.
                            send.clipData = android.content.ClipData.newRawUri("", uri)
                            startActivity(
                                Intent.createChooser(send, null)
                                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
                            )
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("share_failed", e.message, null)
                        }
                    }
                    "pickPhoto" -> pickPhoto(result)
                    "openNotificationSettings" -> {
                        openNotificationSettings()
                        result.success(null)
                    }
                    "installedApps" -> {
                        // Loading labels and icons for every app takes a moment; keep it off the UI thread.
                        Thread {
                            val apps = installedApps()
                            runOnUiThread { result.success(apps) }
                        }.start()
                    }
                    "usageSummary" -> {
                        // Reads days of events and loads icons; keep it off the UI thread.
                        Thread {
                            val summary = try {
                                UsageSummary.load(this) { iconPng(it) }
                            } catch (e: Exception) {
                                mapOf<String, Any>("granted" to false)
                            }
                            runOnUiThread { result.success(summary) }
                        }.start()
                    }
                    "preloadSounds" -> {
                        loadSounds()
                        result.success(null)
                    }
                    "playSound" -> {
                        playSound(call.argument<String>("name") ?: "")
                        result.success(null)
                    }
                    "speak" -> speak(
                        call.argument<String>("text") ?: "",
                        call.argument<String>("lang") ?: "en",
                        call.argument<Boolean>("slow") ?: false,
                        result,
                    )
                    "openUsageAccessSettings" -> {
                        openUsageAccessSettings()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun state(prefs: WordPrefs): Map<String, Any> {
        val db = WordDatabase.get(this)
        val stats = db.stats()
        return mapOf(
            "enabled" to prefs.enabled,
            "onScreenOn" to prefs.onScreenOn,
            "onUnlock" to prefs.onUnlock,
            "languages" to prefs.languages.toList(),
            "notificationsGranted" to WordNotifier.hasPermission(this),
            "batteryUnrestricted" to isIgnoringBatteryOptimizations(),
            "usageAccessGranted" to AppUsageTracker.hasUsageAccess(this),
            "trackedApps" to prefs.trackedApps.toList(),
            "limitMinutes" to prefs.limitMinutes,
            "quietHours" to prefs.quietHours,
            "eveningSummary" to prefs.eveningSummary,
            "malayalam" to prefs.malayalam,
            "wordCount" to db.count(prefs.languages),
            "shownToday" to prefs.shownToday,
            "totalShown" to stats.totalShown,
            "streak" to prefs.streak,
            "learned" to stats.learned,
            "available" to stats.available,
            "remembered" to stats.remembered,
            "unlockEvery" to prefs.unlockEvery,
            "dailyWordCap" to prefs.dailyWordCap,
            "revisionPending" to prefs.revisionPending,
            "todayWordCount" to prefs.todayWordIds.size,
        )
    }

    private fun tryOpen(url: String): Boolean = try {
        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: Exception) {
        false
    }

    private fun isIgnoringBatteryOptimizations(): Boolean =
        (getSystemService(POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(packageName)

    private fun requestIgnoreBatteryOptimizations() {
        try {
            startActivity(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
            )
        } catch (e: Exception) {
            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }

    /** Every app with a launcher icon (except this one), A to Z, with a small PNG icon. */
    /** Waiting for the photo the user is picking for a mugshot. */
    private var photoResult: MethodChannel.Result? = null

    /** The system picker: one photo, so no storage permission is needed. */
    private fun pickPhoto(result: MethodChannel.Result) {
        photoResult?.success(null)
        photoResult = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(
                Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE),
                PICK_PHOTO,
            )
        } catch (e: android.content.ActivityNotFoundException) {
            photoResult = null
            result.error("no_picker", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_PHOTO) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = photoResult ?: return
        photoResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        Thread {
            val jpeg = try {
                photoJpeg(uri)
            } catch (e: Exception) {
                null
            } catch (e: OutOfMemoryError) {
                null
            }
            runOnUiThread {
                if (jpeg == null) result.error("bad_photo", "unreadable", null) else result.success(jpeg)
            }
        }.start()
    }

    /** The photo at [uri], upright and at most [PHOTO_PX] on its longer side. */
    private fun photoJpeg(uri: Uri): ByteArray {
        val bitmap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val source = android.graphics.ImageDecoder.createSource(contentResolver, uri)
            android.graphics.ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                decoder.allocator = android.graphics.ImageDecoder.ALLOCATOR_SOFTWARE
                val longest = maxOf(info.size.width, info.size.height)
                if (longest > PHOTO_PX) {
                    decoder.setTargetSize(
                        maxOf(1, info.size.width * PHOTO_PX / longest),
                        maxOf(1, info.size.height * PHOTO_PX / longest),
                    )
                }
            }
        } else {
            val options = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
            contentResolver.openInputStream(uri).use { android.graphics.BitmapFactory.decodeStream(it, null, options) }
            options.inSampleSize = maxOf(1, maxOf(options.outWidth, options.outHeight) / PHOTO_PX)
            options.inJustDecodeBounds = false
            contentResolver.openInputStream(uri).use {
                android.graphics.BitmapFactory.decodeStream(it, null, options)
            } ?: throw java.io.IOException("unreadable photo")
        }
        return ByteArrayOutputStream().use {
            bitmap.compress(Bitmap.CompressFormat.JPEG, 90, it)
            bitmap.recycle()
            it.toByteArray()
        }
    }

    private fun installedApps(): List<Map<String, Any>> {
        val pm = packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return pm.queryIntentActivities(launcher, 0)
            .distinctBy { it.activityInfo.packageName }
            .filter { it.activityInfo.packageName != packageName }
            .map {
                mapOf(
                    "package" to it.activityInfo.packageName,
                    "label" to it.loadLabel(pm).toString(),
                    "icon" to iconPng(it.loadIcon(pm)),
                )
            }
            .sortedBy { (it["label"] as String).lowercase() }
    }

    private fun iconPng(icon: Drawable, size: Int = 96): ByteArray {
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        icon.setBounds(0, 0, size, size)
        icon.draw(Canvas(bitmap))
        return ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
    }

    private fun openUsageAccessSettings() {
        // Many phones jump straight to this app's toggle with the package URI; others reject it.
        try {
            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, Uri.parse("package:$packageName")))
        } catch (e: Exception) {
            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
        }
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= 26) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
        }
        startActivity(intent)
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (WordNotifier.hasPermission(this)) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
    }

    @Deprecated("Deprecated in Java")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_NOTIFICATIONS) {
            pendingPermission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            pendingPermission = null
        }
    }

    companion object {
        const val EXTRA_WORD = "word"
        const val EXTRA_MEANING = "meaning"
        const val EXTRA_LANG = "lang"
        private const val PICK_PHOTO = 7301
        private const val PHOTO_PX = 1200
        const val EXTRA_ARREST_APP = "arrest_app"
        const val EXTRA_ARREST_MINUTES = "arrest_minutes"
        const val EXTRA_REVISION = "revision"
        const val EXTRA_EXAM_QUESTION = "exam_question"
        const val EXTRA_EXAM_PROMPT = "exam_prompt"
        const val EXTRA_EXAM_ANSWER = "exam_answer"
        const val EXTRA_EXAM_EXPLANATION = "exam_explanation"
        const val EXTRA_EXAM_KIND = "exam_kind"
        private const val CHANNEL = "com.dmonly.app/words"
        private const val REQUEST_NOTIFICATIONS = 4101
    }
}
