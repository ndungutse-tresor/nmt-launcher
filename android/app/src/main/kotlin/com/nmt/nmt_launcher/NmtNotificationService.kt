package com.nmt.nmt_launcher

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Reads the phone's active notifications so NMT Connect can show them on the PC.
 * Requires the user to grant "Notification access" in system settings.
 */
class NmtNotificationService : NotificationListenerService() {

    companion object {
        @Volatile
        var instance: NmtNotificationService? = null
    }

    override fun onListenerConnected() {
        instance = this
    }

    override fun onListenerDisconnected() {
        instance = null
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {}
    override fun onNotificationRemoved(sbn: StatusBarNotification?) {}

    fun snapshot(): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val arr = try {
            activeNotifications
        } catch (e: Exception) {
            return out
        } ?: return out
        for (sbn in arr) {
            val n = sbn.notification ?: continue
            val ex = n.extras ?: continue
            val title = ex.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
            var text = ex.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""
            if (text.isEmpty()) {
                text = ex.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString() ?: ""
            }
            if (title.isEmpty() && text.isEmpty()) continue
            out.add(
                mapOf(
                    "package" to sbn.packageName,
                    "title" to title,
                    "text" to text,
                    "time" to sbn.postTime,
                    "key" to sbn.key
                )
            )
        }
        out.sortByDescending { (it["time"] as? Long) ?: 0L }
        return out
    }
}
