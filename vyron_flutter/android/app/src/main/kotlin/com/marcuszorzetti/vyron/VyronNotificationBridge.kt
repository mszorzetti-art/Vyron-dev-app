package com.marcuszorzetti.vyron

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class VyronNotificationBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.marcuszorzetti.vyron/notifications"
        const val ANDROID_CHANNEL_ID = "vyron_operational_alerts_v1"
        const val EXTRA_NOTIFICATION_PAYLOAD = "vyron_notification_payload"
        private const val PREFS_NAME = "vyron_notification_prefs"
        private const val KEY_PERMISSION_ASKED = "post_notifications_asked"
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 4401
        private val VIBRATION_PATTERN = longArrayOf(0L, 180L, 90L, 180L)
    }

    private val channel = MethodChannel(messenger, CHANNEL_NAME)
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingTapPayload: Map<String, Any?>? = null
    private var dartListeningForTaps = false

    init {
        channel.setMethodCallHandler(this)
        ensureNotificationChannel()
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        pendingPermissionResult = null
    }

    fun handleIntent(intent: Intent?) {
        if (intent == null) return
        val raw = intent.getStringExtra(EXTRA_NOTIFICATION_PAYLOAD) ?: return
        intent.removeExtra(EXTRA_NOTIFICATION_PAYLOAD)
        val parsed = parsePayloadJson(raw) ?: return
        if (dartListeningForTaps) {
            channel.invokeMethod("onNotificationTapped", parsed)
        } else {
            pendingTapPayload = parsed
        }
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        @Suppress("UNUSED_PARAMETER") permissions: Array<out String>,
        @Suppress("UNUSED_PARAMETER") grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_CODE_POST_NOTIFICATIONS) {
            return false
        }
        val result = pendingPermissionResult
        pendingPermissionResult = null
        result?.success(buildStatusMap())
        return true
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getNotificationStatus" -> {
                ensureNotificationChannel()
                result.success(buildStatusMap())
            }

            "requestNotificationPermission" -> {
                handleRequestPermission(result)
            }

            "openNotificationSettings" -> {
                result.success(openAppOrChannelSettings())
            }

            "showLocalNotification" -> {
                @Suppress("UNCHECKED_CAST")
                val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                result.success(showLocalNotification(args))
            }

            "consumeInitialNotificationPayload" -> {
                dartListeningForTaps = true
                val pending = pendingTapPayload
                pendingTapPayload = null
                result.success(pending)
            }

            else -> result.notImplemented()
        }
    }

    private fun appContext(): Context = activity.applicationContext

    private fun prefs() = appContext().getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = appContext().getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val existing = nm.getNotificationChannel(ANDROID_CHANNEL_ID)
        if (existing != null) return

        val appLabel = runCatching {
            appContext().applicationInfo.loadLabel(appContext().packageManager).toString()
        }.getOrDefault("Vyron")

        val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val audioAttrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val channelObj = NotificationChannel(
            ANDROID_CHANNEL_ID,
            "$appLabel · Alertas Operacionais",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Notificações locais operacionais, aprovações e testes simulados do Vyron."
            enableLights(true)
            lightColor = ContextCompat.getColor(appContext(), R.color.vyron_cobalt)
            enableVibration(true)
            vibrationPattern = VIBRATION_PATTERN
            setSound(soundUri, audioAttrs)
        }
        nm.createNotificationChannel(channelObj)
    }

    private fun permissionStatusString(): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return "notRequired"
        }
        val granted = ContextCompat.checkSelfPermission(
            appContext(),
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) return "granted"

        val askedBefore = prefs().getBoolean(KEY_PERMISSION_ASKED, false)
        val shouldShowRationale = ActivityCompat.shouldShowRequestPermissionRationale(
            activity,
            Manifest.permission.POST_NOTIFICATIONS,
        )
        return if (askedBefore && !shouldShowRationale) {
            "permanentlyDenied"
        } else {
            "denied"
        }
    }

    private fun buildStatusMap(): Map<String, Any?> {
        val ctx = appContext()
        val nmCompat = NotificationManagerCompat.from(ctx)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val audio = ctx.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

        val permStatus = permissionStatusString()
        val permGranted = permStatus == "granted" || permStatus == "notRequired"
        val areEnabled = nmCompat.areNotificationsEnabled()

        var channelEnabled = true
        var channelImportance = NotificationManagerCompat.IMPORTANCE_HIGH
        var channelSoundEnabled = true
        var channelVibrationEnabled = true

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = nm.getNotificationChannel(ANDROID_CHANNEL_ID)
            if (ch != null) {
                channelImportance = ch.importance
                channelEnabled = ch.importance != NotificationManager.IMPORTANCE_NONE
                channelSoundEnabled = ch.sound != null && ch.importance >= NotificationManager.IMPORTANCE_DEFAULT
                channelVibrationEnabled = ch.shouldVibrate()
            }
        }

        val ringerMode = when (audio?.ringerMode) {
            AudioManager.RINGER_MODE_SILENT -> "silent"
            AudioManager.RINGER_MODE_VIBRATE -> "vibrate"
            AudioManager.RINGER_MODE_NORMAL -> "normal"
            else -> "normal"
        }

        val interruptionFilter = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            when (nm.currentInterruptionFilter) {
                NotificationManager.INTERRUPTION_FILTER_ALL -> "all"
                NotificationManager.INTERRUPTION_FILTER_PRIORITY -> "priority"
                NotificationManager.INTERRUPTION_FILTER_NONE -> "none"
                NotificationManager.INTERRUPTION_FILTER_ALARMS -> "alarms"
                else -> "unknown"
            }
        } else {
            "all"
        }

        val appLabel = runCatching {
            ctx.applicationInfo.loadLabel(ctx.packageManager).toString()
        }.getOrDefault("Vyron")

        val canDisplayNow = permGranted && areEnabled && channelEnabled

        return mapOf(
            "supported" to true,
            "apiLevel" to Build.VERSION.SDK_INT,
            "packageName" to ctx.packageName,
            "appLabel" to appLabel,
            "permissionStatus" to permStatus,
            "areNotificationsEnabled" to areEnabled,
            "channelId" to ANDROID_CHANNEL_ID,
            "channelEnabled" to channelEnabled,
            "channelImportance" to channelImportance,
            "channelSoundEnabled" to channelSoundEnabled,
            "channelVibrationEnabled" to channelVibrationEnabled,
            "ringerMode" to ringerMode,
            "interruptionFilter" to interruptionFilter,
            "canDisplayNow" to canDisplayNow,
        )
    }

    private fun handleRequestPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(buildStatusMap())
            return
        }
        val granted = ContextCompat.checkSelfPermission(
            appContext(),
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(buildStatusMap())
            return
        }
        if (pendingPermissionResult != null) {
            result.success(buildStatusMap())
            return
        }
        prefs().edit().putBoolean(KEY_PERMISSION_ASKED, true).apply()
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_CODE_POST_NOTIFICATIONS,
        )
    }

    private fun openAppOrChannelSettings(): Boolean {
        val ctx = appContext()
        val pkg = ctx.packageName
        val nmCompat = NotificationManagerCompat.from(ctx)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelDisabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.getNotificationChannel(ANDROID_CHANNEL_ID)?.importance ==
                NotificationManager.IMPORTANCE_NONE
        } else {
            false
        }

        val candidates = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            nmCompat.areNotificationsEnabled() &&
            channelDisabled
        ) {
            candidates.add(
                Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, pkg)
                    putExtra(Settings.EXTRA_CHANNEL_ID, ANDROID_CHANNEL_ID)
                },
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            candidates.add(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, pkg)
                },
            )
        }
        candidates.add(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.fromParts("package", pkg, null)
            },
        )
        for (intent in candidates) {
            val launched = runCatching {
                activity.startActivity(intent)
                true
            }.getOrDefault(false)
            if (launched) {
                return true
            }
        }
        return false
    }

    @SuppressLint("MissingPermission")
    private fun showLocalNotification(args: Map<String, Any?>): Map<String, Any?> {
        ensureNotificationChannel()
        val status = buildStatusMap()
        val permStatus = status["permissionStatus"] as? String ?: "denied"
        val areEnabled = status["areNotificationsEnabled"] as? Boolean ?: false
        val channelEnabled = status["channelEnabled"] as? Boolean ?: false

        if (permStatus != "granted" && permStatus != "notRequired") {
            return mapOf(
                "dispatched" to false,
                "reason" to "permission_denied",
                "status" to status,
            )
        }
        if (!areEnabled) {
            return mapOf(
                "dispatched" to false,
                "reason" to "notifications_disabled",
                "status" to status,
            )
        }
        if (!channelEnabled) {
            return mapOf(
                "dispatched" to false,
                "reason" to "channel_disabled",
                "status" to status,
            )
        }

        val notificationId = (args["id"] as? String)?.takeIf { it.isNotBlank() }
            ?: "vyron-notif-${System.currentTimeMillis()}"
        val title = (args["title"] as? String)?.takeIf { it.isNotBlank() } ?: "Vyron"
        val body = (args["body"] as? String)?.takeIf { it.isNotBlank() } ?: ""
        val subText = args["subText"] as? String
        val targetModule = args["targetModule"] as? String ?: "notifications"
        val targetId = args["targetId"] as? String
        val isSimulated = args["isSimulated"] as? Boolean ?: false
        val playSound = args["playSound"] as? Boolean ?: true
        val vibrate = args["vibrate"] as? Boolean ?: true

        val payloadJson = JSONObject().apply {
            put("notificationId", notificationId)
            put("targetModule", targetModule)
            if (!targetId.isNullOrBlank()) {
                put("targetId", targetId)
            }
            put("isSimulated", isSimulated)
        }.toString()

        val ctx = appContext()
        val launchIntent = Intent(ctx, MainActivity::class.java).apply {
            action = "${ctx.packageName}.ACTION_OPEN_NOTIFICATION"
            data = Uri.parse("vyron-notif://${ctx.packageName}/$notificationId")
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_NOTIFICATION_PAYLOAD, payloadJson)
        }

        val requestCode = notificationId.hashCode()
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pendingIntent = PendingIntent.getActivity(ctx, requestCode, launchIntent, pendingFlags)

        val builder = NotificationCompat.Builder(ctx, ANDROID_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_vyron_notification)
            .setColor(ContextCompat.getColor(ctx, R.color.vyron_cobalt))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(pendingIntent)

        if (!subText.isNullOrBlank()) {
            builder.setSubText(subText)
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            if (playSound) {
                builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            } else {
                builder.setSilent(true)
            }
            if (vibrate) {
                builder.setVibrate(VIBRATION_PATTERN)
            }
        }

        NotificationManagerCompat.from(ctx).notify(requestCode, builder.build())

        val ringerMode = status["ringerMode"] as? String ?: "normal"
        val interruptionFilter = status["interruptionFilter"] as? String ?: "all"
        val mutedByDevice = ringerMode == "silent" ||
            interruptionFilter == "none" ||
            interruptionFilter == "alarms"

        return mapOf(
            "dispatched" to true,
            "reason" to "dispatched",
            "androidNotificationId" to requestCode,
            "mutedByDevice" to mutedByDevice,
            "status" to status,
        )
    }

    private fun parsePayloadJson(raw: String): Map<String, Any?>? {
        return runCatching {
            val obj = JSONObject(raw)
            val rawTargetId = obj.optString("targetId", "")
            mapOf(
                "notificationId" to obj.optString("notificationId", ""),
                "targetModule" to obj.optString("targetModule", "notifications"),
                "targetId" to rawTargetId.takeIf { it.isNotBlank() && it != "null" },
                "isSimulated" to obj.optBoolean("isSimulated", false),
            )
        }.getOrNull()
    }
}
