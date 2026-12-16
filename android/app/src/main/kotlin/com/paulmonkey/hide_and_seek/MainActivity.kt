package com.paulmonkey.hide_and_seek

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_ID = "hide_and_seek_alerts"
        private const val METHOD_CHANNEL = "com.paulmonkey.hideandseek/alerts"
        private const val ENDGAME_NOTIF_ID = 9130
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createAlertsNotificationChannel()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "showForegroundAlert") {
                val title = call.argument<String>("title") ?: "Hide + Seek Alert"
                val body = call.argument<String>("body") ?: ""
                val isEndgame = call.argument<Boolean>("isEndgame") ?: false
                result.success(showForegroundHeadsUp(title, body, isEndgame))
            } else {
                result.notImplemented()
            }
        }
    }

    private fun createAlertsNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Hide + Seek Alerts",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Endgame alerts and round phase notifications"
                enableVibration(true)
            }
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }
    }

    private fun showForegroundHeadsUp(
        title: String,
        body: String,
        isEndgame: Boolean,
    ): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val granted = ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.POST_NOTIFICATIONS,
                ) == PackageManager.PERMISSION_GRANTED
                if (!granted) return false
            }

            createAlertsNotificationChannel()
            val manager = getSystemService(NotificationManager::class.java)
                ?: return false

            val launchIntent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                this,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            @Suppress("DEPRECATION")
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, CHANNEL_ID)
            } else {
                Notification.Builder(this)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setDefaults(Notification.DEFAULT_ALL)
            }

            builder
                .setSmallIcon(applicationInfo.icon)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setContentIntent(pendingIntent)
                .setCategory(
                    if (isEndgame) {
                        Notification.CATEGORY_ALARM
                    } else {
                        Notification.CATEGORY_EVENT
                    },
                )

            val notifId = if (isEndgame) {
                ENDGAME_NOTIF_ID
            } else {
                (System.currentTimeMillis() % 100000L).toInt()
            }
            manager.notify(notifId, builder.build())
            true
        } catch (_: Exception) {
            false
        }
    }
}
