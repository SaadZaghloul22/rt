package com.zakhrafa.names

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Shown when the user selects text in any app and picks "Fancy text" from the
 * selection menu (ACTION_PROCESS_TEXT). Runs the Dart entry point
 * `processTextMain` and hands the styled text back to the calling app.
 */
class ProcessTextActivity : FlutterActivity() {
    override fun getDartEntrypointFunctionName(): String = "processTextMain"

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "zakhrafa/process_text").setMethodCallHandler { call, result ->
            when (call.method) {
                "getText" -> {
                    val text = intent?.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString() ?: ""
                    val readOnly = intent?.getBooleanExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, false) ?: false
                    result.success(mapOf("text" to text, "readOnly" to readOnly))
                }
                "finish" -> {
                    val value = call.argument<String>("text")
                    if (value != null) {
                        setResult(RESULT_OK, Intent().putExtra(Intent.EXTRA_PROCESS_TEXT, value))
                    } else {
                        setResult(RESULT_CANCELED)
                    }
                    result.success(null)
                    finish()
                }
                else -> result.notImplemented()
            }
        }
    }
}
