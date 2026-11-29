package com.example.cam_studio

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val SCREEN_SHARE_CHANNEL = "com.example.cam_studio/screen_share"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCREEN_SHARE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        val title = call.argument<String>("title") ?: "CamStudio Screen Share"
                        val text = call.argument<String>("text")
                            ?: "Streaming device screen live to CamStudio host"
                        ScreenShareForegroundService.startAndWait(this, title, text) {
                            result.success(true)
                        }
                    }

                    "stop" -> {
                        ScreenShareForegroundService.stop(this)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        ScreenShareForegroundService.stop(this)
        super.onDestroy()
    }
}
