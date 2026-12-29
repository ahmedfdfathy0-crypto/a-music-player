package com.a.musicplayer.audio

import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/** Independent measurement helpers (do not reuse production limiter/detector). */
object PcmMeasurements {
    data class Stats(
        val frameCount: Int,
        val channels: Int,
        val peakAbs: Float,
        val peakPos: Float,
        val peakNeg: Float,
        val rms: Float,
        val mean: Float,
        val nanCount: Int,
        val infCount: Int,
        val perChannelPeakAbs: FloatArray,
        val perChannelRms: FloatArray,
    )

    fun decode(buffer: ByteBuffer, channels: Int, encoding: Int): FloatArray {
        val dup = buffer.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val bps = PcmFixtures.bytesPerSample(encoding)
        val frames = dup.remaining() / (bps * channels)
        val out = FloatArray(frames * channels)
        for (i in 0 until frames * channels) {
            out[i] = if (encoding == PcmFixtures.PCM_FLOAT) dup.float else dup.short / 32768f
        }
        return out
    }

    fun stats(buffer: ByteBuffer, channels: Int, encoding: Int): Stats {
        val samples = decode(buffer, channels, encoding)
        val frames = if (channels == 0) 0 else samples.size / channels
        var peakAbs = 0f
        var peakPos = Float.NEGATIVE_INFINITY
        var peakNeg = Float.POSITIVE_INFINITY
        var sum = 0.0
        var sumSq = 0.0
        var nan = 0
        var inf = 0
        val chPeak = FloatArray(channels)
        val chSumSq = DoubleArray(channels)
        for (i in samples.indices) {
            val v = samples[i]
            if (v.isNaN()) { nan++; continue }
            if (v.isInfinite()) { inf++; continue }
            val a = abs(v)
            if (a > peakAbs) peakAbs = a
            if (v > peakPos) peakPos = v
            if (v < peakNeg) peakNeg = v
            sum += v
            sumSq += (v * v).toDouble()
            val ch = i % channels
            if (a > chPeak[ch]) chPeak[ch] = a
            chSumSq[ch] += (v * v).toDouble()
        }
        val count = max(1, samples.size - nan - inf)
        val chRms = FloatArray(channels) { c ->
            val n = max(1, frames)
            sqrt(chSumSq[c] / n).toFloat()
        }
        return Stats(
            frameCount = frames,
            channels = channels,
            peakAbs = peakAbs,
            peakPos = if (peakPos.isFinite()) peakPos else 0f,
            peakNeg = if (peakNeg.isFinite()) peakNeg else 0f,
            rms = sqrt(sumSq / count).toFloat(),
            mean = (sum / count).toFloat(),
            nanCount = nan,
            infCount = inf,
            perChannelPeakAbs = chPeak,
            perChannelRms = chRms,
        )
    }

    fun concatenate(chunks: List<ByteBuffer>): ByteBuffer {
        val total = chunks.sumOf { it.remaining() }
        val out = ByteBuffer.allocateDirect(max(1, total)).order(ByteOrder.LITTLE_ENDIAN)
        for (chunk in chunks) out.put(chunk.duplicate())
        out.flip()
        return out
    }

    fun firstNonSilentFrame(buffer: ByteBuffer, channels: Int, encoding: Int, threshold: Float = 0.0001f): Int {
        val s = decode(buffer, channels, encoding)
        val frames = if (channels == 0) 0 else s.size / channels
        for (f in 0 until frames) {
            var loud = false
            for (c in 0 until channels) if (abs(s[f * channels + c]) > threshold) { loud = true; break }
            if (loud) return f
        }
        return -1
    }

    fun lastNonSilentFrame(buffer: ByteBuffer, channels: Int, encoding: Int, threshold: Float = 0.0001f): Int {
        val s = decode(buffer, channels, encoding)
        val frames = if (channels == 0) 0 else s.size / channels
        for (f in frames - 1 downTo 0) {
            var loud = false
            for (c in 0 until channels) if (abs(s[f * channels + c]) > threshold) { loud = true; break }
            if (loud) return f
        }
        return -1
    }

    fun perChannelFirstNonSilent(samples: FloatArray, channels: Int, threshold: Float = 0.0001f): IntArray {
        val frames = if (channels == 0) 0 else samples.size / channels
        return IntArray(channels) { ch ->
            var found = -1
            for (f in 0 until frames) {
                if (abs(samples[f * channels + ch]) > threshold) { found = f; break }
            }
            found
        }
    }

    fun perChannelLastNonSilent(samples: FloatArray, channels: Int, threshold: Float = 0.0001f): IntArray {
        val frames = if (channels == 0) 0 else samples.size / channels
        return IntArray(channels) { ch ->
            var found = -1
            for (f in frames - 1 downTo 0) {
                if (abs(samples[f * channels + ch]) > threshold) { found = f; break }
            }
            found
        }
    }

    fun maxAbsDifference(a: FloatArray, b: FloatArray): Float {
        val n = min(a.size, b.size)
        var m = 0f
        for (i in 0 until n) {
            val d = abs(a[i] - b[i])
            if (d > m) m = d
        }
        // length mismatch counts as difference at missing tail
        if (a.size != b.size) {
            val longer = if (a.size > b.size) a else b
            for (i in n until longer.size) {
                val d = abs(longer[i])
                if (d > m) m = d
            }
        }
        return m
    }

    fun rmsDifference(a: FloatArray, b: FloatArray): Float {
        val n = max(a.size, b.size)
        if (n == 0) return 0f
        var sum = 0.0
        for (i in 0 until n) {
            val av = if (i < a.size) a[i] else 0f
            val bv = if (i < b.size) b[i] else 0f
            val d = (av - bv).toDouble()
            sum += d * d
        }
        return sqrt(sum / n).toFloat()
    }

    fun tailEnergy(samples: FloatArray, channels: Int, fromFrame: Int): Float {
        val frames = if (channels == 0) 0 else samples.size / channels
        if (fromFrame >= frames) return 0f
        var sum = 0.0
        for (f in max(0, fromFrame) until frames) {
            for (c in 0 until channels) {
                val v = samples[f * channels + c].toDouble()
                sum += v * v
            }
        }
        return sqrt(sum).toFloat()
    }
}
