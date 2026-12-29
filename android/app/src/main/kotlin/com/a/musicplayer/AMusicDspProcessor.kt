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
import kotlin.math.min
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
    val eqEnabled: Boolean = false,
    val eqGains: List<Float> = List(10) { 0f },
    val eqPreamp: Float = 0f,
    val resample96k: Boolean = false,
    val upmix71: Boolean = false,
    val bassMono: Boolean = false,
    val stereoWidth: Float = 1f,
    val karaoke: Boolean = false,
    val karaokeAmount: Float = 0.8f,
    val subBass: Float = 0f,
    val noiseGate: Float = 0f,
    val denoise: Float = 0f,
    val crossfeed: Float = 0f,
    val nightMode: Boolean = false,
    val bassFrequency: Float = 105f,
    val bassHarmonics: Float = 0f,
    val balance: Float = 0f,
    /** Output sample-rate mode: 0 native, 1 = 48 kHz, 2 = 96 kHz. */
    val outputRate: Int = 0,
    /** Master output gain in dB (-12..+6), applied before the limiter. */
    val masterGainDb: Float = 0f,
    /** 1 ms lookahead true-peak limiter instead of the instant limiter. */
    val lookaheadLimiter: Boolean = false,
    /** Resampler quality: 0 eco (16 taps), 1 balanced (32), 2 studio (64). */
    val engineQuality: Int = 1,
)

/**
 * Interleaved PCM processor injected into Media3's DefaultAudioSink.
 *
 * Chain: bass -> rumble guard -> clarity -> 8D orbit -> 10-band EQ ->
 * limiter, then optional polyphase resampling to 96 kHz and an optional
 * stereo-to-7.1 matrix upmix. Bass, 8D and EQ are independent and can run
 * together; resampling and upmix change the output format and therefore take
 * effect when the audio pipeline is (re)configured.
 */
