package com.fxrates.convert

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Home-screen widget: the converter's currency pair, its rate, inverse and daily change. */
class FxWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context, widgetData))
        }
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        setInstalled(context, true)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        setInstalled(context, false)
    }

    companion object {
        fun setInstalled(context: Context, on: Boolean) {
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .edit().putBoolean("flutter.widget_on", on).apply()
        }

        fun buildViews(context: Context, d: SharedPreferences): RemoteViews {
            val v = RemoteViews(context.packageName, R.layout.fx_widget)
            v.setTextViewText(R.id.w_pair, d.getString("w_pair", null) ?: context.getString(R.string.widget_name))
            v.setTextViewText(R.id.w_label, d.getString("w_label", null) ?: "")
            v.setTextViewText(R.id.w_rate, d.getString("w_rate", null) ?: context.getString(R.string.widget_open))
            v.setTextViewText(R.id.w_inv, d.getString("w_inv", null) ?: "")
            v.setTextViewText(R.id.w_time, d.getString("w_time", null) ?: "")
            val change = d.getString("w_change", null) ?: ""
            v.setTextViewText(R.id.w_change, change)
            v.setViewVisibility(R.id.w_change, if (change.isEmpty()) View.GONE else View.VISIBLE)
            val color = when (d.getString("w_dir", "flat")) {
                "up" -> Color.parseColor("#7CE3A6")
                "down" -> Color.parseColor("#FF9A8F")
                else -> Color.WHITE
            }
            v.setTextColor(R.id.w_change, color)
            v.setOnClickPendingIntent(R.id.w_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            return v
        }
    }
}
