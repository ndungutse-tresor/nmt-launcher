package com.nmt.nmt_launcher

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.media.ImageReader
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.SystemClock
import android.view.Surface
import java.io.ByteArrayOutputStream

/**
 * Captures the screen with MediaProjection.
 *  - JPEG mode: keeps the latest frame in [latestJpeg] (served as MJPEG).
 *  - H.264 mode: encodes with MediaCodec and pushes Annex-B packets through
 *    [onPacket] (streamed over a WebSocket, decoded with WebCodecs on the PC).
 * Runs as a foreground service, which screen capture requires.
 */
class ScreenCaptureService : Service() {

    private var projection: MediaProjection? = null
    private var vdisplay: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var codec: MediaCodec? = null
    private var inputSurface: Surface? = null
    private var encThread: Thread? = null
    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var outW = 0
    private var outH = 0
    private var lastTs = 0L
    private var h264 = false
    private var audio = false
    private var audioRecord: AudioRecord? = null
    private var audioThread: Thread? = null

    companion object {
        const val EXTRA_CODE = "code"
        const val EXTRA_DATA = "data"
        const val EXTRA_H264 = "h264"
        const val EXTRA_AUDIO = "audio"
        const val SAMPLE_RATE = 48000
        private const val CHANNEL = "nmt_screen"
        private const val NOTIF_ID = 7788
        private const val MAX_DIM = 900
        private const val QUALITY = 45
        private const val MIN_INTERVAL = 110L

        @Volatile var running: Boolean = false; private set
        @Volatile var latestJpeg: ByteArray? = null; private set

        /** Set by MainActivity to forward H.264 packets to the EventChannel. */
        @Volatile var onPacket: ((ByteArray, Boolean) -> Unit)? = null

        /** Set by MainActivity to forward captured PCM audio to the EventChannel. */
        @Volatile var onAudio: ((ByteArray) -> Unit)? = null

        @Volatile private var csd: ByteArray? = null

        fun start(ctx: Context, resultCode: Int, data: Intent, useH264: Boolean, useAudio: Boolean) {
            val i = Intent(ctx, ScreenCaptureService::class.java)
                .putExtra(EXTRA_CODE, resultCode)
                .putExtra(EXTRA_DATA, data)
                .putExtra(EXTRA_H264, useH264)
                .putExtra(EXTRA_AUDIO, useAudio)
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        }

        fun stop(ctx: Context) {
            ctx.stopService(Intent(ctx, ScreenCaptureService::class.java))
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) { stopSelf(); return START_NOT_STICKY }
        h264 = intent.getBooleanExtra(EXTRA_H264, false)
        audio = intent.getBooleanExtra(EXTRA_AUDIO, false) && micGranted()
        startInForeground()
        val code = intent.getIntExtra(EXTRA_CODE, 0)
        @Suppress("DEPRECATION")
        val data: Intent? = intent.getParcelableExtra(EXTRA_DATA)
        if (code == 0 || data == null) { stopSelf(); return START_NOT_STICKY }
        try {
            beginCapture(code, data)
        } catch (e: Exception) {
            cleanup(); stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun startInForeground() {
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            val ch = NotificationChannel(CHANNEL, "NMT Connect screen",
                NotificationManager.IMPORTANCE_LOW)
            ch.setShowBadge(false)
            nm.createNotificationChannel(ch)
        }
        val notif: Notification = (if (Build.VERSION.SDK_INT >= 26)
            Notification.Builder(this, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(this))
            .setContentTitle("NMT Connect")
            .setContentText("Your screen is being shared with your PC")
            .setSmallIcon(android.R.drawable.ic_menu_view)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= 29) {
            var type = ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            if (audio && Build.VERSION.SDK_INT >= 30) {
                type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            }
            startForeground(NOTIF_ID, notif, type)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    private fun micGranted(): Boolean =
        Build.VERSION.SDK_INT < 23 ||
            checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    private fun beginCapture(resultCode: Int, data: Intent) {
        val metrics = resources.displayMetrics
        val w = metrics.widthPixels
        val h = metrics.heightPixels
        val dpi = metrics.densityDpi
        val scale = (MAX_DIM.toFloat() / maxOf(w, h)).coerceAtMost(1f)
        outW = (w * scale).toInt().let { if (it % 2 == 0) it else it - 1 }.coerceAtLeast(2)
        outH = (h * scale).toInt().let { if (it % 2 == 0) it else it - 1 }.coerceAtLeast(2)

        thread = HandlerThread("nmt-screen").also { it.start() }
        handler = Handler(thread!!.looper)

        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        val mp = mpm.getMediaProjection(resultCode, data) ?: throw IllegalStateException("no projection")
        projection = mp
        mp.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() { cleanup(); stopSelf() }
        }, handler)

        val surface: Surface = if (h264) setupEncoder() else setupReader()

        vdisplay = mp.createVirtualDisplay(
            "nmt-connect", outW, outH, dpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            surface, null, handler)

        running = true

        if (audio && Build.VERSION.SDK_INT >= 29) {
            try {
                setupAudio(mp)
            } catch (e: Exception) {
                // audio is best-effort; never let it break the screen mirror
            }
        }
    }

    // ---------- Audio (playback capture, API 29+) ----------

    @android.annotation.SuppressLint("MissingPermission")
    private fun setupAudio(mp: MediaProjection) {
        if (Build.VERSION.SDK_INT < 29 || !micGranted()) return
        val config = AudioPlaybackCaptureConfiguration.Builder(mp)
            .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
            .addMatchingUsage(AudioAttributes.USAGE_GAME)
            .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
            .build()
        val fmt = AudioFormat.Builder()
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .setSampleRate(SAMPLE_RATE)
            .setChannelMask(AudioFormat.CHANNEL_IN_MONO)
            .build()
        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val rec = AudioRecord.Builder()
            .setAudioFormat(fmt)
            .setBufferSizeInBytes(maxOf(minBuf * 2, 8192))
            .setAudioPlaybackCaptureConfig(config)
            .build()
        rec.startRecording()
        audioRecord = rec
        audioThread = Thread {
            val buf = ByteArray(3840) // ~20ms mono @48k 16-bit
            while (running && audio) {
                val n = try { rec.read(buf, 0, buf.size) } catch (e: Exception) { -1 }
                if (n > 0) {
                    val out = if (n == buf.size) buf.copyOf() else buf.copyOf(n)
                    onAudio?.invoke(out)
                } else if (n < 0) {
                    break
                }
            }
        }.also { it.start() }
    }

    private fun stopAudio() {
        audio = false
        try { audioRecord?.stop() } catch (_: Exception) {}
        try { audioRecord?.release() } catch (_: Exception) {}
        audioRecord = null
        try { audioThread?.join(200) } catch (_: Exception) {}
        audioThread = null
    }

    // ---------- JPEG ----------

    private fun setupReader(): Surface {
        val r = ImageReader.newInstance(outW, outH, PixelFormat.RGBA_8888, 2)
        r.setOnImageAvailableListener({ rr -> onFrame(rr) }, handler)
        reader = r
        return r.surface
    }

    private fun onFrame(r: ImageReader) {
        val image = try { r.acquireLatestImage() } catch (e: Exception) { null } ?: return
        try {
            val now = SystemClock.elapsedRealtime()
            if (now - lastTs < MIN_INTERVAL) return
            lastTs = now
            val plane = image.planes[0]
            val buffer = plane.buffer
            val pixelStride = plane.pixelStride
            val rowStride = plane.rowStride
            val rowPadding = rowStride - pixelStride * outW
            val bmpW = outW + if (pixelStride > 0) rowPadding / pixelStride else 0
            var bmp = Bitmap.createBitmap(bmpW.coerceAtLeast(outW), outH, Bitmap.Config.ARGB_8888)
            bmp.copyPixelsFromBuffer(buffer)
            if (bmpW > outW) {
                val cropped = Bitmap.createBitmap(bmp, 0, 0, outW, outH)
                bmp.recycle(); bmp = cropped
            }
            val baos = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.JPEG, QUALITY, baos)
            bmp.recycle()
            latestJpeg = baos.toByteArray()
        } catch (e: Exception) {
        } finally {
            image.close()
        }
    }

