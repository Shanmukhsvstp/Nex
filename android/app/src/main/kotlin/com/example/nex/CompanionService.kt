package com.example.nex

import android.app.*
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import io.flutter.plugin.common.MethodChannel

// The Flutter engine owns the socket and audio. Keep its process foreground
// only while the user has an active connection to the companion PC.
class CompanionService : Service() {
    companion object {
        var events: MethodChannel? = null
        var running: CompanionService? = null
        private const val CHANNEL = "nex_companion"
        private const val ID = 729
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            "disconnect" -> {
                events?.invokeMethod("disconnect", null)
                stopSelf()
            }
            "mute" -> events?.invokeMethod("mute", null)
            else -> {
                try {
                    display(intent?.getBooleanExtra("live", false) == true)
                    running = this
                } catch (e: RuntimeException) {
                    events?.invokeMethod("unavailable", null)
                    stopSelf()
                }
            }
        }
        return START_NOT_STICKY
    }

    @Suppress("DEPRECATION")
    fun display(live: Boolean) {
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(
                NotificationChannel(CHANNEL, "Nex PC connection", NotificationManager.IMPORTANCE_LOW)
            )
            Notification.Builder(this, CHANNEL)
        } else Notification.Builder(this)
        val open = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val flags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        fun action(name: String) = PendingIntent.getService(
            this, 0, Intent(this, CompanionService::class.java).setAction(name), flags
        )
        builder.setContentTitle(if (live) "Nex · Hands free" else "Nex · PC session")
            .setContentText(if (live) "Microphone streaming to your PC" else "Chat and file transfers active")
            .setSmallIcon(R.drawable.ic_nex_status)
            .setContentIntent(PendingIntent.getActivity(this, 0, open, flags))
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
        if (Build.VERSION.SDK_INT >= 31) builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        if (live) builder.addAction(0, "Mute", action("mute"))
        builder.addAction(0, "Disconnect", action("disconnect"))
        if (Build.VERSION.SDK_INT >= 29) {
            var type = ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
            if (live && Build.VERSION.SDK_INT >= 30) type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            startForeground(ID, builder.build(), type)
        } else startForeground(ID, builder.build())
    }

    override fun onDestroy() {
        running = null
        super.onDestroy()
    }
}
