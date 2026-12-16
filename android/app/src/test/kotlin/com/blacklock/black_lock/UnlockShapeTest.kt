package com.blacklock.black_lock

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

class UnlockShapeTest {

    /** A stroke through [corners] (x, y pairs in dp), with 20 touch points per segment. */
    private fun stroke(vararg corners: Pair<Float, Float>): Pair<FloatArray, FloatArray> {
        val xs = ArrayList<Float>()
        val ys = ArrayList<Float>()
        xs.add(corners[0].first); ys.add(corners[0].second)
        for (s in 0 until corners.size - 1) {
            val (x0, y0) = corners[s]
            val (x1, y1) = corners[s + 1]
            for (i in 1..20) {
                xs.add(x0 + (x1 - x0) * i / 20f)
                ys.add(y0 + (y1 - y0) * i / 20f)
            }
        }
        return xs.toFloatArray() to ys.toFloatArray()
    }

    /** The same stroke moved by [dx],[dy], scaled by [k], with a small sideways wobble. */
    private fun Pair<FloatArray, FloatArray>.redrawn(k: Float, dx: Float, dy: Float, wobble: Float = 0f) =
        FloatArray(first.size) { first[it] * k + dx + wobble * sin(it * 0.7f) } to
            FloatArray(second.size) { second[it] * k + dy + wobble * cos(it * 0.9f) }

    private fun circle(clockwise: Boolean, r: Float = 120f): Pair<FloatArray, FloatArray> {
        val n = 80
        val sign = if (clockwise) 1 else -1
        return FloatArray(n + 1) { 200f + r * cos(sign * 2 * PI.toFloat() * it / n) } to
            FloatArray(n + 1) { 300f + r * sin(sign * 2 * PI.toFloat() * it / n) }
    }

    private fun p(x: Int, y: Int) = x.toFloat() to y.toFloat()

    private val z = stroke(p(100, 100), p(300, 100), p(100, 300), p(300, 300))
    private val zTemplate = UnlockShape.normalize(z.first, z.second)

    private fun matchesZ(s: Pair<FloatArray, FloatArray>) = UnlockShape.matches(zTemplate, s.first, s.second)

    // --- the same shape matches ---

    @Test fun sameStrokeMatches() = assertTrue(matchesZ(z))
    @Test fun smallerAndElsewhereMatches() = assertTrue(matchesZ(z.redrawn(0.5f, 400f, 900f)))
    @Test fun biggerMatches() = assertTrue(matchesZ(z.redrawn(1.8f, -50f, 200f)))
    @Test fun wobblyRedrawMatches() = assertTrue(matchesZ(z.redrawn(1.1f, 30f, 60f, wobble = 12f)))

    @Test fun sloppyRedrawMatches() =
        assertTrue(matchesZ(stroke(p(110, 120), p(290, 95), p(95, 290), p(310, 310))))

    @Test fun widerRedrawMatches() =
        assertTrue(matchesZ(stroke(p(100, 100), p(360, 100), p(100, 300), p(360, 300))))

    @Test fun circleMatchesCircleSameDirection() {
        val c = circle(clockwise = true)
        val t = UnlockShape.normalize(c.first, c.second)
        val again = circle(clockwise = true, r = 80f).redrawn(1f, 50f, 40f, wobble = 6f)
        assertTrue(UnlockShape.matches(t, again.first, again.second))
    }

    // --- other shapes and other directions don't ---

    @Test fun zDrawnBackwardsDoesNotMatch() =
        assertFalse(matchesZ(stroke(p(300, 300), p(100, 300), p(300, 100), p(100, 100))))

    @Test fun nDoesNotMatchZ() =
        assertFalse(matchesZ(stroke(p(100, 300), p(100, 100), p(300, 300), p(300, 100))))

    @Test fun mirroredZDoesNotMatch() =
        assertFalse(matchesZ(stroke(p(300, 100), p(100, 100), p(300, 300), p(100, 300))))

    @Test fun straightSwipeDoesNotMatchZ() = assertFalse(matchesZ(stroke(p(100, 200), p(400, 200))))

    @Test fun vDoesNotMatchUpsideDownV() {
        val v = stroke(p(100, 100), p(200, 300), p(300, 100))
        val t = UnlockShape.normalize(v.first, v.second)
        val upsideDown = stroke(p(100, 300), p(200, 100), p(300, 300))
        assertFalse(UnlockShape.matches(t, upsideDown.first, upsideDown.second))
    }

    @Test fun clockwiseCircleDoesNotMatchAnticlockwise() {
        val c = circle(clockwise = true)
        val t = UnlockShape.normalize(c.first, c.second)
        val other = circle(clockwise = false)
        assertFalse(UnlockShape.matches(t, other.first, other.second))
    }

    @Test fun tinyCopyDoesNotUnlock() = assertFalse(matchesZ(z.redrawn(0.2f, 0f, 0f)))

    @Test fun tapDoesNotUnlock() =
        assertFalse(UnlockShape.matches(zTemplate, floatArrayOf(200f, 201f), floatArrayOf(300f, 300f)))

    @Test fun brokenTemplateNeverMatches() = assertFalse(UnlockShape.matches(FloatArray(10), z.first, z.second))

