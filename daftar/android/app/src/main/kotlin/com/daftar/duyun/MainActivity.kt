package com.daftar.duyun

import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * What the plugins do not cover: opening a contacts file in the phone's own contacts app,
 * and handing a text to WhatsApp's "send to" screen, where the owner picks a broadcast list.
 * Nothing is ever sent from here; the owner presses send inside WhatsApp.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "daftar/phone").setMethodCallHandler { call, result ->
            when (call.method) {
                "whatsapps" -> result.success(WHATSAPPS.filter { installed(it) })
                "openContacts" -> result.success(openContacts(call.arguments as String))
                "sendTo" -> result.success(sendTo(call.argument<String>("app")!!, call.argument<String>("text")!!))
                "openApp" -> result.success(openApp(call.arguments as String))
                else -> result.notImplemented()
            }
        }
    }

    private fun installed(app: String) = packageManager.getLaunchIntentForPackage(app) != null

    private fun launch(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (e: Exception) {
        false
    }

    private fun openContacts(path: String): Boolean {
        val uri = FileProvider.getUriForFile(this, "$packageName.files", File(path))
        return launch(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "text/x-vcard")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
        )
    }

    private fun sendTo(app: String, text: String) =
        launch(Intent(Intent.ACTION_SEND).setType("text/plain").setPackage(app).putExtra(Intent.EXTRA_TEXT, text))

    private fun openApp(app: String): Boolean = packageManager.getLaunchIntentForPackage(app)?.let { launch(it) } ?: false

    private companion object {
        val WHATSAPPS = listOf("com.whatsapp.w4b", "com.whatsapp")
    }
}
