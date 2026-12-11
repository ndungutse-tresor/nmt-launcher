package com.nmt.nmt_launcher

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.Intent
import android.graphics.Path
import android.os.Build
import android.os.Bundle
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Used by NMT Launcher for:
 *  - locking the screen on a double-tap, and
 *  - NMT Connect remote control: injecting taps, swipes, the Back/Home/Recents
 *    buttons and text while you drive the phone from your PC.
 *
 * It reads the focused text field only so typing from the PC works. It does not
 * read or send anything on its own.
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
            } else false
        }

        fun tap(x: Float, y: Float): Boolean = instance?.doTap(x, y) ?: false
        fun longPress(x: Float, y: Float): Boolean = instance?.doSwipe(x, y, x, y, 600) ?: false
        fun swipe(x1: Float, y1: Float, x2: Float, y2: Float, ms: Int): Boolean =
            instance?.doSwipe(x1, y1, x2, y2, ms) ?: false

        fun globalAction(name: String): Boolean = instance?.doGlobal(name) ?: false
        fun typeText(text: String): Boolean = instance?.doType(text) ?: false
        fun backspace(): Boolean = instance?.doBackspace() ?: false
        fun imeEnter(): Boolean = instance?.doImeEnter() ?: false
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

    // ---------- gestures ----------

    private fun doTap(x: Float, y: Float): Boolean {
        if (Build.VERSION.SDK_INT < 24) return false
        val path = Path().apply { moveTo(x, y) }
        val stroke = GestureDescription.StrokeDescription(path, 0, 50)
        return dispatchGesture(
            GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }

    private fun doSwipe(x1: Float, y1: Float, x2: Float, y2: Float, ms: Int): Boolean {
        if (Build.VERSION.SDK_INT < 24) return false
        val path = Path().apply {
            moveTo(x1, y1)
            lineTo(x2, y2)
        }
        val dur = ms.coerceIn(20, 10000).toLong()
        val stroke = GestureDescription.StrokeDescription(path, 0, dur)
        return dispatchGesture(
            GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }

    private fun doGlobal(name: String): Boolean {
        val action = when (name) {
            "back" -> GLOBAL_ACTION_BACK
            "home" -> GLOBAL_ACTION_HOME
            "recents" -> GLOBAL_ACTION_RECENTS
            "notifications" -> GLOBAL_ACTION_NOTIFICATIONS
            "quicksettings" -> if (Build.VERSION.SDK_INT >= 24) GLOBAL_ACTION_QUICK_SETTINGS else return false
            else -> return false
        }
        return performGlobalAction(action)
    }

    // ---------- text ----------

    private fun focusedEditable(): AccessibilityNodeInfo? {
        val root = rootInActiveWindow ?: return null
        val f = root.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
        if (f != null && f.isEditable) return f
        return if (f != null) f else null
    }

    private fun doType(text: String): Boolean {
        val node = focusedEditable() ?: return false
        val current = node.text?.toString() ?: ""
        val args = Bundle()
        args.putCharSequence(
            AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, current + text)
        return node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
    }

    private fun doImeEnter(): Boolean {
        val node = focusedEditable() ?: return false
        return if (Build.VERSION.SDK_INT >= 30) {
            node.performAction(
                AccessibilityNodeInfo.AccessibilityAction.ACTION_IME_ENTER.id)
        } else {
            doType("\n")
        }
    }

    private fun doBackspace(): Boolean {
        val node = focusedEditable() ?: return false
        val current = node.text?.toString() ?: ""
        if (current.isEmpty()) return true
        val args = Bundle()
        args.putCharSequence(
            AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE,
            current.substring(0, current.length - 1))
        return node.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)
    }
}
