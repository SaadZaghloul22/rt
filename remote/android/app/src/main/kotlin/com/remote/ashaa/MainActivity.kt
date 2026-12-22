package com.remote.ashaa

import android.content.Context
import android.hardware.ConsumerIrManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Channel "ir": has() -> Boolean, send(freq: Int, pattern: IntArray in microseconds) -> Boolean. */
class MainActivity : FlutterActivity() {
    // transmit() blocks until the whole signal is out, so it never runs on the main thread.
    private val worker = Executors.newSingleThreadExecutor()

    private val ir: ConsumerIrManager?
        get() = getSystemService(Context.CONSUMER_IR_SERVICE) as? ConsumerIrManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ir").setMethodCallHandler { call, result ->
            when (call.method) {
                "has" -> result.success(has())
                "send" -> {
                    val freq = call.argument<Int>("freq")
                    val pattern = call.argument<IntArray>("pattern")
                    if (freq == null || pattern == null || pattern.isEmpty()) {
                        result.error("args", "freq and pattern are needed", null)
                    } else {
                        worker.execute {
                            val ok = try {
                                ir?.transmit(freq, pattern)
                                true
                            } catch (e: Exception) {
                                android.util.Log.w("ir", "transmit", e)
                                false
                            }
                            runOnUiThread { result.success(ok) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun has(): Boolean = try {
        ir?.hasIrEmitter() == true
    } catch (e: Exception) {
        false
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }
}
