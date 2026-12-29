package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Minimal production smoke test for AMusicDspProcessor.
 * Uses real processor + Media3 AudioProcessor contract.
 */
class DspSmokeTest {
    @Test
    fun smoke_configure_queue_drain_eos_ends() {
        val processor = AMusicDspProcessor()
        val config = DspConfiguration() // neutral/default
        processor.setConfiguration(config)
        processor.replayGainLinear = 1f
        processor.transitionGain = 1f

        val sampleRate = 48000
        val channels = 2
        val encoding = C.ENCODING_PCM_16BIT
        val inputFormat = AudioProcessor.AudioFormat(sampleRate, channels, encoding)
        val outFormat = processor.configure(inputFormat)
        assertTrue("Processor should be active for supported PCM", processor.isActive)

        val frames = 480 // 10ms
        val input = PcmFixtures.sine(frames, channels, sampleRate, 440.0, 0.2f, encoding)
        val inBuf = PcmFixtures.fromBytes(PcmFixtures.toBytes(input)).order(ByteOrder.LITTLE_ENDIAN)

        var outBytes = 0
        var drainIters = 0
        fun drain(max: Int = 64) {
            var i = 0
            while (i < max) {
                val out = processor.output
                if (!out.hasRemaining()) break
                outBytes += out.remaining()
                // consume
                out.position(out.limit())
                drainIters++
                i++
            }
        }

        // queue input (may need loop)
        var safety = 0
        while (inBuf.hasRemaining() && safety < 16) {
            processor.queueInput(inBuf)
            drain()
            safety++
        }
        drain()

        processor.queueEndOfStream()
        // drain until ended
        var eosIters = 0
        while (!processor.isEnded && eosIters < 256) {
            drain()
            eosIters++
        }

        val outEncoding = if (outFormat.encoding == C.ENCODING_INVALID) encoding else outFormat.encoding
        val outChannels = if (outFormat.channelCount <= 0) channels else outFormat.channelCount
        val frameBytes = PcmFixtures.bytesPerSample(outEncoding) * outChannels
        val outFrames = if (frameBytes == 0) 0 else outBytes / frameBytes

        System.out.println(
            "DspSmokeTest inputFrames=$frames inputBytes=${frames * channels * 2} outputFrames=$outFrames outputBytes=$outBytes drainIters=$drainIters eosIters=$eosIters ended=${processor.isEnded}"
        )
        assertTrue("Should produce output frames", outFrames > 0)
        assertTrue("Should end after EOS drain", processor.isEnded)
        assertEquals("Neutral path should preserve frame count (no resample/lookahead)", frames.toLong(), outFrames.toLong())
        assertTrue("Drain iterations bounded", eosIters < 256)
    }
}
