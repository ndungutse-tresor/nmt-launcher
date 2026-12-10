package com.nmt.nmt_launcher

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.SystemClock
import java.io.ByteArrayOutputStream

/**
 * Captures the screen with MediaProjection and keeps the latest frame as a JPEG
 * in [latestJpeg]. The Dart web server pulls that frame and streams it to the PC
 * as MJPEG. Runs as a foreground service (required for screen capture).
 */
class ScreenCaptureService : Service() {

    private var projection: MediaProjection? = null
    private var vdisplay: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var outW = 0
    private var outH = 0
    private var lastTs = 0L

    companion object {
        const val EXTRA_CODE = "code"
        const val EXTRA_DATA = "data"
        private const val CHANNEL = "nmt_screen"
        private const val NOTIF_ID = 7788
        private const val MAX_DIM = 820       // cap the long side to save bandwidth
        private const val QUALITY = 45        // JPEG quality
        private const val MIN_INTERVAL = 110L // ms between encoded frames (~9 fps)

        @Volatile
        var running: Boolean = false
            private set

        @Volatile
        var latestJpeg: ByteArray? = null
            private set

        fun start(ctx: Context, resultCode: Int, data: Intent) {
            val i = Intent(ctx, ScreenCaptureService::class.java)
                .putExtra(EXTRA_CODE, resultCode)
                .putExtra(EXTRA_DATA, data)
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        }

        fun stop(ctx: Context) {
            ctx.stopService(Intent(ctx, ScreenCaptureService::class.java))
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        startInForeground()
        val code = intent.getIntExtra(EXTRA_CODE, 0)
        @Suppress("DEPRECATION")
        val data: Intent? = intent.getParcelableExtra(EXTRA_DATA)
        if (code == 0 || data == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            beginCapture(code, data)
        } catch (e: Exception) {
            cleanup()
            stopSelf()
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
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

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
            override fun onStop() {
                cleanup()
                stopSelf()
            }
        }, handler)

        reader = ImageReader.newInstance(outW, outH, PixelFormat.RGBA_8888, 2)
        reader!!.setOnImageAvailableListener({ r -> onFrame(r) }, handler)

        vdisplay = mp.createVirtualDisplay(
            "nmt-connect",
            outW, outH, dpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            reader!!.surface, null, handler)

        running = true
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
                bmp.recycle()
                bmp = cropped
            }
            val baos = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.JPEG, QUALITY, baos)
            bmp.recycle()
            latestJpeg = baos.toByteArray()
        } catch (e: Exception) {
            // skip this frame
        } finally {
            image.close()
        }
    }

    private fun cleanup() {
        running = false
        latestJpeg = null
        try { vdisplay?.release() } catch (_: Exception) {}
        try { reader?.close() } catch (_: Exception) {}
        try { projection?.stop() } catch (_: Exception) {}
        vdisplay = null
        reader = null
        projection = null
        try { thread?.quitSafely() } catch (_: Exception) {}
        thread = null
        handler = null
    }

    override fun onDestroy() {
        cleanup()
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE)
        else @Suppress("DEPRECATION") stopForeground(true)
        super.onDestroy()
    }
}
