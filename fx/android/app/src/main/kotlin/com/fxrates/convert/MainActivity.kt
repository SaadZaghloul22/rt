package com.fxrates.convert

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fx/widget").setMethodCallHandler { call, result ->
            if (call.method == "update") {
                val mgr = AppWidgetManager.getInstance(this)
                val ids = mgr.getAppWidgetIds(ComponentName(this, FxWidgetProvider::class.java))
                FxWidgetProvider.updateAll(this, mgr, ids)
                result.success(ids.size)
            } else {
                result.notImplemented()
            }
        }
    }
}
