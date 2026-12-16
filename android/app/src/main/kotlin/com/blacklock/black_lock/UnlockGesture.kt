package com.blacklock.black_lock

/**
 * Watches one touch gesture on the black cover and says, when the finger lifts, whether it unlocks.
 * Times are in milliseconds from any monotonic clock.
 */
interface UnlockGesture {
    fun down(x: Float, y: Float, time: Long)
    fun move(x: Float, y: Float, time: Long)

    /** A second finger landed: this gesture can no longer unlock. */
    fun extraPointer()
    fun cancel()

    /** Returns true when the gesture that just ended unlocks the screen. */
    fun up(x: Float, y: Float, time: Long): Boolean
}

/**
 * Unlocks when one finger draws the user's saved shape [template] (see [UnlockShape]),
 * within [maxDurationMs]. Touch positions come in pixels and are turned into dp with [density].
 */
class ShapeUnlockDetector(
    private val template: FloatArray,
    private val density: Float,
    private val maxDurationMs: Long = 4000,
) : UnlockGesture {
    private var tracking = false
    private var startTime = 0L
    private val xs = ArrayList<Float>()
    private val ys = ArrayList<Float>()

    override fun down(x: Float, y: Float, time: Long) {
        tracking = true
        startTime = time
        xs.clear(); ys.clear()
        add(x, y)
    }

    override fun move(x: Float, y: Float, time: Long) {
        if (!tracking) return
        if (time - startTime > maxDurationMs) {
            tracking = false
            return
        }
        add(x, y)
    }

    override fun extraPointer() {
        tracking = false
    }

    override fun cancel() {
        tracking = false
    }

    override fun up(x: Float, y: Float, time: Long): Boolean {
        move(x, y, time)
        if (!tracking) return false
        tracking = false
        val dpX = FloatArray(xs.size) { xs[it] / density }
        val dpY = FloatArray(ys.size) { ys[it] / density }
        return UnlockShape.matches(template, dpX, dpY)
    }

    private fun add(x: Float, y: Float) {
        if (xs.size >= MAX_POINTS) {
            tracking = false
            return
        }
        xs.add(x); ys.add(y)
    }

    private companion object {
        /** Plenty for 4 s of touch events. */
        const val MAX_POINTS = 2000
    }
}
