package com.blacklock.black_lock

import kotlin.math.hypot
import kotlin.math.max

/**
 * The user's own unlock shape: drawn with one finger, in one stroke.
 *
 * Strokes are compared by outline, not by size or position: each is resampled to [POINTS] evenly
 * spaced points, moved so its centre sits at 0,0, and scaled so its longer side is 1. Two strokes
 * match when their points, taken in drawing order, are on average at most [MATCH_DISTANCE] apart.
 * Because points are compared in order, direction counts: a V does not match an upside-down V,
 * and a clockwise circle does not match an anticlockwise one.
 *
 * Every size here is in dp. Pure Kotlin, so it is unit-tested without a device.
 */
object UnlockShape {
    const val POINTS = 64

    /** Average distance allowed between matching points, as a share of the shape's longer side. */
    const val MATCH_DISTANCE = 0.2f

    // Rules for saving a shape: big enough, long enough, and not just a straight line.
    const val MIN_SETUP_SIDE_DP = 100f
    const val MIN_SETUP_PATH_DP = 250f
    const val MAX_SETUP_STRAIGHTNESS = 0.9f

    /** A stroke smaller than this never unlocks, however well its outline matches. */
    const val MIN_UNLOCK_SIDE_DP = 60f

    enum class Problem { TOO_SMALL, TOO_SHORT, TOO_STRAIGHT }

    /** Why the stroke [xs],[ys] can't be saved as an unlock shape, or null when it can. */
    fun problem(xs: FloatArray, ys: FloatArray): Problem? {
        if (xs.size < 2 || longerSide(xs, ys) < MIN_SETUP_SIDE_DP) return Problem.TOO_SMALL
        val path = pathLength(xs, ys)
        if (path < MIN_SETUP_PATH_DP) return Problem.TOO_SHORT
        val chord = hypot(xs.last() - xs.first(), ys.last() - ys.first())
        if (chord / path > MAX_SETUP_STRAIGHTNESS) return Problem.TOO_STRAIGHT
        return null
    }

    /** True when the stroke [xs],[ys] is the saved shape [template] (from [normalize]). */
    fun matches(template: FloatArray, xs: FloatArray, ys: FloatArray): Boolean {
        if (template.size != POINTS * 2 || !bigEnough(xs, ys)) return false
        return distance(template, normalize(xs, ys)) <= MATCH_DISTANCE
    }

    /** True when two raw strokes are the same shape (used to confirm a new shape). */
    fun sameShape(xsA: FloatArray, ysA: FloatArray, xsB: FloatArray, ysB: FloatArray): Boolean {
        if (!bigEnough(xsA, ysA) || !bigEnough(xsB, ysB)) return false
        return distance(normalize(xsA, ysA), normalize(xsB, ysB)) <= MATCH_DISTANCE
    }

    /**
     * The stroke as [POINTS] evenly spaced points, centred on 0,0 and scaled so its longer side is 1,
     * flattened as x0, y0, x1, y1, …
     */
    fun normalize(xs: FloatArray, ys: FloatArray): FloatArray {
        val out = FloatArray(POINTS * 2)
        val total = pathLength(xs, ys)
        if (xs.isEmpty() || total <= 0f) return out

        // Walk the stroke, dropping a point every `step` along it.
        val step = total / (POINTS - 1)
        var px = xs[0]
        var py = ys[0]
        out[0] = px; out[1] = py
        var n = 1
        var walked = 0f
        var i = 1
        while (i < xs.size && n < POINTS) {
            val d = hypot(xs[i] - px, ys[i] - py)
            if (d > 0f && walked + d >= step) {
                val t = (step - walked) / d
                px += t * (xs[i] - px)
                py += t * (ys[i] - py)
                out[2 * n] = px; out[2 * n + 1] = py
                n++
                walked = 0f
            } else {
                walked += d
                px = xs[i]; py = ys[i]
                i++
            }
        }
        while (n < POINTS) { // rounding can leave the last point unplaced
            out[2 * n] = xs.last(); out[2 * n + 1] = ys.last()
            n++
        }

        var cx = 0f
        var cy = 0f
        for (k in 0 until POINTS) { cx += out[2 * k]; cy += out[2 * k + 1] }
        cx /= POINTS; cy /= POINTS
        var minX = Float.MAX_VALUE; var maxX = -Float.MAX_VALUE
        var minY = Float.MAX_VALUE; var maxY = -Float.MAX_VALUE
        for (k in 0 until POINTS) {
            minX = minOf(minX, out[2 * k]); maxX = maxOf(maxX, out[2 * k])
            minY = minOf(minY, out[2 * k + 1]); maxY = maxOf(maxY, out[2 * k + 1])
        }
        val scale = max(maxX - minX, maxY - minY).takeIf { it > 0f } ?: 1f
        for (k in 0 until POINTS) {
            out[2 * k] = (out[2 * k] - cx) / scale
            out[2 * k + 1] = (out[2 * k + 1] - cy) / scale
        }
        return out
    }

    /** Average distance between corresponding points of two normalized shapes. */
    fun distance(a: FloatArray, b: FloatArray): Float {
        var sum = 0f
        for (k in 0 until POINTS) sum += hypot(a[2 * k] - b[2 * k], a[2 * k + 1] - b[2 * k + 1])
        return sum / POINTS
    }

    fun encode(shape: FloatArray): String = shape.joinToString(",")

    /** The shape saved by [encode], or null when [text] is missing or not a shape. */
    fun decode(text: String?): FloatArray? {
        if (text.isNullOrEmpty()) return null
        val values = text.split(',').map { it.toFloatOrNull() ?: return null }
        return if (values.size == POINTS * 2) values.toFloatArray() else null
    }

    private fun bigEnough(xs: FloatArray, ys: FloatArray) =
        xs.size >= 2 && longerSide(xs, ys) >= MIN_UNLOCK_SIDE_DP

    private fun pathLength(xs: FloatArray, ys: FloatArray): Float {
        var total = 0f
        for (i in 1 until xs.size) total += hypot(xs[i] - xs[i - 1], ys[i] - ys[i - 1])
        return total
    }

    private fun longerSide(xs: FloatArray, ys: FloatArray): Float =
        max(xs.max() - xs.min(), ys.max() - ys.min())
}
