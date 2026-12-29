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
import kotlin.random.Random

/** Phase 07: bounded deterministic stability/property checks (JVM). */
class DspStabilityAndPropertyTest {

    private data class Out(val samples: FloatArray, val frames: Int, val ch: Int)

    private fun run(cfg: DspConfiguration, inSr: Int, inCh: Int, input: ByteBuffer, chunkFrames: Int?): Out {
        val p = AMusicDspProcessor(); p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, inCh, C.ENCODING_PCM_16BIT))
        val outCh = fmt.channelCount
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val frameBytes = 2 * inCh
        val chunks = mutableListOf<ByteBuffer>()
        fun drain() { for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) break; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) } }
        if (chunkFrames == null) { while (inp.hasRemaining()) p.queueInput(inp); drain() }
        else {
            val cb = max(1, chunkFrames) * frameBytes
            while (inp.hasRemaining()) {
                val size = min(cb, inp.remaining())
                val sl = inp.slice().order(ByteOrder.LITTLE_ENDIAN); sl.limit(size)
                val chk = ByteBuffer.allocateDirect(size).order(ByteOrder.LITTLE_ENDIAN); chk.put(sl); chk.flip(); inp.position(inp.position()+size)
                while (chk.hasRemaining()) p.queueInput(chk)
                drain()
            }
        }
        p.queueEndOfStream()
        for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) { if (p.isEnded) break; continue }; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) }
        var total = 0; for (c in chunks) total += c.remaining()
        val out = ByteBuffer.allocateDirect(max(1,total)).order(ByteOrder.LITTLE_ENDIAN)
        for (c in chunks) out.put(c.duplicate()); out.flip()
        val s = PcmMeasurements.decode(out, outCh, C.ENCODING_PCM_16BIT)
        assertTrue(p.isEnded)
        return Out(s, s.size/outCh, outCh)
    }

    @Test
    fun longRun_resampleUpmix_isFiniteAndFrameCountStable() {
        val inSr = 48000; val frames = 48000 // 1 second
        val cfg = DspConfiguration(processed = false, outputRate = 2, upmix71 = true)
        val input = PcmFixtures.sine(frames, 2, inSr, 440.0, 0.3f)
        val out = run(cfg, inSr, 2, input, 257) // irregular-ish chunk size
        assertTrue("frames should be > 0", out.frames > 0)
        var nan = 0; var inf = 0; var peak = 0f
        for (v in out.samples) { if (v.isNaN()) nan++; else if (v.isInfinite()) inf++; else { val a = abs(v); if (a > peak) peak = a } }
        assertEquals(0, nan); assertEquals(0, inf)
        assertTrue("peak sane $peak", peak in 0.001f..1.01f)
        // Nominal 2x + upmix delay (1824@96k) + FIR flush (16 input frames => 32 output frames)
        assertTrue("frame count reasonable ${out.frames}", out.frames >= 96000 + 1824)
        assertTrue("frame count bounded ${out.frames}", out.frames < 96000 + 1824 + 4096)
    }

    @Test
    fun deterministic_randomChunkPattern_sameOutput() {
        val inSr = 44100; val frames = 4096
        val cfg = DspConfiguration(processed = false, outputRate = 1, upmix71 = false)
        val input = PcmFixtures.sine(frames, 2, inSr, 997.0, 0.35f)
        val whole = run(cfg, inSr, 2, input.duplicate(), null)
        val rnd = Random(12345)
        // simulate random chunks by feeding manually
        val p = AMusicDspProcessor(); p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        val fmt = p.configure(AudioProcessor.AudioFormat(inSr, 2, C.ENCODING_PCM_16BIT))
        val outCh = fmt.channelCount
        val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
        val chunks = mutableListOf<ByteBuffer>()
        fun drain() { for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) break; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) } }
        while (inp.hasRemaining()) {
            val szFrames = rnd.nextInt(1, 257)
            val size = min(szFrames * 4, inp.remaining())
            val sl = inp.slice().order(ByteOrder.LITTLE_ENDIAN); sl.limit(size)
            val chk = ByteBuffer.allocateDirect(size).order(ByteOrder.LITTLE_ENDIAN); chk.put(sl); chk.flip(); inp.position(inp.position()+size)
            while (chk.hasRemaining()) p.queueInput(chk)
            drain()
        }
        p.queueEndOfStream()
        for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) { if (p.isEnded) break; continue }; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) }
        var total = 0; for (c in chunks) total += c.remaining()
        val out = ByteBuffer.allocateDirect(max(1,total)).order(ByteOrder.LITTLE_ENDIAN)
        for (c in chunks) out.put(c.duplicate()); out.flip()
        val s = PcmMeasurements.decode(out, outCh, C.ENCODING_PCM_16BIT)
        assertTrue(p.isEnded)
        assertEquals("frame count", whole.frames, s.size/outCh)
        val diff = PcmMeasurements.maxAbsDifference(whole.samples, s)
        val rms = PcmMeasurements.rmsDifference(whole.samples, s)
        assertTrue("maxAbsDiff=$diff", diff <= 0.02f)
        assertTrue("rmsDiff=$rms", rms <= 0.005f)
    }

    @Test
    fun resetBetweenStreams_producesIdenticalOutput() {
        val inSr = 48000; val frames = 1024
        val cfg = DspConfiguration(processed = false, outputRate = 2)
        val input = PcmFixtures.sine(frames, 2, inSr, 1000.0, 0.4f)
        val p = AMusicDspProcessor(); p.setConfiguration(cfg); p.replayGainLinear = 1f; p.transitionGain = 1f
        p.configure(AudioProcessor.AudioFormat(inSr, 2, C.ENCODING_PCM_16BIT))
        fun runOnce(): FloatArray {
            val inp = input.duplicate().order(ByteOrder.LITTLE_ENDIAN)
            val chunks = mutableListOf<ByteBuffer>()
            fun drain() { for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) break; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) } }
            while (inp.hasRemaining()) p.queueInput(inp); drain(); p.queueEndOfStream()
            for (i in 0 until 16384) { val o = p.output; if (!o.hasRemaining()) { if (p.isEnded) break; continue }; val c = ByteBuffer.allocateDirect(o.remaining()).order(ByteOrder.LITTLE_ENDIAN); c.put(o); c.flip(); chunks.add(c) }
            var total = 0; for (c in chunks) total += c.remaining()
            val out = ByteBuffer.allocateDirect(max(1,total)).order(ByteOrder.LITTLE_ENDIAN)
            for (c in chunks) out.put(c.duplicate()); out.flip()
            return PcmMeasurements.decode(out, 2, C.ENCODING_PCM_16BIT)
        }
        val a = runOnce()
        p.flush()
        val b = runOnce()
        assertEquals(a.size, b.size)
        for (i in a.indices) assertEquals("sample $i", a[i], b[i])
    }
}
