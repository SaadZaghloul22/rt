package com.quranrecall.hifz

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.MethodChannel
import java.nio.FloatBuffer
import java.nio.LongBuffer
import java.util.concurrent.Executors

/** Runs the speech model on its own thread. Sound in, one symbol number per moment out. */
class SpeechEngine {
    private val work = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var session: OrtSession? = null
    private var opened = ""

    private fun run(result: MethodChannel.Result?, job: () -> Any?) {
        work.execute {
            try {
                val r = job()
                main.post { result?.success(r) }
            } catch (e: Throwable) { // also out of memory: the screen explains it instead of closing
                main.post { result?.error("ear", e.toString(), null) }
            }
        }
    }

    fun open(path: String, result: MethodChannel.Result) = run(result) {
        if (session == null || opened != path) {
            session?.close()
            session = null
            val threads = (Runtime.getRuntime().availableProcessors() / 2).coerceIn(2, 4)
            OrtSession.SessionOptions().use { o ->
                o.setIntraOpNumThreads(threads)
                o.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
                session = OrtEnvironment.getEnvironment().createSession(path, o)
            }
            opened = path
        }
        null
    }

    fun hear(pcm: FloatArray, result: MethodChannel.Result) = run(result) {
        val s = session ?: throw IllegalStateException("closed")
        val env = OrtEnvironment.getEnvironment()
        val began = SystemClock.elapsedRealtime()
        OnnxTensor.createTensor(env, FloatBuffer.wrap(pcm), longArrayOf(1, pcm.size.toLong())).use { sound ->
            OnnxTensor.createTensor(env, LongBuffer.wrap(longArrayOf(pcm.size.toLong())), longArrayOf(1)).use { length ->
                s.run(mapOf("audio_signal" to sound, "length" to length)).use { r ->
                    val t = r.get(0) as OnnxTensor
                    val shape = t.info.shape
                    val frames = shape[1].toInt()
                    val classes = shape[2].toInt()
                    val row = FloatArray(classes)
                    val all = t.floatBuffer
                    val best = IntArray(frames) {
                        all.get(row)
                        var b = 0
                        for (c in 1 until classes) if (row[c] > row[b]) b = c
                        b
                    }
                    mapOf("ids" to best, "ms" to (SystemClock.elapsedRealtime() - began).toInt())
                }
            }
        }
    }

    fun close(result: MethodChannel.Result?) = run(result) {
        session?.close()
        session = null
        opened = ""
        null
    }
}
