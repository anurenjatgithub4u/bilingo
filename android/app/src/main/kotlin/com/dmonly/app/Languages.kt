package com.dmonly.app

/** The languages the app ships words for. Add an entry here plus rows in words.json. */
data class Language(val code: String, val label: String, val badge: String, val color: Int)

object Languages {
    val all = listOf(
        Language("en", "English", "EN", 0xFF3B5BDB.toInt()),
        Language("de", "Deutsch", "DE", 0xFFD9480F.toInt()),
        Language("fr", "Français", "FR", 0xFF1971C2.toInt()),
        Language("es", "Español", "ES", 0xFFE8590C.toInt()),
        Language("hi", "हिन्दी", "HI", 0xFFF08C00.toInt()),
        Language("ja", "日本語", "JA", 0xFFC92A2A.toInt()),
        Language("ko", "한국어", "KO", 0xFF5F3DC4.toInt()),
        Language("ar", "العربية", "AR", 0xFF2B8A3E.toInt()),
    )

    val codes: Set<String> = all.map { it.code }.toSet()

    fun byCode(code: String): Language = all.firstOrNull { it.code == code } ?: all.first()
}
