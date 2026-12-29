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
 * Phase 04.15/16 (partial, JVM): quality-mode sanity + basic frequency/aliasing checks.
 * Uses deterministic Goertzel amplitude measurement (test-only). Not a full FR/aliasing lab.
 */
class DspResamplerQualityAndResponseTest {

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

    private fun goertzelRms(samples: FloatArray, channels: Int, ch: Int, sampleRate: Int, freqHz: Double, startFrame: Int, len: Int): Double {
        val n = min(len, (samples.size / channels) - startFrame)
        if (n <= 0) return 0.0
        val k = round(freqHz * n / sampleRate)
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
        return amp / sqrt(2.0) // RMS of sine
    }

    @Test
    fun qualityModes_allProduceFiniteOutputAndPreserveEndImpulse() {
        for (q in listOf(0, 1, 2)) {
            val cfg = DspConfiguration(processed = false, outputRate = 2, engineQuality = q, lookaheadLimiter = false, upmix71 = false)
            val (s, ch) = run(cfg, 48000, PcmFixtures.impulseAt(480, 2, 479, 0.9f))
            var nan = 0; var inf = 0; var peak = 0f
            for (v in s) { if (v.isNaN()) nan++; else if (v.isInfinite()) inf++; else { val a = abs(v); if (a > peak) peak = a } }
            assertEquals("q=$q nan", 0, nan)
            assertEquals("q=$q inf", 0, inf)
            assertTrue("q=$q final impulse should be preserved peak=$peak", peak > 0.1f)
        }
    }

    @Test
    fun upsample48kTo96k_1kHzPassbandAmplitudePreserved() {
        val inSr = 48000; val outSr = 96000; val freq = 1000.0; val amp = 0.5f
        val frames = 4096
        val cfg = DspConfiguration(processed = false, outputRate = 2, engineQuality = 1)
        val (s, ch) = run(cfg, inSr, PcmFixtures.sine(frames, 2, inSr, freq, amp))
        // Skip startup/tail; measure steady-state middle.
        val totalFrames = s.size / ch
        val start = totalFrames / 4
        val len = totalFrames / 2
        val rmsL = goertzelRms(s, ch, 0, outSr, freq, start, len)
        val rmsR = goertzelRms(s, ch, 1, outSr, freq, start, len)
        val expected = amp / sqrt(2.0)
        assertTrue("L passband RMS too low $rmsL expected~$expected", rmsL > expected * 0.85)
        assertTrue("R passband RMS too low $rmsR expected~$expected", rmsR > expected * 0.85)
        assertTrue("L passband RMS too high $rmsL", rmsL < expected * 1.15)
    }

    @Test
    fun downsample96kTo48k_highFreqAboveTargetNyquist_isAttenuated() {
        val inSr = 96000; val outSr = 48000
        val frames = 8192
        val cfg = DspConfiguration(processed = false, outputRate = 1, engineQuality = 1)
        // 12kHz is well below target Nyquist (24k) - should pass.
        val (s12, ch) = run(cfg, inSr, PcmFixtures.sine(frames, 2, inSr, 12000.0, 0.4f))
        // 30kHz is above target Nyquist (24k) but below source Nyquist (48k) - should be attenuated.
        val (s30, _) = run(cfg, inSr, PcmFixtures.sine(frames, 2, inSr, 30000.0, 0.4f))
        val totalFrames = s12.size / ch
        val start = totalFrames / 4
        val len = totalFrames / 2
        val rms12 = goertzelRms(s12, ch, 0, outSr, 12000.0, start, len)
        // Alias of 30kHz into 48k output would fold to 18kHz; check both alias and total energy.
        val aliasRms18 = goertzelRms(s30, ch, 0, outSr, 18000.0, start, len)
        var sum=0.0; var n=0
        for (i in start until min(start+len, s30.size/ch)) { val v=s30[i*ch].toDouble(); sum+=v*v; n++ }
        val totalRms30 = sqrt(sum/max(1,n))
        assertTrue("12kHz should pass reasonably rms=$rms12", rms12 > 0.15)
        // Anti-aliasing should strongly reduce energy above target Nyquist.
        assertTrue("30kHz should be attenuated after downsample totalRms=$totalRms30 alias18k=$aliasRms18", totalRms30 < 0.10)
        assertTrue("30kHz alias at 18kHz should be attenuated rms=$aliasRms18", aliasRms18 < 0.10)
    }
}
