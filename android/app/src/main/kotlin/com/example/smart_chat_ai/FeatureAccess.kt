package com.example.smart_chat_ai

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

object FeatureAccess {
    private var owner: FlutterEngine? = null
    private var overlayOwner = false

    fun register(engine: FlutterEngine, overlay: Boolean) {
        engine.addEngineLifecycleListener(object : FlutterEngine.EngineLifecycleListener {
            override fun onPreEngineRestart() { release(engine) }
            override fun onEngineWillDestroy() { release(engine) }
        })
        MethodChannel(engine.dartExecutor.binaryMessenger, "com.smartchat.ai/feature_access")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "acquire" -> {
                        if (owner != null) result.success(false)
                        else { owner = engine; overlayOwner = overlay; result.success(true) }
                    }
                    "release" -> { release(engine); result.success(null) }
                    "overlayClosed" -> {
                        if (!overlay && overlayOwner) { owner = null; overlayOwner = false }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun release(engine: FlutterEngine) {
        if (owner === engine) { owner = null; overlayOwner = false }
    }
}
