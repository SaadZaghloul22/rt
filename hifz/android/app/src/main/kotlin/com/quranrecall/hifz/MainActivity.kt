package com.quranrecall.hifz

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/** Connects the screens (Dart) to the microphone and to the speech engine. */
class MainActivity : FlutterActivity() {
    private val engine by lazy { SpeechEngine(applicationContext) }
    private val mic = Mic()
    private val alert by lazy { Alert(applicationContext) }
    private var asked: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "hifz/mic").setStreamHandler(mic)
        MethodChannel(messenger, "hifz/ear").setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> engine.open(call.arguments == true, result)
                "hear" -> engine.hear(call.arguments as FloatArray, result)
                "close" -> engine.close(result)
                "allowed" -> result.success(checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED)
                "ask" -> ask(result)
                "alert" -> {
                    alert.play(call.arguments == true)
                    result.success(null)
                }
                "awake" -> {
                    if (call.arguments == true) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    result.success(null)
                }
                "settings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ask(result: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) return result.success("yes")
        asked?.success("no")
        asked = result
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), MIC)
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, answers: IntArray) {
        super.onRequestPermissionsResult(code, names, answers)
        if (code != MIC) return
        val ok = answers.isNotEmpty() && answers[0] == PackageManager.PERMISSION_GRANTED
        // "never": Android will not show the question again, only the phone's settings can allow it
        asked?.success(if (ok) "yes" else if (shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO)) "no" else "never")
        asked = null
    }

    override fun onDestroy() {
        mic.onCancel(null)
        engine.close(null)
        super.onDestroy()
    }

    private companion object {
        const val MIC = 4107
    }
}
