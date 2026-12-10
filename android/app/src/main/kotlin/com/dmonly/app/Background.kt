package com.dmonly.app

import android.os.Handler
import android.os.Looper
import android.util.Log
import java.util.concurrent.Executors

/**
 * One background thread for word database and notification work, so the
 * main thread never waits on SQLite: the first open fills in 40,000 words,
 * which on a slow phone took long enough for "BiLingo isn't responding".
 * A single thread also keeps the work in order, so a status change lands
 * before the counts read after it.
 */
object Background {
    private val executor = Executors.newSingleThreadExecutor { work ->
        Thread(work, "bilingo-words")
    }
    private val main = Handler(Looper.getMainLooper())

    /** Runs [work] on the background thread; a failure is logged, never thrown. */
    fun execute(work: () -> Unit) {
        executor.execute {
            try {
                work()
            } catch (e: Throwable) {
                Log.w("BiLingo", "background work failed", e)
            }
        }
    }

    /**
     * Runs [work] on the background thread, then hands its result (or what it
     * threw) to [done] on the main thread.
     */
    fun <T> execute(work: () -> T, done: (Result<T>) -> Unit) {
        executor.execute {
            val result = try {
                Result.success(work())
            } catch (e: Throwable) {
                Log.w("BiLingo", "background work failed", e)
                Result.failure(e)
            }
            main.post { done(result) }
        }
    }
}
