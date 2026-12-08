package com.example.smart_chat_ai

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngineGroup
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var overlayPermissionResult: MethodChannel.Result? = null
    private var configuredOverlayEngine: FlutterEngine? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ImageBridge.register(flutterEngine, applicationContext)
        FeatureAccess.register(flutterEngine, false)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.smartchat.ai/overlay_setup")
            .setMethodCallHandler { call, result ->
                if (call.method == "requestPermission") {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)) {
                        result.success(true)
                    } else if (overlayPermissionResult != null) {
                        result.error("busy", "Permission request already in progress", null)
                    } else {
                        overlayPermissionResult = result
                        try {
                            startActivityForResult(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")), 4812)
                        } catch (e: Exception) {
                            overlayPermissionResult = null
                            result.error("permission_settings", e.message, null)
                        }
                    }
                    return@setMethodCallHandler
                }
                if (call.method != "prepare") { result.notImplemented(); return@setMethodCallHandler }
                try {
                    val cache = FlutterEngineCache.getInstance()
                    val overlay = cache.get("myCachedEngine") ?: run {
                        val entrypoint = DartExecutor.DartEntrypoint(
                            FlutterInjector.instance().flutterLoader().findAppBundlePath(),
                            "overlayMain"
                        )
                        FlutterEngineGroup(applicationContext)
                            .createAndRunEngine(applicationContext, entrypoint)
                            .also { cache.put("myCachedEngine", it) }
                    }
                    if (configuredOverlayEngine !== overlay) {
                        ImageBridge.register(overlay, applicationContext)
                        FeatureAccess.register(overlay, true)
                        registerOverlayClipboard(overlay)
                        configuredOverlayEngine = overlay
                    }
                    result.success(null)
                } catch (e: Exception) {
                    result.error("overlay_unavailable", e.message, null)
                }
            }
    }

    override fun onResume() {
        super.onResume()
        // Returning to the app means the external chooser was abandoned.
        // Selected images already being decoded / captured are allowed to finish.
        ImageBridge.cancelSelection()
    }

    private fun registerOverlayClipboard(engine: FlutterEngine) {
        val context = applicationContext
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.smartchat.ai/overlay_clipboard")
            .setMethodCallHandler { call, result ->
                if (call.method != "copyReply") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val text = call.arguments as? String
                if (text == null) {
                    result.error("invalid_reply", "Could not copy the reply.", null)
                    return@setMethodCallHandler
                }
                val clipboard = context.getSystemService(ClipboardManager::class.java)
                if (clipboard == null) {
                    result.error("clipboard_unavailable", "Could not open the Android clipboard.", null)
                    return@setMethodCallHandler
                }
                clipboard.setPrimaryClip(ClipData.newPlainText("SmartChat AI", text))
                result.success(null)
            }
    }

    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 4812) {
            overlayPermissionResult?.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this))
            overlayPermissionResult = null
        }
    }
}
