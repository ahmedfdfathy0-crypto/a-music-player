package com.a.musicplayer.audio

import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sin

/** Deterministic PCM fixtures for DSP regression tests. No I/O, no randomness at runtime. */
object PcmFixtures {
    const val PCM16: Int = 2 // C.ENCODING_PCM_16BIT
    const val PCM_FLOAT: Int = 4 // C.ENCODING_PCM_FLOAT

    fun bytesPerSample(encoding: Int): Int = if (encoding == PCM_FLOAT) 4 else 2

    fun silence(frames: Int, channels: Int, encoding: Int = PCM16): ByteBuffer =
        buffer(frames, channels, encoding) { _, _ -> 0f }

    fun sine(
        frames: Int,
        channels: Int,
        sampleRate: Int,
        freqHz: Double,
        amplitude: Float = 0.5f,
        encoding: Int = PCM16,
        phase: Double = 0.0,
    ): ByteBuffer = buffer(frames, channels, encoding) { frame, _ ->
        (amplitude * sin(2.0 * PI * freqHz * frame / sampleRate + phase)).toFloat()
    }

    fun stereoSine(
        frames: Int,
        sampleRate: Int,
        freqHz: Double,
        leftAmp: Float,
        rightAmp: Float,
        rightPhase: Double = 0.0,
        encoding: Int = PCM16,
    ): ByteBuffer = buffer(frames, 2, encoding) { frame, ch ->
        val a = if (ch == 0) leftAmp else rightAmp
        val p = if (ch == 0) 0.0 else rightPhase
        (a * sin(2.0 * PI * freqHz * frame / sampleRate + p)).toFloat()
    }

    fun impulse(frames: Int, channels: Int, encoding: Int = PCM16, amplitude: Float = 0.9f): ByteBuffer =
        buffer(frames, channels, encoding) { frame, _ -> if (frame == 0) amplitude else 0f }

    fun impulseAt(
        frames: Int,
        channels: Int,
        frameIndex: Int,
        amplitude: Float = 0.9f,
        encoding: Int = PCM16,
    ): ByteBuffer = buffer(frames, channels, encoding) { frame, _ ->
        if (frame == frameIndex) amplitude else 0f
    }

    fun dc(frames: Int, channels: Int, value: Float, encoding: Int = PCM16): ByteBuffer =
        buffer(frames, channels, encoding) { _, _ -> value }

    fun alternatingFullScale(frames: Int, channels: Int): ByteBuffer =
        buffer(frames, channels, PCM16) { frame, _ -> if (frame % 2 == 0) 1.0f else -1.0f }

    /** Deterministic "random" in [-amp, amp] (LCG) so tests are reproducible. */
    fun seededNoise(frames: Int, channels: Int, seed: Long = 123456789L, amp: Float = 0.4f, encoding: Int = PCM16): ByteBuffer {
        var state = seed
        return buffer(frames, channels, encoding) { _, _ ->
            state = (state * 6364136223846793005L + 1442695040888963407L)
            val v = ((state ushr 11) and 0xFFFF).toInt() / 32768f - 1f // [-1,1)
            v * amp
        }
    }

    fun buffer(frames: Int, channels: Int, encoding: Int = PCM16, sample: (frame: Int, ch: Int) -> Float): ByteBuffer {
        val bps = bytesPerSample(encoding)
        val bb = ByteBuffer.allocateDirect(frames * channels * bps).order(ByteOrder.LITTLE_ENDIAN)
        for (frame in 0 until frames) {
            for (ch in 0 until channels) {
                val v = sample(frame, ch)
                if (encoding == PCM_FLOAT) bb.putFloat(v.coerceIn(-1f, 1f))
                else bb.putShort(toPcm16(v))
            }
        }
        bb.flip()
        return bb
    }

    fun toPcm16(value: Float): Short {
        val clamped = value.coerceIn(-1f, 1f)
        return (clamped * 32767f).roundToInt().coerceIn(-32768, 32767).toShort()
    }

    fun toBytes(buffer: ByteBuffer): ByteArray {
        val dup = buffer.duplicate()
        val out = ByteArray(dup.remaining())
        dup.get(out)
        return out
    }

    fun fromBytes(bytes: ByteArray): ByteBuffer {
        val bb = ByteBuffer.allocateDirect(bytes.size).order(ByteOrder.LITTLE_ENDIAN)
        bb.put(bytes)
        bb.flip()
        return bb
    }
}
