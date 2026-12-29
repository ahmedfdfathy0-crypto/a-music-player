package com.a.musicplayer.audio

import androidx.media3.common.C
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Basic limiter behavior and numerical stability checks on the real processor. */
class DspLimiterAndStabilityTest {

    @Test
    fun limit01_silence_staysSilent() {
        val input = PcmFixtures.silence(4096, 2)
        val cfg = DspConfiguration(processed = false, masterGainDb = 6f) // force non-bypass
        val r = DspProcessorHarness().process(input, 48000, 2, C.ENCODING_PCM_16BIT, cfg)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertTrue("Silence should remain near-silent, peak=${stats.peakAbs}", stats.peakAbs < 0.001f)
        assertEquals(0, stats.nanCount)
    }

    @Test
    fun limit02_lowLevelSine_approximatelyUnchangedInPostPath() {
        val input = PcmFixtures.sine(4800, 2, 48000, 1000.0, amplitude = 0.1f)
        val cfg = DspConfiguration(processed = false, masterGainDb = 0f, lookaheadLimiter = false, outputRate = 1)
        // outputRate=1 with 48k input => no resample but non-bypass? full bypass requires !resample (activeResample false when target==input) => it will be full bypass.
        // Use masterGainDb 0 but force postActive with lookaheadLimiter true? that changes behavior.
        // Instead use replayGain 1.0001? no, not neutral. Best: use masterGainDb 0f but set outputRate 0 and use upmix? upmix changes channels.
        // Simple: use default config but replayGain 1.0 and transition 1.0 and check full bypass path (byte-identical already covered).
        // For "post path" approximation, use small master gain 0dB is not postActive. So use lookaheadLimiter false, master 0, but resample 44100->48000.
        val in44 = PcmFixtures.sine(4410, 2, 44100, 1000.0, amplitude = 0.1f)
        val cfgRes = DspConfiguration(processed = false, outputRate = 1) // 44.1k->48k
        val r = DspProcessorHarness().process(in44, 44100, 2, C.ENCODING_PCM_16BIT, cfgRes)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertTrue("Low-level signal should not be massively amplified", stats.peakAbs < 0.25f)
        assertTrue("Low-level signal should not be silenced", stats.rms > 0.02f)
    }

    @Test
    fun limit03_highLevelWithGain_isLimitedNotHardClipped() {
        val input = PcmFixtures.sine(4800, 2, 48000, 440.0, amplitude = 0.95f)
        val cfg = DspConfiguration(processed = false, masterGainDb = 6f) // +6dB on hot signal
        val r = DspProcessorHarness().process(input, 48000, 2, C.ENCODING_PCM_16BIT, cfg)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertTrue("Should not be hard-clipped square wave; rms=${stats.rms}", stats.rms < 0.90f)
        assertTrue("Should remain loud", stats.rms > 0.2f)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
    }

    @Test
    fun num01_noNaNInf_extremeButValidConfig() {
        val input = PcmFixtures.seededNoise(4096, 2, seed = 99L, amp = 0.99f)
        val cfg = DspConfiguration(
            processed = true,
            bass = 1f,
            clarity = 1f,
            spatial = false,
            eqEnabled = true,
            eqGains = List(10) { 12f },
            eqPreamp = 12f,
            subBass = 1f,
            noiseGate = 0.5f,
            denoise = 0.5f,
            crossfeed = 0.5f,
            nightMode = true,
            bassFrequency = 120f,
            bassHarmonics = 1f,
            balance = 0.3f,
            masterGainDb = 6f,
            lookaheadLimiter = false,
        )
        val r = DspProcessorHarness().process(input, 48000, 2, C.ENCODING_PCM_16BIT, cfg, replayGainLinear = 2.0f)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertEquals("NaN count", 0, stats.nanCount)
        assertEquals("Inf count", 0, stats.infCount)
        assertTrue("Output should exist", stats.frameCount > 0)
        assertTrue("Peak finite", stats.peakAbs.isFinite())
    }

    @Test
    fun num02_noNaNInf_minimumMasterGain() {
        // Master gain is smoothed (~50ms) by design; use long buffer and check tail.
        val input = PcmFixtures.sine(22050, 2, 44100, 440.0, amplitude = 0.8f) // 500ms
        val cfg = DspConfiguration(processed = false, masterGainDb = -12f)
        val r = DspProcessorHarness().process(input, 44100, 2, C.ENCODING_PCM_16BIT, cfg)
        // Skip first 220ms to let smoothing settle.
        val skipBytes = (44100 * 0.22).toInt() * 2 * 2
        val tail = r.output.duplicate().order(java.nio.ByteOrder.LITTLE_ENDIAN)
        tail.position(minOf(skipBytes, tail.limit()))
        val stats = PcmMeasurements.stats(tail.slice().order(java.nio.ByteOrder.LITTLE_ENDIAN), 2, C.ENCODING_PCM_16BIT)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
        assertTrue("Should be attenuated after settle peak=${stats.peakAbs}", stats.peakAbs < 0.3f)
    }
}
