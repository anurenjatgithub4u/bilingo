package com.dmonly.app

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.util.JsonReader
import android.util.Log

/**
 * Quick exam questions on unlock, for learners who picked only exams. The
 * questions are the app's own banks (Flutter assets); each exam goes through
 * its questions in a fixed order, easy ones first, so nothing repeats until
 * the bank is done. Kerala PSC shows in Malayalam when the learner chose it.
 *
 * Each question shows with its answer, like a word with its meaning, and is
 * kept for today's revision, which is where the learner is tested on it.
 */
object ExamNotifier {
    private const val VIOLET = 0xFF6E4CF5.toInt()

    private val NAMES = mapOf(
        "psc" to "Kerala PSC", "ssc" to "SSC", "upsc" to "UPSC", "neet" to "NEET", "jee" to "JEE",
    )

    /** Bank files per exam, inside the Flutter assets. */
    private val FILES = mapOf(
        "psc" to listOf("generated/psc.json"),
        "ssc" to listOf("generated/ssc.json"),
        "upsc" to listOf("generated/upsc_facts.json", "exams/upsc.json"),
        "neet" to listOf("generated/neet.json", "generated/neet_facts.json", "exams/neet.json"),
        "jee" to listOf("generated/jee.json", "exams/jee.json"),
    )

    class Question(
        val kind: String,
        val prompt: String,
        val options: List<String>,
        val answer: Int,
        val explanation: String,
        val level: Int,
    )

    /** Questions read so far, by exam; a bank is read once per process. */
    private val banks = HashMap<String, List<Question>>()

    fun bank(context: Context, exam: String, malayalam: Boolean): List<Question> {
        val key = if (malayalam) "$exam:ml" else exam
        banks[key]?.let { return it }
        val out = ArrayList<Question>()
        for (file in FILES[exam].orEmpty()) {
            try {
                context.assets.open("flutter_assets/assets/$file").use { stream ->
                    JsonReader(stream.reader(Charsets.UTF_8)).use { read(it, malayalam, out) }
                }
            } catch (e: Exception) {
                Log.w("BiLingo", "exam bank $file: $e")
            }
        }
        // Easy first; a fixed shuffle within each level so the order is the
        // same every time and the cursor can be kept as a number.
        val random = java.util.Random(exam.hashCode().toLong())
        val ordered = out.groupBy { it.level }.toSortedMap().values.flatMap { it.shuffled(random) }
        banks[key] = ordered
        return ordered
    }

    private fun read(reader: JsonReader, malayalam: Boolean, out: MutableList<Question>) {
        reader.beginArray()
        while (reader.hasNext()) {
            var kind = ""
            var kindMl: String? = null
            var prompt = ""
            var promptMl: String? = null
            var options = emptyList<String>()
            var optionsMl = emptyList<String>()
            var answer = 0
            var explanation = ""
            var explanationMl: String? = null
            var level = 2
            var code = false
            var lines = false
            reader.beginObject()
            while (reader.hasNext()) {
                when (reader.nextName()) {
                    "kind" -> kind = reader.nextString()
                    "kind_ml" -> kindMl = reader.nextString()
                    "prompt" -> prompt = reader.nextString()
                    "prompt_ml" -> promptMl = reader.nextString()
                    "options" -> options = strings(reader)
                    "options_ml" -> optionsMl = strings(reader)
                    "answer" -> answer = reader.nextInt()
                    "explanation" -> explanation = reader.nextString()
                    "explanation_ml" -> explanationMl = reader.nextString()
                    "difficulty" -> level = reader.nextInt()
                    "code" -> { code = true; reader.skipValue() }
                    "lines" -> { lines = true; reader.skipValue() }
                    else -> reader.skipValue()
                }
            }
            reader.endObject()
            // Code and order-the-lines puzzles don't fit a notification.
            if (code || lines || options.size < 2 || answer !in options.indices) continue
            val ml = malayalam && promptMl != null && optionsMl.size == options.size
            out.add(
                Question(
                    kind = if (ml) kindMl ?: kind else kind,
                    prompt = if (ml) promptMl!! else prompt,
                    options = if (ml) optionsMl else options,
                    answer = answer,
                    explanation = if (ml) explanationMl ?: explanation else explanation,
                    level = level,
                ),
            )
        }
        reader.endArray()
    }

    private fun strings(reader: JsonReader): List<String> {
        val out = ArrayList<String>()
        reader.beginArray()
        while (reader.hasNext()) out.add(reader.nextString())
        reader.endArray()
        return out
    }

