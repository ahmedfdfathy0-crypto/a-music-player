package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs
import kotlin.math.max

class DspResamplerCorrectnessTest {

    private fun process(
        config: DspConfiguration,
        inSr: Int,
        input: ByteBuffer,
        channels: Int = 2,
        chunkFrames: Int? = null,
    ): PcmMeasurements.Stats {
        val p = AMusicDspProcessor()
        p.setConfiguration(config)
        p.replayGainLinear = 1f
        p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, channels, C.ENCODING_PCM_16BIT))
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val inFrameBytes = 2 * channels
        val outCh = fmt.channelCount
        val chunks = mutableListOf<ByteBuffer>()
        fun drain() {
            for (i in 0 until 8192) {
                val o = p.output
                if (!o.hasRemaining()) break
                val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN)
                c.put(o); c.flip(); chunks.add(c)
            }
        }
        if (chunkFrames == null) {
            while (inp.hasRemaining()) p.queueInput(inp)
            drain()
        } else {
            val cb = max(1, chunkFrames) * inFrameBytes
            while (inp.hasRemaining()) {
                val size = minOf(cb, inp.remaining())
                val sl = inp.slice().order(ByteOrder.LITTLE_ENDIAN); sl.limit(size)
                val chk = ByteBuffer.allocateDirect(size).order(ByteOrder.LITTLE_ENDIAN)
                chk.put(sl); chk.flip(); inp.position(inp.position() + size)
                while (chk.hasRemaining()) p.queueInput(chk)
                drain()
            }
        }
        p.queueEndOfStream()
        for (i in 0 until 8192) {
            val o = p.output
            if (!o.hasRemaining()) { if (p.isEnded) break; continue }
            val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN)
            c.put(o); c.flip(); chunks.add(c)
        }
        var total = 0; for (c in chunks) total += c.remaining()
        val out = ByteBuffer.allocateDirect(total).order(ByteOrder.LITTLE_ENDIAN)
        for (c in chunks) out.put(c.duplicate())
        out.flip()
        val stats = PcmMeasurements.stats(out, outCh, C.ENCODING_PCM_16BIT)
        assertTrue("Processor should end", p.isEnded)
        return stats
    }

    private fun resampleConfig() = DspConfiguration(processed = false, outputRate = 2, lookaheadLimiter = false, upmix71 = false)

    @Test
    fun resample48kTo96k_nominalFrameCount() {
        val inFrames = 480
        val stats = process(resampleConfig(), 48000, PcmFixtures.sine(inFrames, 2, 48000, 1000.0, 0.5f))
        // Nominal 960 plus resampler FIR group-delay flush (32-tap/2 = 16 input frames => 32 output frames).
        // Old nominal-only expectation hid end-of-stream FIR tail truncation (Phase 04).
        assertEquals("Expected 2x frame count + FIR group-delay flush", 992, stats.frameCount)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
    }

    @Test
    fun resample44100To48k_nominalFrameCount() {
        val cfg = DspConfiguration(processed = false, outputRate = 1, lookaheadLimiter = false, upmix71 = false)
        val inFrames = 441
        val stats = process(cfg, 44100, PcmFixtures.sine(inFrames, 2, 44100, 1000.0, 0.5f))
        // Nominal 480 plus FIR group-delay flush (16 input frames * 160/147 = 18 output frames).
        assertEquals("Expected nominal 44100->48000 frame count + FIR flush", 498, stats.frameCount)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
    }

    @Test
    fun resample96kTo48k_nominalFrameCount() {
        val cfg = DspConfiguration(processed = false, outputRate = 1, lookaheadLimiter = false, upmix71 = false)
        val inFrames = 960
        val stats = process(cfg, 96000, PcmFixtures.sine(inFrames, 2, 96000, 1000.0, 0.5f))
        // Nominal 480 plus FIR group-delay flush (16 input frames / 2 = 8 output frames).
        assertEquals("Expected 96k->48k frame count + FIR flush", 488, stats.frameCount)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
    }

    @Test
    fun resample48kTo96k_chunkInvariance_frameCountAndSimilarity() {
        val inFrames = 1024
        val input = PcmFixtures.sine(inFrames, 2, 48000, 997.0, 0.4f)
        val whole = process(resampleConfig(), 48000, input, 2, null)
        val chunked = process(resampleConfig(), 48000, PcmFixtures.sine(inFrames, 2, 48000, 997.0, 0.4f), 2, 64)
        val single = process(resampleConfig(), 48000, PcmFixtures.sine(inFrames, 2, 48000, 997.0, 0.4f), 2, 1)
        assertEquals("whole vs chunked frame count", whole.frameCount, chunked.frameCount)
        assertEquals("whole vs single-frame chunk count", whole.frameCount, single.frameCount)
        // Similarity: compare peak/RMS as coarse invariant (exact sample equality may differ by quantization/path)
        assertTrue(abs(whole.peakAbs - chunked.peakAbs) < 0.05f)
        assertTrue(abs(whole.rms - chunked.rms) < 0.05f)
        assertTrue(abs(whole.peakAbs - single.peakAbs) < 0.05f)
    }

    @Test
    fun resample48kTo96k_impulseNearEnd_producesFiniteTail() {
        val inFrames = 480
        // Regression: this case was previously misconstructed (position was passed as encoding).
        // It must place a real impulse near the end and preserve finite non-silent output.
        val input = PcmFixtures.impulseAt(inFrames, 2, frameIndex = inFrames - 2, amplitude = 0.9f)
        val stats = process(resampleConfig(), 48000, input, 2, null)
        // Nominal 960 plus FIR group-delay flush (16 input frames => 32 output frames).
        assertEquals(992, stats.frameCount)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
        // Phase 04 defect D-FIR-EOS-001: without resampler EOS tail flush, this was near-silent (~0.00018).
        assertTrue("Impulse near end should be preserved after FIR tail flush, peak=${stats.peakAbs}", stats.peakAbs > 0.5f)
    }
}
