package com.a.musicplayer

import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Cuts a section out of a track. AAC-in-MP4 is remuxed without re-encoding
 * (fast, no quality loss); everything else is decoded and written as 16-bit
 * WAV so any format the player supports can be exported.
 */
object TrimExporter {
    fun export(context: Context, uri: Uri, startMs: Long, endMs: Long, format: String): String {
        val directory = File(context.filesDir, "exports").apply { mkdirs() }
        val stamp = System.currentTimeMillis()
        val startUs = startMs.coerceAtLeast(0) * 1000
        val endUs = endMs.coerceAtLeast(startMs + 100) * 1000
        if (format == "m4a") {
            val target = File(directory, "clip_$stamp.m4a")
            try {
                if (remuxAac(context, uri, startUs, endUs, target)) return target.absolutePath
            } catch (_: Exception) {
            }
            target.delete()
        }
        val target = File(directory, "clip_$stamp.wav")
        exportWav(context, uri, startUs, endUs, target)
        return target.absolutePath
    }

    private fun openExtractor(context: Context, uri: Uri): Pair<MediaExtractor, Int>? {
        val extractor = MediaExtractor()
        extractor.setDataSource(context, uri, null)
        for (i in 0 until extractor.trackCount) {
            val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("audio/")) {
                extractor.selectTrack(i)
                return extractor to i
            }
        }
        extractor.release()
        return null
    }

    private fun remuxAac(
        context: Context,
        uri: Uri,
        startUs: Long,
        endUs: Long,
        target: File,
    ): Boolean {
        val (extractor, trackIndex) = openExtractor(context, uri) ?: return false
        var muxer: MediaMuxer? = null
        try {
            val format = extractor.getTrackFormat(trackIndex)
            if (format.getString(MediaFormat.KEY_MIME) != MediaFormat.MIMETYPE_AUDIO_AAC) return false
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            muxer = MediaMuxer(target.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val outTrack = muxer.addTrack(format)
            muxer.start()
            val buffer = ByteBuffer.allocateDirect(1 shl 20)
            val info = MediaCodec.BufferInfo()
            var wrote = false
            while (true) {
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) break
                val time = extractor.sampleTime
                if (time >= endUs) break
                if (time >= startUs) {
                    info.set(0, size, time - startUs, extractor.sampleFlags)
                    muxer.writeSampleData(outTrack, buffer, info)
                    wrote = true
                }
                extractor.advance()
            }
            muxer.stop()
            return wrote
        } finally {
            try {
                muxer?.release()
            } catch (_: Exception) {
            }
            extractor.release()
        }
    }

    private fun exportWav(
        context: Context,
        uri: Uri,
        startUs: Long,
        endUs: Long,
        target: File,
    ) {
        val (extractor, trackIndex) = openExtractor(context, uri)
            ?: throw IllegalStateException("No audio track in this file.")
        var codec: MediaCodec? = null
        val output = RandomAccessFile(target, "rw")
        try {
            output.setLength(0)
            output.write(ByteArray(44))
            val inputFormat = extractor.getTrackFormat(trackIndex)
            val mime = inputFormat.getString(MediaFormat.KEY_MIME)
                ?: throw IllegalStateException("Unknown audio format.")
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            val decoder = MediaCodec.createDecoderByType(mime)
            codec = decoder
            decoder.configure(inputFormat, null, null, 0)
            decoder.start()
            val info = MediaCodec.BufferInfo()
            var sampleRate = inputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var channels = inputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceIn(1, 2)
            var encoding = if (inputFormat.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                inputFormat.getInteger(MediaFormat.KEY_PCM_ENCODING)
            } else {
                AudioFormat.ENCODING_PCM_16BIT
            }
            var dataBytes = 0L
            var inputDone = false
            var outputDone = false
            while (!outputDone) {
                if (!inputDone) {
                    val inIndex = decoder.dequeueInputBuffer(10_000)
                    if (inIndex >= 0) {
                        val input = decoder.getInputBuffer(inIndex)
                            ?: throw IllegalStateException("Decoder input buffer missing.")
                        val size = extractor.readSampleData(input, 0)
                        if (size < 0) {
                            decoder.queueInputBuffer(
                                inIndex, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                            )
                            inputDone = true
                        } else {
                            decoder.queueInputBuffer(inIndex, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
                when (val outIndex = decoder.dequeueOutputBuffer(info, 10_000)) {
                    MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val outFormat = decoder.outputFormat
                        sampleRate = outFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        channels = outFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceIn(1, 2)
                        if (outFormat.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                            encoding = outFormat.getInteger(MediaFormat.KEY_PCM_ENCODING)
                        }
                    }
                    MediaCodec.INFO_TRY_AGAIN_LATER -> Unit
                    else -> if (outIndex >= 0) {
                        val buffer = decoder.getOutputBuffer(outIndex)
                        if (buffer != null && info.size > 0 &&
                            info.presentationTimeUs in startUs..endUs
                        ) {
                            buffer.position(info.offset)
                            buffer.limit(info.offset + info.size)
                            val chunk = ByteArray(info.size)
                            buffer.get(chunk)
                            if (encoding == AudioFormat.ENCODING_PCM_FLOAT) {
                                val floats = ByteBuffer.wrap(chunk)
                                    .order(ByteOrder.LITTLE_ENDIAN)
                                    .asFloatBuffer()
                                val pcm = ByteBuffer.allocate(floats.remaining() * 2)
                                    .order(ByteOrder.LITTLE_ENDIAN)
                                while (floats.hasRemaining()) {
                                    val value = floats.get().coerceIn(-1f, 1f)
                                    pcm.putShort((value * 32767f).toInt().toShort())
                                }
                                output.write(pcm.array())
                                dataBytes += pcm.capacity()
                            } else {
                                output.write(chunk)
                                dataBytes += chunk.size
                            }
                        }
                        decoder.releaseOutputBuffer(outIndex, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                            outputDone = true
                        }
                    }
                }
            }
            output.seek(0)
            output.write(wavHeader(dataBytes, sampleRate, channels))
        } finally {
            try {
                codec?.stop()
                codec?.release()
            } catch (_: Exception) {
            }
            extractor.release()
            output.close()
        }
    }

    private fun wavHeader(dataBytes: Long, sampleRate: Int, channels: Int): ByteArray {
        val blockAlign = channels * 2
        val buffer = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        buffer.put("RIFF".toByteArray(Charsets.US_ASCII))
        buffer.putInt((36 + dataBytes).toInt())
        buffer.put("WAVE".toByteArray(Charsets.US_ASCII))
        buffer.put("fmt ".toByteArray(Charsets.US_ASCII))
        buffer.putInt(16)
        buffer.putShort(1.toShort())
        buffer.putShort(channels.toShort())
        buffer.putInt(sampleRate)
        buffer.putInt(sampleRate * blockAlign)
        buffer.putShort(blockAlign.toShort())
        buffer.putShort(16.toShort())
        buffer.put("data".toByteArray(Charsets.US_ASCII))
        buffer.putInt(dataBytes.toInt())
        return buffer.array()
    }
}
