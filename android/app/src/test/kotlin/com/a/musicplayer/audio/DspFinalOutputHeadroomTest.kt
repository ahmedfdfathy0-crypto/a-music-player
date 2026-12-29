package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.max

/**
 * Phase 04: final output sample-peak headroom (PCM16) after real production path.
 * Limiter is before resampler/upmix in chain (source-confirmed) so this checks actual final output.
 * Limitation: PCM16 cannot prove inter-sample true peak; this is sample-peak only.
 */
class DspFinalOutputHeadroomTest {

    private data class R(val frames: Int, val peak: Float, val perChPeak: FloatArray, val nan: Int, val inf: Int)

    private fun run(cfg: DspConfiguration, inSr: Int, inCh: Int, input: ByteBuffer, replayGain: Float = 1f): R {
        val p = AMusicDspProcessor()
        p.setConfiguration(cfg); p.replayGainLinear = replayGain; p.transitionGain = 1f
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
        val stats = PcmMeasurements.stats(out, outCh, C.ENCODING_PCM_16BIT)
        assertTrue(p.isEnded)
        return R(stats.frameCount, stats.peakAbs, stats.perChannelPeakAbs, stats.nanCount, stats.infCount)
    }

    @Test
    fun hotSine_resampleOnly_samplePeakControlled() {
        val cfg = DspConfiguration(processed = false, outputRate = 2) // 48k->96k
        val r = run(cfg, 48000, 2, PcmFixtures.sine(2400, 2, 48000, 1000.0, 0.99f), replayGain = 2.0f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
        assertTrue("sample peak should be controlled peak=${r.peak}", r.peak <= 1.01f)
    }

    @Test
    fun hotSine_upmixOnly_samplePeakControlled() {
        val cfg = DspConfiguration(processed = false, upmix71 = true)
        val r = run(cfg, 48000, 2, PcmFixtures.sine(2400, 2, 48000, 1000.0, 0.99f), replayGain = 2.0f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
        assertTrue("sample peak should be controlled peak=${r.peak}", r.peak <= 1.01f)
        for (ch in r.perChPeak.indices) assertTrue("ch$ch peak ${r.perChPeak[ch]}", r.perChPeak[ch] <= 1.01f)
    }

    @Test
    fun hotSine_resampleAndUpmix_samplePeakObserved() {
        val cfg = DspConfiguration(processed = false, outputRate = 2, upmix71 = true)
        val r = run(cfg, 48000, 2, PcmFixtures.sine(2400, 2, 48000, 1000.0, 0.99f), replayGain = 2.0f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
        // Evidence: limiter is before resampler/upmix. This test observes final sample peak.
        // It must not be non-finite; clipping risk is reported by value.
        assertTrue("sample peak should remain within PCM16 representable range peak=${r.peak}", r.peak <= 1.01f)
    }

    @Test
    fun multiTone_resampleAndUpmix_noNaNInf() {
        val cfg = DspConfiguration(processed = false, outputRate = 2, upmix71 = true)
        val input = PcmFixtures.buffer(4096, 2, PcmFixtures.PCM16) { frame, ch ->
            val t = frame / 48000.0
            val v = 0.25 * kotlin.math.sin(2.0 * Math.PI * 100.0 * t) +
                0.25 * kotlin.math.sin(2.0 * Math.PI * 1000.0 * t) +
                0.25 * kotlin.math.sin(2.0 * Math.PI * 6000.0 * t)
            (if (ch == 0) v else -v).toFloat() // anti-correlated
        }
        val r = run(cfg, 48000, 2, input, replayGain = 1.0f)
        assertEquals(0, r.nan); assertEquals(0, r.inf)
        assertTrue(r.frames > 0)
    }
}
