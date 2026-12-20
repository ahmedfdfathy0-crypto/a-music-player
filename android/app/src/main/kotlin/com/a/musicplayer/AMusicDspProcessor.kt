package com.a.musicplayer

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.common.util.UnstableApi
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tanh

/** Immutable real-time controls: updated from the UI, read on the audio thread. */
data class DspConfiguration(
    val processed: Boolean = false,
    val mode: String = "airpods",
    val bass: Float = 0f,
    val clarity: Float = 0.35f,
    val spatial: Boolean = false,
    val orbitSpeed: Float = 1f,
    val orbitDepth: Float = 0.6f,
    val orbitDirection: Int = 1,
)

/**
 * Interleaved PCM processor injected into Media3's DefaultAudioSink.
 *
 * Bass and 8D are independent: either, both or neither can run. The bass
 * stage is a low-band extractor with mud compensation and a presence lift so
 * the low end grows without swallowing vocals; the 8D stage orbits the stereo
 * image with interaural time/level cues and a short room reflection.
 */
@OptIn(UnstableApi::class)
@UnstableApi
class AMusicDspProcessor : BaseAudioProcessor() {
    @Volatile
    var configuration: DspConfiguration = DspConfiguration()
        private set

    fun setConfiguration(value: DspConfiguration) {
        configuration = value.copy(
            bass = value.bass.coerceIn(0f, 1f),
            clarity = value.clarity.coerceIn(0f, 1f),
            mode = if (value.mode == "speaker") "speaker" else "airpods",
            orbitSpeed = value.orbitSpeed.coerceIn(0.25f, 3f),
            orbitDepth = value.orbitDepth.coerceIn(0f, 1f),
            orbitDirection = if (value.orbitDirection < 0) -1 else 1,
        )
    }

    private var sampleRate = 0
    private var channelCount = 0
    private var encoding = C.ENCODING_INVALID
    private var activeConfiguration: DspConfiguration? = null
    private val frameResult = FloatArray(2)
    private var wetMix = 0f
    private var presenceLeft = PeakingEq()
    private var presenceRight = PeakingEq()
    private var bassLowLeft = 0f
    private var bassLowRight = 0f
    private var mudLowLeft = 0f
    private var mudLowRight = 0f
    private var dcLowLeft = 0f
    private var dcLowRight = 0f
    private var bassAlpha = 0f
    private var mudAlpha = 0f
    private var dcAlpha = 0f
    private var bassAmount = 0f
    private var mudAmount = 0f
    private var orbitPhase = 0.0
    private var orbitStep = 0.0
    private var panWidth = 0f
    private var itdScale = 0f
    private var roomMix = 0f
    private var itdLeft = FloatArray(8)
    private var itdRight = FloatArray(8)
    private var itdIndex = 0
    private var roomLeft = FloatArray(8)
    private var roomRight = FloatArray(8)
    private var roomIndex = 0
    private var roomDelay = 0
    private var limiterGain = 1f
    private var limiterAttack = 0f
    private var limiterRelease = 0f

