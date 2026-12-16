package com.blacklock.black_lock

import android.content.Context

/** Keeps the user's unlock shape. No shape saved means the default: draw a V. */
object ShapeStore {
    private const val PREFS = "black_lock"
    private const val KEY = "unlock_shape"

    /** The saved shape (see [UnlockShape.normalize]), or null for the default V. */
    fun load(context: Context): FloatArray? =
        UnlockShape.decode(prefs(context).getString(KEY, null))

    fun save(context: Context, shape: FloatArray) {
        prefs(context).edit().putString(KEY, UnlockShape.encode(shape)).apply()
    }

    fun clear(context: Context) {
        prefs(context).edit().remove(KEY).apply()
    }

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