    /** The next exam (taking turns) and its next question; moves the cursors on. */
    private fun next(context: Context, prefs: WordPrefs): Triple<String, Int, Question>? {
        val exams = prefs.unlockExams.filter { it in FILES }
        if (exams.isEmpty()) return null
        val turn = prefs.examTurn
        prefs.examTurn = turn + 1
        val exam = exams[turn % exams.size]
        val questions = bank(context, exam, exam == "psc" && prefs.pscMalayalam)
        if (questions.isEmpty()) return null
        val index = prefs.examCursor(exam) % questions.size
        prefs.setExamCursor(exam, index + 1)
        return Triple(exam, index, questions[index])
    }

    private val LETTERS = listOf("A", "B", "C", "D")

    /**
     * Posts a question with its answer on unlock; false when there is none
     * to show. With [nudgeTitle], it is a usage warning instead ("25 min on
     * Instagram"), hidden on the lock screen since it names an app.
     */
    fun post(context: Context, nudgeTitle: String? = null, nudgeNote: String? = null): Boolean {
        if (!WordNotifier.hasPermission(context)) return false
        val prefs = WordPrefs(context)
        val (exam, index, q) = next(context, prefs) ?: return false
        val answer = q.options.getOrNull(q.answer) ?: return false
        prefs.recordShown()
        // Kept for today's revision: seeing it here isn't learning it yet.
        prefs.addTodayExam("$exam:$index")
        val title = nudgeTitle ?: "${NAMES[exam] ?: exam} · ${q.kind}"
        val answerLine = "✅ $answer"
        val big = listOf(q.prompt, answerLine, q.explanation)
            .filter { it.isNotBlank() }.joinToString("\n\n")
        val details = openDetails(context, exam, q)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val b = WordNotifier.wordBuilder(context)
            .setLargeIcon(WordNotifier.badgeFor(context, "?", VIOLET))
            .setColor(VIOLET)
            .setContentTitle(title)
            .setContentText("${q.prompt}  ·  $answerLine")
            .setStyle(Notification.BigTextStyle().setBigContentTitle(title).bigText(big))
            .setSubText(nudgeNote ?: "Your revision will test you on this")
            .setContentIntent(details)
            .setAutoCancel(true)
            .setOnlyAlertOnce(false)
            .setVisibility(if (nudgeTitle != null) Notification.VISIBILITY_PRIVATE else Notification.VISIBILITY_PUBLIC)
            .setTimeoutAfter(10 * 60 * 1000L)
            // The same three buttons as a word: Details, 👍 (just closes), Turn off.
            .addAction(
                Notification.Action.Builder(
                    Icon.createWithResource(context, R.drawable.ic_stat_word), "Details", details,
                ).build(),
            )
            .addAction(action(context, 32, "👍", NextWordReceiver.ACTION_DISMISS, exam, index, q.answer))
            .addAction(action(context, 33, "Turn off", NextWordReceiver.ACTION_TURN_OFF, exam, index, q.answer))
        manager.notify(WordNotifier.WORD_NOTIFICATION_ID, b.build())
        return true
    }

