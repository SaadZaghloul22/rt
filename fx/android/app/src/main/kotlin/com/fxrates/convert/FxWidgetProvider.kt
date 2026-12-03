package com.fxrates.convert

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews

/** Home-screen widget: the converter's currency pair, its rate, inverse and daily change. */
class FxWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context, appWidgetManager, appWidgetIds)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        prefs(context).edit().putBoolean("flutter.widget_on", true).apply()
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        prefs(context).edit().putBoolean("flutter.widget_on", false).apply()
    }

    companion object {
        fun prefs(context: Context): SharedPreferences =
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

        fun updateAll(context: Context, mgr: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val views = buildViews(context, prefs(context))
            for (id in ids) mgr.updateAppWidget(id, views)
        }

        fun buildViews(context: Context, d: SharedPreferences): RemoteViews {
            fun get(k: String): String? = d.getString("flutter.$k", null) ?: d.getString(k, null)
            val v = RemoteViews(context.packageName, R.layout.fx_widget)
            v.setTextViewText(R.id.w_pair, get("w_pair") ?: context.getString(R.string.widget_name))
            v.setTextViewText(R.id.w_label, get("w_label") ?: "")
            v.setTextViewText(R.id.w_rate, get("w_rate") ?: context.getString(R.string.widget_open))
            v.setTextViewText(R.id.w_inv, get("w_inv") ?: "")
            v.setTextViewText(R.id.w_time, get("w_time") ?: "")
            val change = get("w_change") ?: ""
            v.setTextViewText(R.id.w_change, change)
            v.setViewVisibility(R.id.w_change, if (change.isEmpty()) View.GONE else View.VISIBLE)
            val color = when (get("w_dir")) {
                "up" -> Color.parseColor("#7CE3A6")
                "down" -> Color.parseColor("#FF9A8F")
                else -> Color.WHITE
            }
            v.setTextColor(R.id.w_change, color)
            val open = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pi = PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            v.setOnClickPendingIntent(R.id.w_root, pi)
            return v
        }
    }
}
