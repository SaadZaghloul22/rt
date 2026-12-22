package com.mulsaqat.dahk

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private companion object {
        const val ADD = 200
        val TARGETS = listOf("com.whatsapp", "com.whatsapp.w4b")
    }

    private var adding: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "stickers").setMethodCallHandler { call, result ->
            when (call.method) {
                "targets" -> result.success(TARGETS.filter(::installed))
                "added" -> result.success(TARGETS.filter { installed(it) && added(it, call.arguments as String) })
                "add" -> add(call, result)
                "custom" -> result.success(Packs.custom(this).map { p -> mapOf("id" to p.id, "name" to p.name, "files" to p.stickers.map { File(File(Packs.customDir(this), p.id), it.file).path }) })
                "save" -> work(result) { save(call) }
                "delete" -> work(result) { delete(call.arguments as String) }
                "check" -> work(result) { check() }
                else -> result.notImplemented()
            }
        }
    }

    /** Runs off the main thread and answers on it. */
    private fun work(result: MethodChannel.Result, job: () -> Any?) {
        thread {
            val answer = runCatching(job)
            Handler(Looper.getMainLooper()).post {
                answer.fold({ result.success(it) }, { result.error("failed", it.message ?: it.javaClass.simpleName, null) })
            }
        }
    }

    private fun installed(name: String) = try {
        packageManager.getApplicationInfo(name, 0).enabled
    } catch (_: Exception) {
        false
    }

    /** Asks WhatsApp whether the pack is already in its tray. */
    private fun added(target: String, id: String): Boolean = try {
        val uri = Uri.Builder().scheme("content").authority("$target.provider.sticker_whitelist_check").appendPath("is_whitelisted")
            .appendQueryParameter("authority", StickerProvider.AUTHORITY).appendQueryParameter("identifier", id).build()
        contentResolver.query(uri, null, null, null, null)?.use { it.moveToFirst() && it.getInt(it.getColumnIndexOrThrow("result")) == 1 } ?: false
    } catch (_: Exception) {
        false
    }

    private fun add(call: MethodCall, result: MethodChannel.Result) {
        if (adding != null) return result.success("busy")
        val intent = Intent("com.whatsapp.intent.action.ENABLE_STICKER_PACK")
            .setPackage(call.argument<String>("target"))
            .putExtra("sticker_pack_id", call.argument<String>("id"))
            .putExtra("sticker_pack_authority", StickerProvider.AUTHORITY)
            .putExtra("sticker_pack_name", call.argument<String>("name"))
        try {
            adding = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, ADD)
        } catch (_: ActivityNotFoundException) {
            adding = null
            result.success("missing")
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != ADD) return
        val result = adding ?: return
        adding = null
        val problem = data?.getStringExtra("validation_error")
        result.success(if (problem != null) "error: $problem" else if (resultCode == Activity.RESULT_OK) "added" else "cancelled")
    }

    /** Turns the drawn PNGs into a pack WhatsApp accepts: 512x512 WebP under 100 KB and a 96x96 tray icon. */
    private fun save(call: MethodCall): Boolean {
        val id = call.argument<String>("id")!!
        require(Regex("[a-z0-9_]{3,40}").matches(id))
        val images = call.argument<List<ByteArray>>("images")!!
        val emojis = call.argument<List<List<String>>>("emojis")!!
        require(images.size in 3..30 && images.size == emojis.size)
        val dir = File(Packs.customDir(this), id).apply { deleteRecursively(); mkdirs() }
        val stickers = images.mapIndexed { i, png ->
            val bitmap = BitmapFactory.decodeByteArray(png, 0, png.size)
            require(bitmap.width == 512 && bitmap.height == 512)
            val name = "%02d.webp".format(java.util.Locale.US, i + 1)
            File(dir, name).writeBytes(webp(bitmap))
            if (i == 0) {
                val tray = Bitmap.createScaledBitmap(bitmap, 96, 96, true)
                File(dir, StickerProvider.TRAY).outputStream().use { tray.compress(Bitmap.CompressFormat.PNG, 100, it) }
            }
            Sticker(name, emojis[i])
        }
        val rest = Packs.custom(this).filter { it.id != id }
        Packs.saveCustom(this, rest + Pack(id, call.argument<String>("name")!!, System.currentTimeMillis().toString(), stickers, true))
        return true
    }

    private fun webp(bitmap: Bitmap): ByteArray {
        @Suppress("DEPRECATION")
        val format = if (Build.VERSION.SDK_INT >= 30) Bitmap.CompressFormat.WEBP_LOSSY else Bitmap.CompressFormat.WEBP
        var quality = 90
        while (true) {
            val out = ByteArrayOutputStream()
            bitmap.compress(format, quality, out)
            if (out.size() < 98_000 || quality <= 20) return out.toByteArray()
            quality -= 15
        }
    }

    private fun delete(id: String): Boolean {
        Packs.saveCustom(this, Packs.custom(this).filter { it.id != id })
        File(Packs.customDir(this), id).deleteRecursively()
        return true
    }

    /** Reads every pack through the provider the way WhatsApp does and applies its published limits. */
    private fun check(): Map<String, Any> {
        val base = Uri.parse("content://${StickerProvider.AUTHORITY}")
        val problems = mutableListOf<String>()
        var stickers = 0
        val ids = mutableListOf<String>()
        contentResolver.query(Uri.withAppendedPath(base, "metadata"), null, null, null, null)!!.use { c ->
            while (c.moveToNext()) ids += c.getString(c.getColumnIndexOrThrow("sticker_pack_identifier"))
        }
        for (id in ids) {
            val names = mutableListOf<String>()
            contentResolver.query(Uri.withAppendedPath(base, "stickers/$id"), null, null, null, null)!!.use { c ->
                while (c.moveToNext()) {
                    names += c.getString(0)
                    if (c.getString(1).split(",").size !in 1..3) problems += "$id/${c.getString(0)}: emojis"
                }
            }
            if (names.size !in 3..30) problems += "$id: ${names.size} stickers"
            for (name in names + StickerProvider.TRAY) {
                val bytes = contentResolver.openAssetFileDescriptor(Uri.withAppendedPath(base, "stickers_asset/$id/$name"), "r")!!.use { it.createInputStream().readBytes() }
                val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size, size)
                val tray = name == StickerProvider.TRAY
                val side = if (tray) 96 else 512
                if (size.outWidth != side || size.outHeight != side) problems += "$id/$name: ${size.outWidth}x${size.outHeight}"
                if (bytes.size > (if (tray) 50 else 100) * 1024) problems += "$id/$name: ${bytes.size} bytes"
                if (size.outMimeType != (if (tray) "image/png" else "image/webp")) problems += "$id/$name: ${size.outMimeType}"
                if (!tray) stickers++
            }
        }
        return mapOf("packs" to ids.size, "stickers" to stickers, "problems" to problems)
    }
}
