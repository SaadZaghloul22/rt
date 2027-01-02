package com.quranrecall.hifz

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/** The microphone: tenths of a second of sound, 16000 samples a second. Nothing is written anywhere. */
class Mic : EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())

    @Volatile private var running: Thread? = null
    private var last: Thread? = null

    @SuppressLint("MissingPermission") // the screen asks for it first
    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        onCancel(null)
        val before = last
        val thread = object : Thread("mic") {
            override fun run() {
                var rec: AudioRecord? = null
                try {
                    before?.join(600) // some phones give the microphone to one at a time
                    rec = start(MediaRecorder.AudioSource.VOICE_RECOGNITION) ?: start(MediaRecorder.AudioSource.MIC)
                    if (rec == null) return fail(sink, "busy")
                    val pcm = ShortArray(RATE / 10)
                    while (running === this) {
                        var n = 0
                        while (n < pcm.size && running === this) {
                            val got = rec.read(pcm, n, pcm.size - n)
                            if (got <= 0) return fail(sink, "lost")
                            n += got
                        }
                        if (running !== this) break
                        val out = FloatArray(n) { pcm[it] / 32768f }
                        main.post { if (running === this) sink.success(out) }
                    }
                } catch (e: Exception) {
                    fail(sink, e.toString())
                } finally {
                    try { rec?.stop() } catch (_: Exception) {}
                    rec?.release()
                }
            }

            private fun fail(sink: EventChannel.EventSink, why: String) {
                main.post { if (running === this) { running = null; sink.error("mic", why, null) } }
            }
        }
        running = thread
        last = thread
        thread.start()
    }

    @SuppressLint("MissingPermission")
    private fun start(source: Int): AudioRecord? {
        val least = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        if (least <= 0) return null
        val r = AudioRecord(source, RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, maxOf(least, RATE * 2 * 2))
        if (r.state == AudioRecord.STATE_INITIALIZED) {
            r.startRecording()
            if (r.recordingState == AudioRecord.RECORDSTATE_RECORDING) return r
        }
        r.release()
        return null
    }

    override fun onCancel(arguments: Any?) {
        running = null
    }

    private companion object {
        const val RATE = 16000
    }
}