    /** Opens the app on this question, with its answer and explanation. */
    private fun openDetails(context: Context, exam: String, q: Question): PendingIntent =
        PendingIntent.getActivity(
            context,
            34,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(MainActivity.EXTRA_EXAM_QUESTION, exam)
                .putExtra(MainActivity.EXTRA_EXAM_PROMPT, q.prompt)
                .putExtra(MainActivity.EXTRA_EXAM_ANSWER, q.options.getOrNull(q.answer) ?: "")
                .putExtra(MainActivity.EXTRA_EXAM_EXPLANATION, q.explanation)
                .putExtra(MainActivity.EXTRA_EXAM_KIND, q.kind),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

    // ── Revision: the questions seen on unlock today, and earlier misses ──

    /** Exam order, for revision ids. */
    private val ORDER = listOf("psc", "ssc", "upsc", "neet", "jee")

    private const val MISTAKES_MAX = 10

    /** A revision id for a question: negative, so it never clashes with a word's. */
    private fun revisionId(key: String): Long? {
        val (exam, index) = parse(key) ?: return null
        val at = ORDER.indexOf(exam)
        return if (at < 0) null else -(at * 1_000_000L + index + 1)
    }

    private fun keyOf(id: Long): String? {
        if (id >= 0) return null
        val n = -id - 1
        val exam = ORDER.getOrNull((n / 1_000_000L).toInt()) ?: return null
        return "$exam:${n % 1_000_000L}"
    }

    private fun parse(key: String): Pair<String, Int>? {
        val at = key.lastIndexOf(':')
        if (at <= 0) return null
        val index = key.substring(at + 1).toIntOrNull() ?: return null
        return key.substring(0, at) to index
    }

    /** What today's exam revision covers: earlier misses first, then the latest seen today. */
    fun revisionKeys(context: Context): List<String> {
        val prefs = WordPrefs(context)
        val exams = prefs.unlockExams.toSet()
        val mistakes = prefs.examMistakes.filter { parse(it)?.first in exams }.take(MISTAKES_MAX)
        val today = prefs.todayExamKeys.filter { it !in mistakes && parse(it)?.first in exams }
        return today.takeLast(WordNotifier.REVISION_MAX - mistakes.size) + mistakes
    }

    /** Revision questions for the app, in the same shape as a word's. */
    fun revisionItems(context: Context): List<Map<String, Any>> {
        val prefs = WordPrefs(context)
        return revisionKeys(context).mapNotNull { key ->
            val (exam, index) = parse(key) ?: return@mapNotNull null
            val q = bank(context, exam, exam == "psc" && prefs.pscMalayalam).getOrNull(index)
                ?: return@mapNotNull null
            val answer = q.options.getOrNull(q.answer) ?: return@mapNotNull null
            val id = revisionId(key) ?: return@mapNotNull null
            mapOf(
                "id" to id,
                "lang" to exam,
                "word" to q.prompt,
                "meaning" to answer,
                "wrongMeanings" to q.options.filterIndexed { i, _ -> i != q.answer },
                "wrongWords" to emptyList<String>(),
                "exam" to true,
                "explanation" to q.explanation,
            )
        }
    }

    /** A revision answer: a miss comes back in the next revision until it is right. */
    fun recordRevisionAnswer(context: Context, id: Long, correct: Boolean) {
        val key = keyOf(id) ?: return
        val prefs = WordPrefs(context)
        prefs.examMistakes = if (correct) prefs.examMistakes - key else prefs.examMistakes + key
    }

    /**
     * Turns the question into its answer and explanation. Only notifications
     * posted before the update still have the button that leads here.
     */
    fun reveal(context: Context, exam: String, index: Int, right: Int) {
        if (!WordNotifier.hasPermission(context)) return
        val prefs = WordPrefs(context)
        val q = bank(context, exam, exam == "psc" && prefs.pscMalayalam).getOrNull(index) ?: return
        val order = q.options.indices.shuffled(java.util.Random(index.toLong() * 31 + exam.hashCode()))
        val answer = q.options[order[right]]
        val title = "✅ ${LETTERS[right]}) $answer"
        val text = listOf(q.prompt, q.explanation).filter { it.isNotBlank() }.joinToString("\n\n")
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val b = WordNotifier.wordBuilder(context)
            .setLargeIcon(WordNotifier.badgeFor(context, "✓", VIOLET))
            .setColor(VIOLET)
            .setContentTitle(title)
            .setContentText(q.explanation.ifBlank { q.prompt })
            .setStyle(Notification.BigTextStyle().setBigContentTitle(title).bigText(text))
            .setSubText("${NAMES[exam] ?: exam} · ${q.kind}")
            .setContentIntent(WordNotifier.openAppIntent(context))
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setTimeoutAfter(5 * 60 * 1000L)
            .addAction(action(context, 31, "Next question", NextWordReceiver.ACTION_EXAM_NEXT, exam, index, right))
        manager.notify(WordNotifier.WORD_NOTIFICATION_ID, b.build())
    }

    private fun action(
        context: Context, code: Int, label: String, act: String, exam: String, index: Int, right: Int,
    ): Notification.Action = Notification.Action.Builder(
        Icon.createWithResource(context, R.drawable.ic_stat_word),
        label,
        PendingIntent.getBroadcast(
            context,
            code,
            Intent(context, NextWordReceiver::class.java)
                .setAction(act)
                .putExtra(NextWordReceiver.EXTRA_EXAM, exam)
                .putExtra(NextWordReceiver.EXTRA_INDEX, index)
                .putExtra(NextWordReceiver.EXTRA_RIGHT, right),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        ),
    ).build()
}
