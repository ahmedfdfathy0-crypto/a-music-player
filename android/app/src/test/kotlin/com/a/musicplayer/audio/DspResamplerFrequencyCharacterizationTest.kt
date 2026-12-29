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
 * Phase 05.02/03 (JVM, deterministic Goertzel): resampler frequency/aliasing characterization.
 * Not a full lab-grade FFT report; provides reproducible passband/stopband sanity evidence.
 */
class DspResamplerFrequencyCharacterizationTest {

    private data class RunOut(val samples: FloatArray, val ch: Int, val sampleRate: Int)

    private fun run(cfg: DspConfiguration, inSr: Int, input: ByteBuffer): RunOut {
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
        return RunOut(PcmMeasurements.decode(out, outCh, C.ENCODING_PCM_16BIT), outCh, fmt.sampleRate)
    }

    private fun goertzelRms(samples: FloatArray, channels: Int, ch: Int, sampleRate: Int, freqHz: Double, startFrame: Int, len: Int): Double {
        val maxN = min(len, (samples.size / channels) - startFrame)
        if (maxN <= 0) return 0.0
        // Use an integer number of cycles to avoid leakage.
        val cycles = floor(freqHz * maxN / sampleRate).toInt().coerceAtLeast(1)
        val n = round(cycles * sampleRate / freqHz).toInt().coerceAtMost(maxN)
        if (n <= 0) return 0.0
        val k = cycles.toDouble()
        val w = 2.0 * PI * k / n
        val coeff = 2.0 * cos(w)
        var s1 = 0.0; var s2 = 0.0
        for (i in 0 until n) {
            val x = samples[(startFrame + i) * channels + ch].toDouble()
            val s0 = x + coeff * s1 - s2
            s2 = s1; s1 = s0
        }
        val power = s1*s1 + s2*s2 - coeff*s1*s2
        val amp = sqrt(max(0.0, power)) * 2.0 / n
        return amp / sqrt(2.0)
    }

    private fun measurePassband(inSr: Int, outMode: Int, outSr: Int, quality: Int, freq: Double): Double {
        val frames = (inSr * 0.25).toInt() // 0.25s
        val cfg = DspConfiguration(processed = false, outputRate = outMode, engineQuality = quality)
        val r = run(cfg, inSr, PcmFixtures.sine(frames, 2, inSr, freq, 0.5f))
        val start = r.samples.size / r.ch / 4
        val len = r.samples.size / r.ch / 2
        return goertzelRms(r.samples, r.ch, 0, r.sampleRate, freq, start, len)
    }

    @Test
    fun passband_48kTo96k_allQualities() {
        val expected = 0.5 / sqrt(2.0)
        for (q in 0..2) {
            for (freq in listOf(100.0, 1000.0, 8000.0, 18000.0)) {
                val rms = measurePassband(48000, 2, 96000, q, freq)
                assertTrue("q=$q f=$freq rms=$rms expected~$expected", rms > expected * 0.80)
                assertTrue("q=$q f=$freq rms too high $rms", rms < expected * 1.20)
            }
        }
    }

    @Test
    fun passband_44100To48k_quality1() {
        val expected = 0.5 / sqrt(2.0)
        for (freq in listOf(100.0, 1000.0, 8000.0, 16000.0)) {
            val rms = measurePassband(44100, 1, 48000, 1, freq)
            assertTrue("f=$freq rms=$rms", rms > expected * 0.75)
            assertTrue("f=$freq rms too high $rms", rms < expected * 1.25)
        }
    }

    @Test
    fun downsample96kTo48k_aliasing_sanity() {
        val inSr = 96000; val outMode = 1; val outSr = 48000
        val frames = inSr / 4
        val cfg = DspConfiguration(processed = false, outputRate = outMode, engineQuality = 1)
        // In-band tone should pass.
        val inBand = run(cfg, inSr, PcmFixtures.sine(frames, 2, inSr, 12000.0, 0.4f))
        val start = inBand.samples.size / inBand.ch / 4
        val len = inBand.samples.size / inBand.ch / 2
        val rms12 = goertzelRms(inBand.samples, inBand.ch, 0, inBand.sampleRate, 12000.0, start, len)
        assertTrue("12kHz in-band should pass rms=$rms12", rms12 > 0.15)

        // Above target Nyquist (30kHz > 24k) should be attenuated.
        val above = run(cfg, inSr, PcmFixtures.sine(frames, 2, inSr, 30000.0, 0.4f))
        val alias18 = goertzelRms(above.samples, above.ch, 0, above.sampleRate, 18000.0, start, len)
        var sum = 0.0; var n = 0
        for (i in start until min(start+len, above.samples.size/above.ch)) { val v = above.samples[i*above.ch].toDouble(); sum += v*v; n++ }
        val totalRms = sqrt(sum/max(1,n))
        assertTrue("30kHz totalRms should be attenuated $totalRms", totalRms < 0.10)
        assertTrue("30kHz alias@18k should be attenuated $alias18", alias18 < 0.10)
    }

    @Test
    fun upsample48kTo96k_noLargeImagingLeak() {
        // 10kHz tone upsampled: energy at 86kHz image (96-10) is not representable/should not appear in-band.
        // We can only observe up to 48k Nyquist in output; check in-band stays clean around 10k and no unexpected 20k.
        val inSr = 48000; val outSr = 96000
        val frames = inSr / 4
        val cfg = DspConfiguration(processed = false, outputRate = 2, engineQuality = 1)
        val r = run(cfg, inSr, PcmFixtures.sine(frames, 2, inSr, 10000.0, 0.4f))
        val start = r.samples.size / r.ch / 4
        val len = r.samples.size / r.ch / 2
        val rms10 = goertzelRms(r.samples, r.ch, 0, r.sampleRate, 10000.0, start, len)
        val rms20 = goertzelRms(r.samples, r.ch, 0, r.sampleRate, 20000.0, start, len)
        assertTrue("10kHz should pass rms=$rms10", rms10 > 0.15)
        assertTrue("20kHz image/leak should be small rms=$rms20", rms20 < 0.05)
    }
}