    override fun onConfigure(inputAudioFormat: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
        if (inputAudioFormat.encoding != C.ENCODING_PCM_16BIT &&
            inputAudioFormat.encoding != C.ENCODING_PCM_FLOAT
        ) return AudioProcessor.AudioFormat.NOT_SET
        if (inputAudioFormat.sampleRate <= 0 || inputAudioFormat.channelCount !in 1..2) {
            return AudioProcessor.AudioFormat.NOT_SET
        }
        sampleRate = inputAudioFormat.sampleRate
        channelCount = inputAudioFormat.channelCount
        encoding = inputAudioFormat.encoding
        bassAlpha = (1.0 - exp(-2.0 * PI * 105.0 / sampleRate)).toFloat()
        mudAlpha = (1.0 - exp(-2.0 * PI * 260.0 / sampleRate)).toFloat()
        dcAlpha = (1.0 - exp(-2.0 * PI * 24.0 / sampleRate)).toFloat()
        limiterAttack = (1.0 - exp(-1.0 / (sampleRate * 0.0015))).toFloat()
        limiterRelease = (1.0 - exp(-1.0 / (sampleRate * 0.085))).toFloat()
        val maxItd = max(4, ceil(sampleRate * 0.002).toInt() + 4)
        itdLeft = FloatArray(maxItd)
        itdRight = FloatArray(maxItd)
        roomDelay = max(1, (sampleRate * 0.031).toInt())
        roomLeft = FloatArray(roomDelay + 2)
        roomRight = FloatArray(roomDelay + 2)
        // New sample rate invalidates the filter coefficients.
        activeConfiguration = null
        return inputAudioFormat
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        val config = configuration
        val bytes = inputBuffer.remaining()
        val output = replaceOutputBuffer(bytes).order(ByteOrder.LITTLE_ENDIAN)
        if (bytes == 0) {
            output.flip()
            return
        }
        if (!config.processed && wetMix <= 0f) {
            output.put(inputBuffer)
            output.flip()
            return
        }
        updateForConfiguration(config)
        val src = inputBuffer.order(ByteOrder.LITTLE_ENDIAN)
        when (encoding) {
            C.ENCODING_PCM_16BIT -> while (src.remaining() >= channelCount * 2) {
                val left = src.short / 32768f
                val right = if (channelCount == 2) src.short / 32768f else left
                processFrame(left, right, config)
                val mix = advanceWetMix(config.processed)
                output.putShort(toPcm16(left + (frameResult[0] - left) * mix))
                if (channelCount == 2) output.putShort(toPcm16(right + (frameResult[1] - right) * mix))
            }
            C.ENCODING_PCM_FLOAT -> while (src.remaining() >= channelCount * 4) {
                val left = src.float
                val right = if (channelCount == 2) src.float else left
                processFrame(left, right, config)
                val mix = advanceWetMix(config.processed)
                output.putFloat((left + (frameResult[0] - left) * mix).coerceIn(-1f, 1f))
                if (channelCount == 2) output.putFloat((right + (frameResult[1] - right) * mix).coerceIn(-1f, 1f))
            }
        }
        output.flip()
    }

    private fun updateForConfiguration(config: DspConfiguration) {
        if (config == activeConfiguration) return
        // Presence lift grows a little with bass so added lows keep vocals clear.
        val presenceDb = config.clarity * 4.0 + config.bass * 1.5
        presenceLeft.configure(sampleRate, 3200.0, 0.8, presenceDb)
        presenceRight.configure(sampleRate, 3200.0, 0.8, presenceDb)
        bassAmount = config.bass * 1.2f
        mudAmount = config.clarity * 0.13f + config.bass * 0.06f
        val depth = config.orbitDepth
        panWidth = 0.18f + 0.42f * depth
        itdScale = 0.0004f + 0.0006f * depth
        roomMix = (if (config.mode == "speaker") 0.03f else 0.055f) * depth
        activeConfiguration = config
    }

    private fun advanceWetMix(enabled: Boolean): Float {
        val step = 1f / max(1f, sampleRate * 0.008f)
        wetMix = if (enabled) minOf(1f, wetMix + step) else max(0f, wetMix - step)
        return wetMix
    }

    private fun processFrame(leftIn: Float, rightIn: Float, config: DspConfiguration) {
        var left = leftIn
        var right = if (channelCount == 2) rightIn else leftIn

        // Bass: add a 105 Hz low band on top of the dry signal.
        bassLowLeft += bassAlpha * (leftIn - bassLowLeft)
        left += bassLowLeft * bassAmount
        if (channelCount == 2) {
            bassLowRight += bassAlpha * (rightIn - bassLowRight)
            right += bassLowRight * bassAmount
        }

        // Rumble/DC guard keeps boosted lows from pulling the mix down.
        dcLowLeft += dcAlpha * (left - dcLowLeft)
        left -= dcLowLeft
        if (channelCount == 2) {
            dcLowRight += dcAlpha * (right - dcLowRight)
            right -= dcLowRight
        }

        left = presenceLeft.process(left)
        mudLowLeft += mudAlpha * (left - mudLowLeft)
        left -= mudLowLeft * mudAmount
        if (channelCount == 2) {
            right = presenceRight.process(right)
            mudLowRight += mudAlpha * (right - mudLowRight)
            right -= mudLowRight * mudAmount
        }

        if (channelCount == 2 && config.spatial) {
            val pan = sin(orbitPhase).toFloat() * panWidth
            orbitStep = 2.0 * PI * 0.085 * config.orbitSpeed / sampleRate * config.orbitDirection
            orbitPhase += orbitStep
            if (orbitPhase >= 2.0 * PI) orbitPhase -= 2.0 * PI
            else if (orbitPhase < 0.0) orbitPhase += 2.0 * PI
            val itd = abs(pan) * sampleRate * itdScale
            left = fractionalDelay(itdLeft, left, if (pan > 0f) itd else 0f)
            right = fractionalDelay(itdRight, right, if (pan < 0f) itd else 0f)
            itdIndex = (itdIndex + 1) % itdLeft.size
            val angle = (pan + 1f) * (PI.toFloat() / 4f)
            left *= (sqrt(2.0) * cos(angle.toDouble())).toFloat()
            right *= (sqrt(2.0) * sin(angle.toDouble())).toFloat()
            val echoL = roomLeft[(roomIndex - roomDelay + roomLeft.size) % roomLeft.size]
            val echoR = roomRight[(roomIndex - roomDelay + roomRight.size) % roomRight.size]
            roomLeft[roomIndex] = left + echoL * 0.20f
            roomRight[roomIndex] = right + echoR * 0.20f
            left += echoL * roomMix
            right += echoR * roomMix
            roomIndex = (roomIndex + 1) % roomLeft.size
        }

        // Stereo-linked peak reduction keeps the image centered; tanh supplies a soft clip knee.
        val peak = max(abs(left), abs(right))
        val targetGain = if (peak > 0.88f) 0.88f / peak else 1f
        val smoothing = if (targetGain < limiterGain) limiterAttack else limiterRelease
        limiterGain += smoothing * (targetGain - limiterGain)
        frameResult[0] = softClip(left * limiterGain)
        frameResult[1] = if (channelCount == 2) softClip(right * limiterGain) else frameResult[0]
    }

