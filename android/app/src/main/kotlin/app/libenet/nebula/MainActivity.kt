package app.libenet.nebula

import android.Manifest
import android.app.KeyguardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.IsoDep
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import android.media.MediaCodecInfo
import android.net.Uri
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.audio.ChannelMixingAudioProcessor
import androidx.media3.common.audio.ChannelMixingMatrix
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import java.io.File
import java.util.Random

class MainActivity : FlutterActivity() {

    private val iconPackage = MainActivity::class.java.name.substringBeforeLast('.')
    private val iconComponents = mapOf(
        "MainActivity" to "$iconPackage.MainActivity",
        "MinimalIcon" to "$iconPackage.MinimalIcon",
    )

    private var nfcAdapter: NfcAdapter? = null
    private var nfcEvents: EventChannel.EventSink? = null
    private val nfcHandler = Handler(Looper.getMainLooper())
    private val nfcJitter = Random()
    private val seenPeers = HashSet<Long>()
    @Volatile private var nfcCycling = false
    private val nfcReaderCallback = NfcAdapter.ReaderCallback { tag -> onNfcTagDiscovered(tag) }

    private var noteRecorder: VideoNoteRecorder? = null
    private var ble: BleContactExchange? = null
    private var pendingSelfId = 0L
    private var pendingSelfPhone = 0L
    private var pendingSession = ""
    private var pendingPeer: NfcExchange.Peer? = null
    @Volatile private var exchangingEmitted = false

    private var pendingCall: Map<String, Any?>? = null
    private var pendingChat: Long = 0L
    private var pendingShare: Map<String, Any?>? = null
    private var pendingShareTask: java.util.concurrent.Future<Map<String, Any?>?>? = null
    private val shareExecutor = java.util.concurrent.Executors.newSingleThreadExecutor()
    private val shareHandler = Handler(Looper.getMainLooper())

    private companion object {
        @Volatile
        var keepAwake = false

        const val SHARE_TAG = "ShareIntake"
        const val NFC_TAG = "NfcExchange"
        const val KEEP_ENGINE_ID = "libenet_keep_engine"
        const val NFC_PHASE_MIN_MS = 350L
        const val NFC_PHASE_JITTER_MS = 400
        const val BLE_PERMS_REQUEST = 7711
        const val NOTE_PERMS_REQUEST = 7712
        val NFC_READER_FLAGS = NfcAdapter.FLAG_READER_NFC_A or
            NfcAdapter.FLAG_READER_NFC_B or
            NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK
    }

