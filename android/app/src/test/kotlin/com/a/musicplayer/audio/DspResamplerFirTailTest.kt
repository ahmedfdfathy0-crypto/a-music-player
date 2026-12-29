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
import kotlin.math.min

/**
 * Phase 04: FIR tail / final-sample preservation for the production resampler.
 *
 * Resampler (source-confirmed): polyphase windowed-sinc rational L/M, Kaiser window (beta=9),
 * 32 taps default (engineQuality=1/balanced), center = resTaps/2 * L, group delay = resTaps/2
 * input frames. Coeffs are phase-major [phase*resTaps + j], read as base-j.
 *
 * Defect D-FIR-EOS-001 (reproduced before fix): pure-resampler EOS did not flush group-delay
 * tail, so the last input sample's symmetric response peak/right-half was truncated while nominal
 * frame count was emitted. Fix: eosPendingFrames() adds resTaps/2 input frames when activeResample
 * and resInCount>0, drained as silence through the real resampler path.
 */
class DspResamplerFirTailTest {

    private data class Run(
        val samples: FloatArray,
        val frames: Int,
        val peak: Float,
        val peakFrame: Int,
        val first: Int,
        val last: Int,
        val nan: Int,
        val inf: Int,
    )

    private fun runResampler(
        input: ByteBuffer,
        inSr: Int = 48000,
        outRateMode: Int = 2, // 96k
        channels: Int = 2,
    ): Run {
        val config = DspConfiguration(processed = false, outputRate = outRateMode, lookaheadLimiter = false, upmix71 = false)
        val p = AMusicDspProcessor()
        p.setConfiguration(config)
        p.replayGainLinear = 1f
        p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, channels, C.ENCODING_PCM_16BIT))
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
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
        while (inp.hasRemaining()) p.queueInput(inp)
        drain()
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
        val s = PcmMeasurements.decode(out.duplicate(), outCh, C.ENCODING_PCM_16BIT)
        val stats = PcmMeasurements.stats(out.duplicate(), outCh, C.ENCODING_PCM_16BIT)
        val first = PcmMeasurements.firstNonSilentFrame(out.duplicate(), outCh, C.ENCODING_PCM_16BIT, 0.0001f)
        val last = PcmMeasurements.lastNonSilentFrame(out.duplicate(), outCh, C.ENCODING_PCM_16BIT, 0.0001f)
        var maxF = -1; var maxV = 0f
        val frames = stats.frameCount
        for (f in 0 until frames) {
            var v = 0f
            for (ch in 0 until outCh) v = max(v, abs(s[f * outCh + ch]))
            if (v > maxV) { maxV = v; maxF = f }
        }
        assertTrue("processor should end", p.isEnded)
        assertEquals("no NaN", 0, stats.nanCount)
        assertEquals("no Inf", 0, stats.infCount)
        return Run(s, frames, maxV, maxF, first, last, stats.nanCount, stats.infCount)
    }

    @Test
    fun finalFrameImpulse_48kTo96k_isPreserved() {
        // D-FIR-EOS-001 regression: impulse at the very last input frame must survive EOS.
        val inFrames = 480
        val r = runResampler(PcmFixtures.impulseAt(inFrames, 2, frameIndex = inFrames - 1, amplitude = 0.9f))
        // nominal 960 + group-delay flush 32 (16 input frames * 2)
        assertEquals(992, r.frames)
        assertTrue("last-frame impulse lost (peak=${r.peak})", r.peak > 0.5f)
        // peak should be near (inFrame*L/M + groupDelayOut) = 479*2 + 32 = 990
        assertTrue("peak frame unexpected: ${r.peakFrame}", r.peakFrame in 985..992)
        assertTrue("tail must extend to/near end: last=${r.last}", r.last >= 985)
    }

    @Test
    fun impulsePositions_48kTo96k_middleAndEndPreserved() {
        val inFrames = 480
        val mid = runResampler(PcmFixtures.impulseAt(inFrames, 2, 240, 0.9f))
        val nearEnd = runResampler(PcmFixtures.impulseAt(inFrames, 2, inFrames - 2, 0.9f))
        val last = runResampler(PcmFixtures.impulseAt(inFrames, 2, inFrames - 1, 0.9f))
        assertEquals(992, mid.frames); assertEquals(992, nearEnd.frames); assertEquals(992, last.frames)
        assertTrue("mid peak ${mid.peak}", mid.peak > 0.5f)
        assertTrue("nearEnd peak ${nearEnd.peak}", nearEnd.peak > 0.5f)
        assertTrue("last peak ${last.peak}", last.peak > 0.5f)
        // group delay = resTaps/2 * L/M = 16*2 = 32 output frames
        assertTrue("mid peak frame ${mid.peakFrame}", mid.peakFrame in 500..524) // 240*2+32=512
        assertTrue("nearEnd peak frame ${nearEnd.peakFrame}", nearEnd.peakFrame in 984..992) // 478*2+32=988
        assertTrue("last peak frame ${last.peakFrame}", last.peakFrame in 985..992) // 479*2+32=990
    }

    @Test
    fun firstFrameImpulse_48kTo96k_preserved() {
        val r = runResampler(PcmFixtures.impulseAt(480, 2, 0, 0.9f))
        assertEquals(992, r.frames)
        assertTrue("first-frame impulse lost peak=${r.peak}", r.peak > 0.5f)
        // first input sample center appears at 0*2+32 = 32
        assertTrue("first impulse peak frame ${r.peakFrame}", r.peakFrame in 20..44)
    }

    @Test
    fun shortStream_finalImpulse_48kTo96k_preserved() {
        // Shorter than filter length (32 taps). Must still preserve final sample contribution.
        for (n in listOf(1, 2, 3, 7, 16, 31, 32, 33)) {
            val r = runResampler(PcmFixtures.impulseAt(n, 2, n - 1, 0.9f), inSr = 48000, outRateMode = 2)
            val expected = n * 2 + 32 // nominal + group-delay flush
            assertEquals("frames for n=$n", expected, r.frames)
            assertTrue("short-stream final impulse lost n=$n peak=${r.peak}", r.peak > 0.1f)
            assertTrue("non-finite/NaN impossible here", r.nan == 0 && r.inf == 0)
        }
    }

    @Test
    fun resample96kTo48k_finalImpulse_preserved() {
        // Downsample case (L=1,M=2). Group delay flush = 16 input frames / 2 = 8 output frames.
        val inFrames = 960
        val r = runResampler(PcmFixtures.impulseAt(inFrames, 2, inFrames - 1, 0.9f), inSr = 96000, outRateMode = 1)
        assertEquals(488, r.frames) // 480 nominal + 8
        // Downsampled impulse peak is lower than upsampled due to anti-alias filtering/phase;
        // pre-fix was near-silence. Threshold proves preservation, not exact amplitude.
        assertTrue("last-frame impulse lost on downsample peak=${r.peak}", r.peak > 0.1f)
    }
}
