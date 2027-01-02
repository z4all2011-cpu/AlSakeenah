package com.alsakeenah.al_sakeenah

import android.appwidget.AppWidgetManager
import android.content.ClipData
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.StatFs
import android.provider.Settings
import androidx.core.content.FileProvider
import com.alsakeenah.al_sakeenah.reminders.PrayerOngoingNotificationManager
import com.alsakeenah.al_sakeenah.reminders.ReminderConstants
import com.alsakeenah.al_sakeenah.reminders.ReminderScheduler
import com.alsakeenah.al_sakeenah.widget.AlSakeenahWidgetProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    private val storageChannel = "com.alsakeenah.al_sakeenah/storage"
    private val installerChannel = "com.alsakeenah.al_sakeenah/installer"
    private val shareChannel = "com.alsakeenah.al_sakeenah/share"
    private val remindersChannelName = "com.alsakeenah.al_sakeenah/reminders"
    private val compassChannelName = "com.alsakeenah.al_sakeenah/compass"

    private var remindersChannel: MethodChannel? = null
    private var pendingReminderTarget: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractReminderTarget(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val target = resolveIncomingTarget(intent)
        if (!target.isNullOrBlank()) {
            val ch = remindersChannel
            if (ch != null) {
                ch.invokeMethod("onReminderTapped", target)
            } else {
                pendingReminderTarget = target
            }
        }
    }

    private fun extractReminderTarget(intent: Intent?) {
        val target = resolveIncomingTarget(intent)
        if (!target.isNullOrBlank()) {
            pendingReminderTarget = target
        }
    }

    private fun resolveIncomingTarget(intent: Intent?): String? {
        if (intent == null) return null
        val reminderTarget = intent.getStringExtra(ReminderConstants.EXTRA_REMINDER_TARGET)
        if (!reminderTarget.isNullOrBlank()) return reminderTarget

        val data = intent.data
        if (intent.action == Intent.ACTION_VIEW &&
            data != null &&
            data.scheme.equals("alsakeenah", ignoreCase = true) &&
            data.host.equals("khatmah", ignoreCase = true)
        ) {
            val rawCode = data.pathSegments.firstOrNull()?.trim()?.uppercase()
            if (!rawCode.isNullOrBlank() && rawCode.matches(Regex("^[A-Z0-9]{6}$"))) {
                return "khatmah_group:$rawCode"
            }
        }
        return null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "getAvailableBytes") {
                    try {
                        val stat = StatFs(filesDir.path)
                        result.success(stat.availableBytes)
                    } catch (e: Exception) {
                        result.success(null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, installerChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "installApk") {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "APK path is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val apkFile = File(path)
                        if (!apkFile.exists()) {
                            result.error("FILE_NOT_FOUND", "APK file not found", null)
                            return@setMethodCallHandler
                        }

                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val settingsIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(settingsIntent)
                            result.success("permission_required")
                            return@setMethodCallHandler
                        }

                        val contentUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            apkFile
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(
                                contentUri,
                                "application/vnd.android.package-archive"
                            )
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success("launched")
                    } catch (e: Exception) {
                        result.error("INSTALL_FAILED", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareText" -> {
                        val text = call.argument<String>("text")
                        val subject = call.argument<String>("subject")
                        val chooserTitle = call.argument<String>("chooserTitle")
                        if (text.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Text is required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                                if (!subject.isNullOrBlank()) {
                                    putExtra(Intent.EXTRA_SUBJECT, subject)
                                }
                            }
                            val chooser = Intent.createChooser(
                                sendIntent,
                                chooserTitle ?: "مشاركة تطبيق السكينة"
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(chooser)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message, null)
                        }
                    }

                    "shareImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val rawName = call.argument<String>("fileName") ?: "alsakeenah_ayah.png"
                        val caption = call.argument<String>("caption")
                        val chooserTitle = call.argument<String>("chooserTitle")
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("INVALID_ARGS", "Image bytes are required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val safeName = rawName
                                .replace(Regex("[^a-zA-Z0-9._-]"), "_")
                                .let { if (it.endsWith(".png")) it else "$it.png" }
                            val cardsDir = File(cacheDir, "shared_cards").apply {
                                if (!exists()) mkdirs()
                            }
                            val outFile = File(cardsDir, safeName)
                            outFile.writeBytes(bytes)

                            val contentUri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                outFile
                            )
                            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "image/png"
                                putExtra(Intent.EXTRA_STREAM, contentUri)
                                if (!caption.isNullOrBlank()) {
                                    putExtra(Intent.EXTRA_TEXT, caption)
                                }
                                clipData = ClipData.newRawUri("Ayah Card", contentUri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            val chooser = Intent.createChooser(
                                sendIntent,
                                chooserTitle ?: "مشاركة بطاقة الآية"
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(chooser)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_IMAGE_FAILED", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        remindersChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            remindersChannelName
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSoundMode" -> {
                        val useSound = call.argument<Boolean>("useSound") ?: true
                        ReminderScheduler.setUseSound(this, useSound)
                        result.success(true)
                    }

                    "scheduleReminder" -> {
                        val id = call.argument<String>("id")
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val hour = call.argument<Int>("hour") ?: 7
                        val minute = call.argument<Int>("minute") ?: 0
                        if (id.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Reminder id is required", null)
                            return@setMethodCallHandler
                        }
                        ReminderScheduler.saveAndApplyReminder(this, id, enabled, hour, minute)
                        result.success(true)
                    }

                    "schedulePrayerAlarm" -> {
                        val prayerId = call.argument<String>("prayerId")
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val hour = call.argument<Int>("hour") ?: 5
                        val minute = call.argument<Int>("minute") ?: 0
                        val useSound = call.argument<Boolean>("useSound") ?: true
                        if (prayerId.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "prayerId is required", null)
                            return@setMethodCallHandler
                        }
                        ReminderScheduler.setPrayerUseSound(this, useSound)
                        ReminderScheduler.saveAndApplyReminder(
                            this,
                            "prayer_$prayerId",
                            enabled,
                            hour,
                            minute
                        )
                        result.success(true)
                    }

                    "syncOngoingPrayerNotification" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val cityName = call.argument<String>("cityName") ?: "القاهرة"
                        val latitude = call.argument<Double>("latitude") ?: 30.0444
                        val longitude = call.argument<Double>("longitude") ?: 31.2357
                        val utcOffsetHours = call.argument<Double>("utcOffsetHours") ?: 2.0
                        val method = call.argument<String>("method") ?: "egyptian"
                        val madhab = call.argument<String>("madhab") ?: "shafii"
                        val hijriDayOffset = call.argument<Int>("hijriDayOffset") ?: 0
                        PrayerOngoingNotificationManager.saveAndSync(
                            context = this,
                            enabled = enabled,
                            cityName = cityName,
                            latitude = latitude,
                            longitude = longitude,
                            utcOffsetHours = utcOffsetHours,
                            method = method,
                            madhab = madhab,
                            hijriDayOffset = hijriDayOffset
                        )
                        result.success(true)
                    }

                    "testNotification" -> {
                        val useSound = call.argument<Boolean>("useSound") ?: true
                        ReminderScheduler.setUseSound(this, useSound)
                        ReminderScheduler.showReminderNotification(
                            this,
                            ReminderConstants.ID_MORNING_ADHKAR,
                            isTest = true
                        )
                        result.success(true)
                    }

                    "consumeInitialTarget" -> {
                        val target = pendingReminderTarget
                        pendingReminderTarget = null
                        result.success(target)
                    }

                    "requestPinWidget" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            try {
                                val manager = AppWidgetManager.getInstance(this)
                                if (manager.isRequestPinAppWidgetSupported) {
                                    val provider = ComponentName(
                                        this,
                                        AlSakeenahWidgetProvider::class.java
                                    )
                                    val requested = manager.requestPinAppWidget(provider, null, null)
                                    result.success(if (requested) "requested" else "unsupported")
                                } else {
                                    result.success("unsupported")
                                }
                            } catch (e: Exception) {
                                result.success("unsupported")
                            }
                        } else {
                            result.success("unsupported")
                        }
                    }

                    else -> result.notImplemented()
                }
            }
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, compassChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var sensorManager: SensorManager? = null
                private var listener: SensorEventListener? = null
                private var gravity: FloatArray? = null
                private var geomagnetic: FloatArray? = null

                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
                    if (sm == null || events == null) {
                        events?.success(-1.0)
                        return
                    }
                    sensorManager = sm
                    val rotationSensor = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                    val accel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                    val magnet = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)

                    if (rotationSensor == null && (accel == null || magnet == null)) {
                        events.success(-1.0)
                        return
                    }

                    val sensorListener = object : SensorEventListener {
                        private val rotationMatrix = FloatArray(9)
                        private val orientation = FloatArray(3)

                        override fun onSensorChanged(event: SensorEvent) {
                            when (event.sensor.type) {
                                Sensor.TYPE_ROTATION_VECTOR -> {
                                    SensorManager.getRotationMatrixFromVector(rotationMatrix, event.values)
                                    SensorManager.getOrientation(rotationMatrix, orientation)
                                    val azimuth = ((Math.toDegrees(orientation[0].toDouble()) + 360.0) % 360.0)
                                    events.success(azimuth)
                                }
                                Sensor.TYPE_ACCELEROMETER -> {
                                    gravity = event.values.clone()
                                    emitFromAccelMagnet()
                                }
                                Sensor.TYPE_MAGNETIC_FIELD -> {
                                    geomagnetic = event.values.clone()
                                    emitFromAccelMagnet()
                                }
                            }
                        }

                        private fun emitFromAccelMagnet() {
                            val g = gravity ?: return
                            val m = geomagnetic ?: return
                            if (SensorManager.getRotationMatrix(rotationMatrix, null, g, m)) {
                                SensorManager.getOrientation(rotationMatrix, orientation)
                                val azimuth = ((Math.toDegrees(orientation[0].toDouble()) + 360.0) % 360.0)
                                events.success(azimuth)
                            }
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }

                    listener = sensorListener
                    if (rotationSensor != null) {
                        sm.registerListener(sensorListener, rotationSensor, SensorManager.SENSOR_DELAY_UI)
                    } else {
                        sm.registerListener(sensorListener, accel, SensorManager.SENSOR_DELAY_UI)
                        sm.registerListener(sensorListener, magnet, SensorManager.SENSOR_DELAY_UI)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    listener?.let { sensorManager?.unregisterListener(it) }
                    listener = null
                    sensorManager = null
                    gravity = null
                    geomagnetic = null
                }
            })
    }
}
