package app.audira.mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.audira.mobile/notifications",
        ).setMethodCallHandler { call, result ->
            if (call.method == "ensurePlaybackChannel") {
                val id = call.argument<String>("id") ?: "app.audira.mobile.playback.v1"
                val name = call.argument<String>("name") ?: "Audira playback"
                val description = call.argument<String>("description")
                ensurePlaybackChannel(id, name, description)
                result.success(null)
            } else if (call.method == "playbackNotificationStatus") {
                ensurePlaybackChannel(PLAYBACK_CHANNEL_ID, "Audira playback", "Music playback controls")
                val manager = getSystemService(NotificationManager::class.java)
                val channel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                    manager?.getNotificationChannel(PLAYBACK_CHANNEL_ID) else null
                result.success(mapOf(
                    "appEnabled" to (manager?.areNotificationsEnabled() ?: false),
                    "channelEnabled" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                        (channel != null && channel.importance != NotificationManager.IMPORTANCE_NONE)),
                ))
            } else if (call.method == "openPlaybackNotificationSettings") {
                val notificationsEnabled = getSystemService(NotificationManager::class.java)
                    ?.areNotificationsEnabled() ?: false
                val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !notificationsEnabled) {
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        .putExtra(Settings.EXTRA_CHANNEL_ID, PLAYBACK_CHANNEL_ID)
                } else {
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                        .setData(android.net.Uri.parse("package:$packageName"))
                }
                try {
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    companion object {
        private const val PLAYBACK_CHANNEL_ID = "app.audira.mobile.playback.v1"
    }

    private fun ensurePlaybackChannel(id: String, name: String, description: String?) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        // Normal importance keeps the media controls out of the "Silent" group
        // (some devices hide silent notifications on the lock screen), while a
        // null sound and disabled vibration keep it quiet on every update.
        val channel = NotificationChannel(
            id,
            name,
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            this.description = description
            setSound(null, null)
            enableVibration(false)
            enableLights(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }
}
