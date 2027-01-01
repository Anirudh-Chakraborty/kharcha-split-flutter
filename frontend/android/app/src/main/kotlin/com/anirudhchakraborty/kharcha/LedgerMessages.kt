package com.anirudhchakraborty.kharcha

import android.app.*
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

class LedgerMessages : FirebaseMessagingService() {
    companion object {
        var channel = WeakReference<MethodChannel>(null)
        private const val CHANNEL = "ledger"
        fun clear(context: Context) = synchronized(LedgerMessages::class.java) {
            context.getSharedPreferences("push", 0).edit().clear().commit()
            context.getSystemService(NotificationManager::class.java).cancelAll()
        }
    }

    override fun onNewToken(token: String) {
        Handler(Looper.getMainLooper()).post { channel.get()?.invokeMethod("refresh", null) }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val binding = message.data["binding"] ?: return
        val event = message.data["event"] ?: return
        synchronized(LedgerMessages::class.java) {
            val prefs = getSharedPreferences("push", 0)
            if (prefs.getString("binding", null) != binding) return
            val history = prefs.getString("recent", "")!!.split(",")
            if (event in history) return
            prefs.edit().putString("recent", (history + event).takeLast(100).joinToString(",")).apply()
            Handler(Looper.getMainLooper()).post { channel.get()?.invokeMethod("activity", null) }
            val manager = getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= 24 && !manager.areNotificationsEnabled()) return
            val builder = if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(CHANNEL, "Activity", NotificationManager.IMPORTANCE_DEFAULT))
                Notification.Builder(this, CHANNEL)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP), PendingIntent.FLAG_IMMUTABLE)
            try {
                manager.notify(event, 1, builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle("Kharcha").setContentText("New activity in your ledger")
                    .setContentIntent(open).setAutoCancel(true).build())
            } catch (_: SecurityException) {
                // Notification permission may be revoked while the message is in flight.
            }
        }
    }
}
