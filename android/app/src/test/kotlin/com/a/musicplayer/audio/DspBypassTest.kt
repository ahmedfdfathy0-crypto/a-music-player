package com.a.musicplayer.audio

import androidx.media3.common.C
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Strict bypass / neutrality contract for the real AMusicDspProcessor. */
class DspBypassTest {
    private val neutral = DspConfiguration() // processed=false, all neutral defaults

    @Test
    fun bypass01_pcm16_deterministicNoise_byteIdentical() {
        val input = PcmFixtures.seededNoise(frames = 4096, channels = 2, seed = 42L, amp = 0.4f, encoding = C.ENCODING_PCM_16BIT)
        val expected = PcmFixtures.toBytes(input)
        val r = DspProcessorHarness().process(input, 44100, 2, C.ENCODING_PCM_16BIT, neutral)
        assertArrayEquals("Neutral path must preserve PCM16 bytes", expected, PcmFixtures.toBytes(r.output))
        assertEquals(4096, r.outputFrames)
    }

    @Test
    fun bypass02_silence_byteIdentical() {
        val input = PcmFixtures.silence(2048, 2, C.ENCODING_PCM_16BIT)
        val expected = PcmFixtures.toBytes(input)
        val r = DspProcessorHarness().process(input, 48000, 2, C.ENCODING_PCM_16BIT, neutral)
        assertArrayEquals(expected, PcmFixtures.toBytes(r.output))
    }

    @Test
    fun bypass03_alternatingFullScale_byteIdentical() {
        val input = PcmFixtures.alternatingFullScale(1024, 2)
        val expected = PcmFixtures.toBytes(input)
        val r = DspProcessorHarness().process(input, 44100, 2, C.ENCODING_PCM_16BIT, neutral)
        assertArrayEquals(expected, PcmFixtures.toBytes(r.output))
    }

    @Test
    fun bypass04_boundaries_byteIdentical() {
        val input = PcmFixtures.buffer(4, 1, C.ENCODING_PCM_16BIT) { frame, _ ->
            when (frame) { 0 -> 32767f / 32768f; 1 -> -1f; 2 -> 0f; else -> 1f / 32768f }
        }
        val expected = PcmFixtures.toBytes(input)
        val r = DspProcessorHarness().process(input, 44100, 1, C.ENCODING_PCM_16BIT, neutral)
        assertArrayEquals(expected, PcmFixtures.toBytes(r.output))
    }

    @Test
    fun bypass05_stereoChannelOrder_preserved() {
        // Left-only: right must remain silent.
        val input = PcmFixtures.stereoSine(2048, 44100, 440.0, leftAmp = 0.7f, rightAmp = 0.0f)
        val r = DspProcessorHarness().process(input, 44100, 2, C.ENCODING_PCM_16BIT, neutral)
        val stats = PcmMeasurements.stats(r.output, 2, C.ENCODING_PCM_16BIT)
        assertTrue("Left channel should carry signal", stats.perChannelPeakAbs[0] > 0.5f)
        assertTrue("Right channel must stay silent in bypass", stats.perChannelPeakAbs[1] < 0.0001f)
    }

    @Test
    fun bypass06_irregularChunkSizes_byteIdentical() {
        val full = PcmFixtures.seededNoise(frames = 4096, channels = 2, seed = 7L, amp = 0.3f)
        val expected = PcmFixtures.toBytes(full)
        val r = DspProcessorHarness().process(
            PcmFixtures.fromBytes(expected),
            sampleRate = 44100, channels = 2, encoding = C.ENCODING_PCM_16BIT,
            config = neutral, chunkFrames = 333,
        )
        assertArrayEquals("Chunked neutral input must preserve bytes", expected, PcmFixtures.toBytes(r.output))
        assertEquals(4096, r.outputFrames)
    }

    @Test
    fun bypass07_emptyInput_noCrash() {
        val input = PcmFixtures.silence(0, 2, C.ENCODING_PCM_16BIT)
        val r = DspProcessorHarness().process(input, 44100, 2, C.ENCODING_PCM_16BIT, neutral)
        assertEquals(0, r.outputFrames)
    }
}
