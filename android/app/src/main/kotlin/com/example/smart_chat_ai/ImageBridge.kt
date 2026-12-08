package com.example.smart_chat_ai

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.IntentFilter
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.projection.MediaProjectionManager
import android.os.Bundle
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Base64
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.lang.ref.WeakReference

object ImageBridge {
    private val requests = ImageRequestRegistry<MethodChannel.Result>()
    private val handler = Handler(Looper.getMainLooper())
    private var activity: WeakReference<ImageBridgeActivity>? = null
    private var receiverContext: Context? = null
    private var timeout: Runnable? = null
    private val homeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val reason = intent.getStringExtra("reason")
            if (reason == "homekey" || reason == "recentapps") cancelSelection()
        }
    }

    fun register(engine: FlutterEngine, context: Context) {
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() { cancelForEngine(engine) }
            override fun onEngineWillDestroy() { cancelForEngine(engine) }
        })
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.smartchat.ai/screen_capture")
            .setMethodCallHandler { call, result ->
                if (call.method == "cancelImageRequest") {
                    cancelForEngine(engine)
                    result.success(null)
                    return@setMethodCallHandler
                }
                if (call.method != "captureScreen" && call.method != "pickImage" && call.method != "pickImages") {
                    result.notImplemented(); return@setMethodCallHandler
                }
                if (call.method == "captureScreen") {
                    val service = CaptureAccessibilityService.instance
                    if (service == null) {
                        try {
                            context.startActivity(Intent(android.provider.Settings.ACTION_ACCESSIBILITY_SETTINGS)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        } catch (_: Exception) {}
                        result.error("accessibility_required",
                            "Enable TikiTalk screen capture in Accessibility settings, then try again.", null)
                        return@setMethodCallHandler
                    }
                    requests.current?.let { cancel(it.id) }
                    val id = requests.begin(engine, result)
                    service.capture(id)
                    return@setMethodCallHandler
                }
                // A new explicit request replaces an abandoned chooser. Old activity
                // results cannot complete this request because every request has an ID.
                requests.current?.let { cancel(it.id) }
                val id = requests.begin(engine, result)
                watchForHome(context.applicationContext)
                timeout = Runnable { cancel(id) }.also {
                    handler.postDelayed(it, 5 * 60 * 1000L)
                }
                try {
                    context.startActivity(Intent(context, ImageBridgeActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        .putExtra("requestId", id)
                        .putExtra("maxImages", (call.argument<Int>("maxImages") ?: 5).coerceIn(1, 5))
                        .putExtra("operation", call.method))
                } catch (e: Exception) { fail(id, "launch_failed", "Could not start the image request.") }
            }
    }

    private fun watchForHome(context: Context) {
        try {
            val filter = IntentFilter(Intent.ACTION_CLOSE_SYSTEM_DIALOGS)
            if (Build.VERSION.SDK_INT >= 33) {
                context.registerReceiver(homeReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                @Suppress("DEPRECATION")
                context.registerReceiver(homeReceiver, filter)
            }
            receiverContext = context
        } catch (_: Exception) {
            // App resume, explicit replacement and the cancel button also clean up
            // on devices that do not deliver this system broadcast.
        }
    }

    fun attach(id: Long, owner: ImageBridgeActivity): Boolean {
        if (!isCurrent(id)) return false
        activity = WeakReference(owner)
        return true
    }

    fun isCurrent(id: Long) = requests.current?.id == id
    fun markProcessing(id: Long) = requests.markProcessing(id)

    fun cancelSelection() {
        requests.current?.takeIf { it.selecting }?.let { cancel(it.id) }
    }

    private fun cancelForEngine(engine: FlutterEngine) {
        requests.current?.takeIf { it.owner === engine }?.let { cancel(it.id) }
    }

    fun cancel(id: Long) {
        val request = take(id) ?: return
        val owner = activity?.get()
        activity = null
        // Clear the shared lock BEFORE replying to Dart or finishing an activity.
        request.value.success(null)
        ScreenCaptureForegroundService.cancel(id)
        owner?.cancelPicker()
    }

    fun success(id: Long, value: Any?) {
        val request = take(id) ?: return
        activity = null
        request.value.success(value)
    }

    fun fail(id: Long, code: String, message: String) {
        val request = take(id) ?: return
        activity = null
        request.value.error(code, message, null)
    }

    private fun take(id: Long): ImageRequestRegistry.Request<MethodChannel.Result>? {
        val request = requests.take(id) ?: return null
        timeout?.let { handler.removeCallbacks(it) }
        timeout = null
        receiverContext?.let { it.unregisterReceiver(homeReceiver) }
        receiverContext = null
        return request
    }
}

class ImageBridgeActivity : Activity() {
    private val requestId: Long get() = intent.getLongExtra("requestId", -1L)
    private var handedToCapture = false

    fun cancelPicker() {
        finishActivity(1)
        finishActivity(2)
        finishAndRemoveTask()
    }

    override fun onDestroy() {
        if (!isChangingConfigurations && !handedToCapture) ImageBridge.cancel(requestId)
        super.onDestroy()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (!ImageBridge.attach(requestId, this)) { finish(); return }
        if (savedInstanceState != null) return
        try {
            if (intent.getStringExtra("operation") == "captureScreen") {
                val manager = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                startActivityForResult(manager.createScreenCaptureIntent(), 1)
            } else {
                val picker = Intent(Intent.ACTION_GET_CONTENT).apply { type = "image/*"; addCategory(Intent.CATEGORY_OPENABLE); putExtra(Intent.EXTRA_ALLOW_MULTIPLE, intent.getStringExtra("operation") == "pickImages") }
                startActivityForResult(Intent.createChooser(picker, "Choose images"), 2)
            }
        } catch (e: Exception) { ImageBridge.fail(requestId, "launch_failed", "Could not open the system picker."); finish() }
    }
    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (!ImageBridge.isCurrent(requestId)) { finish(); return }
        if (resultCode != RESULT_OK || data == null) { ImageBridge.success(requestId, null); finish(); return }
        if (requestCode != 1 && requestCode != 2) return
        ImageBridge.markProcessing(requestId)
        if (requestCode == 1) {
            try {
                val service = Intent(this, ScreenCaptureForegroundService::class.java)
                    .putExtra("resultCode", resultCode).putExtra("data", data)
                    .putExtra("requestId", requestId)
                if (android.os.Build.VERSION.SDK_INT >= 26) startForegroundService(service) else startService(service)
                handedToCapture = true
            } catch (e: Exception) { ImageBridge.fail(requestId, "capture_failed", "Could not start screen capture.") }
            finish()
        } else if (requestCode == 2) {
            val uris = if (data.clipData != null) {
                (0 until data.clipData!!.itemCount).map { data.clipData!!.getItemAt(it).uri }
            } else listOfNotNull(data.data)
            val multiple = intent.getStringExtra("operation") == "pickImages"
            val maxImages = intent.getIntExtra("maxImages", 5).coerceIn(1, 5)
            if (uris.size > maxImages) {
                ImageBridge.fail(requestId, "too_many_images", "Select up to $maxImages images.")
                finish()
                return
            }
            Thread {
                try {
                    val images = uris.map { uri ->
                        if (!ImageBridge.isCurrent(requestId)) throw InterruptedException()
                        // 원본 PNG 여러 장은 Base64 변환 후 서버 요청 한도를 초과합니다.
                        // 디코딩 전 크기를 확인하여 태블릿 메모리를 보호하고, JPEG로 전송합니다.
                        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                        contentResolver.openInputStream(uri).use { BitmapFactory.decodeStream(it, null, bounds) }
                        val options = BitmapFactory.Options().apply {
                            inSampleSize = 1
                            while (maxOf(bounds.outWidth, bounds.outHeight) / inSampleSize > 3200) inSampleSize *= 2
                        }
                        val bitmap = contentResolver.openInputStream(uri).use { BitmapFactory.decodeStream(it, null, options) }
                            ?: throw IllegalArgumentException()
                        var working = bitmap
                        try {
                            val scale = minOf(1.0, 2000.0 / maxOf(bitmap.width, bitmap.height))
                            if (scale < 1.0) working = Bitmap.createScaledBitmap(bitmap,
                                maxOf(1, (bitmap.width * scale).toInt()), maxOf(1, (bitmap.height * scale).toInt()), true)
                            // 장당 450KB 이하로 제한해 5장도 Base64 포함 약 3MB 이내로 유지합니다.
                            var quality = 88
                            var encoded: ByteArray
                            while (true) {
                                encoded = ByteArrayOutputStream().use { out ->
                                    working.compress(Bitmap.CompressFormat.JPEG, quality, out)
                                    out.toByteArray()
                                }
                                if (encoded.size <= 450_000) break
                                if (quality > 58) { quality -= 10; continue }
                                if (minOf(working.width, working.height) < 300) {
                                    throw IllegalArgumentException("Could not reduce the image size.")
                                }
                                val smaller = Bitmap.createScaledBitmap(working,
                                    maxOf(1, working.width * 4 / 5), maxOf(1, working.height * 4 / 5), true)
                                if (working !== bitmap) working.recycle()
                                working = smaller
                                quality = 80
                            }
                            Base64.encodeToString(encoded, Base64.NO_WRAP)
                        } finally {
                            if (working !== bitmap) working.recycle()
                            bitmap.recycle()
                        }
                    }
                    // URI 임시 읽기 권한을 유지하려면 모든 사진 처리가 끝난 뒤 Activity를 종료합니다.
                    runOnUiThread {
                        ImageBridge.success(requestId, if (multiple) images else images.firstOrNull())
                        finish()
                    }
                } catch (e: Exception) {
                    runOnUiThread {
                        ImageBridge.fail(requestId, "image_failed", "Could not read the selected images. Download them to this device and try again.")
                        finish()
                    }
                }
            }.start()
        }
    }
}
