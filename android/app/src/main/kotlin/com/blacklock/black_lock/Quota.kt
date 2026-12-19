package com.blacklock.black_lock

import android.content.Context

/**
 * Free users get [LIMIT_MS] of black-screen time per [PERIOD_MS]. The period starts with the
 * first lock; once it has run out, the next lock starts a fresh one. A lock that is already on
 * is never cut short: the limit only stops new locks. Premium users have no limit.
 *
 * [periodStart] is wall-clock ms, or 0 before the first lock (or after a period ended).
 */
data class Quota(val periodStart: Long = 0, val usedMs: Long = 0) {

    /** The same quota as seen at [now]: a fresh, unstarted one if the period is over. */
    fun at(now: Long): Quota =
        if (periodStart != 0L && now >= periodStart + PERIOD_MS) Quota() else this

    fun remainingMs(now: Long): Long = (LIMIT_MS - at(now).usedMs).coerceAtLeast(0)

    fun canLock(now: Long): Boolean = remainingMs(now) > 0

    /** When the current period ends, or 0 if none has started. */
    fun periodEnd(now: Long): Long = at(now).periodStart.let { if (it == 0L) 0 else it + PERIOD_MS }

    /** The cover went up at [now]: starts a period if none is running. */
    fun started(now: Long): Quota = at(now).let { if (it.periodStart == 0L) Quota(now, 0) else it }

    /**
     * The cover came down after [ms]. The time goes to the period the lock started in,
     * even if that period has ended since.
     */
    fun plus(ms: Long): Quota = copy(usedMs = usedMs + ms.coerceAtLeast(0))

    companion object {
        const val LIMIT_MS = 30L * 60 * 60 * 1000 // 30 hours
        const val PERIOD_MS = 30L * 24 * 60 * 60 * 1000 // 30 days
    }
}

/** Keeps the [Quota] and the Premium flag where both the app screens and the cover can read them. */
object Plan {
    private const val PREFS = "black_lock"
    private const val KEY_PREMIUM = "premium"
    private const val KEY_START = "quota_period_start"
    private const val KEY_USED = "quota_used_ms"

    /** Bought Premium. Set from Flutter, which asks Google Play; read here offline. */
    fun isPremium(context: Context): Boolean = prefs(context).getBoolean(KEY_PREMIUM, false)

    fun setPremium(context: Context, premium: Boolean) {
        prefs(context).edit().putBoolean(KEY_PREMIUM, premium).apply()
    }

    fun quota(context: Context): Quota = prefs(context).let {
        Quota(it.getLong(KEY_START, 0), it.getLong(KEY_USED, 0))
    }

    /** Whether a new lock may start now. */
    fun canLock(context: Context): Boolean =
        isPremium(context) || quota(context).canLock(System.currentTimeMillis())

    fun lockStarted(context: Context) {
        if (!isPremium(context)) save(context, quota(context).started(System.currentTimeMillis()))
    }

    fun lockEnded(context: Context, lockedMs: Long) {
        if (!isPremium(context)) save(context, quota(context).plus(lockedMs))
    }

    private fun save(context: Context, quota: Quota) {
        prefs(context).edit()
            .putLong(KEY_START, quota.periodStart)
            .putLong(KEY_USED, quota.usedMs)
            .apply()
    }

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
