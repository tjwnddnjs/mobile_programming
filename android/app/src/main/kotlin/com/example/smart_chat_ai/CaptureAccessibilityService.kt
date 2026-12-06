package com.example.smart_chat_ai

import android.accessibilityservice.AccessibilityService
import android.graphics.Bitmap
import android.os.Build
import android.util.Base64
import android.view.Display
import android.view.accessibility.AccessibilityEvent
import java.io.ByteArrayOutputStream

class CaptureAccessibilityService : AccessibilityService() {
    companion object {
        var instance: CaptureAccessibilityService? = null
            private set
    }

    override fun onServiceConnected() { instance = this }
    override fun onInterrupt() {}
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}
    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    fun capture(id: Long) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            ImageBridge.fail(id, "unsupported", "Screen capture requires Android 11 or later.")
            return
        }
        takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, object : TakeScreenshotCallback {
            override fun onSuccess(result: ScreenshotResult) {
                val buffer = result.hardwareBuffer
                try {
                    val image = Bitmap.wrapHardwareBuffer(buffer, result.colorSpace)
                        ?: throw IllegalStateException()
                    val bitmap = image.copy(Bitmap.Config.ARGB_8888, false)
                    val bytes = ByteArrayOutputStream().use { out ->
                        bitmap.compress(Bitmap.CompressFormat.JPEG, 85, out)
                        out.toByteArray()
                    }
                    bitmap.recycle()
                    image.recycle()
                    ImageBridge.success(id, Base64.encodeToString(bytes, Base64.NO_WRAP))
                } catch (e: Exception) {
                    ImageBridge.fail(id, "capture_failed", "Could not capture the screen.")
                } finally {
                    buffer.close()
                }
            }
            override fun onFailure(errorCode: Int) {
                ImageBridge.fail(id, "capture_failed", "Could not capture the screen. Please try again.")
            }
        })
    }
}
