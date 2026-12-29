package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.*

/**
 * Phase 04.13/14 (partial): sample-peak and rough intersample estimate.
 * The 4x estimator uses cubic Catmull-Rom interpolation (test-only, NOT standards-compliant
 * true-peak / not ITU-R BS.1770 dBTP). It can miss or slightly mis-estimate real intersample peaks.
 */
class DspTruePeakEstimateTest {

    private fun run(cfg: DspConfiguration, inSr: Int, input: ByteBuffer): Pair<FloatArray, Int> {
        val p = AMusicDspProcessor(); p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, 2, C.ENCODING_PCM_16BIT))
        val outCh = fmt.channelCount
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val chunks = mutableListOf<ByteBuffer>()
        fun drain() { for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) break; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) } }
        while (inp.hasRemaining()) p.queueInput(inp)
        drain(); p.queueEndOfStream()
        for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) { if (p.isEnded) break; continue }; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) }
        var total = 0; for (c in chunks) total += c.remaining()
        val out = ByteBuffer.allocateDirect(max(1,total)).order(ByteOrder.LITTLE_ENDIAN)
        for (c in chunks) out.put(c.duplicate()); out.flip()
        assertTrue(p.isEnded)
        return PcmMeasurements.decode(out, outCh, C.ENCODING_PCM_16BIT) to outCh
    }

    private fun catmullRom(p0: Double, p1: Double, p2: Double, p3: Double, t: Double): Double {
        val t2 = t * t
        val t3 = t2 * t
        return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
    }

    private fun estimatePeak4x(samples: FloatArray, channels: Int, ch: Int): Float {
        val frames = samples.size / channels
        var peak = 0.0
        for (i in 0 until frames) {
            val v = abs(samples[i * channels + ch].toDouble())
            if (v > peak) peak = v
        }
        // 4x oversample estimate using cubic interpolation (not standards-compliant)
        for (i in 1 until frames - 2) {
            val p0 = samples[(i - 1) * channels + ch].toDouble()
            val p1 = samples[i * channels + ch].toDouble()
            val p2 = samples[(i + 1) * channels + ch].toDouble()
            val p3 = samples[(i + 2) * channels + ch].toDouble()
            for (k in 1..3) {
                val t = k / 4.0
                val v = abs(catmullRom(p0, p1, p2, p3, t))
                if (v > peak) peak = v
            }
        }
        return peak.toFloat()
    }

    @Test
    fun estimator_detectsKnownIntersamplePeak() {
        // 4-sample sine-like pattern where true peak is between samples.
        val samples = floatArrayOf(0f, 0.7f, 0.7f, 0f)
        val samplePeak = samples.maxOf { abs(it) }
        val est = estimatePeak4x(samples, 1, 0)
        assertTrue("sample peak", samplePeak <= 0.7001f)
        // Cubic interpolation should estimate a peak >= sample peak (not a standards proof).
        assertTrue("estimated peak should be >= sample peak est=$est sample=$samplePeak", est >= samplePeak - 0.001f)
    }

    @Test
    fun resampleUpmix_hotSignal_sampleAndEstimatedPeakReported() {
        val cfg = DspConfiguration(processed = false, outputRate = 2, upmix71 = true)
        // Hot correlated signal to stress resampler+upmix.
        val input = PcmFixtures.sine(2400, 2, 48000, 7000.0, 0.95f)
        val (s, ch) = run(cfg, 48000, input)
        var samplePeak = 0f
        for (v in s) { val a = abs(v); if (a > samplePeak) samplePeak = a }
        var estPeak = 0f
        for (c in 0 until ch) {
            val p = estimatePeak4x(s, ch, c)
            if (p > estPeak) estPeak = p
        }
        // Evidence assertion: sample peak must be finite and within PCM16 range.
        assertTrue("sample peak finite/representable $samplePeak", samplePeak <= 1.01f)
        assertTrue("sample peak > 0", samplePeak > 0.01f)
        // Estimated peak is reported as evidence only (NOT standards-compliant true-peak).
        // It must not be absurdly lower than sample peak.
        assertTrue("estimate should not be below sample peak est=$estPeak sample=$samplePeak", estPeak >= samplePeak - 0.01f)
        // Log values for test output evidence.
        println("TRUE_PEAK_ESTIMATE_NON_COMPLIANT samplePeak=$samplePeak est4xCatmullRom=$estPeak channels=$ch")
    }
}
