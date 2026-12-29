package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.*

/** Phase 05.05/06/07 (partial): limiter/EQ/bass characterization on real processor. */
class DspLimiterEqBassCharacterizationTest {

    private fun run(cfg: DspConfiguration, inSr: Int, input: ByteBuffer, replayGain: Float = 1f): Pair<FloatArray, Int> {
        val p = AMusicDspProcessor(); p.setConfiguration(cfg); p.replayGainLinear = replayGain; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, 2, C.ENCODING_PCM_16BIT))
        val outCh = fmt.channelCount
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val chunks = mutableListOf<ByteBuffer>()
        fun drain() { for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) break; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) } }
        while (inp.hasRemaining()) p.queueInput(inp)
        drain(); p.queueEndOfStream()
        for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) { if (p.isEnded) break; continue }; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) }
        var total = 0; for (c in chunks) total += c.remaining()
        val out = ByteBuffer.allocateDirect(max(1,total)).order(ByteOrder.LITTLE_ENDIAN)
        for (c in chunks) out.put(c.duplicate()); out.flip()
        assertTrue(p.isEnded)
        return PcmMeasurements.decode(out, outCh, C.ENCODING_PCM_16BIT) to outCh
    }

    private fun rms(samples: FloatArray, channels: Int, ch: Int, start: Int, len: Int): Double {
        val frames = samples.size / channels
        val n = min(len, frames - start)
        if (n <= 0) return 0.0
        var sum = 0.0
        for (i in start until start + n) { val v = samples[i * channels + ch].toDouble(); sum += v*v }
        return sqrt(sum / n)
    }

    @Test
    fun limiter_hotSignal_isControlled() {
        val inSr = 48000
        val input = PcmFixtures.sine(4800, 2, inSr, 1000.0, 0.98f)
        val cfg = DspConfiguration(processed = false, masterGainDb = 6f, lookaheadLimiter = false)
        val (s, ch) = run(cfg, inSr, input)
        var peak = 0f; var nan = 0
        for (v in s) { if (v.isNaN() || v.isInfinite()) nan++ else { val a = abs(v); if (a > peak) peak = a } }
        assertEquals(0, nan)
        assertTrue("hot signal should be limited/controlled peak=$peak", peak <= 1.01f)
        assertTrue("signal should remain present peak=$peak", peak > 0.2f)
    }

    @Test
    fun lookaheadLimiter_hotTransient_noNaNAndControlled() {
        val inSr = 48000
        // transient + sustained
        val input = PcmFixtures.buffer(4800, 2, PcmFixtures.PCM16) { f, _ ->
            if (f in 100..120) 0.99f else (0.8f * sin(2.0 * PI * 2000.0 * f / inSr)).toFloat()
        }
        val cfg = DspConfiguration(processed = false, masterGainDb = 6f, lookaheadLimiter = true)
        val (s, _) = run(cfg, inSr, input)
        var peak = 0f; var nan = 0
        for (v in s) { if (v.isNaN() || v.isInfinite()) nan++ else { val a = abs(v); if (a > peak) peak = a } }
        assertEquals(0, nan)
        assertTrue("lookahead peak controlled $peak", peak <= 1.01f)
    }

    @Test
    fun eqPositiveGainBoostsBand_negativeCuts() {
        val inSr = 48000
        val input = PcmFixtures.sine(4800, 2, inSr, 1000.0, 0.25f)
        val neutral = DspConfiguration(processed = true, eqEnabled = true, eqGains = List(10) { 0f })
        val boost = DspConfiguration(processed = true, eqEnabled = true, eqGains = List(10) { i -> if (i == 5) 9f else 0f }) // 1kHz band
        val cut = DspConfiguration(processed = true, eqEnabled = true, eqGains = List(10) { i -> if (i == 5) -9f else 0f })
        val (sN, ch) = run(neutral, inSr, input)
        val (sB, _) = run(boost, inSr, input)
        val (sC, _) = run(cut, inSr, input)
        val start = (sN.size / ch) / 4; val len = (sN.size / ch) / 2
        val rN = rms(sN, ch, 0, start, len)
        val rB = rms(sB, ch, 0, start, len)
        val rC = rms(sC, ch, 0, start, len)
        assertTrue("boost should increase RMS boost=$rB neutral=$rN", rB > rN * 1.2)
        assertTrue("cut should decrease RMS cut=$rC neutral=$rN", rC < rN * 0.8)
    }

    @Test
    fun bassBoost_increasesLowBandEnergy_noNaN() {
        val inSr = 48000
        val input = PcmFixtures.sine(4800, 2, inSr, 80.0, 0.2f)
        val off = DspConfiguration(processed = true, bass = 0f, clarity = 0f)
        val on = DspConfiguration(processed = true, bass = 1f, clarity = 0f)
        val (sOff, ch) = run(off, inSr, input)
        val (sOn, _) = run(on, inSr, input)
        val start = (sOff.size / ch) / 4; val len = (sOff.size / ch) / 2
        val rOff = rms(sOff, ch, 0, start, len)
        val rOn = rms(sOn, ch, 0, start, len)
        var nan = 0; for (v in sOn) if (v.isNaN() || v.isInfinite()) nan++
        assertEquals(0, nan)
        assertTrue("bass should increase low-band energy on=$rOn off=$rOff", rOn > rOff * 1.1)
    }
}
