package com.a.musicplayer.audio

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import com.a.musicplayer.AMusicDspProcessor
import com.a.musicplayer.DspConfiguration
import org.junit.Assert.*
import org.junit.Test
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.max

/**
 * Phase 04.06: resampler frame accounting across ratios/lengths.
 * Expected = output positions emitted for (N + flushInputFrames) input frames, where
 * flushInputFrames = resTaps/2 (16 for default engineQuality=1/32 taps) when N>0.
 */
class DspResamplerFrameAccountingTest {

    private fun expectedFramesExact(nIn: Int, inSr: Int, outSr: Int): Int {
        if (nIn <= 0) return 0
        val g = gcd(inSr, outSr)
        val l = outSr / g
        val m = inSr / g
        val flush = 16
        val totalIn = nIn + flush
        // count integers r >=0 with r*m < totalIn*l  => r < totalIn*l/m
        val num = totalIn.toLong() * l.toLong()
        val den = m.toLong()
        return if (num % den == 0L) (num / den).toInt() else (num / den + 1).toInt()
    }

    private fun gcd(a: Int, b: Int): Int { var x=a; var y=b; while (y!=0){ val t=x%y; x=y; y=t }; return x }

    private fun run(inSr: Int, outMode: Int, nIn: Int): Int {
        val cfg = DspConfiguration(processed = false, outputRate = outMode, lookaheadLimiter = false, upmix71 = false)
        val p = AMusicDspProcessor()
        p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, 2, C.ENCODING_PCM_16BIT))
        val outCh = fmt.channelCount
        val inp = PcmFixtures.sine(max(1,nIn), 2, inSr, 440.0, 0.3f).duplicate().order(ByteOrder.LITTLE_ENDIAN)
        if (nIn == 0) {
            // empty stream
            p.queueEndOfStream()
        } else {
            while (inp.hasRemaining()) p.queueInput(inp)
            p.queueEndOfStream()
        }
        var totalBytes = 0
        for (i in 0 until 16384) {
            val o = p.output
            if (!o.hasRemaining()) { if (p.isEnded) break; continue }
            totalBytes += o.remaining(); o.position(o.limit())
        }
        assertTrue(p.isEnded)
        return totalBytes / (2 * outCh)
    }

    @Test
    fun frameAccounting_commonRatios() {
        val cases = listOf(
            Triple(48000, 2, 96000), // 48k->96k
            Triple(96000, 1, 48000), // 96k->48k
            Triple(44100, 1, 48000), // 44100->48k
        )
        val lengths = listOf(1, 2, 7, 15, 16, 31, 32, 63, 64, 127, 255, 256, 441, 480, 511, 960, 1024)
        for ((inSr, outMode, outSr) in cases) {
            for (n in lengths) {
                val expected = expectedFramesExact(n, inSr, outSr)
                val got = run(inSr, outMode, n)
                assertEquals("inSr=$inSr outSr=$outSr n=$n", expected, got)
            }
        }
    }

    @Test
    fun frameAccounting_nativePassthrough_noResample() {
        // Native mode (no resampling) should not add resampler tail flush.
        val lengths = listOf(0, 1, 16, 64, 256, 480, 1024)
        for (n in lengths) {
            val got = run(48000, 0 /*native*/, n)
            assertEquals("native n=$n", n, got)
        }
    }
}
