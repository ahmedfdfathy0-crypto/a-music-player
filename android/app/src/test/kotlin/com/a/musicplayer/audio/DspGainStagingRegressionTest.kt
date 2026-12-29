package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs

/**
 * Regression tests for gain-staging ordering and dry/wet protection.
 * Exercises the real AMusicDspProcessor.
 */
class DspGainStagingRegressionTest {

    private fun processSimple(
        input: ByteBuffer,
        sampleRate: Int = 44100,
        channels: Int = 2,
        config: DspConfiguration = DspConfiguration(),
        replayGain: Float = 1f,
        transition: Float = 1f,
    ): Pair<ByteBuffer, AudioProcessor.AudioFormat> {
        val h = DspProcessorHarness()
        val fmt = h.configure(sampleRate, channels, C.ENCODING_PCM_16BIT, config, replayGain, transition)
        val r = h.process(input, sampleRate, channels, C.ENCODING_PCM_16BIT, config, replayGain, transition)
        return r.output to r.outputFormat
    }

    @Test
    fun r01_replayGainAppliedBeforeLimiter_noPostLimiterOverload() {
        // High ReplayGain on a near-full-scale sine would hard-clip if applied after limiter.
        // Correct: RG applied before limiter => limiter reduces gain, output stays a clean-ish sine.
        // Old bug: limiter saw 0.9 (no-op), then RG*4.0 => 3.6 hard-clipped to PCM16 square wave.
        val input = PcmFixtures.sine(4800, 2, 48000, 1000.0, amplitude = 0.90f)
        val (out, _) = processSimple(input, 48000, 2, DspConfiguration(), replayGain = 4.0f)
        val stats = PcmMeasurements.stats(out, 2, C.ENCODING_PCM_16BIT)
        // Hard-clipped 3.6 would give RMS ~0.97; properly limited sine should be much lower.
        assertTrue("RMS indicates hard clipping (old RG-after-limiter bug); rms=${stats.rms}", stats.rms < 0.85f)
        assertTrue("Signal should not be silent", stats.rms > 0.05f)
        assertTrue("Peak should be controlled", stats.peakAbs <= 1.01f)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
    }

    @Test
    fun r02_transitionAppliedBeforeLimiter_noOverload() {
        // transitionGain < 1 is attenuation; it must not cause overload. Use 0.5 and RG 3.0.
        val input = PcmFixtures.sine(4800, 2, 48000, 440.0, amplitude = 0.95f)
        val (out, _) = processSimple(input, 48000, 2, DspConfiguration(), replayGain = 3.0f, transition = 0.5f)
        val stats = PcmMeasurements.stats(out, 2, C.ENCODING_PCM_16BIT)
        assertTrue(stats.peakAbs <= 1.01f)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
    }

    @Test
    fun r03_masterGainActiveWhenEffectsDisabled() {
        // Effects disabled, no resample/upmix, but master gain set => postActive path.
        // Master gain is smoothed (~50ms) by design; measure steady-state tail.
        val input = PcmFixtures.sine(24000, 2, 48000, 1000.0, amplitude = 0.5f) // 500ms
        val cfg = DspConfiguration(processed = false, masterGainDb = -6.0f)
        val (out, _) = processSimple(input, 48000, 2, cfg)
        // Skip first 240ms (11520 frames) to let master smoothing settle.
        val skipBytes = 11520 * 2 * 2
        val tail = out.duplicate().order(java.nio.ByteOrder.LITTLE_ENDIAN)
        tail.position(minOf(skipBytes, tail.limit()))
        val stats = PcmMeasurements.stats(tail.slice().order(java.nio.ByteOrder.LITTLE_ENDIAN), 2, C.ENCODING_PCM_16BIT)
        // -6dB ~ 0.501x; expect clearly lower than input 0.5 peak (~0.25)
        assertTrue("Master gain -6dB should attenuate (L) peak=${stats.perChannelPeakAbs[0]}", stats.perChannelPeakAbs[0] < 0.35f)
        assertTrue("Master gain -6dB should attenuate (R) peak=${stats.perChannelPeakAbs[1]}", stats.perChannelPeakAbs[1] < 0.35f)
        assertTrue("Signal should remain audible (L) peak=${stats.perChannelPeakAbs[0]}", stats.perChannelPeakAbs[0] > 0.15f)
    }

    @Test
    fun r04_limiterActiveWhenEffectsDisabledAndResampling() {
        // Effects disabled but resample active (48k->96k) and hot signal + RG boost.
        val input = PcmFixtures.sine(2400, 2, 48000, 1000.0, amplitude = 0.95f)
        val cfg = DspConfiguration(processed = false, outputRate = 2) // 96k
        val h = DspProcessorHarness()
        val r = h.process(input, 48000, 2, C.ENCODING_PCM_16BIT, cfg, replayGainLinear = 4.0f)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertTrue("Output should be controlled", stats.peakAbs <= 1.01f)
        assertEquals("No NaN", 0, stats.nanCount)
        assertEquals("No Inf", 0, stats.infCount)
        assertTrue("Should produce output frames", r.outputFrames > 0)
    }

