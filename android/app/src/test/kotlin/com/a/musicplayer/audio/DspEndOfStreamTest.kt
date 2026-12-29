package com.a.musicplayer.audio

import androidx.media3.common.C
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * End-of-stream / tail integrity characterization for the real AMusicDspProcessor.
 * NOTE: These tests are source-authored; execution requires Android/Gradle+Media3 runtime.
 */
class DspEndOfStreamTest {

    private fun runEos(
        input: ByteBuffer,
        config: DspConfiguration = DspConfiguration(),
        sampleRate: Int = 44100,
        channels: Int = 2,
        replayGain: Float = 1f,
        chunkFrames: Int? = null,
    ): PcmMeasurements.Stats {
        val h = DspProcessorHarness()
        val r = h.process(input, sampleRate, channels, C.ENCODING_PCM_16BIT, config, replayGain, 1f, chunkFrames, signalEndOfStream = true)
        return PcmMeasurements.stats(r.output, channels, C.ENCODING_PCM_16BIT)
    }

    @Test
    fun eos01_emptyInput_followedByEos_noCrashNoOutput() {
        val stats = runEos(PcmFixtures.silence(0, 2))
        assertEquals(0, stats.frameCount)
        assertEquals(0, stats.nanCount)
    }

    @Test
    fun eos02_silence_eos_preservesFrameCount() {
        val stats = runEos(PcmFixtures.silence(2048, 2))
        assertEquals("Silence frame count should be preserved", 2048, stats.frameCount)
        assertTrue(stats.peakAbs < 0.001f)
    }

    @Test
    fun eos03_impulse_nearBeginning_notLost() {
        val input = PcmFixtures.impulse(2048, 2, amplitude = 0.8f)
        val h = DspProcessorHarness()
        val r = h.process(input, 44100, 2, C.ENCODING_PCM_16BIT, DspConfiguration(), 1f, 1f, null, true)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertEquals(2048, stats.frameCount)
        assertTrue("Impulse should survive EOS path", stats.peakAbs > 0.5f)
    }

    @Test
    fun eos04_impulse_nearEnd_tailCharacterization() {
        // Impulse at last frame: with lookahead off there is no delay line; frame count should match.
        val frames = 2048
        val input = PcmFixtures.buffer(frames, 2, C.ENCODING_PCM_16BIT) { f, _ -> if (f == frames - 1) 0.8f else 0f }
        val h = DspProcessorHarness()
        val r = h.process(input, 44100, 2, C.ENCODING_PCM_16BIT, DspConfiguration(), 1f, 1f, null, true)
        val out = r.output
        val stats = PcmMeasurements.stats(out, 2, C.ENCODING_PCM_16BIT)
        val last = PcmMeasurements.lastNonSilentFrame(out, 2, C.ENCODING_PCM_16BIT, 0.01f)
        assertEquals("Frame count should be preserved (instant limiter)", frames, stats.frameCount)
        assertTrue("Tail impulse should be present (lastNonSilent=$last)", last >= frames - 4)
    }

    @Test
    fun eos05_shortInput_smallerThanLookahead_noCrash() {
        // 10 frames is smaller than lookahead delay (~48 frames @48k). Processor uses instant limiter by default.
        val input = PcmFixtures.sine(10, 2, 48000, 440.0, 0.5f)
        val stats = runEos(input, sampleRate = 48000)
        assertEquals(10, stats.frameCount)
        assertEquals(0, stats.nanCount)
    }

    @Test
    fun eos08_chunkedVsWhole_sameFrameCount() {
        val whole = PcmFixtures.seededNoise(3000, 2, seed = 11L, amp = 0.3f)
        val wholeStats = runEos(PcmFixtures.fromBytes(PcmFixtures.toBytes(whole)), chunkFrames = null)
        val chunkStats = runEos(PcmFixtures.fromBytes(PcmFixtures.toBytes(whole)), chunkFrames = 137)
        assertEquals("Chunked and whole should produce same frame count", wholeStats.frameCount, chunkStats.frameCount)
    }

    @Test
    fun eos14_withLimiterEnabled_noNaN() {
        val input = PcmFixtures.sine(4096, 2, 48000, 1000.0, 0.95f)
        val cfg = DspConfiguration(processed = false, lookaheadLimiter = true, masterGainDb = 6f)
        val h = DspProcessorHarness()
        val r = h.process(input, 48000, 2, C.ENCODING_PCM_16BIT, cfg, 1f, 1f, null, true)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
        assertTrue("Should produce output", stats.frameCount > 0)
        // Known risk: lookahead may delay/drop tail; characterize frame count, do not over-assert.
        assertTrue("Frame count should be within reasonable range of input", stats.frameCount >= 4000)
    }

    @Test
    fun eos15_limiterAndResampling_combined_noNaN() {
        val input = PcmFixtures.sine(2205, 2, 44100, 1000.0, 0.9f)
        val cfg = DspConfiguration(processed = false, lookaheadLimiter = true, outputRate = 1) // 44.1k->48k
        val h = DspProcessorHarness()
        val r = h.process(input, 44100, 2, C.ENCODING_PCM_16BIT, cfg, 1f, 1f, null, true)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
        assertTrue(stats.frameCount > 0)
    }

    @Test
    fun eos16_lookaheadTail_impulseNearEnd_shouldNotBeDropped() {
        // With lookahead enabled, priming zeros are emitted at start and delayed
        // real frames must be drained at EOS. An impulse near end must survive.
        val frames = 4096
        val input = PcmFixtures.buffer(frames, 2, C.ENCODING_PCM_16BIT) { f, _ -> if (f == frames - 20) 0.8f else 0f }
        val cfg = DspConfiguration(processed = false, lookaheadLimiter = true)
        val h = DspProcessorHarness()
        val r = h.process(input, 48000, 2, C.ENCODING_PCM_16BIT, cfg, 1f, 1f, null, true)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertEquals(0, stats.nanCount)
        assertTrue("Tail impulse should survive lookahead EOS drain", stats.peakAbs > 0.2f)
        assertTrue("Output should not drop large tail (frames=${stats.frameCount})", stats.frameCount >= frames - 64)
    }
}

