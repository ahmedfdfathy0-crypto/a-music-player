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

/**
 * Phase 05.06/08 (partial): EQ neutral sanity and LFE frequency response characterization.
 */
class DspEqLfeCharacterizationTest {

    private fun run(cfg: DspConfiguration, inSr: Int, input: ByteBuffer, outChExpected: Int? = null): Pair<FloatArray, Int> {
        val p = AMusicDspProcessor(); p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, 2, C.ENCODING_PCM_16BIT))
        val outCh = fmt.channelCount
        if (outChExpected != null) assertEquals(outChExpected, outCh)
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
    fun eqNeutral_zeroGains_doesNotBreakOutput() {
        val inSr = 48000
        val input = PcmFixtures.sine(4800, 2, inSr, 1000.0, 0.4f)
        val cfg = DspConfiguration(processed = true, eqEnabled = true, eqGains = List(10) { 0f }, eqPreamp = 0f, bass = 0f, clarity = 0f)
        val (s, ch) = run(cfg, inSr, input)
        val start = (s.size / ch) / 4
        val len = (s.size / ch) / 2
        val rmsL = rms(s, ch, 0, start, len)
        val rmsR = rms(s, ch, 1, start, len)
        val expected = 0.4 / sqrt(2.0)
        // Neutral EQ should keep signal in reasonable range (not silence, not clipped).
        assertTrue("L rms=$rmsL", rmsL > expected * 0.6)
        assertTrue("R rms=$rmsR", rmsR > expected * 0.6)
        assertTrue("L rms not exploded $rmsL", rmsL < expected * 1.5)
    }

    @Test
    fun lfeResponse_lowPassCharacterization() {
        val inSr = 48000
        val cfg = DspConfiguration(processed = false, upmix71 = true)
        val freqs = listOf(40.0, 60.0, 120.0, 300.0, 1000.0, 5000.0)
        val results = linkedMapOf<Double, Double>()
        for (f in freqs) {
            val (s, ch) = run(cfg, inSr, PcmFixtures.sine(4800, 2, inSr, f, 0.5f), outChExpected = 8)
            val start = (s.size / ch) / 4
            val len = (s.size / ch) / 2
            results[f] = rms(s, ch, 3, start, len) // LFE channel
        }
        val r60 = results[60.0]!!
        val r120 = results[120.0]!!
        val r5k = results[5000.0]!!
        assertTrue("60Hz LFE should be present $r60", r60 > 0.02)
        assertTrue("120Hz LFE should be present $r120", r120 > 0.01)
        assertTrue("5kHz should be attenuated vs 60Hz 5k=$r5k 60=$r60", r5k < r60 * 0.35)
        // Monotonic-ish attenuation in high range.
        assertTrue("5kHz should be below 300Hz", r5k < (results[300.0] ?: 0.0) + 0.05)
        println("LFE_RESPONSE " + results.entries.joinToString(" ") { "${it.key}Hz=${it.value}" })
    }
}
