package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Minimal harness around the real [AMusicDspProcessor].
 * Exercises the actual Media3 AudioProcessor contract.
 */
class DspProcessorHarness(
    val processor: AMusicDspProcessor = AMusicDspProcessor(),
) {
    data class Result(
        val output: ByteBuffer,
        val outputFormat: AudioProcessor.AudioFormat,
        val inputFrames: Int,
        val outputFrames: Int,
    )

    fun configure(
        sampleRate: Int,
        channels: Int,
        encoding: Int = C.ENCODING_PCM_16BIT,
        config: DspConfiguration = DspConfiguration(),
        replayGainLinear: Float = 1f,
        transitionGain: Float = 1f,
    ): AudioProcessor.AudioFormat {
        processor.setConfiguration(config)
        processor.replayGainLinear = replayGainLinear
        processor.transitionGain = transitionGain
        return processor.configure(AudioProcessor.AudioFormat(sampleRate, channels, encoding))
    }

    fun process(
        input: ByteBuffer,
        sampleRate: Int,
        channels: Int,
        encoding: Int = C.ENCODING_PCM_16BIT,
        config: DspConfiguration = DspConfiguration(),
        replayGainLinear: Float = 1f,
        transitionGain: Float = 1f,
        chunkFrames: Int? = null,
        signalEndOfStream: Boolean = false,
        drainLimit: Int = 128,
    ): Result {
        val outFormat = configure(sampleRate, channels, encoding, config, replayGainLinear, transitionGain)
        val bps = PcmFixtures.bytesPerSample(encoding)
        val frameBytes = bps * channels
        val srcBuf = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val inputFrames = srcBuf.remaining() / frameBytes
        val chunks = mutableListOf<ByteBuffer>()

        fun drain() {
            var i = 0
            while (i < drainLimit) {
                val out = processor.output
                if (!out.hasRemaining()) break
                val copy = ByteBuffer.allocateDirect(out.remaining()).order(ByteOrder.LITTLE_ENDIAN)
                copy.put(out)
                copy.flip()
                chunks.add(copy)
                i++
            }
        }

        if (chunkFrames == null || chunkFrames <= 0) {
            feedAll(srcBuf)
            drain()
        } else {
            val chunkBytes = chunkFrames * frameBytes
            while (srcBuf.hasRemaining()) {
                val size = minOf(chunkBytes, srcBuf.remaining())
                val slice = srcBuf.slice().order(ByteOrder.LITTLE_ENDIAN)
                slice.limit(size)
                val chunk = ByteBuffer.allocateDirect(size).order(ByteOrder.LITTLE_ENDIAN)
                chunk.put(slice)
                chunk.flip()
                srcBuf.position(srcBuf.position() + size)
                feedAll(chunk)
                drain()
            }
        }
        if (signalEndOfStream) {
            processor.queueEndOfStream()
            var i = 0
            while (i < drainLimit && !processor.isEnded) {
                drain()
                val out = processor.output
                if (!out.hasRemaining()) {
                    // Some processors need another poll; avoid tight spin.
                    i++
                    continue
                }
                i++
            }
            drain()
        }

        val output = PcmMeasurements.concatenate(chunks)
        val outEncoding = if (outFormat.encoding == C.ENCODING_INVALID) encoding else outFormat.encoding
        val outChannels = if (outFormat.channelCount <= 0) channels else outFormat.channelCount
        val actualOutFrameBytes = PcmFixtures.bytesPerSample(outEncoding) * outChannels
        val outputFrames = if (actualOutFrameBytes == 0) 0 else output.remaining() / actualOutFrameBytes
        return Result(output, outFormat, inputFrames, outputFrames)
    }

    private fun feedAll(buf: ByteBuffer) {
        val b = buf.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        // queueInput expects direct buffer in normal use; ensure direct.
        val direct = if (b.isDirect) b else {
            val d = ByteBuffer.allocateDirect(b.remaining()).order(ByteOrder.LITTLE_ENDIAN); d.put(b); d.flip(); d
        }
        while (direct.hasRemaining()) {
            processor.queueInput(direct)
            // BaseAudioProcessor may consume fully; guard against infinite loop
            if (direct.hasRemaining()) {
                // shouldn't happen for BaseAudioProcessor, but avoid hang
                val copy = ByteBuffer.allocateDirect(direct.remaining()).order(ByteOrder.LITTLE_ENDIAN)
                copy.put(direct); copy.flip(); processor.queueInput(copy); break
            }
        }
    }

    fun flush() = processor.flush()
    fun reset() = processor.reset()
}
