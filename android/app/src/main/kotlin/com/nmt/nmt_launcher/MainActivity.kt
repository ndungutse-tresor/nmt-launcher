package com.nmt.nmt_launcher

import android.Manifest
import android.annotation.SuppressLint
import android.app.ActivityManager
import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.StatFs
import android.os.SystemClock
import android.provider.ContactsContract
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.Calendar
import java.util.concurrent.Executors

/**
 * NMT Launcher — native side.
 * Everything Android-specific (listing apps, launching, settings, USSD, usage stats…)
 * lives here and is exposed to Flutter over the "nmt/launcher" method channel.
 */
class MainActivity : FlutterFragmentActivity() {

    private val channelName = "nmt/launcher"
    private var channel: MethodChannel? = null
    private val executor = Executors.newFixedThreadPool(2)
    private val mainHandler = Handler(Looper.getMainLooper())
    private var packageReceiver: BroadcastReceiver? = null
    private var pendingPermission: MethodChannel.Result? = null
    private var videoSink: EventChannel.EventSink? = null
    private var audioSink: EventChannel.EventSink? = null
    private var pendingH264 = false
    private var pendingAudio = false

    // Transparent Flutter view so the real phone wallpaper can show behind the launcher.
    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel = ch

        // Stream H.264 packets from the screen encoder to Dart (NMT Connect HQ mode).
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "nmt/video")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    videoSink = events
                    ScreenCaptureService.onPacket = { data, key ->
                        mainHandler.post {
                            videoSink?.success(mapOf("key" to key, "data" to data))
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    ScreenCaptureService.onPacket = null
                    videoSink = null
                }
            })

        // Stream captured PCM audio to Dart (NMT Connect "Sound to PC").
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "nmt/audio")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    audioSink = events
                    ScreenCaptureService.onAudio = { pcm ->
                        mainHandler.post { audioSink?.success(pcm) }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    ScreenCaptureService.onAudio = null
                    audioSink = null
                }
            })
        ch.setMethodCallHandler { call, result ->
            try {
                val pkg = call.argument<String>("package") ?: ""
                when (call.method) {
                    "getApps" -> executor.execute {
                        val apps = try { loadApps() } catch (e: Exception) { emptyList<Map<String, Any?>>() }
                        mainHandler.post { result.success(apps) }
                    }
                    "launch" -> result.success(launchApp(pkg))
                    "appInfo" -> result.success(startSafe(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$pkg"))))
                    "uninstall" -> result.success(startSafe(Intent(Intent.ACTION_DELETE, Uri.parse("package:$pkg"))))
                    "openUrl" -> result.success(startSafe(Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url") ?: ""))))
                    "openSettings" -> {
                        val action = call.argument<String>("action") ?: Settings.ACTION_SETTINGS
                        result.success(startSafe(Intent(action)) || startSafe(Intent(Settings.ACTION_SETTINGS)))
                    }
                    "openHomeSettings" -> result.success(
                        startSafe(Intent(Settings.ACTION_HOME_SETTINGS)) || startSafe(Intent(Settings.ACTION_SETTINGS))
                    )
                    "dial" -> result.success(dial(call.argument<String>("code") ?: ""))
                    "expandNotifications" -> result.success(expandNotifications())
                    "lockScreen" -> result.success(NmtAccessibilityService.lock())
                    "accessibilityOn" -> result.success(NmtAccessibilityService.isOn())
                    "isDefaultLauncher" -> result.success(isDefaultLauncher())
                    "hasUsageAccess" -> result.success(hasUsageAccess())
                    "usageToday" -> executor.execute {
                        val u = try { usageToday() } catch (e: Exception) { emptyMap<String, Long>() }
                        mainHandler.post { result.success(u) }
                    }
                    "deviceInfo" -> result.success(deviceInfo())
                    "battery" -> result.success(mapOf("level" to batteryLevel(), "charging" to isCharging()))
                    "searchContacts" -> {
                        val q = call.argument<String>("query") ?: ""
                        executor.execute {
                            val r = try { searchContacts(q) } catch (e: Exception) { emptyList<Map<String, String>>() }
                            mainHandler.post { result.success(r) }
                        }
                    }
                    "hasPermission" -> result.success(hasPermission(permissionFor(call.argument<String>("name"))))
                    "requestPermission" -> {
                        val p = permissionFor(call.argument<String>("name"))
                        if (p == null || Build.VERSION.SDK_INT < 23 || hasPermission(p)) {
                            result.success(hasPermission(p))
                        } else {
                            pendingPermission?.success(false)
                            pendingPermission = result
                            requestPermissions(arrayOf(p), PERMISSION_CODE)
                        }
                    }
                    "storageRoots" -> result.success(storageRoots())
                    "allFilesStatus" -> result.success(allFilesStatus())
                    "requestAllFiles" -> result.success(requestAllFiles())
                    "ring" -> result.success(ring())
                    "stopRing" -> result.success(stopRing())
                    "screenStatus" -> result.success(ScreenCaptureService.running)
                    "startScreen" -> result.success(startScreen(
                        call.argument<Boolean>("h264") ?: false,
                        call.argument<Boolean>("audio") ?: false))
                    "setDim" -> result.success(setDim(call.argument<Boolean>("on") ?: false))
                    "canWriteSettings" -> result.success(
                        Build.VERSION.SDK_INT < 23 || Settings.System.canWrite(this))
                    "requestWriteSettings" -> result.success(requestWriteSettings())
                    "keepAwake" -> {
                        setKeepAwake(call.argument<Boolean>("on") ?: false)
                        result.success(true)
                    }
                    "connectKeepAlive" -> {
                        if (call.argument<Boolean>("on") == true) ConnectService.start(this)
                        else ConnectService.stop(this)
                        result.success(true)
                    }
                    "stopScreen" -> {
                        ScreenCaptureService.stop(this)
                        result.success(true)
                    }
                    "getFrame" -> result.success(ScreenCaptureService.latestJpeg)
                    "screenSize" -> {
                        val m = resources.displayMetrics
                        result.success(mapOf("w" to m.widthPixels, "h" to m.heightPixels))
                    }
                    "tap" -> result.success(injectTap(call))
                    "swipe" -> result.success(injectSwipe(call))
                    "press" -> result.success(
                        NmtAccessibilityService.globalAction(call.argument<String>("name") ?: ""))
                    "typeText" -> result.success(
                        NmtAccessibilityService.typeText(call.argument<String>("text") ?: ""))
                    "backspace" -> result.success(NmtAccessibilityService.backspace())
                    "enter" -> result.success(NmtAccessibilityService.imeEnter())
                    "notifications" -> result.success(
                        NmtNotificationService.instance?.snapshot() ?: emptyList<Any?>())
                    "notifAccess" -> result.success(notifAccess())
                    "requestNotifAccess" -> result.success(
                        startSafe(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)))
                    "dialNumber" -> result.success(dial(call.argument<String>("number") ?: ""))
                    "answerCall" -> result.success(answerCall())
                    "endCall" -> result.success(endCall())
                    "speaker" -> result.success(setSpeaker(call.argument<Boolean>("on") ?: false))
                    "appVersion" -> result.success(appVersion())
                    "canInstall" -> result.success(canInstall())
                    "requestInstall" -> result.success(requestInstall())
                    "installApk" -> result.success(installApk(call.argument<String>("path") ?: ""))
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("NMT_ERROR", e.message, null)
            }
        }
        registerPackageReceiver()
    }

    // ---------- Apps ----------

    private fun loadApps(): List<Map<String, Any?>> {
        val pm = packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        @Suppress("DEPRECATION")
        val list = pm.queryIntentActivities(intent, 0)
        val seen = HashSet<String>()
        val out = ArrayList<Map<String, Any?>>()
        for (ri in list) {
            val pkg = ri.activityInfo.packageName
            if (pkg == packageName || !seen.add(pkg)) continue
            val label = ri.loadLabel(pm).toString()
            val icon = try { drawableToPng(ri.loadIcon(pm), 128) } catch (e: Exception) { null }
            val system = (ri.activityInfo.applicationInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            out.add(mapOf("name" to label, "package" to pkg, "icon" to icon, "system" to system))
        }
        return out
    }

    private fun drawableToPng(d: Drawable, size: Int): ByteArray {
        val bmp: Bitmap = if (d is BitmapDrawable && d.bitmap != null) {
            Bitmap.createScaledBitmap(d.bitmap, size, size, true)
        } else {
            val b = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val c = Canvas(b)
            d.setBounds(0, 0, size, size)
            d.draw(c)
            b
        }
        val stream = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, stream)
        return stream.toByteArray()
    }

    private fun launchApp(pkg: String): Boolean {
        val i = packageManager.getLaunchIntentForPackage(pkg) ?: return false
        return startSafe(i)
    }

    // ---------- Notifications & calls (NMT Connect) ----------

    private fun notifAccess(): Boolean {
        val flat = Settings.Secure.getString(
            contentResolver, "enabled_notification_listeners") ?: ""
        return flat.contains(packageName)
    }

    @SuppressLint("MissingPermission")
    private fun answerCall(): Boolean {
        if (Build.VERSION.SDK_INT < 26) return false
        if (checkSelfPermission(Manifest.permission.ANSWER_PHONE_CALLS)
            != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.ANSWER_PHONE_CALLS), 4080)
            return false
        }
        return try {
            val tm = getSystemService(Context.TELECOM_SERVICE) as android.telecom.TelecomManager
            tm.acceptRingingCall()
            true
        } catch (e: Exception) {
            false
        }
    }

    @SuppressLint("MissingPermission")
    private fun endCall(): Boolean {
        if (Build.VERSION.SDK_INT < 28) return false
        if (checkSelfPermission(Manifest.permission.ANSWER_PHONE_CALLS)
            != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.ANSWER_PHONE_CALLS), 4080)
            return false
        }
        return try {
            val tm = getSystemService(Context.TELECOM_SERVICE) as android.telecom.TelecomManager
            tm.endCall()
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun setSpeaker(on: Boolean): Boolean {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager
            @Suppress("DEPRECATION")
            am.isSpeakerphoneOn = on
            true
        } catch (e: Exception) {
            false
        }
    }

    // ---------- In-app updates ----------

    private fun appVersion(): Map<String, Any?> {
        val pi = packageManager.getPackageInfo(packageName, 0)
        val code = if (Build.VERSION.SDK_INT >= 28) pi.longVersionCode
        else @Suppress("DEPRECATION") pi.versionCode.toLong()
        return mapOf("name" to (pi.versionName ?: "1.0"), "code" to code)
    }

    private fun canInstall(): Boolean =
        if (Build.VERSION.SDK_INT >= 26) packageManager.canRequestPackageInstalls() else true

    private fun requestInstall(): Boolean {
        if (Build.VERSION.SDK_INT < 26) return true
        return startSafe(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
            Uri.parse("package:$packageName")))
    }

    private fun installApk(path: String): Boolean {
        if (path.isEmpty()) return false
        val file = File(path)
        if (!file.exists()) return false
        val uri = if (Build.VERSION.SDK_INT >= 24)
            androidx.core.content.FileProvider.getUriForFile(
                this, "$packageName.fileprovider", file)
        else Uri.fromFile(file)
        val i = Intent(Intent.ACTION_VIEW)
        i.setDataAndType(uri, "application/vnd.android.package-archive")
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return startSafe(i)
    }

    // ---------- NMT Connect screen control ----------

    private fun startScreen(useH264: Boolean, useAudio: Boolean): Boolean = try {
        pendingH264 = useH264
        pendingAudio = useAudio
        if (useAudio && Build.VERSION.SDK_INT >= 23 &&
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 4079)
        }
        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        startActivityForResult(mpm.createScreenCaptureIntent(), SCREEN_REQ)
        true
    } catch (e: Exception) {
        false
    }

    private fun requestWriteSettings(): Boolean {
        if (Build.VERSION.SDK_INT < 23 || Settings.System.canWrite(this)) return true
        return startSafe(Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS,
            Uri.parse("package:$packageName")))
    }

    private var savedBrightness = -1
    private var savedBrightnessMode = -1

    private fun setDim(on: Boolean): Boolean {
        if (Build.VERSION.SDK_INT >= 23 && !Settings.System.canWrite(this)) {
            requestWriteSettings()
            return false
        }
        return try {
            val cr = contentResolver
            if (on) {
                if (savedBrightness < 0) {
                    savedBrightness = Settings.System.getInt(
                        cr, Settings.System.SCREEN_BRIGHTNESS, 120)
                    savedBrightnessMode = Settings.System.getInt(
                        cr, Settings.System.SCREEN_BRIGHTNESS_MODE,
                        Settings.System.SCREEN_BRIGHTNESS_MODE_AUTOMATIC)
                }
                Settings.System.putInt(cr, Settings.System.SCREEN_BRIGHTNESS_MODE,
                    Settings.System.SCREEN_BRIGHTNESS_MODE_MANUAL)
                Settings.System.putInt(cr, Settings.System.SCREEN_BRIGHTNESS, 0)
            } else {
                if (savedBrightness >= 0) {
                    Settings.System.putInt(cr, Settings.System.SCREEN_BRIGHTNESS, savedBrightness)
                    Settings.System.putInt(cr, Settings.System.SCREEN_BRIGHTNESS_MODE, savedBrightnessMode)
                    savedBrightness = -1
                }
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun setKeepAwake(on: Boolean) {
        mainHandler.post {
            if (on) window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            else window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    private fun injectTap(call: MethodCall): Boolean {
        val m = resources.displayMetrics
        val x = (call.argument<Double>("x") ?: 0.0) * m.widthPixels
        val y = (call.argument<Double>("y") ?: 0.0) * m.heightPixels
        return NmtAccessibilityService.tap(x.toFloat(), y.toFloat())
    }

    private fun injectSwipe(call: MethodCall): Boolean {
        val m = resources.displayMetrics
        val x1 = (call.argument<Double>("x1") ?: 0.0) * m.widthPixels
        val y1 = (call.argument<Double>("y1") ?: 0.0) * m.heightPixels
        val x2 = (call.argument<Double>("x2") ?: 0.0) * m.widthPixels
        val y2 = (call.argument<Double>("y2") ?: 0.0) * m.heightPixels
        val ms = call.argument<Int>("ms") ?: 200
        return NmtAccessibilityService.swipe(
            x1.toFloat(), y1.toFloat(), x2.toFloat(), y2.toFloat(), ms)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == SCREEN_REQ && resultCode == RESULT_OK && data != null) {
            ScreenCaptureService.start(this, resultCode, data, pendingH264, pendingAudio)
        }
    }

    // ---------- NMT Connect (PC access over Wi-Fi) ----------

    /** Accessible storage roots: internal shared storage plus any SD card. */
    private fun storageRoots(): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val primary = Environment.getExternalStorageDirectory()
        if (primary != null) {
            out.add(mapOf("label" to "Internal storage", "path" to primary.absolutePath))
        }
        try {
            for (d in getExternalFilesDirs(null)) {
                if (d == null) continue
                val p = d.absolutePath
                val idx = p.indexOf("/Android/")
                if (idx > 0) {
                    val root = p.substring(0, idx)
                    if ((primary == null || !root.startsWith(primary.absolutePath)) &&
                        out.none { it["path"] == root }) {
                        out.add(mapOf("label" to "SD card", "path" to root))
                    }
                }
            }
        } catch (_: Exception) {}
        val dl = File(primary, "Download")
        if (dl.exists()) out.add(mapOf("label" to "Downloads", "path" to dl.absolutePath))
        val dcim = File(primary, "DCIM")
        if (dcim.exists()) out.add(mapOf("label" to "Camera (DCIM)", "path" to dcim.absolutePath))
        return out
    }

    private fun allFilesStatus(): Boolean =
        if (Build.VERSION.SDK_INT >= 30) Environment.isExternalStorageManager()
        else hasPermission(Manifest.permission.READ_EXTERNAL_STORAGE)

    private fun requestAllFiles(): Boolean {
        return if (Build.VERSION.SDK_INT >= 30) {
            startSafe(Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                Uri.parse("package:$packageName"))) ||
                startSafe(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
        } else {
            if (Build.VERSION.SDK_INT >= 23) {
                requestPermissions(
                    arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE,
                        Manifest.permission.WRITE_EXTERNAL_STORAGE), 4078)
            }
            true
        }
    }

    private var ringtone: android.media.Ringtone? = null

    private fun ring(): Boolean = try {
        val uri = android.media.RingtoneManager
            .getActualDefaultRingtoneUri(this, android.media.RingtoneManager.TYPE_ALARM)
            ?: android.media.RingtoneManager
                .getActualDefaultRingtoneUri(this, android.media.RingtoneManager.TYPE_RINGTONE)
        ringtone?.stop()
        ringtone = android.media.RingtoneManager.getRingtone(this, uri)
        ringtone?.play()
        val vib = getSystemService(Context.VIBRATOR_SERVICE) as? android.os.Vibrator
        val pattern = longArrayOf(0, 500, 300, 500, 300, 500)
        if (Build.VERSION.SDK_INT >= 26) {
            vib?.vibrate(android.os.VibrationEffect.createWaveform(pattern, -1))
        } else {
            @Suppress("DEPRECATION") vib?.vibrate(pattern, -1)
        }
        mainHandler.postDelayed({ ringtone?.stop() }, 6000)
        true
    } catch (e: Exception) {
        false
    }

    private fun stopRing(): Boolean {
        ringtone?.stop()
        return true
    }

    private fun startSafe(i: Intent): Boolean = try {
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(i)
        true
    } catch (e: Exception) {
        false
    }

    private fun registerPackageReceiver() {
        if (packageReceiver != null) return
        val r = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                channel?.invokeMethod("appsChanged", null)
            }
        }
        val f = IntentFilter().apply {
            addAction(Intent.ACTION_PACKAGE_ADDED)
            addAction(Intent.ACTION_PACKAGE_REMOVED)
            addAction(Intent.ACTION_PACKAGE_CHANGED)
            addAction(Intent.ACTION_PACKAGE_REPLACED)
            addDataScheme("package")
        }
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(r, f, Context.RECEIVER_EXPORTED)
        } else {
            registerReceiver(r, f)
        }
        packageReceiver = r
    }

    // Home button pressed while the launcher is already open -> tell Flutter to close menus.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (Intent.ACTION_MAIN == intent.action) {
            channel?.invokeMethod("homePressed", null)
        }
    }

    override fun onDestroy() {
        packageReceiver?.let {
            try { unregisterReceiver(it) } catch (e: Exception) { }
        }
        packageReceiver = null
        super.onDestroy()
    }

    // ---------- System ----------

    private fun dial(code: String): Boolean {
        if (code.isBlank()) return false
        val uri = Uri.parse("tel:" + Uri.encode(code))
        val canCall = Build.VERSION.SDK_INT < 23 ||
            checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED
        if (canCall && startSafe(Intent(Intent.ACTION_CALL, uri))) return true
        return startSafe(Intent(Intent.ACTION_DIAL, uri))
    }

    @Suppress("WrongConstant")
    private fun expandNotifications(): Boolean = try {
        val sbs = getSystemService("statusbar")
        val cls = Class.forName("android.app.StatusBarManager")
        cls.getMethod("expandNotificationsPanel").invoke(sbs)
        true
    } catch (e: Exception) {
        false
    }

    private fun isDefaultLauncher(): Boolean {
        val i = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val ri = packageManager.resolveActivity(i, PackageManager.MATCH_DEFAULT_ONLY)
        return ri?.activityInfo?.packageName == packageName
    }

    @Suppress("DEPRECATION")
    private fun hasUsageAccess(): Boolean {
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= 29) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        } else {
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /** Foreground time per app since midnight, in milliseconds. */
    @Suppress("DEPRECATION")
    private fun usageToday(): Map<String, Long> {
        if (Build.VERSION.SDK_INT < 22 || !hasUsageAccess()) return emptyMap()
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, 0)
        cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        val start = cal.timeInMillis
        val now = System.currentTimeMillis()
        val events = usm.queryEvents(start, now)
        val ev = UsageEvents.Event()
        val openSince = HashMap<String, Long>()
        val out = HashMap<String, Long>()
        while (events.hasNextEvent()) {
            events.getNextEvent(ev)
            val p = ev.packageName ?: continue
            when (ev.eventType) {
                UsageEvents.Event.MOVE_TO_FOREGROUND -> openSince[p] = ev.timeStamp
                UsageEvents.Event.MOVE_TO_BACKGROUND -> {
                    val s = openSince.remove(p)
                    if (s != null) out[p] = (out[p] ?: 0L) + (ev.timeStamp - s)
                }
            }
        }
        for ((p, s) in openSince) out[p] = (out[p] ?: 0L) + (now - s)
        return out
    }

    private fun deviceInfo(): Map<String, Any?> {
        val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val mi = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mi)
        val st = StatFs(Environment.getDataDirectory().path)
        return mapOf(
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "android" to Build.VERSION.RELEASE,
            "sdk" to Build.VERSION.SDK_INT,
            "totalRam" to mi.totalMem,
            "availRam" to mi.availMem,
            "totalStorage" to st.totalBytes,
            "freeStorage" to st.availableBytes,
            "uptime" to SystemClock.elapsedRealtime(),
            "battery" to batteryLevel(),
            "charging" to isCharging(),
            "cpu" to (Build.SUPPORTED_ABIS.firstOrNull() ?: ""),
            "cores" to Runtime.getRuntime().availableProcessors()
        )
    }

    private fun batteryLevel(): Int = try {
        val bm = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
    } catch (e: Exception) {
        -1
    }

    private fun isCharging(): Boolean {
        val i = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return false
        val status = i.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        return status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL
    }

    // ---------- Contacts & permissions ----------

    private fun permissionFor(name: String?): String? = when (name) {
        "contacts" -> Manifest.permission.READ_CONTACTS
        "microphone" -> Manifest.permission.RECORD_AUDIO
        "phone" -> Manifest.permission.CALL_PHONE
        else -> null
    }

    private fun hasPermission(p: String?): Boolean {
        if (p == null) return false
        if (Build.VERSION.SDK_INT < 23) return true
        return checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED
    }

    private fun searchContacts(q: String): List<Map<String, String>>? {
        if (!hasPermission(Manifest.permission.READ_CONTACTS)) return null
        val out = ArrayList<Map<String, String>>()
        if (q.isBlank()) return out
        val uri = ContactsContract.CommonDataKinds.Phone.CONTENT_URI
        val projection = arrayOf("display_name", "data1")
        val cursor = contentResolver.query(uri, projection, "display_name LIKE ?", arrayOf("%$q%"), "display_name ASC")
        cursor?.use { c ->
            val seen = HashSet<String>()
            while (c.moveToNext() && out.size < 6) {
                val name = c.getString(0) ?: continue
                val number = c.getString(1) ?: continue
                if (seen.add(name + number.replace(" ", ""))) {
                    out.add(mapOf("name" to name, "number" to number))
                }
            }
        }
        return out
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_CODE) {
            val ok = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermission?.success(ok)
            pendingPermission = null
        }
    }

    companion object {
        private const val PERMISSION_CODE = 4077
        private const val SCREEN_REQ = 5001
    }
}