    private fun fractionalDelay(buffer: FloatArray, value: Float, delaySamples: Float): Float {
        if (delaySamples < 0.5f) {
            buffer[itdIndex] = value
            return value
        }
        val capacity = buffer.size
        var read = itdIndex - delaySamples
        while (read < 0.0f) read += capacity
        val floored = floor(read.toDouble())
        val i0 = floored.toInt() % capacity
        val i1 = (i0 + 1) % capacity
        val fraction = read - floored.toFloat()
        val delayed = buffer[i0] * (1f - fraction) + buffer[i1] * fraction
        buffer[itdIndex] = value
        return delayed
    }

    private fun softClip(value: Float): Float {
        val magnitude = abs(value)
        if (magnitude <= 0.84f) return value
        val compressed = 0.84f + 0.16f * tanh((magnitude - 0.84f) / 0.16f)
        return if (value < 0f) -compressed else compressed
    }

    private fun toPcm16(value: Float): Short =
        (value.coerceIn(-1f, 1f) * 32767f).roundToInt().coerceIn(-32768, 32767).toShort()

    override fun onFlush() {
        bassLowLeft = 0f
        bassLowRight = 0f
        mudLowLeft = 0f
        mudLowRight = 0f
        dcLowLeft = 0f
        dcLowRight = 0f
        orbitPhase = 0.0
        itdLeft.fill(0f)
        itdRight.fill(0f)
        roomLeft.fill(0f)
        roomRight.fill(0f)
        itdIndex = 0
        roomIndex = 0
        limiterGain = 1f
        wetMix = if (configuration.processed) 1f else 0f
        presenceLeft.reset()
        presenceRight.reset()
        activeConfiguration = null
    }

    private class PeakingEq {
        private var b0 = 1.0
        private var b1 = 0.0
        private var b2 = 0.0
        private var a1 = 0.0
        private var a2 = 0.0
        private var z1 = 0.0
        private var z2 = 0.0

        fun configure(rate: Int, frequency: Double, q: Double, gainDb: Double) {
            if (gainDb == 0.0 || rate <= 0) {
                b0 = 1.0; b1 = 0.0; b2 = 0.0; a1 = 0.0; a2 = 0.0
                return
            }
            val omega = 2.0 * PI * frequency / rate
            val alpha = sin(omega) / (2.0 * q)
            val a = 10.0.pow(gainDb / 40.0)
            val a0 = 1.0 + alpha / a
            b0 = (1.0 + alpha * a) / a0
            b1 = (-2.0 * cos(omega)) / a0
            b2 = (1.0 - alpha * a) / a0
            a1 = (-2.0 * cos(omega)) / a0
            a2 = (1.0 - alpha / a) / a0
            z1 = 0.0; z2 = 0.0
        }

        fun process(input: Float): Float {
            val x = input.toDouble()
            val output = b0 * x + z1
            z1 = b1 * x - a1 * output + z2
            z2 = b2 * x - a2 * output
            return output.toFloat()
        }

        fun reset() { z1 = 0.0; z2 = 0.0 }
    }
}
