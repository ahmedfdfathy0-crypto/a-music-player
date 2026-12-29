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

/**
 * Phase 04: cumulative EOS across stateful stages (lookahead, resampler, upmix delay/LFE).
 * Uses real AMusicDspProcessor. Verifies final-frame impulse preservation and finite drain.
 */
class DspCumulativeEosIntegrationTest {

    private data class R(val frames: Int, val peak: Float, val last: Int, val nan: Int, val inf: Int)

    private fun run(cfg: DspConfiguration, inSr: Int, inCh: Int, input: ByteBuffer): R {
        val p = AMusicDspProcessor()
        p.setConfiguration(cfg)
        p.replayGainLinear = 1f
        p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, inCh, C.ENCODING_PCM_16BIT))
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
        val stats = PcmMeasurements.stats(out.duplicate(), outCh, C.ENCODING_PCM_16BIT)
        val last = PcmMeasurements.lastNonSilentFrame(out.duplicate(), outCh, C.ENCODING_PCM_16BIT, 0.0001f)
        assertTrue("ended", p.isEnded)
        return R(stats.frameCount, stats.peakAbs, last, stats.nanCount, stats.infCount)
    }

    @Test
    fun lookaheadOnly_finalImpulse_preserved() {
        val inFrames = 480
        val cfg = DspConfiguration(processed = false, lookaheadLimiter = true)
        val r = run(cfg, 48000, 2, PcmFixtures.impulseAt(inFrames, 2, inFrames - 1, 0.9f))
        assertTrue(r.frames >= inFrames)
        assertTrue("final impulse lost peak=${r.peak}", r.peak > 0.1f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
    }

    @Test
    fun lookaheadPlusResample_finalImpulse_preserved() {
        val inFrames = 480
        val cfg = DspConfiguration(processed = false, lookaheadLimiter = true, outputRate = 2)
        val r = run(cfg, 48000, 2, PcmFixtures.impulseAt(inFrames, 2, inFrames - 1, 0.9f))
        assertTrue("frames ${r.frames}", r.frames >= 960)
        assertTrue("final impulse lost peak=${r.peak}", r.peak > 0.1f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
    }

    @Test
    fun resamplePlusUpmix_finalImpulse_preserved() {
        val inFrames = 480
        val cfg = DspConfiguration(processed = false, outputRate = 2, upmix71 = true)
        val r = run(cfg, 48000, 2, PcmFixtures.impulseAt(inFrames, 2, inFrames - 1, 0.9f))
        // nominal 960 + upmix rear delay 1824 (@96k) + resampler flush (covered) => >= 2784
        assertTrue("frames ${r.frames}", r.frames >= 2784)
        assertTrue("final impulse lost peak=${r.peak}", r.peak > 0.01f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
    }

    @Test
    fun lookaheadResampleUpmix_finalImpulse_preserved() {
        val inFrames = 480
        val cfg = DspConfiguration(processed = false, lookaheadLimiter = true, outputRate = 2, upmix71 = true)
        val r = run(cfg, 48000, 2, PcmFixtures.impulseAt(inFrames, 2, inFrames - 1, 0.9f))
        assertTrue("frames ${r.frames}", r.frames >= 2784)
        assertTrue("final impulse lost peak=${r.peak}", r.peak > 0.01f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
    }

    @Test
    fun allStateful_noLookahead_resampleUpmixLfePath_finiteAndEnds() {
        // Upmix includes LFE lowpass state + rear/side delays. No lookahead.
        val inFrames = 1024
        val cfg = DspConfiguration(processed = false, outputRate = 2, upmix71 = true)
        val r = run(cfg, 48000, 2, PcmFixtures.sine(inFrames, 2, 48000, 80.0, 0.5f))
        assertTrue(r.frames >= 2048)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
        assertTrue(r.peak > 0.001f)
    }

    @Test
    fun lookaheadResampleUpmix_96kTo48k_finalImpulse_preserved() {
        val inFrames = 960
        val cfg = DspConfiguration(processed = false, lookaheadLimiter = true, outputRate = 1, upmix71 = true)
        val r = run(cfg, 96000, 2, PcmFixtures.impulseAt(inFrames, 2, inFrames - 1, 0.9f))
        // 96k->48k nominal 480 plus lookahead/upmix delays in output domain.
        assertTrue("frames ${r.frames}", r.frames >= 480)
        assertTrue("final impulse lost peak=${r.peak}", r.peak > 0.01f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
    }
}