    // --- rules for saving a shape ---

    @Test fun zCanBeSaved() = assertNull(UnlockShape.problem(z.first, z.second))

    @Test fun tapIsTooSmall() =
        assertEquals(UnlockShape.Problem.TOO_SMALL, UnlockShape.problem(floatArrayOf(5f, 6f), floatArrayOf(5f, 5f)))

    @Test fun tinyScribbleIsTooSmall() {
        val s = stroke(p(0, 0), p(60, 10), p(0, 40), p(60, 60), p(0, 80))
        assertEquals(UnlockShape.Problem.TOO_SMALL, UnlockShape.problem(s.first, s.second))
    }

    @Test fun shortCornerIsTooShort() {
        val s = stroke(p(0, 0), p(0, 120), p(100, 120))
        assertEquals(UnlockShape.Problem.TOO_SHORT, UnlockShape.problem(s.first, s.second))
    }

    @Test fun straightLineIsTooStraight() {
        val s = stroke(p(0, 0), p(400, 30))
        assertEquals(UnlockShape.Problem.TOO_STRAIGHT, UnlockShape.problem(s.first, s.second))
    }

    // --- confirming a new shape ---

    @Test fun twoDrawingsOfTheSameShapeAreTheSame() {
        val again = z.redrawn(0.7f, 80f, 150f, wobble = 8f)
        assertTrue(UnlockShape.sameShape(z.first, z.second, again.first, again.second))
    }

    @Test fun differentShapesAreNotTheSame() {
        val n = stroke(p(100, 300), p(100, 100), p(300, 300), p(300, 100))
        assertFalse(UnlockShape.sameShape(z.first, z.second, n.first, n.second))
    }

    // --- saving ---

    @Test fun normalizedShapeIsCentredAndUnitSized() {
        var cx = 0f
        var cy = 0f
        var minX = 9f; var maxX = -9f; var minY = 9f; var maxY = -9f
        for (k in 0 until UnlockShape.POINTS) {
            val x = zTemplate[2 * k]; val y = zTemplate[2 * k + 1]
            cx += x; cy += y
            minX = minOf(minX, x); maxX = maxOf(maxX, x); minY = minOf(minY, y); maxY = maxOf(maxY, y)
        }
        assertEquals(0f, cx / UnlockShape.POINTS, 1e-4f)
        assertEquals(0f, cy / UnlockShape.POINTS, 1e-4f)
        assertEquals(1f, maxOf(maxX - minX, maxY - minY), 1e-4f)
    }

    @Test fun encodeThenDecodeGivesTheSameShape() {
        val back = UnlockShape.decode(UnlockShape.encode(zTemplate))!!
        assertEquals(0f, UnlockShape.distance(zTemplate, back), 1e-6f)
    }

    @Test fun decodeRejectsJunk() {
        assertNull(UnlockShape.decode(null))
        assertNull(UnlockShape.decode(""))
        assertNull(UnlockShape.decode("1,2,3"))
        assertNull(UnlockShape.decode("a,b"))
    }
}

class ShapeUnlockDetectorTest {

    private val density = 2.5f

    /** The Z of [UnlockShapeTest], in pixels at [density]. */
    private val template: FloatArray = run {
        val xs = floatArrayOf(100f, 300f, 100f, 300f)
        val ys = floatArrayOf(100f, 100f, 300f, 300f)
        UnlockShape.normalize(dense(xs), dense(ys))
    }

    private fun dense(c: FloatArray) = FloatArray((c.size - 1) * 20 + 1) {
        val s = minOf(it / 20, c.size - 2)
        val f = (it - s * 20) / 20f
        c[s] + (c[s + 1] - c[s]) * f
    }

    private fun drawZ(detector: ShapeUnlockDetector, ms: Long = 800, secondFinger: Boolean = false): Boolean {
        val xs = dense(floatArrayOf(100f, 300f, 100f, 300f)).map { it * density }
        val ys = dense(floatArrayOf(100f, 100f, 300f, 300f)).map { it * density }
        detector.down(xs[0], ys[0], 0)
        for (i in 1 until xs.size - 1) {
            if (secondFinger && i == 10) detector.extraPointer()
            detector.move(xs[i], ys[i], ms * i / xs.size)
        }
        return detector.up(xs.last(), ys.last(), ms)
    }

    @Test fun drawingTheShapeUnlocks() = assertTrue(drawZ(ShapeUnlockDetector(template, density)))
    @Test fun tooSlowDoesNotUnlock() = assertFalse(drawZ(ShapeUnlockDetector(template, density), ms = 5000))
    @Test fun secondFingerCancels() = assertFalse(drawZ(ShapeUnlockDetector(template, density), secondFinger = true))

    @Test fun tapDoesNotUnlock() {
        val d = ShapeUnlockDetector(template, density)
        d.down(500f, 500f, 0)
        assertFalse(d.up(501f, 500f, 80))
    }

    @Test fun cancelledGestureDoesNotUnlock() {
        val d = ShapeUnlockDetector(template, density)
        d.down(250f, 250f, 0)
        d.cancel()
        assertFalse(d.up(750f, 750f, 300))
    }
}