    private fun applyIcon(name: String) {
        val pm = packageManager
        val targetClass = iconComponents[name] ?: return
        pm.setComponentEnabledSetting(
            ComponentName(packageName, targetClass),
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP,
        )
        for ((alias, className) in iconComponents) {
            if (alias == name) continue
            pm.setComponentEnabledSetting(
                ComponentName(packageName, className),
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
        Handler(Looper.getMainLooper()).postDelayed({
            finishAndRemoveTask()
        }, 250L)
    }

    private fun pinCustomIcon(imagePath: String, label: String): Boolean {
        if (!ShortcutManagerCompat.isRequestPinShortcutSupported(this)) {
            return false
        }
        val raw = BitmapFactory.decodeFile(imagePath) ?: return false
        val size = minOf(raw.width, raw.height)
        val x = (raw.width - size) / 2
        val y = (raw.height - size) / 2
        val square = Bitmap.createBitmap(raw, x, y, size, size)
        val scaled = Bitmap.createScaledBitmap(square, 192, 192, true)
        if (square != raw) square.recycle()
        raw.recycle()
        val intent = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val shortcut = ShortcutInfoCompat.Builder(this, "libenet_custom_${System.currentTimeMillis()}")
            .setShortLabel(label.ifBlank { "LibeNet Nebula" })
            .setIcon(IconCompat.createWithAdaptiveBitmap(scaled))
            .setIntent(intent)
            .build()
        return ShortcutManagerCompat.requestPinShortcut(this, shortcut, null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        nfcAdapter = NfcAdapter.getDefaultAdapter(this)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/privacy",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setNotificationPrivacy" -> {
                    val text = call.argument<Boolean>("showText") ?: false
                    val sender = call.argument<Boolean>("showSender") ?: false
                    NebulaNotificationPrivacy.update(this, text, sender)
                    result.success(null)
                }
                "setSecureScreen" -> {
                    val secure = call.arguments as? Boolean
                    if (secure == null) {
                        result.error("BAD_ARGS", "Expected boolean", null)
                    } else {
                        NebulaNotificationPrivacy.setSecureScreen(this, secure)
                        if (secure) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // User-confirmed process termination from the hidden developer center.
        // This is NOT Android's force-stop and does not disable future FCM.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/developer",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "terminate" -> {
                    NebulaNativeTrace.record(this, "process_terminate_requested")
                    result.success(null)
                    try { stopService(Intent(this, FkmService::class.java)) } catch (_: Exception) {}
                    try { stopService(Intent(this, UploadForegroundService::class.java)) } catch (_: Exception) {}
                    try { stopService(Intent(this, CallForegroundService::class.java)) } catch (_: Exception) {}
                    Handler(Looper.getMainLooper()).postDelayed({
                        finishAndRemoveTask()
                        android.os.Process.killProcess(android.os.Process.myPid())
                    }, 100L)
                }
                "setNativeCapture" -> {
                    val enabled = call.arguments as? Boolean
                    if (enabled == null) result.error("BAD_ARGS", "Expected boolean", null)
                    else {
                        NebulaNativeTrace.setEnabled(this, enabled)
                        result.success(null)
                    }
                }
                "nativeCaptureStatus" -> result.success(NebulaNativeTrace.enabled(this))
                "readNativeTrace" -> result.success(NebulaNativeTrace.read(this))
                "clearNativeTrace" -> {
                    NebulaNativeTrace.clear(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/nfc",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(nfcStatus())
                "start" -> {
                    val selfId = longArg(call.argument<Any>("selfId"))
                    val selfPhone = longArg(call.argument<Any>("selfPhone"))
                    if (selfId <= 0L) {
                        result.error("INVALID_ID", "selfId must be positive", null)
                    } else {
                        startNfcExchange(selfId, selfPhone)
                        result.success(null)
                    }
                }
                "stop" -> {
                    stopNfcExchange()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/nfc_events",
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                nfcEvents = events
            }

            override fun onCancel(arguments: Any?) {
                nfcEvents = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/app_icon",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setAppIcon" -> {
                    val name = call.argument<String>("name")
                    if (name == null || !iconComponents.containsKey(name)) {
                        result.error("INVALID_ICON", "Unknown icon: $name", null)
                        return@setMethodCallHandler
                    }
                    try {
                        applyIcon(name)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("APPLY_FAILED", e.message, null)
                    }
                }
                "pinCustomIcon" -> {
                    val path = call.argument<String>("path")
                    val label = call.argument<String>("label") ?: "LibeNet Nebula"
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Image path is empty", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val ok = pinCustomIcon(path, label)
                        result.success(ok)
                    } catch (e: Exception) {
                        result.error("PIN_FAILED", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/upload_service",
        ).setMethodCallHandler { call, result ->
            val ctx = this
            fun uploadIntent(call: MethodCall, action: String) =
                Intent(ctx, UploadForegroundService::class.java).apply {
                    this.action = action
                    putExtra(UploadForegroundService.EXTRA_TITLE, call.argument<String>("title"))
                    putExtra(UploadForegroundService.EXTRA_BODY, call.argument<String>("body") ?: "")
                    putExtra(UploadForegroundService.EXTRA_PROGRESS, call.argument<Int>("progress") ?: 0)
                    putExtra(
                        UploadForegroundService.EXTRA_INDETERMINATE,
                        call.argument<Boolean>("indeterminate") ?: true,
                    )
                }

            fun launch(intent: Intent, asForeground: Boolean) {
                try {
                    if (asForeground && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                } catch (e: Exception) {
                    Log.w("UploadService", "${intent.action} failed: ${e.message}")
                }
            }

            when (call.method) {
                "start" -> {
                    launch(uploadIntent(call, UploadForegroundService.ACTION_START), true)
                    result.success(null)
                }
                "update" -> {
                    launch(uploadIntent(call, UploadForegroundService.ACTION_UPDATE), false)
                    result.success(null)
                }
                "stop" -> {
                    launch(
                        Intent(ctx, UploadForegroundService::class.java).apply {
                            action = UploadForegroundService.ACTION_STOP
                        },
                        false,
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/video_note",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> requestNotePermissions(result)
                "init" -> {
                    val front = call.argument<Boolean>("front") ?: true
                    val size = call.argument<Int>("size") ?: 480
                    val fps = call.argument<Int>("fps") ?: 30
                    val rec = VideoNoteRecorder(
                        applicationContext,
                        flutterEngine.renderer,
                        size,
                        fps,
                    )
                    noteRecorder?.dispose()
                    noteRecorder = rec
                    rec.init(front, result)
                }
                "start" -> noteRecorder?.start(result)
                    ?: result.error("NOT_READY", "recorder not initialized", null)
                "switch" -> noteRecorder?.switchCamera(result)
                "torch" -> noteRecorder?.setTorch(
                    call.argument<Boolean>("on") ?: false,
                    result,
                )
                    ?: result.error("NOT_READY", "recorder not initialized", null)
                "stop" -> noteRecorder?.stop(result)
                    ?: result.error("NOT_READY", "recorder not initialized", null)
                "dispose" -> {
                    noteRecorder?.dispose()
                    noteRecorder = null
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/video",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "cropSquare" -> {
                    val input = call.argument<String>("input")
                    val output = call.argument<String>("output")
                    val size = call.argument<Int>("size") ?: 480
                    if (input == null || output == null) {
                        result.error("BAD_ARGS", "input/output required", null)
                    } else {
                        cropSquare(input, output, size, result)
                    }
                }
                "probe" -> {
                    val input = call.argument<String>("input")
                    if (input == null) {
                        result.error("BAD_ARGS", "input required", null)
                    } else {
                        probeVideo(input, result)
                    }
                }
                "frames" -> {
                    val input = call.argument<String>("input")
                    val times = call.argument<List<Int>>("times")
                    if (input == null || times == null) {
                        result.error("BAD_ARGS", "input/times required", null)
                    } else {
                        videoFrames(
                            input,
                            times,
                            call.argument<Int>("size") ?: 256,
                            call.argument<Boolean>("precise") == true,
                            result,
                        )
                    }
                }
                "edit" -> editVideo(call, result)
                "editProgress" -> editVideoProgress(result)
                "editCancel" -> editVideoCancel(result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/calls",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "consumeInitialCall" -> {
                    val p = pendingCall
                    pendingCall = null
                    result.success(p)
                }
                "notifyAccepted" -> {
                    val caller = call.argument<String>("caller") ?: "Звонок"
                    CallRinger.stop()
                    NotificationManagerCompat.from(this).cancel(CallConst.NOTIF_ID)
                    CallForegroundService.start(applicationContext, caller)
                    result.success(null)
                }
                "ensureOngoing" -> {
                    val caller = call.argument<String>("caller") ?: "Звонок"
                    CallForegroundService.start(applicationContext, caller)
                    result.success(null)
                }
                "setScreenShare" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val caller = call.argument<String>("caller") ?: "Звонок"
                    CallForegroundService.setScreenShare(
                        applicationContext,
                        enabled,
                        caller,
                    )
                    result.success(null)
                }
                "dropOngoing" -> {
                    CallForegroundService.stop(applicationContext)
                    result.success(null)
                }
                "notifyEnded" -> {
                    CallRinger.stop()
                    NotificationManagerCompat.from(this).cancel(CallConst.NOTIF_ID)
                    CallForegroundService.stop(applicationContext)
                    clearCallWindowFlags()
                    result.success(null)
                }
                "cancelIncoming" -> {
                    CallRinger.stop()
                    NotificationManagerCompat.from(this).cancel(CallConst.NOTIF_ID)
                    result.success(null)
                }
                "canUseFullScreenIntent" -> {
                    result.success(
                        NotificationManagerCompat.from(this).canUseFullScreenIntent(),
                    )
                }
                "openFullScreenIntentSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                    Uri.parse("package:$packageName"),
                                ),
                            )
                        } catch (e: Exception) {
                            Log.w("LibeNetFcm", "open FSI settings failed: ${e.message}")
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/screen",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setKeepAwake" -> {
                    setKeepAwake(call.argument<Boolean>("enabled") == true)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/calls_events",
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                CallEvents.sink = events
            }

            override fun onCancel(arguments: Any?) {
                CallEvents.sink = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/notifications",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "consumeInitialChat" -> {
                    stashChatOpen(intent, emit = false)
                    val chatId = pendingChat
                    pendingChat = 0L
                    result.success(if (chatId > 0L) chatId else null)
                }
                "setActiveChat" -> {
                    ChatNotifications.activeChatId = longArg(call.argument<Any>("chatId"))
                    result.success(null)
                }
                "clearActiveChat" -> {
                    ChatNotifications.activeChatId = 0L
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/notification_events",
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                ChatNotifications.sink = events
            }

            override fun onCancel(arguments: Any?) {
                ChatNotifications.sink = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/share",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "consumeInitialShare" -> {
                    stashShare(intent, emit = false)
                    val ready = pendingShare
                    val task = pendingShareTask
                    if (ready != null) {
                        pendingShare = null
                        result.success(ready)
                    } else if (task != null) {
                        pendingShareTask = null
                        shareExecutor.execute {
                            val payload = try {
                                task.get()
                            } catch (e: Exception) {
                                Log.w(SHARE_TAG, "materialize incoming share failed")
                                null
                            }
                            shareHandler.post { result.success(payload) }
                        }
                    } else {
                        result.success(null)
                    }
                }
                "clearCache" -> {
                    ShareIntake.clearCache(applicationContext)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.libenet.nebula/share_events",
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                ShareIntake.sink = events
            }

            override fun onCancel(arguments: Any?) {
                ShareIntake.sink = null
            }
        })

        FkmChannel.attach(flutterEngine, this)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Apply before Flutter paints the first frame; prevents a screenshot
        // privacy setting from briefly disappearing on Activity recreation.
        if (NebulaNotificationPrivacy.secureScreen(this)) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        if (intent?.hasExtra(CallConst.EXTRA_CALL) == true) applyCallWindowFlags()
        super.onCreate(savedInstanceState)
        applyKeepAwake()
        intent?.let { if (it.hasExtra(CallConst.EXTRA_CALL)) stashCall(it, emit = false) }
        stashChatOpen(intent, emit = false)
        stashShare(intent, emit = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.hasExtra(CallConst.EXTRA_CALL)) {
            applyCallWindowFlags()
            stashCall(intent, emit = true)
        }
        stashChatOpen(intent, emit = true)
        stashShare(intent, emit = true)
    }

    private fun stashChatOpen(source: Intent?, emit: Boolean) {
        val chatId = ChatNotifications.chatIdFrom(source)
        if (chatId == 0L) return
        source?.removeExtra(ChatNotifications.EXTRA_CHAT)
        val sink = ChatNotifications.sink
        if (emit && sink != null) {
            sink.success(chatId)
        } else {
            pendingChat = chatId
        }
    }

    private fun stashShare(source: Intent?, emit: Boolean) {
        if (!ShareIntake.isShare(source)) return
        val intent = source ?: return
        val snapshot = ShareIntake.snapshot(intent) ?: return
        intent.action = Intent.ACTION_MAIN
        intent.removeExtra(Intent.EXTRA_STREAM)
        intent.removeExtra(Intent.EXTRA_TEXT)
        val task = shareExecutor.submit<Map<String, Any?>?> {
            ShareIntake.materialize(applicationContext, snapshot)
        }
        if (!emit) {
            pendingShareTask = task
            return
        }
        shareExecutor.execute {
            val payload = try {
                task.get()
            } catch (e: Exception) {
                Log.w(SHARE_TAG, "materialize incoming share failed")
                null
            } ?: return@execute
            shareHandler.post {
                val sink = ShareIntake.sink
                if (sink != null) sink.success(payload) else pendingShare = payload
            }
        }
    }

    private fun stashCall(intent: Intent, emit: Boolean) {
        val json = intent.getStringExtra(CallConst.EXTRA_CALL) ?: return
        val action = intent.getStringExtra(CallConst.EXTRA_ACTION) ?: CallConst.ACTION_RING
        intent.removeExtra(CallConst.EXTRA_CALL)
        intent.removeExtra(CallConst.EXTRA_ACTION)
        intent.removeExtra(CallConst.EXTRA_CALLER)
        if (action == CallConst.ACTION_ANSWER) CallRinger.stop()
        val map = mapOf<String, Any?>("data" to json, "action" to action)
        val sink = CallEvents.sink
        if (emit && sink != null) {
            sink.success(map)
        } else {
            pendingCall = map
        }
    }

    private fun applyCallWindowFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
            km?.requestDismissKeyguard(this, null)
        }
    }

    private fun clearCallWindowFlags() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(false)
            setTurnScreenOn(false)
        } else {
            @Suppress("DEPRECATION")
            window.clearFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
    }

    private fun setKeepAwake(enabled: Boolean) {
        keepAwake = enabled
        runOnUiThread { applyKeepAwake() }
    }

    private fun applyKeepAwake() {
        if (keepAwake) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    // Центр-кроп видео в квадрат size×size (без искажений) через media3
    // Transformer: LAYOUT_SCALE_TO_FIT_WITH_CROP заполняет квадрат и обрезает
    // лишнее по бокам.
    @androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
    private fun cropSquare(
        input: String,
        output: String,
        size: Int,
        result: MethodChannel.Result,
    ) {
        try {
            // Параметры энкодера как у официального клиента: H.264 ~1 Мбит/с CBR.
            val videoSettings = VideoEncoderSettings.Builder()
                .setBitrate(1_024_000)
                .setBitrateMode(MediaCodecInfo.EncoderCapabilities.BITRATE_MODE_CBR)
                .build()
            val encoderFactory = DefaultEncoderFactory.Builder(this)
                .setRequestedVideoEncoderSettings(videoSettings)
                .build()
            val transformer = Transformer.Builder(this)
                .setEncoderFactory(encoderFactory)
                .addListener(object : Transformer.Listener {
                    override fun onCompleted(
                        composition: Composition,
                        exportResult: ExportResult,
                    ) {
                        result.success(output)
                    }

                    override fun onError(
                        composition: Composition,
                        exportResult: ExportResult,
                        exportException: ExportException,
                    ) {
                        result.error(
                            "TRANSCODE_FAILED",
                            exportException.message,
                            null,
                        )
                    }
                })
                .build()
            // Аудио в моно (как у клиента).
            val mono = ChannelMixingAudioProcessor()
            mono.putChannelMixingMatrix(ChannelMixingMatrix.create(1, 1))
            mono.putChannelMixingMatrix(ChannelMixingMatrix.create(2, 1))
            val effects = Effects(
                listOf(mono),
                listOf<Effect>(
                    Presentation.createForWidthAndHeight(
                        size,
                        size,
                        Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP,
                    ),
                ),
            )
            val edited = EditedMediaItem.Builder(
                MediaItem.fromUri(Uri.fromFile(File(input))),
            ).setEffects(effects).build()
            transformer.start(edited, output)
        } catch (e: Exception) {
            result.error("TRANSCODE_FAILED", e.message, null)
        }
    }

    @androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
    private fun probeVideo(input: String, result: MethodChannel.Result) =
        VideoEditor.probe(input, result)

    @androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
    private fun videoFrames(
        input: String,
        times: List<Int>,
        size: Int,
        precise: Boolean,
        result: MethodChannel.Result,
    ) = VideoEditor.frames(input, times, size, precise, result)

    @androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
    private fun editVideo(call: MethodCall, result: MethodChannel.Result) =
        VideoEditor.edit(this, call, result)

    @androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
    private fun editVideoProgress(result: MethodChannel.Result) =
        VideoEditor.progress(result)

    @androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
    private fun editVideoCancel(result: MethodChannel.Result) =
        VideoEditor.cancel(result)

    private fun nfcStatus(): Map<String, Any> {
        val adapter = nfcAdapter
        return mapOf(
            "supported" to (adapter != null),
            "enabled" to (adapter?.isEnabled == true),
        )
    }

    private fun startNfcExchange(selfId: Long, selfPhone: Long) {
        val session = "%08x".format(nfcJitter.nextInt())
        NfcExchange.selfId = selfId
        NfcExchange.selfSession = session
        NfcExchange.selfPhone = selfPhone
        NfcExchange.active = true
        NfcExchange.onServed = { onNfcServed() }
        seenPeers.clear()
        exchangingEmitted = false
        pendingPeer = null
        pendingSelfId = selfId
        pendingSelfPhone = selfPhone
        pendingSession = session
        nfcCycling = true
        nfcHandler.removeCallbacksAndMessages(null)
        nfcReaderOn()
        ensureBleStarted()
    }

    private fun stopNfcExchange() {
        nfcCycling = false
        NfcExchange.active = false
        NfcExchange.selfId = 0L
        NfcExchange.selfSession = ""
        NfcExchange.selfPhone = 0L
        NfcExchange.onServed = null
        pendingPeer = null
        nfcHandler.removeCallbacksAndMessages(null)
        nfcReaderDisable()
        ble?.stop()
    }

    private fun blePermissions(): Array<String> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_ADVERTISE,
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_CONNECT,
            )
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

    private fun hasBlePermissions(): Boolean = blePermissions().all {
        ContextCompat.checkSelfPermission(this, it) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun ensureBleStarted() {
        if (hasBlePermissions()) {
            startBle()
        } else {
            ActivityCompat.requestPermissions(this, blePermissions(), BLE_PERMS_REQUEST)
        }
    }

    private fun startBle() {
        val exchange = ble ?: BleContactExchange(applicationContext).also {
            it.onReceived = { id, phone -> revealPeer(id, phone) }
            it.onSent = { _ -> pendingPeer?.let { p -> revealPeer(p.id, p.phone) } }
            it.onError = { reason -> onBleError(reason) }
            ble = it
        }
        exchange.start(pendingSelfId, pendingSession, pendingSelfPhone)
    }

    private fun emitExchanging() {
        if (exchangingEmitted) return
        exchangingEmitted = true
        nfcEvents?.success(mapOf("event" to "exchanging"))
    }

    private fun revealPeer(id: Long, phone: Long) {
        if (id == NfcExchange.selfId || !seenPeers.add(id)) return
        nfcEvents?.success(mapOf("event" to "received", "id" to id, "phone" to phone))
    }

    private fun longArg(value: Any?): Long = when (value) {
        is Int -> value.toLong()
        is Long -> value
        else -> 0L
    }

    private fun onBleError(reason: String) {
        nfcEvents?.success(mapOf("event" to "error", "reason" to reason))
    }

    private fun onNfcServed() {
        nfcHandler.post {
            if (!NfcExchange.active) return@post
            nfcCycling = false
            nfcReaderDisable()
            emitExchanging()
        }
    }

    private var notePermResult: MethodChannel.Result? = null

    private fun isGranted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(this, permission) ==
            PackageManager.PERMISSION_GRANTED

    private fun notePermissionState(): Map<String, Boolean> = mapOf(
        "camera" to isGranted(Manifest.permission.CAMERA),
        "microphone" to isGranted(Manifest.permission.RECORD_AUDIO),
    )

    private fun requestNotePermissions(result: MethodChannel.Result) {
        val state = notePermissionState()
        if (state.values.all { it } || notePermResult != null) {
            result.success(state); return
        }
        notePermResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO),
            NOTE_PERMS_REQUEST,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == FkmChannel.NOTIF_PERMS_REQUEST) {
            FkmChannel.onPermissionResult(grantResults)
            return
        }
        if (requestCode == NOTE_PERMS_REQUEST) {
            val pending = notePermResult
            notePermResult = null
            pending?.success(notePermissionState())
            return
        }
        if (requestCode != BLE_PERMS_REQUEST) return
        if (!NfcExchange.active) return
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        if (granted) {
            startBle()
        } else {
            onBleError("permission")
        }
    }

    private fun nfcReaderOn() {
        if (!nfcCycling) return
        nfcReaderEnable()
        nfcHandler.postDelayed({ nfcReaderOff() }, nfcPhaseDuration())
    }

    private fun nfcReaderOff() {
        if (!nfcCycling) return
        nfcReaderDisable()
        nfcHandler.postDelayed({ nfcReaderOn() }, nfcPhaseDuration())
    }

    private fun nfcPhaseDuration(): Long =
        NFC_PHASE_MIN_MS + nfcJitter.nextInt(NFC_PHASE_JITTER_MS)

    private fun nfcReaderEnable() {
        val adapter = nfcAdapter ?: return
        try {
            adapter.enableReaderMode(this, nfcReaderCallback, NFC_READER_FLAGS, null)
        } catch (e: Exception) {
            Log.w(NFC_TAG, "enableReaderMode failed: ${e.message}")
        }
    }

    private fun nfcReaderDisable() {
        try {
            nfcAdapter?.disableReaderMode(this)
        } catch (e: Exception) {
            Log.w(NFC_TAG, "disableReaderMode failed: ${e.message}")
        }
    }

    private fun onNfcTagDiscovered(tag: Tag) {
        val isoDep = IsoDep.get(tag) ?: return
        val peer = try {
            isoDep.connect()
            NfcExchange.parsePeer(isoDep.transceive(NfcExchange.buildSelectCommand()))
        } catch (e: Exception) {
            Log.w(NFC_TAG, "transceive failed: ${e.message}")
            null
        } finally {
            try {
                isoDep.close()
            } catch (_: Exception) {
            }
        }
        if (peer == null || peer.id <= 0L) return
        nfcHandler.post {
            if (peer.id == NfcExchange.selfId) return@post
            nfcCycling = false
            nfcReaderDisable()
            emitExchanging()
            pendingPeer = peer
            ble?.connectTo(peer.session, peer.id)
            nfcHandler.postDelayed({ revealPeer(peer.id, peer.phone) }, 3000L)
        }
    }

    // Движок переживает смерть активити, пока идёт звонок или включён FKM:
    // в обоих случаях в фоне должно жить то же соединение, что и в UI.
    private fun keepEngineAlive(): Boolean = CallState.inCall || FkmState.enabled

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        val cache = FlutterEngineCache.getInstance()
        val cached = cache.get(KEEP_ENGINE_ID)
        if (cached != null) {
            if (keepEngineAlive()) return cached
            cache.remove(KEEP_ENGINE_ID)
            cached.destroy()
        }
        return super.provideFlutterEngine(context)
    }

    override fun shouldDestroyEngineWithHost(): Boolean = !keepEngineAlive()

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (!keepEngineAlive()) {
            FlutterEngineCache.getInstance().remove(KEEP_ENGINE_ID)
            FkmChannel.detach()
        }
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        shareExecutor.shutdown()
        if (keepEngineAlive() && isFinishing) {
            Log.d("LibeNetFcm", "task removed, caching engine (call=${CallState.inCall} fkm=${FkmState.enabled})")
            flutterEngine?.let { FlutterEngineCache.getInstance().put(KEEP_ENGINE_ID, it) }
        }
        super.onDestroy()
    }

    override fun onResume() {
        super.onResume()
        AppState.resumed = true
        stashChatOpen(intent, emit = true)
    }

    override fun onPause() {
        super.onPause()
        AppState.resumed = false
        if (NfcExchange.active) {
            stopNfcExchange()
            nfcEvents?.success(mapOf("event" to "cancelled"))
        }
    }
}
