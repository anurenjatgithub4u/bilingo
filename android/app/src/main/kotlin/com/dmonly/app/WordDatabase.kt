package com.dmonly.app

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.util.JsonReader

data class Word(val id: Long, val lang: String, val word: String, val meaning: String)

/** Lifetime progress. "Learned" = distinct words shown at least once. */
data class Stats(
    val totalShown: Int,
    val learned: Map<String, Int>,
    val available: Map<String, Int>,
    /** Words answered right at least once in a revision. */
    val remembered: Map<String, Int> = emptyMap(),
)

/**
 * Local SQLite store of words. Seeded once from assets/words.json, so adding
 * words later is a JSON edit plus a DB_VERSION bump and an onUpgrade that seeds the new rows. Words are served
 * least-shown-first (random among ties) so nothing repeats until every word
 * in the chosen languages has been seen. Words the user marked as known or
 * hidden ([STATUS_KNOWN], [STATUS_HIDDEN]) are never picked again until restored.
 */
class WordDatabase private constructor(private val context: Context) :
    SQLiteOpenHelper(context.applicationContext, DB_NAME, null, DB_VERSION) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            "CREATE TABLE words (" +
                "id INTEGER PRIMARY KEY AUTOINCREMENT, " +
                "lang TEXT NOT NULL, " +
                "word TEXT NOT NULL, " +
                "meaning TEXT NOT NULL, " +
                "shown INTEGER NOT NULL DEFAULT 0, " +
                "status INTEGER NOT NULL DEFAULT 0, " +
                "level INTEGER NOT NULL DEFAULT 2, " +
                "last_shown INTEGER NOT NULL DEFAULT 0, " +
                "right_count INTEGER NOT NULL DEFAULT 0, " +
                "wrong_count INTEGER NOT NULL DEFAULT 0, " +
                "needs_review INTEGER NOT NULL DEFAULT 0)"
        )
        db.execSQL("CREATE INDEX idx_words_lang_shown ON words(lang, shown)")
        seed(db)
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        // v2 added Hindi. Insert only the new language so existing counts survive.
        if (oldVersion < 2) seed(db, only = setOf("hi"))
        // v3 added per-word user control (known / hidden).
        if (oldVersion < 3) db.execSQL("ALTER TABLE words ADD COLUMN status INTEGER NOT NULL DEFAULT 0")
        // v4 added a difficulty level (1 beginner, 2 intermediate, 3 advanced) for the learning path.
        if (oldVersion < 4) {
            db.execSQL("ALTER TABLE words ADD COLUMN level INTEGER NOT NULL DEFAULT 2")
            applyLevels(db)
        }
        // v5 added about 100 words per language; existing words keep their progress.
        if (oldVersion < 5) seedMissing(db)
        // v6 records when each word was last shown, so a word never comes back
        // before every other word has had its turn, and then oldest first.
        if (oldVersion < 6) db.execSQL("ALTER TABLE words ADD COLUMN last_shown INTEGER NOT NULL DEFAULT 0")
        // v7 added French, Spanish, Japanese, Korean and Arabic words.
        if (oldVersion < 7) seedMissing(db)
        // v8 grew every language to 5,000 words, graded Easy / Medium / Hard.
        if (oldVersion < 8) seedMissing(db)
        // v9 replaced a few crude or misleading English words from v8 with clean ones.
        if (oldVersion < 9) {
            val dropped = REMOVED_EN.toTypedArray()
            db.delete("words", "lang = 'en' AND word IN (${dropped.joinToString(",") { "?" }})", dropped)
            seedMissing(db)
        }
        // v10 records revision answers: right/wrong counts, and whether the
        // last answer was wrong so the word comes back in the next revision.
        if (oldVersion < 10) {
            db.execSQL("ALTER TABLE words ADD COLUMN right_count INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE words ADD COLUMN wrong_count INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE words ADD COLUMN needs_review INTEGER NOT NULL DEFAULT 0")
        }
    }

    /** Every word as if never shown, marked or revised: a new learner. */
    fun clearLearner() {
        writableDatabase.execSQL(
            "UPDATE words SET shown = 0, status = 0, last_shown = 0, " +
                "right_count = 0, wrong_count = 0, needs_review = 0"
        )
    }

    /** Inserts seed words that are not in the table yet (matched by language and word). */
    private fun seedMissing(db: SQLiteDatabase) {
        val existing = HashSet<String>()
        db.rawQuery("SELECT lang, word FROM words", null).use {
            while (it.moveToNext()) existing += it.getString(0) + "|" + it.getString(1)
        }
        insertSeed(db) { it.lang + "|" + it.word !in existing }
    }

    /** One word from assets/words.json. */
    private class SeedWord(val lang: String, val word: String, val meaning: String, val level: Int)

    /**
     * Calls [each] for every seed word, read as a stream: the file is 5 MB,
     * and holding it all as text and JSON objects at once is a lot for a
     * phone with little memory.
     */
    private fun forEachSeed(each: (SeedWord) -> Unit) {
        JsonReader(context.assets.open(SEED_ASSET).bufferedReader()).use { reader ->
            reader.beginArray()
            while (reader.hasNext()) {
                var lang = ""
                var word = ""
                var meaning = ""
                var level = 2
                reader.beginObject()
                while (reader.hasNext()) {
                    when (reader.nextName()) {
                        "lang" -> lang = reader.nextString()
                        "word" -> word = reader.nextString()
                        "meaning" -> meaning = reader.nextString()
                        "level" -> level = reader.nextInt()
                        else -> reader.skipValue()
                    }
                }
                reader.endObject()
                each(SeedWord(lang, word, meaning, level))
            }
            reader.endArray()
        }
    }

    /** Inserts the seed words that pass [keep], in one transaction with one prepared statement. */
    private fun insertSeed(db: SQLiteDatabase, keep: (SeedWord) -> Boolean) {
        db.beginTransaction()
        try {
            db.compileStatement("INSERT INTO words (lang, word, meaning, level) VALUES (?, ?, ?, ?)").use { insert ->
                forEachSeed { item ->
                    if (!keep(item)) return@forEachSeed
                    insert.bindString(1, item.lang)
                    insert.bindString(2, item.word)
                    insert.bindString(3, item.meaning)
                    insert.bindLong(4, item.level.toLong())
                    insert.executeInsert()
                }
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    private fun applyLevels(db: SQLiteDatabase) {
        db.beginTransaction()
        try {
            db.compileStatement("UPDATE words SET level = ? WHERE lang = ? AND word = ?").use { update ->
                forEachSeed { item ->
                    update.bindLong(1, item.level.toLong())
                    update.bindString(2, item.lang)
                    update.bindString(3, item.word)
                    update.executeUpdateDelete()
                }
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    private fun seed(db: SQLiteDatabase, only: Set<String>? = null) {
        insertSeed(db) { only == null || it.lang in only }
    }

    /** Words in [languages] that can still be shown. */
    fun count(languages: Set<String>): Int {
        val (clause, args) = activeFilter(languages)
        readableDatabase.rawQuery("SELECT COUNT(*) FROM words WHERE $clause", args).use {
            return if (it.moveToFirst()) it.getInt(0) else 0
        }
    }

    fun stats(): Stats {
        val learned = Languages.all.associate { it.code to 0 }.toMutableMap()
        val available = Languages.all.associate { it.code to 0 }.toMutableMap()
        val remembered = Languages.all.associate { it.code to 0 }.toMutableMap()
        var total = 0
        readableDatabase.rawQuery(
            // Hidden words drop out of the totals; known words count as learned.
            "SELECT lang, SUM(CASE WHEN status != $STATUS_HIDDEN THEN 1 ELSE 0 END), " +
                "SUM(CASE WHEN status != $STATUS_HIDDEN AND (shown > 0 OR status = $STATUS_KNOWN) " +
                "THEN 1 ELSE 0 END), SUM(shown), " +
                "SUM(CASE WHEN status != $STATUS_HIDDEN AND right_count > 0 AND needs_review = 0 " +
                "THEN 1 ELSE 0 END) FROM words GROUP BY lang",
            null,
        ).use {
            while (it.moveToNext()) {
                available[it.getString(0)] = it.getInt(1)
                learned[it.getString(0)] = it.getInt(2)
                total += it.getInt(3)
                remembered[it.getString(0)] = it.getInt(4)
            }
        }
        return Stats(total, learned, available, remembered)
    }

    /** Picks the next word and records that it was shown. Null if none match. */
    @Synchronized
    fun nextWord(languages: Set<String>, excludeId: Long = -1): Word? {
        val (clause, args) = activeFilter(languages)
        val db = writableDatabase
        // Least-shown first, but never the word that was just shown (matters when a new
        // cycle starts and every word is tied). Falls back if it is the only word left.
        val word = query(db, "$clause AND id != ?", args + excludeId.toString())
            ?: query(db, clause, args)
            ?: return null
        db.execSQL(
            "UPDATE words SET shown = shown + 1, last_shown = ? WHERE id = ?",
            arrayOf<Any>(System.currentTimeMillis(), word.id),
        )
        return word
    }

    /** Words shown on or after [since] (epoch ms), newest first: what the user saw today. */
    fun shownSince(since: Long, limit: Int = 50): List<Word> =
        readableDatabase.rawQuery(
            "SELECT id, lang, word, meaning FROM words WHERE last_shown >= ? ORDER BY last_shown DESC LIMIT ?",
            arrayOf(since.toString(), limit.toString()),
        ).use {
            val words = mutableListOf<Word>()
            while (it.moveToNext()) words += Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3))
            words
        }

    /**
     * Words in [languages] whose text matches [text], best match first: exact, prefix,
     * then anywhere. Meanings are searched too once the query is long enough to be useful.
     * Hidden words are left out.
     */
    fun search(text: String, languages: Set<String>, limit: Int = 5): List<Word> {
        val q = text.trim().lowercase()
        if (q.isEmpty()) return emptyList()
        val like = "%$q%"
        val (langClause, langArgs) = languageFilter(languages)
        val meaningClause = if (q.length >= 3) " OR LOWER(meaning) LIKE ?" else ""
        val whereArgs = if (q.length >= 3) arrayOf(like, like) else arrayOf(like)
        readableDatabase.rawQuery(
            "SELECT id, lang, word, meaning FROM words WHERE $langClause AND status != $STATUS_HIDDEN " +
                "AND (LOWER(word) LIKE ?$meaningClause) " +
                "ORDER BY CASE WHEN LOWER(word) = ? THEN 0 WHEN LOWER(word) LIKE ? THEN 1 " +
                "WHEN LOWER(word) LIKE ? THEN 2 ELSE 3 END, LENGTH(word) LIMIT ?",
            langArgs + whereArgs + arrayOf(q, "$q%", like, limit.toString()),
        ).use {
            val words = mutableListOf<Word>()
            while (it.moveToNext()) {
                words += Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3))
            }
            return words
        }
    }

    /** A least-seen word for in-app browsing; unlike [nextWord] it is not counted as shown. */
    fun peekWord(languages: Set<String>): Word? {
        val (clause, args) = activeFilter(languages)
        return query(readableDatabase, clause, args)
    }

    /** Marks a word known, hidden, or back to active ([STATUS_ACTIVE]). */
    fun setStatus(id: Long, status: Int) {
        writableDatabase.execSQL("UPDATE words SET status = ? WHERE id = ?", arrayOf<Any>(status, id))
    }

    /** Same as [setStatus], for callers (Flutter) that only know the word itself. */
    fun setStatus(lang: String, word: String, status: Int) {
        writableDatabase.execSQL(
            "UPDATE words SET status = ? WHERE lang = ? AND word = ?",
            arrayOf<Any>(status, lang, word),
        )
    }

    fun isActive(id: Long): Boolean =
        readableDatabase.rawQuery("SELECT status FROM words WHERE id = ?", arrayOf(id.toString())).use {
            it.moveToFirst() && it.getInt(0) == STATUS_ACTIVE
        }

    /** Every word with [status], alphabetically within each language. */
    fun wordsWithStatus(status: Int): List<Word> =
        readableDatabase.rawQuery(
            "SELECT id, lang, word, meaning FROM words WHERE status = ? ORDER BY lang, LOWER(word)",
            arrayOf(status.toString()),
        ).use {
            val words = mutableListOf<Word>()
            while (it.moveToNext()) {
                words += Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3))
            }
            words
        }

    /**
     * Every word in [lang] except hidden ones (or the first [limit]), easiest first, as
     * (word, level) for the learning path.
     */
    fun pathWords(lang: String, limit: Int? = null): List<Pair<Word, Int>> =
        readableDatabase.rawQuery(
            "SELECT id, lang, word, meaning, level FROM words WHERE lang = ? AND status != $STATUS_HIDDEN " +
                "ORDER BY level, id" + (if (limit != null) " LIMIT $limit" else ""),
            arrayOf(lang),
        ).use {
            val words = mutableListOf<Pair<Word, Int>>()
            while (it.moveToNext()) {
                words += Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3)) to it.getInt(4)
            }
            words
        }

    /**
     * The words for [keys] ("lang|word"), whatever their status, as (word, level).
     * Keys that match no word are left out.
     */
    fun byKeys(keys: List<String>): List<Pair<Word, Int>> {
        val pairs = keys.mapNotNull { key ->
            val bar = key.indexOf('|')
            if (bar > 0) key.substring(0, bar) to key.substring(bar + 1) else null
        }.distinct()
        val words = mutableListOf<Pair<Word, Int>>()
        // SQLite allows at most 999 arguments in one query on older phones.
        for (chunk in pairs.chunked(400)) {
            readableDatabase.rawQuery(
                "SELECT id, lang, word, meaning, level FROM words WHERE " +
                    chunk.joinToString(" OR ") { "(lang = ? AND word = ?)" },
                chunk.flatMap { listOf(it.first, it.second) }.toTypedArray(),
            ).use {
                while (it.moveToNext()) {
                    words += Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3)) to it.getInt(4)
                }
            }
        }
        return words
    }

    /** The active words among [ids], in the order given. */
    fun activeByIds(ids: List<Long>): List<Word> {
        if (ids.isEmpty()) return emptyList()
        val found = HashMap<Long, Word>()
        readableDatabase.rawQuery(
            "SELECT id, lang, word, meaning FROM words WHERE status = $STATUS_ACTIVE " +
                "AND id IN (${ids.joinToString(",") { "?" }})",
            ids.map { it.toString() }.toTypedArray(),
        ).use {
            while (it.moveToNext()) {
                found[it.getLong(0)] = Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3))
            }
        }
        return ids.mapNotNull { found[it] }
    }

    /** Words whose last revision answer was wrong, most recently shown first. */
    fun mistakes(languages: Set<String>, limit: Int): List<Word> {
        val (clause, args) = activeFilter(languages)
        return readableDatabase.rawQuery(
            "SELECT id, lang, word, meaning FROM words WHERE $clause AND needs_review = 1 " +
                "ORDER BY last_shown DESC LIMIT ?",
            args + limit.toString(),
        ).use {
            val words = mutableListOf<Word>()
            while (it.moveToNext()) words += Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3))
            words
        }
    }

    /** [count] random other words in the same language, for wrong answers in a quiz. */
    fun others(word: Word, count: Int): List<Word> =
        readableDatabase.rawQuery(
            "SELECT id, lang, word, meaning FROM words WHERE lang = ? AND id != ? AND meaning != ? " +
                "AND status != $STATUS_HIDDEN ORDER BY RANDOM() LIMIT ?",
            arrayOf(word.lang, word.id.toString(), word.meaning, (count * 3).toString()),
        ).use {
            val words = mutableListOf<Word>()
            val meanings = HashSet<String>()
            while (it.moveToNext() && words.size < count) {
                val w = Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3))
                // Two words that mean the same thing would make two right answers.
                if (meanings.add(w.meaning.lowercase()) && w.word != word.word) words += w
            }
            words
        }

    /** A revision answer: right clears the word for now, wrong brings it back next time. */
    fun recordAnswer(id: Long, correct: Boolean) {
        writableDatabase.execSQL(
            if (correct) "UPDATE words SET right_count = right_count + 1, needs_review = 0 WHERE id = ?"
            else "UPDATE words SET wrong_count = wrong_count + 1, needs_review = 1 WHERE id = ?",
            arrayOf<Any>(id),
        )
    }

    private fun query(db: SQLiteDatabase, where: String, args: Array<String>): Word? =
        db.rawQuery(
            "SELECT id, lang, word, meaning FROM words WHERE $where " +
                // Unseen words first, easiest level first (Easy, then Medium, then
                // Hard); once all are seen, the one seen longest ago.
                "ORDER BY shown ASC, level ASC, last_shown ASC, RANDOM() LIMIT 1",
            args,
        ).use {
            if (it.moveToFirst()) Word(it.getLong(0), it.getString(1), it.getString(2), it.getString(3))
            else null
        }

    private fun languageFilter(languages: Set<String>): Pair<String, Array<String>> {
        val langs = languages.intersect(Languages.codes).ifEmpty { Languages.codes }.toTypedArray()
        return "lang IN (${langs.joinToString(",") { "?" }})" to langs
    }

    /** [languageFilter] limited to words the user has not marked known or hidden. */
    private fun activeFilter(languages: Set<String>): Pair<String, Array<String>> {
        val (clause, args) = languageFilter(languages)
        return "$clause AND status = $STATUS_ACTIVE" to args
    }

    companion object {
        private const val DB_NAME = "words.db"
        private const val DB_VERSION = 10

        /** English words taken out in v9 (see EN_BLOCK in tool/gen/build_wordlists.py). */
        private val REMOVED_EN = listOf(
            "bullshit", "shitty", "goddamn", "cum", "pee", "anal", "randy", "dope",
            "bunny", "mistress", "bra", "sperm", "urine", "max", "lynch",
        )
        private const val SEED_ASSET = "words.json"

        const val STATUS_ACTIVE = 0
        const val STATUS_KNOWN = 1
        const val STATUS_HIDDEN = 2

        @Volatile private var instance: WordDatabase? = null

        fun get(context: Context): WordDatabase =
            instance ?: synchronized(this) {
                instance ?: WordDatabase(context.applicationContext).also { instance = it }
            }
    }
}
