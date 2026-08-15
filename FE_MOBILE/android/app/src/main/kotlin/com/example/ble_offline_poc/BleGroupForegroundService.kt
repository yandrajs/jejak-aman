package com.example.ble_offline_poc

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/**
 * Android Foreground Service that keeps BLE advertising & scanning alive
 * when the app is moved to the background.
 *
 * The service is started from Dart via MethodChannel 'ble_poc/native'
 * method 'startForegroundService' and stopped via 'stopForegroundService'.
 */
class BleGroupForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "jejakaman_ble_group"
        const val NOTIFICATION_ID = 1001
        const val ACTION_START = "com.example.ble_offline_poc.BLE_START"
        const val ACTION_STOP  = "com.example.ble_offline_poc.BLE_STOP"

        fun startIntent(context: Context): Intent =
            Intent(context, BleGroupForegroundService::class.java).also {
                it.action = ACTION_START
            }

        fun stopIntent(context: Context): Intent =
            Intent(context, BleGroupForegroundService::class.java).also {
                it.action = ACTION_STOP
            }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            else -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val type = android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE or 
                               android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
                    startForeground(NOTIFICATION_ID, buildNotification(), type)
                } else {
                    startForeground(NOTIFICATION_ID, buildNotification())
                }
            }
        }
        // Restart if killed by OS
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        super.onDestroy()
    }

    private fun buildNotification(): Notification {
        // Tap notification → open MainActivity
        val openAppIntent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("JejakAman — Group Safety Active")
            .setContentText("🟢 OFFLINE — Safety system aktif. BLE scanning berjalan.")
            .setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "JejakAman BLE Group Service",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Keeps BLE group monitoring active in the background"
                setShowBadge(false)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }
}
