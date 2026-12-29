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
import kotlin.math.min

/**
 * Phase 04: upmix channel mapping, rear/side delay, LFE basic response.
 * Source-confirmed (AMusicDspProcessor.kt): output order [L,R,C,LFE,RL,RR,SL,SR].
 * Rear delay = 0.019s, side delay = 0.009s, both in output-rate frames.
 * LFE = 1-pole lowpass of mid (120Hz), output upmixOut[3]=lfeLow*0.6.
 */
class DspUpmixChannelAndDelayTest {

    private fun runUpmix(input: ByteBuffer, inSr: Int = 48000, inCh: Int = 2): Pair<FloatArray, Int> {
        val cfg = DspConfiguration(processed = false, upmix71 = true, lookaheadLimiter = false)
        val p = AMusicDspProcessor()
        p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, inCh, C.ENCODING_PCM_16BIT))
        assertEquals(8, fmt.channelCount)
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val chunks = mutableListOf<ByteBuffer>()
        fun drain() { for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) break; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) } }
        while (inp.hasRemaining()) p.queueInput(inp)
        drain(); p.queueEndOfStream()
        for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) { if (p.isEnded) break; continue }; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) }
        var total = 0; for (c in chunks) total += c.remaining()
        val out = ByteBuffer.allocateDirect(max(1,total)).order(ByteOrder.LITTLE_ENDIAN)
        for (c in chunks) out.put(c.duplicate()); out.flip()
        val s = PcmMeasurements.decode(out, 8, C.ENCODING_PCM_16BIT)
        val frames = s.size / 8
        assertTrue(p.isEnded)
        return s to frames
    }

    private fun chPeak(samples: FloatArray, frames: Int, ch: Int): Float {
        var p = 0f; for (f in 0 until frames) { val v = abs(samples[f*8+ch]); if (v > p) p = v }; return p
    }
    private fun chRms(samples: FloatArray, frames: Int, ch: Int, from: Int = 0, to: Int = frames): Float {
        var sum = 0.0; val n = max(1, min(to,frames)-from)
        for (f in max(0,from) until min(to,frames)) { val v = samples[f*8+ch].toDouble(); sum += v*v }
        return kotlin.math.sqrt(sum / n).toFloat()
    }
    private fun firstNonSilent(samples: FloatArray, frames: Int, ch: Int, th: Float = 0.001f): Int {
        for (f in 0 until frames) if (abs(samples[f*8+ch]) > th) return f
        return -1
    }

    @Test
    fun leftOnlyImpulse_mapsToLeftAndCenter_notSwappedToRight() {
        val inFrames = 2400
        val input = PcmFixtures.buffer(inFrames, 2, PcmFixtures.PCM16) { frame, ch -> if (frame == 100 && ch == 0) 0.9f else 0f }
        val (s, frames) = runUpmix(input, 48000)
        val pL = chPeak(s, frames, 0)
        val pR = chPeak(s, frames, 1)
        val pC = chPeak(s, frames, 2)
        val pLfe = chPeak(s, frames, 3)
        // Left should carry the impulse; right should be much smaller (no direct path from L-only input).
        assertTrue("L should have signal peak=$pL", pL > 0.2f)
        assertTrue("R should be near silent for left-only impulse peak=$pR", pR < 0.05f)
        assertTrue("Center should have some mid signal peak=$pC", pC > 0.05f)
        // LFE should be low but may react slightly to transient; no NaN/Inf.
        assertTrue("LFE not absurd peak=$pLfe", pLfe <= 1.0f)
    }

    @Test
    fun rightOnlyImpulse_mapsToRightNotLeft() {
        val inFrames = 2400
        val (s, frames) = runUpmix(PcmFixtures.impulseAt(inFrames, 2, 100, 0.9f).let {
            // build right-only impulse
            PcmFixtures.buffer(inFrames, 2, PcmFixtures.PCM16) { frame, ch -> if (frame == 100 && ch == 1) 0.9f else 0f }
        }, 48000)
        val pL = chPeak(s, frames, 0)
        val pR = chPeak(s, frames, 1)
        assertTrue("R should have signal peak=$pR", pR > 0.2f)
        assertTrue("L should be near silent for right-only impulse peak=$pL", pL < 0.05f)
    }

    @Test
    fun centerAndLfe_presentForCorrelatedLowFreq() {
        val inFrames = 4800
        // Correlated low-frequency stereo signal
        val input = PcmFixtures.sine(inFrames, 2, 48000, 60.0, 0.5f)
        val (s, frames) = runUpmix(input, 48000)
        val steadyFrom = 480 // skip startup
        val rmsC = chRms(s, frames, 2, steadyFrom)
        val rmsLfe = chRms(s, frames, 3, steadyFrom)
        val rmsL = chRms(s, frames, 0, steadyFrom)
        assertTrue("center RMS should be present rmsC=$rmsC", rmsC > 0.05f)
        assertTrue("LFE RMS should be present for 60Hz rmsLfe=$rmsLfe", rmsLfe > 0.01f)
        assertTrue("L should be present rmsL=$rmsL", rmsL > 0.1f)
    }

    @Test
    fun rearAndSide_delays_matchNominalRates() {
        val inFrames = 4800
        val rearDelay = (48000 * 0.019).toInt() // 912
        val sideDelay = (48000 * 0.009).toInt() // 432

        // Correlated (L==R) impulse: mid=0.9, side=0 => rear path only (RL/RR), SL/SR should stay silent.
        val correlated = PcmFixtures.buffer(inFrames, 2, PcmFixtures.PCM16) { frame, _ -> if (frame == 100) 0.9f else 0f }
        val (sC, fC) = runUpmix(correlated, 48000)
        val rlFirst = firstNonSilent(sC, fC, 4, 0.001f)
        val rrFirst = firstNonSilent(sC, fC, 5, 0.001f)
        val slPeakCorrelated = chPeak(sC, fC, 6)
        val srPeakCorrelated = chPeak(sC, fC, 7)
        assertTrue("RL first=$rlFirst expected~${100+rearDelay}", rlFirst in (100 + rearDelay - 2)..(100 + rearDelay + 2))
        assertTrue("RR first=$rrFirst", rrFirst in (100 + rearDelay - 2)..(100 + rearDelay + 2))
        assertTrue("SL should be silent for correlated input peak=$slPeakCorrelated", slPeakCorrelated < 0.01f)
        assertTrue("SR should be silent for correlated input peak=$srPeakCorrelated", srPeakCorrelated < 0.01f)

        // Side-only impulse (L=+0.9,R=-0.9): mid=0, side=0.9 => SL/SR and side component on RL/RR.
        val sideOnly = PcmFixtures.buffer(inFrames, 2, PcmFixtures.PCM16) { frame, ch -> if (frame == 100) (if (ch == 0) 0.9f else -0.9f) else 0f }
        val (sS, fS) = runUpmix(sideOnly, 48000)
        val slFirst = firstNonSilent(sS, fS, 6, 0.001f)
        val srFirst = firstNonSilent(sS, fS, 7, 0.001f)
        assertTrue("SL first=$slFirst expected~${100+sideDelay}", slFirst in (100 + sideDelay - 2)..(100 + sideDelay + 2))
        assertTrue("SR first=$srFirst", srFirst in (100 + sideDelay - 2)..(100 + sideDelay + 2))
    }

    @Test
    fun lfe_lowpass_attenuatesHighFrequency() {
        val inFrames = 4800
        val steadyFrom = 1000
        val (low, fLow) = runUpmix(PcmFixtures.sine(inFrames, 2, 48000, 60.0, 0.5f), 48000)
        val (high, fHigh) = runUpmix(PcmFixtures.sine(inFrames, 2, 48000, 5000.0, 0.5f), 48000)
        val lfeLow = chRms(low, fLow, 3, steadyFrom)
        val lfeHigh = chRms(high, fHigh, 3, steadyFrom)
        // 1-pole 120Hz should pass 60Hz much more than 5kHz.
        assertTrue("LFE 60Hz should be present rms=$lfeLow", lfeLow > 0.02f)
        assertTrue("LFE 5kHz should be attenuated rms=$lfeHigh (60Hz was $lfeLow)", lfeHigh < lfeLow * 0.25f)
    }
}
