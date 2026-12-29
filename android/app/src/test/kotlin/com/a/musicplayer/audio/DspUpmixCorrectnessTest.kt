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

class DspUpmixCorrectnessTest {

    private fun feedAndDrain(
        p: AMusicDspProcessor,
        input: ByteBuffer,
        channelsIn: Int,
        channelsOut: Int,
        chunkFrames: Int? = null,
    ): ByteBuffer {
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val inFrameBytes = 2 * channelsIn
        val outFrameBytes = 2 * channelsOut
        val chunks = mutableListOf<ByteBuffer>()
        fun drain() {
            for (i in 0 until 4096) {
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
            val cb = chunkFrames * inFrameBytes
            while (inp.hasRemaining()) {
                val size = minOf(cb, inp.remaining())
                val sl = inp.slice().order(ByteOrder.LITTLE_ENDIAN); sl.limit(size)
                val chk = ByteBuffer.allocateDirect(size).order(ByteOrder.LITTLE_ENDIAN)
                chk.put(sl); chk.flip(); inp.position(inp.position() + size)
                while (chk.hasRemaining()) p.queueInput(chk)
                drain()
            }
        }
        // EOS
        p.queueEndOfStream()
        for (i in 0 until 4096) {
            val o = p.output
            if (!o.hasRemaining()) { if (p.isEnded) break; continue }
            val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN)
            c.put(o); c.flip(); chunks.add(c)
        }
        var total = 0; for (c in chunks) total += c.remaining()
        val out = ByteBuffer.allocateDirect(total).order(ByteOrder.LITTLE_ENDIAN)
        for (c in chunks) out.put(c.duplicate())
        out.flip()
        return out
    }

    @Test
    fun upmix_eos_drainsRearDelayTail_noTruncation() {
        // Regression: upmix rear/side delay lines held delayed samples at EOS.
        // 19ms rear delay @48kHz = 912 frames must be flushed.
        val sr = 48000
        val inCh = 2
        val outCh = 8
        val inputFrames = 480
        val rearDelayFrames = (sr * 0.019).toInt().coerceAtLeast(1) // 912
        val p = AMusicDspProcessor()
        p.setConfiguration(DspConfiguration(processed = false, upmix71 = true, lookaheadLimiter = false))
        p.replayGainLinear = 1f
        p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(sr, inCh, C.ENCODING_PCM_16BIT))
        assertEquals(8, fmt.channelCount)
        assertEquals(sr, fmt.sampleRate)

        val input = PcmFixtures.impulse(inputFrames, inCh)
        val out = feedAndDrain(p, input, inCh, outCh)
        val outFrames = out.remaining() / (2 * outCh)
        // Must include input frames plus flushed upmix delay tail.
        assertTrue("Expected >= input+rearDelay frames, got out=$outFrames in=$inputFrames rearDelay=$rearDelayFrames",
            outFrames >= inputFrames + rearDelayFrames)
        // Should not be wildly larger.
        assertTrue("Unexpectedly large output: $outFrames", outFrames <= inputFrames + rearDelayFrames + 256)
        assertTrue("Processor should end", p.isEnded)

        // Ensure output is finite/non-NaN (PCM16 decode).
        val stats = PcmMeasurements.stats(out, outCh, C.ENCODING_PCM_16BIT)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
        assertTrue("Impulse should produce non-silent output", stats.peakAbs > 0.001f)
    }

    @Test
    fun upmix_shortInput_eos_endsWithoutHang() {
        val sr = 48000
        val p = AMusicDspProcessor()
        p.setConfiguration(DspConfiguration(processed = false, upmix71 = true, lookaheadLimiter = false))
        p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(sr, 2, C.ENCODING_PCM_16BIT))
        val input = PcmFixtures.silence(1, 2)
        val out = feedAndDrain(p, input, 2, fmt.channelCount)
        val outFrames = out.remaining() / (2 * fmt.channelCount)
        assertTrue("Should end", p.isEnded)
        assertTrue("Should produce at least 1 frame", outFrames >= 1)
    }

    @Test
    fun upmix_withLookahead_eos_drainsBoth() {
        val sr = 48000
        val inCh = 2
        val p = AMusicDspProcessor()
        p.setConfiguration(DspConfiguration(processed = false, upmix71 = true, lookaheadLimiter = true))
        p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(sr, inCh, C.ENCODING_PCM_16BIT))
        val inputFrames = 480
        val rearDelayFrames = (sr * 0.019).toInt().coerceAtLeast(1)
        val input = PcmFixtures.impulse(inputFrames, inCh)
        val out = feedAndDrain(p, input, inCh, fmt.channelCount)
        val outFrames = out.remaining() / (2 * fmt.channelCount)
        // Must flush upmix tail; lookahead tail is also included (overlapped by max()).
        assertTrue("Expected >= input+rearDelay frames, got $outFrames", outFrames >= inputFrames + rearDelayFrames)
        assertTrue(p.isEnded)
        val stats = PcmMeasurements.stats(out, fmt.channelCount, C.ENCODING_PCM_16BIT)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
    }

    @Test
    fun upmix_withResample48kTo96k_eos_drainsTail_noOverDrain() {
        // Regression: upmix delay is in output-rate frames; drain must convert to input frames
        // when resampler is active to avoid over-flushing.
        val inSr = 48000
        val outSr = 96000
        val inCh = 2
        val outCh = 8
        val inputFrames = 480
        val upmixRearDelayOutFrames = (outSr * 0.019).toInt().coerceAtLeast(1) // 1824 @96k
        val expectedNominalOut = inputFrames * 2 // 960
        val p = AMusicDspProcessor()
        p.setConfiguration(DspConfiguration(processed = false, upmix71 = true, lookaheadLimiter = false, outputRate = 2))
        p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, inCh, C.ENCODING_PCM_16BIT))
        assertEquals(outSr, fmt.sampleRate)
        assertEquals(outCh, fmt.channelCount)
        val input = PcmFixtures.impulse(inputFrames, inCh)
        val out = feedAndDrain(p, input, inCh, outCh)
        val outFrames = out.remaining() / (2 * outCh)
        val minExpected = expectedNominalOut + upmixRearDelayOutFrames
        val maxExpected = minExpected + 256 // small tolerance for resampler phase
        assertTrue("Expected >= $minExpected frames, got $outFrames", outFrames >= minExpected)
        assertTrue("Over-drain suspected (too many frames): got $outFrames maxExpected=$maxExpected", outFrames <= maxExpected)
        assertTrue("Processor should end", p.isEnded)
        val stats = PcmMeasurements.stats(out, outCh, C.ENCODING_PCM_16BIT)
        assertEquals(0, stats.nanCount)
        assertEquals(0, stats.infCount)
        assertTrue(stats.peakAbs > 0.001f)
    }
}
