package com.blacklock.black_lock

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class QuotaTest {
    private val hour = 60L * 60 * 1000
    private val day = 24 * hour
    private val t0 = 1_800_000_000_000L // some wall-clock time

    @Test
    fun `a new user has the full 30 hours and no period yet`() {
        val q = Quota()
        assertEquals(30 * hour, q.remainingMs(t0))
        assertTrue(q.canLock(t0))
        assertEquals(0L, q.periodEnd(t0))
    }

    @Test
    fun `the first lock starts a 30-day period`() {
        val q = Quota().started(t0)
        assertEquals(t0, q.periodStart)
        assertEquals(t0 + 30 * day, q.periodEnd(t0 + day))
    }

    @Test
    fun `locked time is subtracted`() {
        val q = Quota().started(t0).plus(2 * hour)
        assertEquals(28 * hour, q.remainingMs(t0 + 2 * hour))
    }

    @Test
    fun `a later lock in the same period keeps its start`() {
        val q = Quota().started(t0).plus(hour).started(t0 + 10 * day)
        assertEquals(t0, q.periodStart)
        assertEquals(hour, q.usedMs)
    }

    @Test
    fun `no new lock once 30 hours are used`() {
        val q = Quota().started(t0).plus(30 * hour)
        assertEquals(0L, q.remainingMs(t0 + 2 * day))
        assertFalse(q.canLock(t0 + 2 * day))
    }

    @Test
    fun `going over in one long lock still leaves zero, not negative`() {
        val q = Quota().started(t0).plus(29 * hour).plus(5 * hour)
        assertEquals(0L, q.remainingMs(t0 + 3 * day))
    }

    @Test
    fun `after 30 days the time comes back`() {
        val q = Quota().started(t0).plus(30 * hour)
        assertFalse(q.canLock(t0 + 30 * day - 1))
        assertTrue(q.canLock(t0 + 30 * day))
        assertEquals(30 * hour, q.remainingMs(t0 + 45 * day))
        assertEquals(0L, q.periodEnd(t0 + 45 * day))
    }

    @Test
    fun `the next lock after a period ends starts a new period then`() {
        val later = t0 + 40 * day
        val q = Quota().started(t0).plus(30 * hour).started(later)
        assertEquals(later, q.periodStart)
        assertEquals(0L, q.usedMs)
        assertEquals(later + 30 * day, q.periodEnd(later))
    }

    @Test
    fun `a lock that runs past the period end is charged to the old period`() {
        val q = Quota().started(t0).started(t0 + 30 * day - hour).plus(3 * hour)
        assertEquals(t0, q.periodStart)
        assertEquals(30 * hour, q.remainingMs(t0 + 30 * day + 2 * hour)) // new period: full time
    }

    @Test
    fun `negative durations are ignored`() {
        assertEquals(0L, Quota().started(t0).plus(-5).usedMs)
    }
}