@OptIn(UnstableApi::class)
@UnstableApi
class AMusicDspProcessor : BaseAudioProcessor() {
    companion object {
        private val EQ_FREQUENCIES = doubleArrayOf(31.0, 62.0, 125.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0, 8000.0, 16000.0)
        private const val RESAMPLE_TAPS = 48
        private const val UPMIX_CHANNELS = 8
    }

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
            orbitDirection = value.orbitDirection.coerceIn(-1, 1),
            eqGains = List(10) { i -> value.eqGains.getOrElse(i) { 0f }.coerceIn(-12f, 12f) },
            eqPreamp = value.eqPreamp.coerceIn(-12f, 12f),
            stereoWidth = value.stereoWidth.coerceIn(0f, 2f),
            karaokeAmount = value.karaokeAmount.coerceIn(-1f, 1f),
            subBass = value.subBass.coerceIn(0f, 1f),
            noiseGate = value.noiseGate.coerceIn(0f, 1f),
            denoise = value.denoise.coerceIn(0f, 1f),
            crossfeed = value.crossfeed.coerceIn(0f, 1f),
            bassFrequency = value.bassFrequency.coerceIn(60f, 180f),
            bassHarmonics = value.bassHarmonics.coerceIn(0f, 1f),
            balance = value.balance.coerceIn(-1f, 1f),
            outputRate = value.outputRate.coerceIn(0, 2),
            masterGainDb = value.masterGainDb.coerceIn(-12f, 6f),
            engineQuality = value.engineQuality.coerceIn(0, 2),
        )
    }

    // Input / output formats.
    private var sampleRate = 0
    private var channelCount = 0
    private var encoding = C.ENCODING_INVALID
    private var outputSampleRate = 0
    private var outputChannelCount = 0
    private var activeResample = false
    private var activeUpmix = false

    private var activeConfiguration: DspConfiguration? = null
    private val frameResult = FloatArray(2)
    private var wetMix = 0f

    // Bass / clarity / 8D state.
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
    private var orbitPingDirection = 1.0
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

    // Click-free parameter smoothing: slider moves ramp over ~20-50 ms
    // instead of stepping, so live tweaks never zipper or thump.
    private var bassNow = 0f
    private var subNow = 0f
    private var masterNow = 1f
    private var masterTarget = 1f
    private var transitionNow = 1f
    private var paramSmooth = 0f
    private var masterSmooth = 0f
    private var transitionSmooth = 0f

    // Lookahead limiter: a ~1 ms delay line lets the gain dip before a
    // transient peaks instead of reacting after it.
    private var laBufL = FloatArray(256)
    private var laBufR = FloatArray(256)
    private var laWrite = 0
    private var laCount = 0
    private var laDelay = 48
    private var laGain = 1f
    private var laAttack = 0f

    // Live engine format, surfaced to the UI (Sound Studio HUD).
    @Volatile private var engineInputRate = 0
    @Volatile private var engineOutputRate = 0
    @Volatile private var engineChannels = 0
    @Volatile private var engineEncoding = ""
    @Volatile private var engineTaps = 0

    fun engineInfo(): Map<String, Any> = mapOf(
        "inputRate" to engineInputRate,
        "outputRate" to engineOutputRate,
        "channels" to engineChannels,
        "encoding" to engineEncoding,
        "resampling" to activeResample,
        "taps" to engineTaps,
        "upmix" to activeUpmix,
    )

    // Sub-bass (50 Hz band cascaded from the bass low-pass) and noise gate.
    private var subLowLeft = 0f
    private var subLowRight = 0f
    private var subAlpha = 0f
    private var subAmount = 0f
    private var gateEnv = 0f
    private var gateGain = 1f
    private var gateThreshold = 0f
    private var gateSmooth = 0f

    // Smart denoise: adaptive expander that follows the noise floor.
    private var dnEnv = 0f
    private var dnFloor = 0f
    private var dnGain = 1f
    private var dnAttack = 0f
    private var dnRelease = 0f
    private var dnFloorDown = 0f
    private var dnFloorUp = 0f

    // Crossfeed and night-mode compressor.
    private var cfBufL = FloatArray(64)
    private var cfBufR = FloatArray(64)
    private var cfIndex = 0
    private var cfLowL = 0f
    private var cfLowR = 0f
    private var cfAlpha = 0f
    private var cfDelay = 14
    private var compEnv = 0f
    private var compGain = 1f
    private var compRelease = 0f
    private var compSmooth = 0f

    // 10-band equalizer.
    private val eqLeft = Array(10) { PeakingEq() }
    private val eqRight = Array(10) { PeakingEq() }
    private var eqPreampLinear = 1f

    // Polyphase resampler (SoX-style windowed-sinc, rational ratio).
    private var resL = 1
    private var resM = 1
    private var resTaps = RESAMPLE_TAPS
    private var resMask = 63
    private var resCoefficients = FloatArray(0)
    private var resRingL = FloatArray(64)
    private var resRingR = FloatArray(64)
    private var resWrite = 0
    private var resInCount = 0L
    private var resNextOut = 0L
    private val resOutL = FloatArray(16)
    private val resOutR = FloatArray(16)
    private var resOutCount = 0

    // 7.1 upmix state (runs at the output rate).
    private var upmixRear = FloatArray(2048)
    private var upmixSide = FloatArray(2048)
    private var upmixRearWrite = 0
    private var upmixSideWrite = 0
    private var upmixRearDelay = 1
    private var upmixSideDelay = 1
    private var upmixRearMask = 2047
    private var upmixSideMask = 2047
    private var lfeLow = 0f
    private var lfeAlpha = 0f
    private val upmixOut = FloatArray(UPMIX_CHANNELS)

    // Live spectrum: 512-point FFT of the mid signal, folded into 16 bands.
    private val fftSize = 512
    private val fftReal = FloatArray(fftSize)
    private val fftImag = FloatArray(fftSize)
    private var fftFill = 0
    @Volatile private var spectrum = FloatArray(16)
    @Volatile private var spectrumEnabled = true

    /** The FFT only runs while the UI actually displays the spectrum. */
    fun setSpectrumEnabled(enabled: Boolean) {
        spectrumEnabled = enabled
        if (!enabled) spectrum = FloatArray(16)
    }

    @Volatile var bassEnergy = 0f
        private set

    /** Smooth fade between tracks (crossfade); 1 = full level. */
    @Volatile var transitionGain = 1f

    /** Linear ReplayGain of the current track; 1 = untouched. */
    @Volatile var replayGainLinear = 1f

    // EOS drain: when lookahead has pending tail but output buffer was still
    // pending at onQueueEndOfStream(), defer drain until getOutput() is drained.
    private var eosDrainPending = false

    fun spectrumSnapshot(): FloatArray = spectrum.copyOf()

    private fun feedSpectrum(l: Float, r: Float) {
        if (!spectrumEnabled) return
        fftReal[fftFill] = (l + r) * 0.5f
        fftFill++
        if (fftFill < fftSize) return
        fftFill = 0
        for (i in 0 until fftSize) {
            fftReal[i] *= (0.5 - 0.5 * cos(2.0 * PI * i / (fftSize - 1))).toFloat()
            fftImag[i] = 0f
        }
        var j = 0
        for (i in 1 until fftSize) {
            var bit = fftSize shr 1
            while (j and bit != 0) {
                j = j xor bit
                bit = bit shr 1
            }
            j = j xor bit
            if (i < j) {
                val tr = fftReal[i]; fftReal[i] = fftReal[j]; fftReal[j] = tr
                val ti = fftImag[i]; fftImag[i] = fftImag[j]; fftImag[j] = ti
            }
        }
        var len = 2
        while (len <= fftSize) {
            val angle = -2.0 * PI / len
            val wRe = cos(angle).toFloat()
            val wIm = sin(angle).toFloat()
            var start = 0
            while (start < fftSize) {
                var curRe = 1f
                var curIm = 0f
                for (k in 0 until len / 2) {
                    val even = start + k
                    val odd = even + len / 2
                    val tRe = fftReal[odd] * curRe - fftImag[odd] * curIm
                    val tIm = fftReal[odd] * curIm + fftImag[odd] * curRe
                    fftReal[odd] = fftReal[even] - tRe
                    fftImag[odd] = fftImag[even] - tIm
                    fftReal[even] += tRe
                    fftImag[even] += tIm
                    val nextRe = curRe * wRe - curIm * wIm
                    curIm = curRe * wIm + curIm * wRe
                    curRe = nextRe
                }
                start += len
            }
            len = len shl 1
        }
        val bands = FloatArray(16)
        val binHz = sampleRate.toFloat() / fftSize
        for (i in 0 until 16) {
            // Log-spaced 40 Hz .. 16 kHz so every band is actually audible.
            val low = 40.0 * Math.pow(16000.0 / 40.0, i / 16.0)
            val high = 40.0 * Math.pow(16000.0 / 40.0, (i + 1) / 16.0)
            var peak = 0f
            var bin = (low / binHz).toInt().coerceAtLeast(1)
            val last = (high / binHz).toInt().coerceAtMost(fftSize / 2 - 1)
            while (bin <= last) {
                val magnitude = kotlin.math.sqrt(fftReal[bin] * fftReal[bin] + fftImag[bin] * fftImag[bin])
                if (magnitude > peak) peak = magnitude
                bin++
            }
            bands[i] = (peak / (fftSize / 4f)).coerceIn(0f, 1f)
        }
        spectrum = bands
    }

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

        val config = configuration
        // Unified output-rate mode; the legacy resample96k flag still wins
        // in Native mode so old saved settings keep working.
        val targetRate = when (config.outputRate) {
            1 -> 48000
            2 -> 96000
            else -> if (config.resample96k) 96000 else sampleRate
        }
        activeResample = targetRate != sampleRate
        activeUpmix = config.upmix71
        outputSampleRate = if (activeResample) targetRate else sampleRate
        outputChannelCount = if (activeUpmix) UPMIX_CHANNELS else channelCount
        engineInputRate = sampleRate
        engineOutputRate = outputSampleRate
        engineChannels = outputChannelCount
        engineEncoding = if (encoding == C.ENCODING_PCM_FLOAT) "float" else "16-bit"
        engineTaps = when (config.engineQuality) {
            0 -> 16
            2 -> 64
            else -> 32
        }
        laDelay = (sampleRate * 0.001).toInt().coerceIn(8, laBufL.size - 1)
        laAttack = (1.0 - exp(-1.0 / (sampleRate * 0.0003))).toFloat()
        paramSmooth = (1.0 - exp(-1.0 / (sampleRate * 0.02))).toFloat()
        masterSmooth = (1.0 - exp(-1.0 / (sampleRate * 0.05))).toFloat()
        transitionSmooth = (1.0 - exp(-1.0 / (sampleRate * 0.03))).toFloat()

        bassAlpha = (1.0 - exp(-2.0 * PI * config.bassFrequency / sampleRate)).toFloat()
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

        if (activeResample) configureResampler(sampleRate, outputSampleRate, engineTaps)
        if (activeUpmix) configureUpmix(outputSampleRate)

        // New sample rate invalidates the filter coefficients.
        activeConfiguration = null
        return AudioProcessor.AudioFormat(outputSampleRate, outputChannelCount, encoding)
    }

    private fun configureResampler(inputRate: Int, outputRate: Int, taps: Int) {
        resTaps = taps.coerceIn(8, 128)
        val g = gcd(inputRate, outputRate)
        resL = outputRate / g
        resM = inputRate / g
        var size = 1
        while (size < resTaps + 2) size = size shl 1
        resMask = size - 1
        resRingL = FloatArray(size)
        resRingR = FloatArray(size)
        resWrite = 0
        resInCount = 0L
        resNextOut = 0L
        resOutCount = 0
        val length = resL * resTaps
        resCoefficients = FloatArray(length)
        // Ideal low-pass at the lower Nyquist, Kaiser-windowed sinc.
        val fc = min(1.0, resL.toDouble() / resM) / (2.0 * resL)
        val center = resTaps / 2.0 * resL
        val beta = 9.0
        val i0Beta = besselI0(beta)
        for (k in 0 until length) {
            val x = k - center
            val sincValue = if (abs(x) < 1e-9) 1.0 else sin(2.0 * PI * fc * x) / (2.0 * PI * fc * x)
            val windowArg = 1.0 - ((k - center) / center).let { it * it }
            val window = if (windowArg <= 0.0) 0.0
                else besselI0(beta * sqrt(windowArg)) / i0Beta
            // Interpolation filter with overall DC gain L so each polyphase
            // branch sums to ~1 and the resampled signal keeps its level.
            // Stored phase-major: branch `phase` holds h[j * L + phase] at j.
            val value = (2.0 * fc * resL * sincValue * window).toFloat()
            resCoefficients[(k % resL) * resTaps + k / resL] = value
        }
    }

    private fun configureUpmix(rate: Int) {
        upmixRearDelay = (rate * 0.019).toInt().coerceAtLeast(1)
        upmixSideDelay = (rate * 0.009).toInt().coerceAtLeast(1)
        var rearSize = 1
        while (rearSize < upmixRearDelay + 2) rearSize = rearSize shl 1
        var sideSize = 1
        while (sideSize < upmixSideDelay + 2) sideSize = sideSize shl 1
        upmixRear = FloatArray(rearSize)
        upmixSide = FloatArray(sideSize)
        upmixRearMask = rearSize - 1
        upmixSideMask = sideSize - 1
        upmixRearWrite = 0
        upmixSideWrite = 0
        lfeAlpha = (1.0 - exp(-2.0 * PI * 120.0 / rate)).toFloat()
        lfeLow = 0f
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        val config = configuration
        val bytes = inputBuffer.remaining()
        val bytesPerSample = if (encoding == C.ENCODING_PCM_FLOAT) 4 else 2
        val frameBytes = channelCount * bytesPerSample
        val inputFrames = if (frameBytes > 0) bytes / frameBytes else 0
        val maxOutFrames = if (activeResample) {
            ((inputFrames.toLong() + 2) * resL / resM).toInt() + 8
        } else {
            inputFrames
        }
        val output = replaceOutputBuffer(max(1, maxOutFrames * outputChannelCount * bytesPerSample))
            .order(ByteOrder.LITTLE_ENDIAN)
        if (bytes == 0) {
            output.flip()
            return
        }
        val effectsActive = config.processed || wetMix > 0f
        // Master gain and the limiter are post-fader: they must work even
        // when the creative DSP chain is bypassed.
        val postActive = config.masterGainDb != 0f || config.lookaheadLimiter
        if (!effectsActive && !activeResample && !activeUpmix && !postActive &&
            transitionGain >= 1f && replayGainLinear == 1f
        ) {
            // Even with DSP fully bypassed the visualizer and haptic bass
            // need the signal: read a duplicate view, then copy untouched.
            val view = inputBuffer.duplicate().order(ByteOrder.LITTLE_ENDIAN)
            while (view.remaining() >= frameBytes) {
                val l = if (encoding == C.ENCODING_PCM_16BIT) view.short / 32768f else view.float
                val r = if (channelCount == 2) {
                    if (encoding == C.ENCODING_PCM_16BIT) view.short / 32768f else view.float
                } else l
                if (spectrumEnabled) feedSpectrum(l, r)
                bassLowLeft += bassAlpha * (l - bassLowLeft)
                if (channelCount == 2) bassLowRight += bassAlpha * (r - bassLowRight)
                bassEnergy = (abs(bassLowLeft) + abs(bassLowRight)).coerceIn(0f, 1f)
            }
            output.put(inputBuffer)
            output.flip()
            return
        }
        if (!effectsActive && !activeResample && !activeUpmix) {
            // Bypassed creative chain, but post-fader/master/limiter is on.
            updateForConfiguration(config)
            val src = inputBuffer.order(ByteOrder.LITTLE_ENDIAN)
            while (src.remaining() >= frameBytes) {
                var l = if (encoding == C.ENCODING_PCM_16BIT) src.short / 32768f else src.float
                var r = if (channelCount == 2) {
                    if (encoding == C.ENCODING_PCM_16BIT) src.short / 32768f else src.float
                } else l
                bassLowLeft += bassAlpha * (l - bassLowLeft)
                if (channelCount == 2) bassLowRight += bassAlpha * (r - bassLowRight)
                bassEnergy = (abs(bassLowLeft) + abs(bassLowRight)).coerceIn(0f, 1f)
                transitionNow += (transitionGain - transitionNow) * transitionSmooth
                val preGain = transitionNow * replayGainLinear
                l *= preGain; r *= preGain
                applyPost(l, r, config)
                writeFrame(output, frameResult[0], frameResult[1])
            }
            output.flip()
            return
        }
        updateForConfiguration(config)
        val src = inputBuffer.order(ByteOrder.LITTLE_ENDIAN)
        try {
        while (src.remaining() >= frameBytes) {
            val leftIn: Float
            val rightIn: Float
            if (encoding == C.ENCODING_PCM_16BIT) {
                leftIn = src.short / 32768f
                rightIn = if (channelCount == 2) src.short / 32768f else leftIn
            } else {
                leftIn = src.float
                rightIn = if (channelCount == 2) src.float else leftIn
            }
            // Apply replayGain/transition before protection so they cannot
            // push the signal above the final limiter ceiling.
            transitionNow += (transitionGain - transitionNow) * transitionSmooth
            val preGain = transitionNow * replayGainLinear
            var l = leftIn * preGain
            var r = rightIn * preGain
            if (effectsActive) {
                processFrame(l, r, config)
                val mix = advanceWetMix(config.processed)
                l = l + (frameResult[0] - l) * mix
                r = r + (frameResult[1] - r) * mix
                applyPost(l, r, config)
                l = frameResult[0]; r = frameResult[1]
            } else {
                // Creative DSP bypassed (or only resample/upmix/RG/transition active).
                // Keep bass metering and apply post-fader (master+limiter) so
                // RG/transition/master can never push past the limiter ceiling.
                bassLowLeft += bassAlpha * (l - bassLowLeft)
                if (channelCount == 2) bassLowRight += bassAlpha * (r - bassLowRight)
                bassEnergy = (abs(bassLowLeft) + abs(bassLowRight)).coerceIn(0f, 1f)
                applyPost(l, r, config)
                l = frameResult[0]; r = frameResult[1]
            }
            if (activeResample) {
                pushResampler(l, r)
                for (i in 0 until resOutCount) writeFrame(output, resOutL[i], resOutR[i])
                resOutCount = 0
            } else {
                writeFrame(output, l, r)
            }
        }
        } catch (error: RuntimeException) {
            // An audio-thread exception would kill the whole process: emit
            // silence for the rest of this buffer and keep the session alive.
            android.util.Log.e("AMusicDsp", "DSP frame failed; muting the rest of the buffer", error)
            while (output.remaining() >= 2) {
                if (encoding == C.ENCODING_PCM_FLOAT && output.remaining() >= 4) output.putFloat(0f)
                else output.putShort(0)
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
        bassAlpha = (1.0 - exp(-2.0 * PI * config.bassFrequency / sampleRate)).toFloat()
        // Sub-bass sits an octave under the chosen bass band.
        subAlpha = (1.0 - exp(-2.0 * PI * (config.bassFrequency / 2.0) / sampleRate)).toFloat()
        subAmount = config.subBass * 1.5f
        // Gentle downward gate: threshold -26 dBFS at 100%, 8 ms smoothing.
        gateThreshold = config.noiseGate * 0.05f
        gateSmooth = (1.0 - exp(-1.0 / (sampleRate * 0.008))).toFloat()
        // Smart denoise: 2 ms attack, 120 ms release; the noise floor drops
        // fast and rises very slowly so music does not lift it.
        dnAttack = (1.0 - exp(-1.0 / (sampleRate * 0.002))).toFloat()
        dnRelease = (1.0 - exp(-1.0 / (sampleRate * 0.12))).toFloat()
        dnFloorDown = (1.0 - exp(-1.0 / (sampleRate * 0.8))).toFloat()
        dnFloorUp = (1.0 - exp(-1.0 / (sampleRate * 12.0))).toFloat()
        // Crossfeed: ~0.3 ms interaural delay, 700 Hz low-pass.
        cfAlpha = (1.0 - exp(-2.0 * PI * 700.0 / sampleRate)).toFloat()
        cfDelay = (sampleRate * 0.0003).toInt().coerceIn(1, cfBufL.size - 1)
        // Night mode: 250 ms release, 10 ms gain smoothing.
        compRelease = exp(-1.0 / (sampleRate * 0.25)).toFloat()
        compSmooth = (1.0 - exp(-1.0 / (sampleRate * 0.01))).toFloat()
        val depth = config.orbitDepth
        panWidth = 0.18f + 0.42f * depth
        itdScale = 0.0004f + 0.0006f * depth
        roomMix = (if (config.mode == "speaker") 0.03f else 0.055f) * depth
        eqPreampLinear = if (config.eqEnabled) 10.0.pow(config.eqPreamp / 20.0).toFloat() else 1f
        masterTarget = 10.0.pow(config.masterGainDb / 20.0).toFloat()
        for (i in 0 until 10) {
            val frequency = EQ_FREQUENCIES[i]
            // Bands above the Nyquist limit are skipped instead of being clamped,
            // which would stack several filters on the same frequency.
            val audible = frequency <= sampleRate * 0.45
            val gain = if (config.eqEnabled && audible) config.eqGains.getOrElse(i) { 0f }.toDouble() else 0.0
            eqLeft[i].configure(sampleRate, if (audible) frequency else 1000.0, 1.4, gain)
            eqRight[i].configure(sampleRate, if (audible) frequency else 1000.0, 1.4, gain)
        }
        activeConfiguration = config
    }

    private fun advanceWetMix(enabled: Boolean): Float {
        // ~25 ms crossfade between dry and processed: click-free A/B.
        val step = 1f / max(1f, sampleRate * 0.025f)
        wetMix = if (enabled) minOf(1f, wetMix + step) else max(0f, wetMix - step)
        return wetMix
    }

    private fun processFrame(leftIn: Float, rightIn: Float, config: DspConfiguration) {
        var left = leftIn
        var right = if (channelCount == 2) rightIn else leftIn

        // Ramp the live amounts toward their targets (see paramSmooth).
        bassNow += (bassAmount - bassNow) * paramSmooth
        subNow += (subAmount - subNow) * paramSmooth
        masterNow += (masterTarget - masterNow) * masterSmooth

        // Smart denoise: expander with a tracked noise floor, so quiet hiss
        // between phrases is pulled down without chopping the music.
        if (config.denoise > 0f) {
            val level = max(abs(left), abs(right))
            dnEnv += (level - dnEnv) * (if (level > dnEnv) dnAttack else dnRelease)
            if (dnEnv < dnFloor) dnFloor += (dnEnv - dnFloor) * dnFloorDown
            else dnFloor += (dnEnv - dnFloor) * dnFloorUp
            val threshold = dnFloor * (2.6f - 1.6f * config.denoise) + 0.0005f
            val ratio = 1f + 3f * config.denoise
            val target = if (dnEnv >= threshold) 1f
            else ((dnEnv / threshold).coerceIn(0.02f, 1f)).pow(1f / ratio)
            dnGain += (target - dnGain) * (if (target < dnGain) dnAttack else dnRelease)
            left *= dnGain
            right *= dnGain
        }

        // Noise gate next, so boosted lows never amplify hiss between phrases.
        if (config.noiseGate > 0f) {
            val level = max(abs(left), abs(right))
            gateEnv = if (level > gateEnv) level else gateEnv + (level - gateEnv) * gateSmooth
            val target = if (gateEnv < gateThreshold) 0.15f else 1f
            gateGain += (target - gateGain) * gateSmooth
            left *= gateGain
            right *= gateGain
        }

        // Bass: add a 105 Hz low band on top of the dry signal. Mono bass keeps
        // the low end centered (tighter, no phase smear on headphones).
        bassLowLeft += bassAlpha * (leftIn - bassLowLeft)
        if (channelCount == 2) bassLowRight += bassAlpha * (rightIn - bassLowRight)
        bassEnergy = (abs(bassLowLeft) + abs(bassLowRight)).coerceIn(0f, 1f)
        if (config.bassMono && channelCount == 2) {
            val lowMono = (bassLowLeft + bassLowRight) * 0.5f
            left += lowMono * bassNow
            right += lowMono * bassNow
        } else {
            left += bassLowLeft * bassNow
            if (channelCount == 2) right += bassLowRight * bassNow
        }

        // Harmonic bass: adds the upper harmonics of the low band so bass
        // stays audible on small speakers without a louder sub.
        if (config.bassHarmonics > 0f) {
            val drive = 2.5f
            left += (tanh(bassLowLeft * drive) - bassLowLeft) * config.bassHarmonics * 0.5f
            if (channelCount == 2) {
                right += (tanh(bassLowRight * drive) - bassLowRight) * config.bassHarmonics * 0.5f
            }
        }

        // Sub-bass: a layer an octave under the bass band.
        if (config.subBass > 0f) {
            subLowLeft += subAlpha * (bassLowLeft - subLowLeft)
            if (channelCount == 2) subLowRight += subAlpha * (bassLowRight - subLowRight)
            left += subLowLeft * subNow
            if (channelCount == 2) right += subLowRight * subNow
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
            val baseStep = 2.0 * PI * 0.085 * config.orbitSpeed / sampleRate
            if (config.orbitDirection == 0) {
                // "Both": swing left-right and bounce at the extremes.
                orbitPhase += baseStep * orbitPingDirection
                if (orbitPhase > PI / 2) {
                    orbitPhase = PI - orbitPhase
                    orbitPingDirection = -1.0
                } else if (orbitPhase < -PI / 2) {
                    orbitPhase = -PI - orbitPhase
                    orbitPingDirection = 1.0
                }
            } else {
                orbitPhase += baseStep * config.orbitDirection
                if (orbitPhase >= 2.0 * PI) orbitPhase -= 2.0 * PI
                else if (orbitPhase < 0.0) orbitPhase += 2.0 * PI
            }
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

        if (channelCount == 2 && config.stereoWidth != 1f) {
            val mid = (left + right) * 0.5f
            val side = (left - right) * 0.5f * config.stereoWidth
            left = mid + side
            right = mid - side
        }

        // Karaoke: positive values cancel the centered vocal image (and
        // restore the low end); negative values isolate the center instead,
        // which is the vocal-isolation mode for headphones.
        if (channelCount == 2 && config.karaoke && config.karaokeAmount != 0f) {
            val amount = config.karaokeAmount
            val mid = (left + right) * 0.5f
            if (amount > 0f) {
                left -= mid * amount
                right -= mid * amount
                val low = (bassLowLeft + bassLowRight) * 0.5f
                left += low * amount * 0.8f
                right += low * amount * 0.8f
            } else {
                val isolate = -amount
                left = left * (1f - isolate) + mid * isolate
                right = right * (1f - isolate) + mid * isolate
            }
        }

        if (config.eqEnabled) {
            var l = left * eqPreampLinear
            var r = right * eqPreampLinear
            for (i in 0 until 10) {
                l = eqLeft[i].process(l)
                r = eqRight[i].process(r)
            }
            left = l
            right = r
        }

        // Crossfeed: a delayed, low-passed copy of the opposite channel is
        // mixed in so headphones feel like speakers (less ear fatigue).
        if (channelCount == 2 && config.crossfeed > 0f) {
            cfBufL[cfIndex] = left
            cfBufR[cfIndex] = right
            val read = (cfIndex - cfDelay + cfBufL.size) % cfBufL.size
            cfLowL += cfAlpha * (cfBufR[read] - cfLowL)
            cfLowR += cfAlpha * (cfBufL[read] - cfLowR)
            val mix = config.crossfeed * 0.4f
            left = left * (1f - mix * 0.25f) + cfLowL * mix
            right = right * (1f - mix * 0.25f) + cfLowR * mix
            cfIndex = (cfIndex + 1) % cfBufL.size
        }

        // Night mode: slow compressor with makeup for quiet dialogue.
        if (config.nightMode) {
            val level = max(abs(left), abs(right))
            compEnv = if (level > compEnv) level else compEnv * compRelease + level * (1f - compRelease)
            val threshold = 0.12f
            val target = if (compEnv > threshold) (threshold / compEnv).coerceIn(0.25f, 1f) else 1f
            compGain += compSmooth * (target - compGain)
            // Makeup only replaces what the compressor actually took, so
            // quiet passages do not jump louder when night mode turns on.
            val makeup = (1f + (1f - compGain) * 1.2f).coerceIn(1f, 1.6f)
            left *= compGain * makeup
            right *= compGain * makeup
        }

        // Manual left/right balance: -1 is fully left, +1 fully right.
        // Attenuate-only law: the favored channel is never boosted above
        // unity, so balancing cannot push it into clipping.
        if (channelCount == 2 && config.balance != 0f) {
            val amount = abs(config.balance)
            if (config.balance < 0f) right *= (1f - amount).coerceIn(0f, 1f)
            else left *= (1f - amount).coerceIn(0f, 1f)
        }

        // Store pre-master DSP result; caller applies master+limiter once
        // after any dry/wet mix so protection covers the final signal.
        frameResult[0] = left
        frameResult[1] = if (channelCount == 2) right else left
    }

    /**
     * Post-fader stage: smoothed master gain, sample-peak limiter (instant or
     * lookahead), and spectrum feed. Applied once per output frame on the final
     * mixed signal so no gain stage (RG/transition/master/dry mix) can bypass it.
     */
    private fun applyPost(left: Float, right: Float, config: DspConfiguration) {
        masterNow += (masterTarget - masterNow) * masterSmooth
        var l = left
        var r = right
        if (masterNow != 1f) {
            l *= masterNow
            r *= masterNow
        }
        if (config.lookaheadLimiter) {
            applyLookaheadLimiter(l, r)
        } else {
            // Stereo-linked peak reduction keeps the image centered; tanh
            // supplies a soft clip knee.
            val peak = max(abs(l), abs(r))
            val targetGain = if (peak > 0.88f) 0.88f / peak else 1f
            val smoothing = if (targetGain < limiterGain) limiterAttack else limiterRelease
            limiterGain += smoothing * (targetGain - limiterGain)
            frameResult[0] = softClip(l * limiterGain)
            frameResult[1] = if (channelCount == 2) softClip(r * limiterGain) else frameResult[0]
        }
        // The spectrum shows what actually leaves the chain (post-limiter).
        feedSpectrum(frameResult[0], frameResult[1])
    }

    /**
     * Lookahead limiter: the frame enters a short delay line and the gain
     * is computed from the loudest sample inside the lookahead window, so
     * the dip starts before the transient instead of after it. Output is
     * delayed by [laDelay] samples (~1 ms, inaudible).
     */
    private fun applyLookaheadLimiter(left: Float, right: Float) {
        laBufL[laWrite] = left
        laBufR[laWrite] = right
        laWrite = (laWrite + 1) % laBufL.size
        if (laCount < laBufL.size) laCount++

        var peak = 0f
        val window = min(laDelay, laCount)
        for (i in 0 until window) {
            val idx = (laWrite - 1 - i + laBufL.size * 2) % laBufL.size
            val p = max(abs(laBufL[idx]), abs(laBufR[idx]))
            if (p > peak) peak = p
        }
        val target = if (peak > 0.88f) 0.88f / peak else 1f
        val smoothing = if (target < laGain) laAttack else limiterRelease
        laGain += smoothing * (target - laGain)

        if (laCount <= laDelay) {
            // Line not primed yet: emit silence for the first ~1 ms instead
            // of repeating the priming samples when the delay starts.
            frameResult[0] = 0f
            frameResult[1] = 0f
            return
        }
        val read = (laWrite - laDelay - 1 + laBufL.size * 2) % laBufL.size
        frameResult[0] = softClip(laBufL[read] * laGain)
        frameResult[1] = if (channelCount == 2) softClip(laBufR[read] * laGain) else frameResult[0]
    }

    // -- resampling ----------------------------------------------------------

    private fun pushResampler(l: Float, r: Float) {
        resRingL[resWrite] = l
        resRingR[resWrite] = r
        resWrite = (resWrite + 1) and resMask
        resInCount++
        while (resNextOut * resM / resL < resInCount) {
            val position = resNextOut * resM
            val base = (position / resL).toInt()
            val phase = (position % resL).toInt()
            var accL = 0f
            var accR = 0f
            // Sample n lives at ring index n mod size; with resWrite == resInCount mod size
            // the oldest needed index is (resWrite - (resInCount - base)) mod size.
            var read = (resWrite - (resInCount - base).toInt()) and resMask
            val coefficientOffset = phase * resTaps
            for (j in 0 until resTaps) {
                val c = resCoefficients[coefficientOffset + j]
                accL += c * resRingL[read]
                accR += c * resRingR[read]
                read = (read - 1) and resMask
            }
            if (resOutCount < resOutL.size) {
                resOutL[resOutCount] = accL
                resOutR[resOutCount] = accR
                resOutCount++
            }
            resNextOut++
        }
    }

    // -- 7.1 upmix -----------------------------------------------------------

    private fun upmix(l: Float, r: Float) {
        val mid = (l + r) * 0.5f
        val side = (l - r) * 0.5f
        lfeLow += lfeAlpha * (mid - lfeLow)
        upmixRear[upmixRearWrite and upmixRearMask] = mid
        upmixSide[upmixSideWrite and upmixSideMask] = side
        val rear = upmixRear[(upmixRearWrite - upmixRearDelay) and upmixRearMask]
        val sideDelayed = upmixSide[(upmixSideWrite - upmixSideDelay) and upmixSideMask]
        upmixRearWrite++
        upmixSideWrite++
        upmixOut[0] = l * 0.85f
        upmixOut[1] = r * 0.85f
        upmixOut[2] = mid * 0.55f
        upmixOut[3] = lfeLow * 0.6f
        upmixOut[4] = rear * 0.45f + sideDelayed * 0.15f
        upmixOut[5] = rear * 0.45f - sideDelayed * 0.15f
        upmixOut[6] = sideDelayed * 0.55f
        upmixOut[7] = -sideDelayed * 0.55f
    }

    // -- output --------------------------------------------------------------

    private fun writeFrame(output: ByteBuffer, l: Float, r: Float) {
        if (activeUpmix) {
            upmix(l, r)
            for (channel in 0 until UPMIX_CHANNELS) writeSample(output, upmixOut[channel])
            return
        }
        if (outputChannelCount == 1) {
            writeSample(output, l)
            return
        }
        writeSample(output, l)
        writeSample(output, r)
    }

    private fun writeSample(output: ByteBuffer, value: Float) {
        if (encoding == C.ENCODING_PCM_16BIT) output.putShort(toPcm16(value))
        else output.putFloat(value.coerceIn(-1f, 1f))
    }

    // -- helpers -------------------------------------------------------------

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

    private fun gcd(a: Int, b: Int): Int {
        var x = a
        var y = b
        while (y != 0) {
            val t = x % y
            x = y
            y = t
        }
        return x
    }

    private fun besselI0(x: Double): Double {
        var sum = 1.0
        var term = 1.0
        val half = x / 2.0
        var k = 1
        while (k < 24) {
            term *= (half / k) * (half / k)
            sum += term
            k++
        }
        return sum
    }

    private fun eosPendingFrames(): Int {
        val lookaheadPending = if (configuration.lookaheadLimiter) minOf(laDelay, laCount) else 0 // input-rate frames
        val upmixPendingOut = if (activeUpmix) maxOf(upmixRearDelay, upmixSideDelay) else 0 // output-rate frames
        val upmixPendingIn = if (activeResample && upmixPendingOut > 0) {
            // Convert output-rate delay frames to input-rate frames to feed through resampler.
            kotlin.math.ceil(upmixPendingOut.toDouble() * resM.toDouble() / resL.toDouble()).toInt()
        } else {
            upmixPendingOut
        }
        // Resampler FIR group delay: flush half-taps so the last input sample's
        // symmetric response center (and right half) is emitted. Without this,
        // end-of-stream truncates valid final audio. (See Phase 04 FIR tail audit.)
        val resamplerPending = if (activeResample && resInCount > 0) (resTaps / 2) else 0 // input-rate frames
        // Lookahead is pre-resampler/upmix in the signal flow (applyPost before resample/upmix),
        // so its delayed content emerges only after lookaheadPending drain frames and then the
        // post-lookahead chain (resampler FIR tail / upmix delay) still needs flushing.
        return lookaheadPending + maxOf(upmixPendingIn, resamplerPending)
    }

    override fun onQueueEndOfStream() {
        // Drain internal delayed state at EOS.
        // - Lookahead limiter: priming emitted `laDelay` zeros at start, so last
        //   min(laDelay, laCount) real frames remain buffered.
        // - Upmix: rear/side delay lines hold delayed samples that must be flushed.
        // Hook is onQueueEndOfStream() (BaseAudioProcessor.queueEndOfStream() is final in Media3 1.11.2).
        val pending = eosPendingFrames()
        if (pending <= 0) {
            eosDrainPending = false
            return
        }
        if (hasPendingOutput()) {
            // Do not replace unread output; drain after it is consumed.
            eosDrainPending = true
            return
        }
        drainPendingTail(pending)
        eosDrainPending = false
    }

    private fun drainPendingTail(pending: Int) {
        val bytesPerSample = if (encoding == C.ENCODING_PCM_FLOAT) 4 else 2
        // Upmix/resample may expand count; allocate generously.
        val maxFrames = if (activeResample) {
            // Worst case: each input frame can produce several output frames.
            val ratio = if (resM > 0) (resL.toDouble() / resM.toDouble()) else 1.0
            ((pending.toDouble() * ratio) + 16.0).toInt().coerceAtLeast(pending)
        } else pending
        val out = replaceOutputBuffer(maxFrames * outputChannelCount * bytesPerSample)
            .order(ByteOrder.LITTLE_ENDIAN)
        for (i in 0 until pending) {
            // Push silence through lookahead to emit delayed real frames (or silence after drain).
            val l: Float
            val r: Float
            if (configuration.lookaheadLimiter) {
                applyLookaheadLimiter(0f, 0f)
                l = frameResult[0]
                r = frameResult[1]
            } else {
                // No lookahead delay to drain; flush upmix/resampler tail with silence.
                l = 0f
                r = 0f
            }
            if (activeResample) {
                pushResampler(l, r)
                for (j in 0 until resOutCount) writeFrame(out, resOutL[j], resOutR[j])
                resOutCount = 0
            } else {
                // writeFrame() applies upmix when active.
                writeFrame(out, l, r)
            }
        }
        out.flip()
    }

    override fun getOutput(): ByteBuffer {
        val out = super.getOutput()
        if (!out.hasRemaining() && eosDrainPending) {
            val pending = eosPendingFrames()
            eosDrainPending = false
            if (pending > 0) {
                drainPendingTail(pending)
                return super.getOutput()
            }
        }
        return out
    }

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
        subLowLeft = 0f
        subLowRight = 0f
        gateEnv = 0f
        gateGain = 1f
        dnEnv = 0f
        dnFloor = 0f
        dnGain = 1f
        cfLowL = 0f
        cfLowR = 0f
        cfBufL.fill(0f)
        cfBufR.fill(0f)
        cfIndex = 0
        compEnv = 0f
        compGain = 1f
        bassNow = bassAmount
        subNow = subAmount
        masterNow = masterTarget
        transitionNow = transitionGain
        laBufL.fill(0f)
        laBufR.fill(0f)
        laWrite = 0
        laCount = 0
        laGain = 1f
        wetMix = if (configuration.processed) 1f else 0f
        presenceLeft.reset()
        presenceRight.reset()
        eqLeft.forEach { it.reset() }
        eqRight.forEach { it.reset() }
        resRingL.fill(0f)
        resRingR.fill(0f)
        resWrite = 0
        resInCount = 0L
        resNextOut = 0L
        resOutCount = 0
        upmixRear.fill(0f)
        upmixSide.fill(0f)
        upmixRearWrite = 0
        upmixSideWrite = 0
        lfeLow = 0f
        activeConfiguration = null
        eosDrainPending = false
    }

    override fun onReset() {
        onFlush()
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
            // Deliberately keep z1/z2: wiping the state on every slider tick
            // clicks; with the state kept, the old ringing decays naturally
            // into the new coefficients within a few samples.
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