    @Test
    fun r06_dryWetPartialMix_appliesMasterAndProtection() {
        // Regression: dry component used to bypass master/limiter during partial mix.
        // Setup: start with processed=false (wetMix 0 after flush), then switch to processed=true
        // so wetMix ramps up from 0 -> partial mix. Use high RG to force limiting need.
        val sampleRate = 48000
        val channels = 2
        val p = AMusicDspProcessor()
        val neutral = DspConfiguration(processed = false)
        p.setConfiguration(neutral)
        p.replayGainLinear = 4.0f
        p.transitionGain = 1f
        p.configure(AudioProcessor.AudioFormat(sampleRate, channels, C.ENCODING_PCM_16BIT))
        p.flush() // wetMix becomes 0 (processed=false)

        // Now enable processing; wetMix will ramp from 0 upward per frame (partial mix window).
        val processed = DspConfiguration(processed = true, bass = 0f, clarity = 0f)
        p.setConfiguration(processed)

        val input = PcmFixtures.sine(4800, channels, sampleRate, 800.0, amplitude = 0.95f)
        val src = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val chunks = mutableListOf<ByteBuffer>()
        // feed in small chunks to observe ramp
        val frameBytes = 2 * channels
        val chunkBytes = 256 * frameBytes
        while (src.hasRemaining()) {
            val size = minOf(chunkBytes, src.remaining())
            val chunk = ByteBuffer.allocateDirect(size).order(ByteOrder.LITTLE_ENDIAN)
            val slice = src.slice().order(ByteOrder.LITTLE_ENDIAN); slice.limit(size)
            chunk.put(slice); chunk.flip(); src.position(src.position() + size)
            p.queueInput(chunk)
            var guard = 0
            while (guard < 16) { val o = p.output; if (!o.hasRemaining()) break; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c); guard++ }
        }
        val out = PcmMeasurements.concatenate(chunks)
        val stats = PcmMeasurements.stats(out, channels, C.ENCODING_PCM_16BIT)
        // The critical assertion: no hard-clipped square-wave (would mean dry bypassed limiter).
        assertTrue("Dry/wet mixed output shows hard clipping (dry bypass bug); rms=${stats.rms} peak=${stats.peakAbs}", stats.rms < 0.90f)
        assertTrue("Peak must remain controlled (peak=${stats.peakAbs})", stats.peakAbs <= 1.01f)
        assertEquals("No NaN during dry/wet ramp", 0, stats.nanCount)
        assertEquals("No Inf during dry/wet ramp", 0, stats.infCount)
        assertTrue("Output should not be empty", stats.frameCount > 0)
    }

    @Test
    fun gain01_unityGain_neutralNonBypassPath_noLargeChange() {
        // Use a non-bypass path (masterGainDb 0 but lookaheadLimiter true makes postActive? yes)
        // to ensure gain is unity when master=0dB and RG=1.
        val input = PcmFixtures.sine(4800, 2, 48000, 1000.0, amplitude = 0.2f)
        val cfg = DspConfiguration(processed = false, masterGainDb = 0f, lookaheadLimiter = false, outputRate = 1) // 48k resample same rate? 48k->48k means no resample
        // outputRate=1 means 48k target; input is 48k so no resample. But this makes non-full-bypass? full bypass requires !resample&&!upmix&&!postActive&&transition>=1&&RG==1.
        // with outputRate=1 target==input => activeResample false. so this would be full bypass. Not useful.
        // Instead use RG=1.0 but force non-bypass via upmix? upmix changes channels; harder to compare.
        // Use masterGainDb = 0.0001? no, not neutral. Better use postActive by lookaheadLimiter=false, master 0, but RG slightly !=1? No.
        // Simplest: use a case where RG=1 and transition=1 but processed=false and we take post-only branch by making resample active? outputRate=1 with 44100 input => resample to 48k active.
        val input44 = PcmFixtures.sine(4410, 2, 44100, 1000.0, amplitude = 0.2f)
        val cfgResample = DspConfiguration(processed = false, outputRate = 1) // 44100->48000
        val (out, _) = processSimple(input44, 44100, 2, cfgResample, replayGain = 1f)
        val stats = PcmMeasurements.stats(out, 2, C.ENCODING_PCM_16BIT)
        // Resampling changes sample count; gain should remain roughly similar (not doubled/clipped).
        assertTrue("RMS should stay in reasonable range", stats.rms > 0.05f && stats.rms < 0.4f)
        assertTrue("Peak should not clip", stats.peakAbs <= 1.01f)
    }

    @Test
    fun gain05_positiveMasterGain_increasesLevel() {
        val input = PcmFixtures.sine(4800, 2, 48000, 1000.0, amplitude = 0.1f)
        val (out0, _) = processSimple(input.duplicate(), 48000, 2, DspConfiguration(masterGainDb = 0f, lookaheadLimiter = false))
        // neutral full-bypass gives original; for +6dB we need non-bypass
        val (out6, _) = processSimple(PcmFixtures.sine(4800, 2, 48000, 1000.0, amplitude = 0.1f), 48000, 2, DspConfiguration(masterGainDb = 6f))
        val s0 = PcmMeasurements.stats(out0, 2, C.ENCODING_PCM_16BIT)
        val s6 = PcmMeasurements.stats(out6, 2, C.ENCODING_PCM_16BIT)
        assertTrue(" +6dB should be louder than unity", s6.rms > s0.rms * 1.5f)
        assertTrue("+6dB should not be absurdly loud for 0.1 input", s6.peakAbs < 0.5f)
    }
}
