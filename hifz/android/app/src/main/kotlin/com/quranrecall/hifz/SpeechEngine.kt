package com.quranrecall.hifz

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.IOException
import java.nio.ByteBuffer
import java.nio.FloatBuffer
import java.nio.LongBuffer
import java.nio.channels.FileChannel
import java.util.concurrent.Executors

/** Runs the speech model on its own thread. Sound in, one symbol number per moment out. The model is part of the app: nothing is downloaded. */
class SpeechEngine(private val context: Context) {
    private val work = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var session: OrtSession? = null

    // Some phones are fastest with four threads, others with two (their other cores are slow ones).
    // The first recitation tries one, the second the other, and then the faster one stays.
    private val tried by lazy { context.getSharedPreferences("ear", Context.MODE_PRIVATE) }
    private var threads = 0
    private var spent = 0L
    private var heard = 0f
    private var runs = 0

    private fun bestThreads(): Int {
        val ways = listOf(Runtime.getRuntime().availableProcessors().coerceIn(2, 4), 2).distinct()
        return ways.firstOrNull { !tried.contains("ms$it") } ?: ways.minBy { tried.getFloat("ms$it", 0f) }
    }

    private fun time(ms: Long, seconds: Float) {
        if (seconds < 2) return
        spent += ms
        heard += seconds
        if (++runs == 20) tried.edit().putFloat("ms$threads", spent / heard).apply()
    }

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

    /** The model as it lies in the app package, read in place; null when the package holds it compressed. */
    private fun inPlace(): ByteBuffer? = try {
        context.assets.openFd(MODEL).use { f ->
            FileInputStream(f.fileDescriptor).channel.use { it.map(FileChannel.MapMode.READ_ONLY, f.startOffset, f.declaredLength) }
        }
    } catch (e: IOException) {
        null
    }

    private fun unpacked(): String {
        val file = File(context.noBackupFilesDir, MODEL)
        val size = context.assets.open(MODEL).use { it.available().toLong() }
        if (!file.exists() || file.length() != size) {
            val part = File(file.path + ".part")
            context.assets.open(MODEL).use { from -> part.outputStream().use { from.copyTo(it, 1 shl 16) } }
            if (!part.renameTo(file)) throw IOException("rename")
        }
        return file.path
    }

    /** [renew]: he is still choosing what to recite, so there is time to change the setting. Never between two suras. */
    fun open(renew: Boolean, result: MethodChannel.Result) = run(result) {
        val want = if (session == null || renew) bestThreads() else threads
        if (session == null || want != threads) {
            session?.close()
            session = null
            threads = want
            spent = 0
            heard = 0f
            runs = 0
            OrtSession.SessionOptions().use { o ->
                o.setIntraOpNumThreads(threads)
                o.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
                val env = OrtEnvironment.getEnvironment()
                val model = inPlace()
                session = if (model != null) env.createSession(model, o) else env.createSession(unpacked(), o)
            }
        }
        threads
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
                    val ms = SystemClock.elapsedRealtime() - began
                    time(ms, pcm.size / 16000f)
                    mapOf("ids" to best, "ms" to ms.toInt())
                }
            }
        }
    }

    fun close(result: MethodChannel.Result?) = run(result) {
        session?.close()
        session = null
        null
    }

    private companion object {
        const val MODEL = "ear.onnx"
    }
}
