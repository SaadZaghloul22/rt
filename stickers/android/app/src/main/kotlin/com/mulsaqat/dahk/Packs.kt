package com.mulsaqat.dahk

import android.content.Context
import org.json.JSONArray
import java.io.File

data class Sticker(val file: String, val emojis: List<String>)

data class Pack(val id: String, val name: String, val version: String, val stickers: List<Sticker>, val custom: Boolean)

/** The built-in packs (Flutter assets) and the ones the user made (app files). */
object Packs {
    private const val ASSETS = "flutter_assets/assets/stickers"

    fun customDir(context: Context) = File(context.filesDir, "custom_stickers")

    fun all(context: Context): List<Pack> {
        val builtIn = context.assets.open("$ASSETS/packs.json").bufferedReader().use { parse(it.readText(), false) }
        return builtIn + custom(context)
    }

    @Synchronized
    fun custom(context: Context): List<Pack> {
        val index = File(customDir(context), "packs.json")
        if (!index.exists()) return emptyList()
        return try {
            parse(index.readText(), true)
        } catch (_: Exception) {
            emptyList()
        }
    }

    @Synchronized
    fun saveCustom(context: Context, packs: List<Pack>) {
        val dir = customDir(context).apply { mkdirs() }
        val json = JSONArray()
        for (p in packs) {
            json.put(org.json.JSONObject().put("id", p.id).put("name", p.name).put("version", p.version).put("stickers", JSONArray().apply {
                for (s in p.stickers) put(org.json.JSONObject().put("file", s.file).put("emojis", JSONArray(s.emojis)))
            }))
        }
        val tmp = File(dir, "packs.json.tmp")
        tmp.writeText(json.toString())
        tmp.renameTo(File(dir, "packs.json"))
    }

    fun assetPath(pack: Pack, file: String) = "$ASSETS/${pack.id}/$file"

    private fun parse(text: String, custom: Boolean): List<Pack> {
        val list = JSONArray(text)
        return List(list.length()) { i ->
            val p = list.getJSONObject(i)
            val stickers = p.getJSONArray("stickers")
            Pack(
                p.getString("id"), p.getString("name"), p.optString("version", "1"),
                List(stickers.length()) { k ->
                    val s = stickers.getJSONObject(k)
                    val e = s.getJSONArray("emojis")
                    Sticker(s.getString("file"), List(e.length()) { e.getString(it) })
                },
                custom,
            )
        }
    }
}
