package dev.openultra.open_ultra

import android.app.Notification
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.plugin.common.EventChannel

/**
 * Escuta notificações reais do Android (WhatsApp, Ligações, SMS, Telegram, etc.)
 * e envia ao Flutter via EventChannel para encaminhamento ao Ultra5.
 */
class UltraNotificationListener : NotificationListenerService() {
    companion object {
        @Volatile
        var eventSink: EventChannel.EventSink? = null
        private val mainHandler = Handler(Looper.getMainLooper())
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val sink = eventSink ?: return
        val statusBar = sbn ?: return
        val pkg = statusBar.packageName ?: return
        if (pkg == applicationContext.packageName) return
        if (statusBar.isOngoing) return

        val notification = statusBar.notification ?: return
        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val text = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))
            ?.toString()?.trim().orEmpty()

        if (title.isEmpty() && text.isEmpty()) return

        val payload = hashMapOf<String, Any>(
            "package" to pkg,
            "title" to title,
            "text" to text,
            "category" to (notification.category ?: ""),
            "timestamp" to statusBar.postTime
        )
        mainHandler.post {
            try {
                sink.success(payload)
            } catch (_: Throwable) {
            }
        }
    }
}
