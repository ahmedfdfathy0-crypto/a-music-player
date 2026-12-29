package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Phase 04: Media3 1.11.2 lifecycle/ownership basics on real processor.
 */
class DspMedia3LifecycleTest {

    @Test
    fun flushAfterEos_resetsState_secondStreamIndependent() {
        val cfg = DspConfiguration(processed = false, outputRate = 2) // resampler active
        val p = AMusicDspProcessor()
        p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        p.configure(AudioProcessor.AudioFormat(48000, 2, C.ENCODING_PCM_16BIT))

        fun runOne(): Int {
            val inp = PcmFixtures.sine(480, 2, 48000, 1000.0, 0.4f).duplicate().order(ByteOrder.LITTLE_ENDIAN)
            while (inp.hasRemaining()) p.queueInput(inp)
            p.queueEndOfStream()
            var total = 0
            for (i in 0 until 16384) {
                val o = p.output
                if (!o.hasRemaining()) { if (p.isEnded) break; continue }
                total += o.remaining(); o.position(o.limit())
            }
            assertTrue(p.isEnded)
            return total / (2 * 2) // 16-bit stereo
        }

        val frames1 = runOne()
        p.flush()
        val frames2 = runOne()
        assertEquals("second stream should match first after flush", frames1, frames2)
        assertTrue(frames1 > 0)
    }

    @Test
    fun resetClearsPendingAndEnds() {
        val cfg = DspConfiguration(processed = false, lookaheadLimiter = true)
        val p = AMusicDspProcessor()
        p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        p.configure(AudioProcessor.AudioFormat(48000, 2, C.ENCODING_PCM_16BIT))
        val inp = PcmFixtures.sine(480, 2, 48000, 1000.0, 0.4f).duplicate().order(ByteOrder.LITTLE_ENDIAN)
        while (inp.hasRemaining()) p.queueInput(inp)
        p.queueEndOfStream()
        // do not drain; reset should clear state
        p.reset()
        // after reset, processor should be in reset state; configure again works
        val fmt = p.configure(AudioProcessor.AudioFormat(48000, 2, C.ENCODING_PCM_16BIT))
        assertEquals(48000, fmt.sampleRate)
    }

    @Test
    fun reconfigureDifferentRate_secondRunProducesOutput() {
        val p = AMusicDspProcessor()
        p.setConfiguration(DspConfiguration(processed = false, outputRate = 2))
        p.replayGainLinear = 1f; p.transitionGain = 1f
        p.configure(AudioProcessor.AudioFormat(48000, 2, C.ENCODING_PCM_16BIT))
        val in1 = PcmFixtures.sine(240, 2, 48000, 1000.0, 0.4f).duplicate().order(ByteOrder.LITTLE_ENDIAN)
        while (in1.hasRemaining()) p.queueInput(in1)
        p.queueEndOfStream()
        while (!p.isEnded) { val o = p.output; if (!o.hasRemaining()) continue; o.position(o.limit()) }
        p.flush()
        // Reconfigure to 44100->48k
        p.setConfiguration(DspConfiguration(processed = false, outputRate = 1))
        val fmt2 = p.configure(AudioProcessor.AudioFormat(44100, 2, C.ENCODING_PCM_16BIT))
        assertEquals(48000, fmt2.sampleRate)
        val in2 = PcmFixtures.sine(441, 2, 44100, 1000.0, 0.4f).duplicate().order(ByteOrder.LITTLE_ENDIAN)
        while (in2.hasRemaining()) p.queueInput(in2)
        p.queueEndOfStream()
        var frames = 0
        for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) { if (p.isEnded) break; continue }; frames += o.remaining() / 4; o.position(o.limit()) }
        assertTrue(p.isEnded)
        assertTrue("expected output frames > 0 got $frames", frames > 0)
    }
}
