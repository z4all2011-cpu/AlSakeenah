package com.alsakeenah.al_sakeenah

import android.appwidget.AppWidgetManager
import android.content.ClipData
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import androidx.core.content.FileProvider
import java.util.Locale
import kotlin.random.Random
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
    private val kidsTtsChannelName = "com.alsakeenah.al_sakeenah/kids_tts"

    private var remindersChannel: MethodChannel? = null
    private var kidsTtsChannel: MethodChannel? = null
    private var kidsTts: TextToSpeech? = null
    private var kidsTtsReady: Boolean = false
    private var kidsTtsInitializing: Boolean = false
    private var kidsTtsArabicAvailable: Boolean = false
    private var kidsTtsTriedGoogleFallback: Boolean = false
    private var pendingTtsText: String? = null
    private var pendingTtsRate: Float = 0.85f
    private var pendingTtsPitch: Float = 1.04f
    private var lastSpokenText: String? = null
    private var lastSpokenRate: Float = 0.85f
    private var lastSpokenPitch: Float = 1.04f
    private var activeTtsEngine: String? = null
    private var kidsSoundPool: SoundPool? = null
    private val kidsSfxIds = mutableMapOf<String, Int>()
    private val kidsSfxLoaded = mutableSetOf<Int>()
    private val pendingKidsSfx = mutableListOf<String>()
    private val mainHandler = Handler(Looper.getMainLooper())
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

        // Lazy Native Android TTS channel for Kids Corner (براعم السكينة) — initialized ONLY on first speak()
        kidsTtsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            kidsTtsChannelName
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text")?.trim()
                        val rate = (call.argument<Double>("rate") ?: 0.85).toFloat().coerceIn(0.5f, 1.5f)
                        val pitch = (call.argument<Double>("pitch") ?: 1.04).toFloat().coerceIn(0.7f, 1.4f)
                        if (text.isNullOrEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        speakKidsText(text, rate, pitch)
                        result.success(true)
                    }
                    "stop" -> {
                        pendingTtsText = null
                        try {
                            kidsTts?.stop()
                        } catch (_: Exception) {}
                        result.success(true)
                    }
                    "loadSfx" -> {
                        ensureKidsSoundPoolLoaded()
                        result.success(true)
                    }
                    "playSfx" -> {
                        val name = call.argument<String>("name") ?: "pop"
                        playKidsSfx(name)
                        result.success(true)
                    }
                    "releaseSfx" -> {
                        releaseKidsSoundPool()
                        result.success(true)
                    }
                    "openTtsSettings" -> {
                        try {
                            val intent = Intent("com.android.settings.TTS_SETTINGS").apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            try {
                                val fallback = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(fallback)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun isPackageInstalled(pkg: String): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(pkg, PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(pkg, 0)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun speakKidsText(text: String, rate: Float, pitch: Float) {
        if (kidsTtsReady && kidsTtsArabicAvailable && kidsTts != null) {
            dispatchTtsSpeak(text, rate, pitch)
            return
        }

        // Queue text to speak automatically once TTS finishes initialization (including Google fallback)
        pendingTtsText = text
        pendingTtsRate = rate
        pendingTtsPitch = pitch

        if (kidsTtsInitializing) {
            return
        }

        // Fresh initialization (or retry if user just installed Arabic voice data)
        kidsTtsTriedGoogleFallback = false
        initKidsTts(enginePackage = null)
    }

    private fun initKidsTts(enginePackage: String?) {
        kidsTtsInitializing = true
        kidsTtsReady = false
        kidsTtsArabicAvailable = false

        try {
            kidsTts?.stop()
            kidsTts?.shutdown()
        } catch (_: Exception) {}
        kidsTts = null

        val googlePkg = "com.google.android.tts"
        val holder = arrayOfNulls<TextToSpeech>(1)
        val listener = TextToSpeech.OnInitListener { status ->
            kidsTtsInitializing = false
            val tts = holder[0] ?: kidsTts
            if (status == TextToSpeech.SUCCESS && tts != null) {
                configureTtsAudioAttributes(tts)
                val arabicOk = selectArabicLocale(tts)
                if (arabicOk) {
                    kidsTtsReady = true
                    kidsTtsArabicAvailable = true
                    activeTtsEngine = enginePackage ?: tts.defaultEngine
                    Log.i(
                        "AlSakeenahKidsTTS",
                        "TTS ready with Arabic locale (engine=$activeTtsEngine)"
                    )
                    tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(utteranceId: String?) {}
                        override fun onDone(utteranceId: String?) {
                            mainHandler.post {
                                kidsTtsChannel?.invokeMethod("onSpeakDone", utteranceId ?: "")
                            }
                        }
                        @Deprecated("Deprecated in Java")
                        override fun onError(utteranceId: String?) {
                            handleTtsSpeakError(-1, utteranceId)
                        }
                        override fun onError(utteranceId: String?, errorCode: Int) {
                            handleTtsSpeakError(errorCode, utteranceId)
                        }
                    })
                    mainHandler.post {
                        kidsTtsChannel?.invokeMethod(
                            "onTtsStatus",
                            mapOf("status" to "ready", "engine" to activeTtsEngine)
                        )
                    }
                    val queued = pendingTtsText
                    pendingTtsText = null
                    if (!queued.isNullOrEmpty()) {
                        dispatchTtsSpeak(queued, pendingTtsRate, pendingTtsPitch)
                    }
                    return@OnInitListener
                }
                Log.w(
                    "AlSakeenahKidsTTS",
                    "Arabic unsupported on engine=${enginePackage ?: tts.defaultEngine}"
                )
            } else {
                Log.w(
                    "AlSakeenahKidsTTS",
                    "TTS init failed status=$status engine=${enginePackage ?: "default"}"
                )
            }

            // Automatic fallback to Google TTS if default engine (e.g. Samsung SMT) lacks Arabic
            if (!kidsTtsTriedGoogleFallback &&
                enginePackage != googlePkg &&
                isPackageInstalled(googlePkg)
            ) {
                kidsTtsTriedGoogleFallback = true
                Log.i("AlSakeenahKidsTTS", "Falling back to $googlePkg for Arabic TTS")
                mainHandler.post { initKidsTts(enginePackage = googlePkg) }
                return@OnInitListener
            }

            // No engine on this device supports Arabic TTS right now
            kidsTtsReady = false
            kidsTtsArabicAvailable = false
            pendingTtsText = null
            mainHandler.post {
                kidsTtsChannel?.invokeMethod(
                    "onTtsStatus",
                    mapOf("status" to "arabic_unavailable")
                )
                kidsTtsChannel?.invokeMethod("onSpeakError", "arabic_unavailable")
            }
        }

        val created = if (enginePackage != null) {
            TextToSpeech(applicationContext, listener, enginePackage)
        } else {
            TextToSpeech(applicationContext, listener)
        }
        holder[0] = created
        kidsTts = created
    }

    private fun handleTtsSpeakError(errorCode: Int, utteranceId: String?) {
        Log.w("AlSakeenahKidsTTS", "TTS speak errorCode=$errorCode engine=$activeTtsEngine id=$utteranceId")
        val googlePkg = "com.google.android.tts"
        if (!kidsTtsTriedGoogleFallback &&
            activeTtsEngine != googlePkg &&
            isPackageInstalled(googlePkg)
        ) {
            kidsTtsTriedGoogleFallback = true
            pendingTtsText = lastSpokenText
            pendingTtsRate = lastSpokenRate
            pendingTtsPitch = lastSpokenPitch
            Log.i("AlSakeenahKidsTTS", "Retrying utterance on $googlePkg after speak error")
            mainHandler.post { initKidsTts(enginePackage = googlePkg) }
            return
        }
        mainHandler.post {
            kidsTtsChannel?.invokeMethod("onSpeakError", "error_$errorCode")
        }
    }

    private fun configureTtsAudioAttributes(tts: TextToSpeech) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            try {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
                tts.setAudioAttributes(attrs)
            } catch (_: Exception) {}
        }
    }

    private fun selectArabicLocale(tts: TextToSpeech): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            try {
                val voices = tts.voices
                if (voices != null && voices.isNotEmpty()) {
                    val installedArabic = voices.filter { voice ->
                        voice.locale?.language.equals("ar", ignoreCase = true) &&
                            !voice.features.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)
                    }
                    val chosen = installedArabic.firstOrNull { !it.isNetworkConnectionRequired }
                        ?: installedArabic.firstOrNull()
                    if (chosen != null) {
                        val vRes = tts.setVoice(chosen)
                        if (vRes == TextToSpeech.SUCCESS) {
                            return true
                        }
                    }
                }
            } catch (_: Exception) {}
        }

        val candidates = listOf(
            Locale("ar", "SA"),
            Locale("ar", "EG"),
            Locale("ar")
        )
        for (locale in candidates) {
            val res = try {
                tts.setLanguage(locale)
            } catch (_: Exception) {
                TextToSpeech.LANG_NOT_SUPPORTED
            }
            if (res != TextToSpeech.LANG_MISSING_DATA &&
                res != TextToSpeech.LANG_NOT_SUPPORTED
            ) {
                return true
            }
        }
        return false
    }

    private fun dispatchTtsSpeak(text: String, rate: Float, pitch: Float) {
        val tts = kidsTts ?: return
        lastSpokenText = text
        lastSpokenRate = rate
        lastSpokenPitch = pitch
        try {
            configureTtsAudioAttributes(tts)
            tts.setSpeechRate(rate)
            tts.setPitch(pitch)
            val params = Bundle().apply {
                putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_MUSIC)
                putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, 1.0f)
            }
            val utteranceId = "kids_${System.currentTimeMillis()}"
            val rc = tts.speak(text, TextToSpeech.QUEUE_FLUSH, params, utteranceId)
            if (rc != TextToSpeech.SUCCESS) {
                Log.w("AlSakeenahKidsTTS", "tts.speak returned $rc")
                mainHandler.post {
                    kidsTtsChannel?.invokeMethod("onSpeakError", "speak_rc_$rc")
                }
            }
        } catch (e: Exception) {
            Log.w("AlSakeenahKidsTTS", "tts.speak exception: ${e.message}")
            mainHandler.post {
                kidsTtsChannel?.invokeMethod("onSpeakError", "speak_failed")
            }
        }
    }

    private fun ensureKidsSoundPoolLoaded() {
        if (kidsSoundPool != null) return
        try {
            // USAGE_GAME routes through standard Media volume on Samsung One UI
            // (never muted by silent touch-sound settings) without stealing AudioFocus!
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val pool = SoundPool.Builder()
                .setMaxStreams(6)
                .setAudioAttributes(attrs)
                .build()
            pool.setOnLoadCompleteListener { _, sampleId, status ->
                if (status == 0) {
                    kidsSfxLoaded.add(sampleId)
                    val matchingName = kidsSfxIds.entries.firstOrNull { it.value == sampleId }?.key
                    if (matchingName != null) {
                        val queued = pendingKidsSfx.filter { it == matchingName }
                        pendingKidsSfx.removeAll { it == matchingName }
                        if (queued.isNotEmpty()) {
                            playLoadedSfx(pool, matchingName, sampleId)
                        }
                    }
                } else {
                    Log.w("AlSakeenahKidsSFX", "SoundPool load failed sampleId=$sampleId status=$status")
                }
            }
            kidsSfxIds["pop"] = pool.load(applicationContext, R.raw.kids_pop, 1)
            kidsSfxIds["snap"] = pool.load(applicationContext, R.raw.kids_snap, 1)
            kidsSfxIds["sparkle"] = pool.load(applicationContext, R.raw.kids_sparkle, 1)
            kidsSoundPool = pool
            Log.i("AlSakeenahKidsSFX", "SoundPool initialized (USAGE_GAME) ids=$kidsSfxIds")
        } catch (e: Exception) {
            Log.w("AlSakeenahKidsSFX", "Failed to initialize SoundPool: ${e.message}")
        }
    }

    private fun playKidsSfx(name: String) {
        if (kidsSoundPool == null) {
            ensureKidsSoundPoolLoaded()
        }
        val pool = kidsSoundPool ?: return
        val soundId = kidsSfxIds[name] ?: return
        if (!kidsSfxLoaded.contains(soundId)) {
            if (pendingKidsSfx.size < 4) {
                pendingKidsSfx.add(name)
            }
            return
        }
        playLoadedSfx(pool, name, soundId)
    }

    private fun playLoadedSfx(pool: SoundPool, name: String, soundId: Int) {
        try {
            val rate = 0.96f + Random.nextFloat() * 0.08f
            val streamId = pool.play(soundId, 1.0f, 1.0f, 1, 0, rate)
            Log.i("AlSakeenahKidsSFX", "play name=$name soundId=$soundId streamId=$streamId rate=$rate")
        } catch (e: Exception) {
            Log.w("AlSakeenahKidsSFX", "play error name=$name: ${e.message}")
        }
    }

    private fun releaseKidsSoundPool() {
        try {
            kidsSoundPool?.release()
        } catch (_: Exception) {}
        kidsSoundPool = null
        kidsSfxIds.clear()
        kidsSfxLoaded.clear()
        pendingKidsSfx.clear()
    }

    override fun onDestroy() {
        releaseKidsSoundPool()
        try {
            kidsTts?.stop()
            kidsTts?.shutdown()
        } catch (_: Exception) {}
        kidsTts = null
        kidsTtsReady = false
        kidsTtsInitializing = false
        kidsTtsArabicAvailable = false
        super.onDestroy()
    }
}
