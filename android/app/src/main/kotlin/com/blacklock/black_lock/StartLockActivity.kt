package com.blacklock.black_lock

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/** Invisible, instant activity the tile opens: it starts the lock and closes straight away. */
class StartLockActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Plan.canLock(this)) {
            LockService.lock(this, source = "tile")
        } else {
            // Free time used up: show the Premium screen instead.
            Analytics.log(this, "quota_used_up", "source" to "tile")
            startActivity(
                Intent(this, MainActivity::class.java)
                    .putExtra(MainActivity.EXTRA_OPEN_PREMIUM, true)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }
        finish()
        @Suppress("DEPRECATION")
        overridePendingTransition(0, 0)
    }
}
