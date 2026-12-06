package com.nmt.nmt_launcher

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.Build
import android.view.accessibility.AccessibilityEvent

/**
 * Only used for one thing: locking the screen when you double-tap the home screen.
 * It never reads what is on your screen.
 */
class NmtAccessibilityService : AccessibilityService() {

    companion object {
        @Volatile
        var instance: NmtAccessibilityService? = null

        fun isOn(): Boolean = instance != null

        fun lock(): Boolean {
            val s = instance ?: return false
            return if (Build.VERSION.SDK_INT >= 28) {
                s.performGlobalAction(AccessibilityService.GLOBAL_ACTION_LOCK_SCREEN)
            } else {
                false
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}

    override fun onInterrupt() {}

    override fun onUnbind(intent: Intent?): Boolean {
        instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }
}
