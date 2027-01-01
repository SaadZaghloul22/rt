package com.quranrecall.hifz

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import java.util.concurrent.Executors
import kotlin.math.PI
import kotlin.math.sin

/** Tells the reciter that he has slipped: a short shake, and a soft low tone when he wants one. */
class Alert(private val context: Context) {
    private val work = Executors.newSingleThreadExecutor()

    private val vibrator: Vibrator? by lazy {
        if (Build.VERSION.SDK_INT >= 31) {
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    // two soft falling notes, 0.22 seconds in all
    private val tone by lazy {
        ShortArray(RATE * 22 / 100) {
            val t = it.toDouble() / RATE
            val note = if (t < .11) 520.0 else 415.0
            val part = (t % .11) / .11
            (sin(2 * PI * note * t) * sin(PI * part) * .45 * Short.MAX_VALUE).toInt().toShort()
        }
    }

    fun play(sound: Boolean) {
        work.execute {
            try {
                vibrator?.takeIf { it.hasVibrator() }?.let { v ->
                    if (Build.VERSION.SDK_INT >= 26) v.vibrate(VibrationEffect.createOneShot(160, VibrationEffect.DEFAULT_AMPLITUDE))
                    else @Suppress("DEPRECATION") v.vibrate(160)
                }
            } catch (_: Exception) {
            }
            if (sound) try { ring() } catch (_: Exception) {}
        }
    }

    private fun ring() {
        val track = AudioTrack(
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build(),
            AudioFormat.Builder().setSampleRate(RATE).setEncoding(AudioFormat.ENCODING_PCM_16BIT).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build(),
            tone.size * 2, AudioTrack.MODE_STATIC, 0,
        )
        try {
            track.write(tone, 0, tone.size)
            track.play()
            Thread.sleep(420)
        } finally {
            track.release()
        }
    }

    private companion object {
        const val RATE = 22050
    }
}
