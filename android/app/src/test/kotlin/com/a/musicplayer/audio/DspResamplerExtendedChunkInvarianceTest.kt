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
 * Phase 04.07: extended chunk invariance for production resampler path.
 * Same deterministic input/config/EOS semantics; only chunk partition differs.
 */
class DspResamplerExtendedChunkInvarianceTest {

    private data class Out(val samples: FloatArray, val frames: Int, val ch: Int)

    private fun run(cfg: DspConfiguration, inSr: Int, input: ByteBuffer, chunkFrames: Int?): Out {
        val p = AMusicDspProcessor()
        p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, 2, C.ENCODING_PCM_16BIT))
        val outCh = fmt.channelCount
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val inFrameBytes = 4
        val chunks = mutableListOf<ByteBuffer>()
        fun drain() { for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) break; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) } }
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
        for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) { if (p.isEnded) break; continue }; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) }
        var total = 0; for (c in chunks) total += c.remaining()
        val out = ByteBuffer.allocateDirect(max(1,total)).order(ByteOrder.LITTLE_ENDIAN)
        for (c in chunks) out.put(c.duplicate()); out.flip()
        val s = PcmMeasurements.decode(out, outCh, C.ENCODING_PCM_16BIT)
        assertTrue(p.isEnded)
        return Out(s, s.size / outCh, outCh)
    }

    private fun assertInvariant(name: String, ref: Out, other: Out, maxAbsTol: Float, rmsTol: Float) {
        assertEquals("$name frame count", ref.frames, other.frames)
        assertEquals("$name channels", ref.ch, other.ch)
        val maxDiff = PcmMeasurements.maxAbsDifference(ref.samples, other.samples)
        val rmsDiff = PcmMeasurements.rmsDifference(ref.samples, other.samples)
        assertTrue("$name maxAbsDiff=$maxDiff > $maxAbsTol", maxDiff <= maxAbsTol)
        assertTrue("$name rmsDiff=$rmsDiff > $rmsTol", rmsDiff <= rmsTol)
    }

    private fun checkMatrix(cfg: DspConfiguration, inSr: Int, input: ByteBuffer, label: String) {
        val whole = run(cfg, inSr, input.duplicate(), null)
        for (chunk in listOf(1, 2, 7, 15, 16, 31, 32, 63, 64, 127, 255, 256, 511)) {
            val c = run(cfg, inSr, input.duplicate(), chunk)
            // Tolerance: PCM16 quantization + floating path can differ slightly across chunk boundaries.
            // Same algorithm/state should be identical; allow tiny epsilon for float ordering.
            assertInvariant("$label chunk=$chunk", whole, c, 0.02f, 0.005f)
        }
    }

    @Test
    fun chunkInvariance_48kTo96k_sineAndImpulse() {
        val cfg = DspConfiguration(processed = false, outputRate = 2, lookaheadLimiter = false, upmix71 = false)
        checkMatrix(cfg, 48000, PcmFixtures.sine(1024, 2, 48000, 997.0, 0.4f), "48k96k-sine")
        checkMatrix(cfg, 48000, PcmFixtures.impulseAt(1024, 2, 900, 0.9f), "48k96k-impulse-end")
    }

    @Test
    fun chunkInvariance_44100To48k_sine() {
        val cfg = DspConfiguration(processed = false, outputRate = 1, lookaheadLimiter = false, upmix71 = false)
        checkMatrix(cfg, 44100, PcmFixtures.sine(1024, 2, 44100, 997.0, 0.4f), "44100to48k-sine")
    }

    @Test
    fun chunkInvariance_96kTo48k_sine() {
        val cfg = DspConfiguration(processed = false, outputRate = 1, lookaheadLimiter = false, upmix71 = false)
        checkMatrix(cfg, 96000, PcmFixtures.sine(2048, 2, 96000, 1993.0, 0.4f), "96kto48k-sine")
    }

    @Test
    fun chunkInvariance_stereoEdgeCases() {
        val cfg = DspConfiguration(processed = false, outputRate = 2, lookaheadLimiter = false, upmix71 = false)
        // Left-only / right-only / opposite polarity
        val leftOnly = PcmFixtures.buffer(512, 2, PcmFixtures.PCM16) { f, ch -> if (ch == 0) (0.4 * kotlin.math.sin(2.0 * Math.PI * 440.0 * f / 48000.0)).toFloat() else 0f }
        val rightOnly = PcmFixtures.buffer(512, 2, PcmFixtures.PCM16) { f, ch -> if (ch == 1) (0.4 * kotlin.math.sin(2.0 * Math.PI * 440.0 * f / 48000.0)).toFloat() else 0f }
        val opposite = PcmFixtures.buffer(512, 2, PcmFixtures.PCM16) { f, ch ->
            val v = (0.4 * kotlin.math.sin(2.0 * Math.PI * 440.0 * f / 48000.0)).toFloat()
            if (ch == 0) v else -v
        }
        checkMatrix(cfg, 48000, leftOnly, "leftOnly")
        checkMatrix(cfg, 48000, rightOnly, "rightOnly")
        checkMatrix(cfg, 48000, opposite, "oppositePolarity")
    }
}
