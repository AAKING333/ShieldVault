package com.shieldvault.app

import android.app.Activity
import android.app.Application
import android.os.Bundle
import android.view.WindowManager

class ShieldVaultApplication : Application() {
    @Volatile
    var captureBlockingEnabled: Boolean = true
        private set

    fun setCaptureBlocking(enabled: Boolean) {
        captureBlockingEnabled = enabled
    }

    override fun onCreate() {
        super.onCreate()
        registerActivityLifecycleCallbacks(object : ActivityLifecycleCallbacks {
            override fun onActivityStarted(activity: Activity) {
                applyCaptureProtection(activity)
            }

            override fun onActivityResumed(activity: Activity) {
                applyCaptureProtection(activity)
            }

            override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {
                applyCaptureProtection(activity)
            }

            override fun onActivityPaused(activity: Activity) = Unit
            override fun onActivityStopped(activity: Activity) = Unit
            override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit
            override fun onActivityDestroyed(activity: Activity) = Unit
        })
    }

    private fun applyCaptureProtection(activity: Activity) {
        if (captureBlockingEnabled) {
            activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }
}
