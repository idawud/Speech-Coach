package uk.speechcoach.speech_coach

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.StatFs
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var audioSession: AudioSessionBridge? = null

    override fun onDestroy() {
        try {
            audioSession?.dispose()
        } finally {
            audioSession = null
            super.onDestroy()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Audio focus, calls and headsets during a Chat conversation
        // (lib/engine/chat/device/).
        audioSession = AudioSessionBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        // Chat conversations keep the screen on: nobody touches it while talking
        // (lib/ui/chat/session/keep_screen_on.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "speech_coach/screen")
            .setMethodCallHandler { call, result ->
                if (call.method == "keepOn") {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // Free space, asked before a Chat model download
        // (lib/engine/chat/models/free_space.dart), and total memory, which decides
        // whether the conversation model is offered (device_memory.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "speech_coach/storage")
            .setMethodCallHandler { call, result ->
                if (call.method == "totalMemory") {
                    val info = ActivityManager.MemoryInfo()
                    (getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager)
                        .getMemoryInfo(info)
                    result.success(info.totalMem)
                    return@setMethodCallHandler
                }
                if (call.method == "primaryAbi") {
                    result.success(Build.SUPPORTED_ABIS.firstOrNull())
                    return@setMethodCallHandler
                }
                val path = call.arguments as? String
                if (call.method != "freeBytes" || path == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    result.success(StatFs(path).availableBytes)
                } catch (e: IllegalArgumentException) {
                    result.error("statfs", e.message, null)
                }
            }
    }
}
