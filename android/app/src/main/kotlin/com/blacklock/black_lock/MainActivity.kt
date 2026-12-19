package com.blacklock.black_lock

import android.Manifest
import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Hosts the Flutter screen and answers its calls on the "black_lock" channel. */
class MainActivity : FlutterActivity() {

    companion object {
        /** Set by the tile when the free time is used up: Flutter then opens the Premium screen. */
        const val EXTRA_OPEN_PREMIUM = "openPremium"
    }

    private var openPremium = false

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        openPremium = openPremium || intent.getBooleanExtra(EXTRA_OPEN_PREMIUM, false)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) openPremium = intent.getBooleanExtra(EXTRA_OPEN_PREMIUM, false)
        // Only so the "Screen is locked / Unlock" notification shows; the lock works without it.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            savedInstanceState == null &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "black_lock").setMethodCallHandler { call, result ->
            when (call.method) {
                "canDrawOverlays" -> result.success(Settings.canDrawOverlays(this))
                "openOverlaySettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")),
                    )
                    result.success(null)
                }
                "lock" -> {
                    val delayMs = (call.argument<Number>("delayMs") ?: 0).toLong()
                    val source = if (delayMs > 0) "delayed" else "button"
                    if (Plan.canLock(this)) {
                        LockService.lock(this, delayMs, source)
                        result.success("ok")
                    } else {
                        Analytics.log(this, "quota_used_up", "source" to source)
                        result.success("no_time")
                    }
                }
                "getQuota" -> {
                    val now = System.currentTimeMillis()
                    val quota = Plan.quota(this)
                    result.success(
                        mapOf(
                            "limitMs" to Quota.LIMIT_MS,
                            "remainingMs" to quota.remainingMs(now),
                            "periodEndMs" to quota.periodEnd(now),
                        ),
                    )
                }
                "isPremium" -> result.success(Plan.isPremium(this))
                "setPremium" -> {
                    Plan.setPremium(this, call.argument<Boolean>("premium") == true)
                    result.success(null)
                }
                "takeOpenPremium" -> {
                    result.success(openPremium)
                    openPremium = false
                }
                "unlock" -> {
                    LockService.unlock("app")
                    result.success(null)
                }
                "canAddTile" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
                "addTile" -> requestAddTile(result)
                "getUnlockShape" -> result.success(ShapeStore.load(this)?.map { it.toDouble() })
                "checkShape" -> {
                    val (xs, ys) = stroke(call, "points")
                    result.success(problemName(UnlockShape.problem(xs, ys)))
                }
                "shapesMatch" -> {
                    val (xsA, ysA) = stroke(call, "a")
                    val (xsB, ysB) = stroke(call, "b")
                    result.success(UnlockShape.sameShape(xsA, ysA, xsB, ysB))
                }
                "saveUnlockShape" -> {
                    val (xs, ys) = stroke(call, "points")
                    val problem = UnlockShape.problem(xs, ys)
                    if (problem != null) {
                        result.error("bad_shape", problemName(problem), null)
                    } else {
                        val shape = UnlockShape.normalize(xs, ys)
                        ShapeStore.save(this, shape)
                        result.success(shape.map { it.toDouble() })
                    }
                }
                "resetUnlockShape" -> {
                    ShapeStore.clear(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** A stroke sent from Flutter as a flat list x0, y0, x1, y1, … in dp. */
    private fun stroke(call: MethodCall, key: String): Pair<FloatArray, FloatArray> {
        val flat = call.argument<List<Number>>(key).orEmpty()
        val n = flat.size / 2
        return FloatArray(n) { flat[2 * it].toFloat() } to FloatArray(n) { flat[2 * it + 1].toFloat() }
    }

    private fun problemName(problem: UnlockShape.Problem?) = when (problem) {
        null -> "ok"
        UnlockShape.Problem.TOO_SMALL -> "too_small"
        UnlockShape.Problem.TOO_SHORT -> "too_short"
        UnlockShape.Problem.TOO_STRAIGHT -> "too_straight"
    }

    private fun requestAddTile(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success("unsupported")
            return
        }
        getSystemService(StatusBarManager::class.java).requestAddTileService(
            ComponentName(this, LockTileService::class.java),
            getString(R.string.tile_label),
            Icon.createWithResource(this, R.drawable.ic_lock),
            mainExecutor,
        ) { code ->
            result.success(
                when (code) {
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED -> "added"
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> "already"
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_NOT_ADDED -> "declined"
                    else -> "error"
                },
            )
        }
    }
}
