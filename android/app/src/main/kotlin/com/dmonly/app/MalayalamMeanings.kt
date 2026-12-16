package com.dmonly.app

import android.content.Context
import android.util.Log
import org.json.JSONObject

/**
 * Malayalam meanings of the English words, shared with Flutter: the file is a
 * Flutter asset (assets/meanings_ml.json), packed under flutter_assets/.
 */
object MalayalamMeanings {
    private const val ASSET = "flutter_assets/assets/meanings_ml.json"

    @Volatile private var map: Map<String, String>? = null

    /** The Malayalam meaning of an English [word], or null for other languages. */
    fun of(context: Context, word: Word): String? =
        if (word.lang != "en") null else load(context)[word.word]

    private fun load(context: Context): Map<String, String> =
        map ?: try {
            val json = JSONObject(context.assets.open(ASSET).bufferedReader().use { it.readText() })
            json.keys().asSequence().associateWith { json.getString(it) }
        } catch (e: Exception) {
            // Better the English meaning alone than no notification.
            Log.w("BiLingo", "no Malayalam meanings", e)
            emptyMap()
        }.also { map = it }
}
