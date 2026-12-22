package com.mulsaqat.dahk

import android.content.ContentProvider
import android.content.ContentValues
import android.content.UriMatcher
import android.content.res.AssetFileDescriptor
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import java.io.File
import java.io.FileNotFoundException

/** Serves the packs to WhatsApp in the layout its sticker API defines. Read only. */
class StickerProvider : ContentProvider() {
    companion object {
        const val AUTHORITY = "com.mulsaqat.dahk.stickercontentprovider"
        const val TRAY = "tray.png"
        private const val PUBLISHER = "ملصقات ضحك"
        private const val STORE = "https://play.google.com/store/apps/details?id=com.mulsaqat.dahk"
        private const val PRIVACY = "https://github.com/SaadZaghloul22/azkar/blob/main/docs/PRIVACY-STICKERS.md"
        private const val METADATA = 1
        private const val METADATA_ONE = 2
        private const val STICKERS = 3
        private const val FILE = 4
        private val matcher = UriMatcher(UriMatcher.NO_MATCH).apply {
            addURI(AUTHORITY, "metadata", METADATA)
            addURI(AUTHORITY, "metadata/*", METADATA_ONE)
            addURI(AUTHORITY, "stickers/*", STICKERS)
            addURI(AUTHORITY, "stickers_asset/*/*", FILE)
        }
    }

    override fun onCreate() = true

    override fun query(uri: Uri, projection: Array<String>?, selection: String?, args: Array<String>?, sort: String?): Cursor {
        val context = context ?: throw IllegalStateException("no context")
        val packs = Packs.all(context)
        val cursor = when (matcher.match(uri)) {
            METADATA -> metadata(packs)
            METADATA_ONE -> metadata(packs.filter { it.id == uri.lastPathSegment })
            STICKERS -> MatrixCursor(arrayOf("sticker_file_name", "sticker_emoji", "sticker_accessibility_text")).apply {
                packs.firstOrNull { it.id == uri.lastPathSegment }?.stickers?.forEach { addRow(arrayOf(it.file, it.emojis.joinToString(","), "")) }
            }
            else -> throw IllegalArgumentException("Unknown URI: $uri")
        }
        cursor.setNotificationUri(context.contentResolver, uri)
        return cursor
    }

    private fun metadata(packs: List<Pack>) = MatrixCursor(
        arrayOf(
            "sticker_pack_identifier", "sticker_pack_name", "sticker_pack_publisher", "sticker_pack_icon", "android_play_store_link",
            "ios_app_download_link", "sticker_pack_publisher_email", "sticker_pack_publisher_website", "sticker_pack_privacy_policy_website",
            "sticker_pack_license_agreement_website", "image_data_version", "whatsapp_will_not_cache_stickers", "animated_sticker_pack",
        ),
    ).apply {
        for (p in packs) addRow(arrayOf<Any>(p.id, p.name, PUBLISHER, TRAY, STORE, "", "", "", PRIVACY, "", p.version, 0, 0))
    }

    override fun openAssetFile(uri: Uri, mode: String): AssetFileDescriptor {
        val context = context ?: throw FileNotFoundException()
        if (matcher.match(uri) != FILE) throw FileNotFoundException(uri.toString())
        val (_, id, file) = uri.pathSegments
        val pack = Packs.all(context).firstOrNull { it.id == id } ?: throw FileNotFoundException(id)
        // Only names listed in the pack are ever opened.
        if (file != TRAY && pack.stickers.none { it.file == file }) throw FileNotFoundException(file)
        if (pack.custom) return whole(File(File(Packs.customDir(context), id), file))
        return try {
            context.assets.openFd(Packs.assetPath(pack, file))
        } catch (_: FileNotFoundException) {
            // Compressed inside the APK: hand out an unpacked copy.
            val copy = File(File(context.cacheDir, "stickers/$id").apply { mkdirs() }, file)
            if (copy.length() == 0L) context.assets.open(Packs.assetPath(pack, file)).use { i -> copy.outputStream().use { i.copyTo(it) } }
            whole(copy)
        }
    }

    private fun whole(file: File) = AssetFileDescriptor(ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY), 0, AssetFileDescriptor.UNKNOWN_LENGTH)

    override fun getType(uri: Uri): String = when (matcher.match(uri)) {
        METADATA -> "vnd.android.cursor.dir/vnd.$AUTHORITY.metadata"
        METADATA_ONE -> "vnd.android.cursor.item/vnd.$AUTHORITY.metadata"
        STICKERS -> "vnd.android.cursor.dir/vnd.$AUTHORITY.stickers"
        FILE -> if (uri.lastPathSegment == TRAY) "image/png" else "image/webp"
        else -> throw IllegalArgumentException("Unknown URI: $uri")
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri = throw UnsupportedOperationException("read only")
    override fun delete(uri: Uri, selection: String?, args: Array<String>?): Int = throw UnsupportedOperationException("read only")
    override fun update(uri: Uri, values: ContentValues?, selection: String?, args: Array<String>?): Int = throw UnsupportedOperationException("read only")
}
