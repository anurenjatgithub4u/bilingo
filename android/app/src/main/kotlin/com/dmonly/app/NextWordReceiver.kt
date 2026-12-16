package com.dmonly.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Handles the notification buttons. The thumbs-up just closes the
 * notification (the word or question stays in today's revision). "Next word" just moves on; "I know it" and
 * "Hide" first mark the current word so it never comes back, then move on.
 * "Turn off" stops words on unlock (app timing and blocking carry on); they
 * can be switched back on in the app.
 */
class NextWordReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_EXAM_ANSWER) {
            val exam = intent.getStringExtra(EXTRA_EXAM) ?: return
            val index = intent.getIntExtra(EXTRA_INDEX, -1)
            val right = intent.getIntExtra(EXTRA_RIGHT, -1)
            if (index >= 0 && right >= 0) inBackground { ExamNotifier.reveal(context, exam, index, right) }
            return
        }
        if (intent.action == ACTION_EXAM_NEXT) {
            inBackground { ExamNotifier.post(context) || run { WordNotifier.cancelWord(context); true } }
            return
        }
        if (intent.action == ACTION_QUIZ) {
            val id = intent.getLongExtra(EXTRA_WORD_ID, -1)
            val correct = intent.getBooleanExtra(EXTRA_CORRECT, false)
            if (id >= 0) inBackground { WordNotifier.answerQuiz(context, id, correct) }
            return
        }
        if (intent.action == ACTION_DISMISS) {
            // The thumbs-up: seen it, close it. It stays in today's revision.
            WordNotifier.cancelWord(context)
            return
        }
        if (intent.action == ACTION_TURN_OFF) {
            val prefs = WordPrefs(context)
            prefs.onUnlock = false
            prefs.onScreenOn = false
            WordNotifier.cancelWord(context)
            android.widget.Toast.makeText(
                context,
                "Unlock words are off. Turn them back on in BiLingo › Profile.",
                android.widget.Toast.LENGTH_LONG,
            ).show()
            return
        }
        if (intent.action == ACTION_SNOOZE) {
            // A break from usage nudges; the current one goes away.
            WordPrefs(context).snoozeUntil = System.currentTimeMillis() + SNOOZE_MS
            WordNotifier.cancelWord(context)
            WordNotifier.cancelWarning(context)
            WordNotifier.cancelUsage(context)
            return
        }
        val id = intent.getLongExtra(EXTRA_WORD_ID, -1)
        val status = when (intent.action) {
            ACTION_KNOWN -> WordDatabase.STATUS_KNOWN
            ACTION_HIDE -> WordDatabase.STATUS_HIDDEN
            else -> null
        }
        inBackground {
            if (status != null && id >= 0) WordDatabase.get(context).setStatus(id, status)
            WordNotifier.show(context) ?: WordNotifier.cancelWord(context)
        }
    }

    /** Database work off the main thread, keeping this receiver alive until it is done. */
    private fun inBackground(work: () -> Unit) {
        val pending = goAsync()
        Background.execute {
            try {
                work()
            } finally {
                pending.finish()
            }
        }
    }

    companion object {
        const val ACTION_NEXT = "com.dmonly.app.action.NEXT_WORD"
        const val ACTION_KNOWN = "com.dmonly.app.action.KNOWN_WORD"
        const val ACTION_HIDE = "com.dmonly.app.action.HIDE_WORD"
        const val ACTION_TURN_OFF = "com.dmonly.app.action.TURN_OFF_WORDS"
        const val ACTION_DISMISS = "com.dmonly.app.action.DISMISS_WORD"
        const val EXTRA_WORD_ID = "word_id"
        const val ACTION_QUIZ = "com.dmonly.app.action.QUIZ_ANSWER"
        const val ACTION_EXAM_ANSWER = "com.dmonly.app.action.EXAM_ANSWER"
        const val ACTION_EXAM_NEXT = "com.dmonly.app.action.EXAM_NEXT"
        const val EXTRA_EXAM = "exam"
        const val EXTRA_INDEX = "index"
        const val EXTRA_RIGHT = "right"
        const val EXTRA_CORRECT = "correct"
        const val ACTION_SNOOZE = "com.dmonly.app.action.SNOOZE"
        private const val SNOOZE_MS = 30 * 60_000L
    }
}