    // ---------- H.264 ----------

    private fun setupEncoder(): Surface {
        csd = null
        val fmt = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, outW, outH)
        fmt.setInteger(MediaFormat.KEY_COLOR_FORMAT,
            MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
        val bitrate = (outW * outH * 4).coerceIn(1_500_000, 6_000_000)
        fmt.setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
        fmt.setInteger(MediaFormat.KEY_FRAME_RATE, 30)
        fmt.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        if (Build.VERSION.SDK_INT >= 21) {
            fmt.setInteger(MediaFormat.KEY_PROFILE,
                MediaCodecInfo.CodecProfileLevel.AVCProfileBaseline)
        }
        val c = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        c.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        inputSurface = c.createInputSurface()
        c.start()
        codec = c
        encThread = Thread { drainEncoder() }.also { it.start() }
        return inputSurface!!
    }

    private fun drainEncoder() {
        val c = codec ?: return
        val info = MediaCodec.BufferInfo()
        while (running && h264) {
            try {
                val idx = c.dequeueOutputBuffer(info, 20000)
                if (idx >= 0) {
                    val buf = c.getOutputBuffer(idx)
                    if (buf != null && info.size > 0) {
                        buf.position(info.offset)
                        buf.limit(info.offset + info.size)
                        val bytes = ByteArray(info.size)
                        buf.get(bytes)
                        val isConfig =
                            (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0
                        if (isConfig) {
                            csd = bytes
                        } else {
                            val key = (info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME) != 0
                            val out = if (key && csd != null) csd!! + bytes else bytes
                            onPacket?.invoke(out, key)
                        }
                    }
                    c.releaseOutputBuffer(idx, false)
                }
            } catch (e: Exception) {
                break
            }
        }
    }

    private fun cleanup() {
        running = false
        stopAudio()
        latestJpeg = null
        csd = null
        try { vdisplay?.release() } catch (_: Exception) {}
        try { reader?.close() } catch (_: Exception) {}
        try {
            codec?.stop()
            codec?.release()
        } catch (_: Exception) {}
        try { inputSurface?.release() } catch (_: Exception) {}
        try { projection?.stop() } catch (_: Exception) {}
        vdisplay = null; reader = null; codec = null; inputSurface = null; projection = null
        try { encThread?.join(300) } catch (_: Exception) {}
        encThread = null
        try { thread?.quitSafely() } catch (_: Exception) {}
        thread = null; handler = null
    }

    override fun onDestroy() {
        cleanup()
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE)
        else @Suppress("DEPRECATION") stopForeground(true)
        super.onDestroy()
    }
}
