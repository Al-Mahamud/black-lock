package com.blacklock.black_lock

import android.content.Context
import android.os.Bundle
import com.google.firebase.analytics.FirebaseAnalytics

/**
 * Firebase Analytics events from the native side: the black cover lives here, not in Flutter.
 * Without google-services.json Firebase isn't set up, and these calls do nothing.
 *
 *  - `lock`: the cover went up. `source` = button | delayed | tile
 *  - `lock_cancelled`: a delayed lock was cancelled before it started.
 *  - `unlock`: the cover came down. `method` = v_shape | custom_shape | power | notification | tile | app,
 *    and `locked_seconds`.
 */
object Analytics {
    fun log(context: Context, event: String, vararg params: Pair<String, Any>) {
        try {
            val bundle = Bundle()
            for ((key, value) in params) {
                when (value) {
                    is String -> bundle.putString(key, value)
                    is Long -> bundle.putLong(key, value)
                    is Int -> bundle.putLong(key, value.toLong())
                    else -> bundle.putString(key, value.toString())
                }
            }
            FirebaseAnalytics.getInstance(context).logEvent(event, bundle)
        } catch (_: RuntimeException) {
            // Analytics must never break the lock.
        }
    }
}
