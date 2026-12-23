package com.a.musicplayer

import android.content.Context
import android.net.Uri
import java.io.FileInputStream
import java.io.InputStream
import kotlin.math.min

/** ReplayGain info read from the file tags (gain in dB and optional peak). */
data class ReplayGainInfo(val gainDb: Float, val peak: Float?)

/**
 * Reads ReplayGain tags without a tag library: ID3v2 TXXX frames for MP3 and
 * Vorbis comments for FLAC. Other containers simply return null, which keeps
 * playback at the normal level.
 */
object ReplayGainReader {
    fun read(context: Context, uri: Uri, album: Boolean): ReplayGainInfo? = try {
        context.contentResolver.openFileDescriptor(uri, "r")?.use { descriptor ->
            FileInputStream(descriptor.fileDescriptor).use { input ->
                val head = ByteArray(4)
                if (!readFully(input, head)) {
                    null
                } else if (head[0] == 'I'.code.toByte() && head[1] == 'D'.code.toByte() && head[2] == '3'.code.toByte()) {
                    readId3(input, head[3].toInt() and 0xff, album)
                } else if (head[0] == 'f'.code.toByte() && head[1] == 'L'.code.toByte() &&
                    head[2] == 'a'.code.toByte() && head[3] == 'C'.code.toByte()
                ) {
                    readFlac(input, album)
                } else {
                    null
                }
            }
        }
    } catch (_: Exception) {
        null
    }

    private fun readId3(input: InputStream, major: Int, album: Boolean): ReplayGainInfo? {
        // We already consumed "ID3" + major version.
        val rest = ByteArray(6)
        if (!readFully(input, rest)) return null
        val flags = rest[1].toInt() and 0xff
        val tagSize = syncSafe(rest, 2)
        if (tagSize <= 0 || tagSize > 8 * 1024 * 1024) return null
        val body = ByteArray(tagSize)
        if (!readFully(input, body)) return null
        var offset = 0
        // Extended header (v2.3/2.4) sits before the frames.
        if (flags and 0x40 != 0 && body.size >= 4) {
            offset = if (major >= 4) syncSafe(body, 0) else beInt(body, 0) + 4
        }
        val values = HashMap<String, String>()
        while (offset + 10 <= body.size) {
            val id = ascii(body, offset, 4)
            if (id[0] == '\u0000') break
            val frameSize = if (major >= 4) syncSafe(body, offset + 4) else beInt(body, offset + 4)
            if (frameSize <= 0 || offset + 10 + frameSize > body.size) break
            if (id == "TXXX") {
                val (description, value) = decodeId3Text(body, offset + 10, frameSize) ?: ("" to "")
                if (description.isNotEmpty()) values[description.uppercase()] = value
            }
            offset += 10 + frameSize
        }
        return pick(values, album)
    }

    private fun readFlac(input: InputStream, album: Boolean): ReplayGainInfo? {
        // We already consumed "fLaC".
        while (true) {
            val header = ByteArray(4)
            if (!readFully(input, header)) return null
            val last = (header[0].toInt() and 0x80) != 0
            val type = header[0].toInt() and 0x7f
            val length = ((header[1].toInt() and 0xff) shl 16) or
                ((header[2].toInt() and 0xff) shl 8) or
                (header[3].toInt() and 0xff)
            if (type == 4 && length in 8..(1024 * 1024)) {
                val block = ByteArray(length)
                if (!readFully(input, block)) return null
                return pick(vorbisComments(block), album)
            }
            if (!skipFully(input, length.toLong())) return null
            if (last) return null
        }
    }

    private fun vorbisComments(block: ByteArray): Map<String, String> {
        val values = HashMap<String, String>()
        var offset = 0
        if (block.size < 8) return values
        val vendorLength = leInt(block, offset)
        offset += 4 + vendorLength
        if (offset + 4 > block.size) return values
        val count = leInt(block, offset)
        offset += 4
        repeat(count.coerceAtMost(4096)) {
            if (offset + 4 > block.size) return values
            val length = leInt(block, offset)
            offset += 4
            if (length < 0 || offset + length > block.size) return values
            val comment = String(block, offset, length, Charsets.UTF_8)
            offset += length
            val equals = comment.indexOf('=')
            if (equals > 0) {
                values[comment.substring(0, equals).uppercase()] = comment.substring(equals + 1)
            }
        }
        return values
    }

    private fun pick(values: Map<String, String>, album: Boolean): ReplayGainInfo? {
        fun number(vararg keys: String): Float? {
            for (key in keys) {
                val raw = values[key] ?: continue
                val match = Regex("[-+]?\\d+(?:\\.\\d+)?").find(raw) ?: continue
                val value = match.value.toFloatOrNull() ?: continue
                return value
            }
            return null
        }

        val gain = if (album) {
            number("REPLAYGAIN_ALBUM_GAIN", "REPLAYGAIN_TRACK_GAIN")
        } else {
            number("REPLAYGAIN_TRACK_GAIN", "REPLAYGAIN_ALBUM_GAIN")
        } ?: return null
        val peak = if (album) {
            number("REPLAYGAIN_ALBUM_PEAK", "REPLAYGAIN_TRACK_PEAK")
        } else {
            number("REPLAYGAIN_TRACK_PEAK", "REPLAYGAIN_ALBUM_PEAK")
        }
        return ReplayGainInfo(gain.coerceIn(-30f, 30f), peak?.takeIf { it > 0f })
    }

    private fun decodeId3Text(data: ByteArray, start: Int, length: Int): Pair<String, String>? {
        if (length < 2 || start + length > data.size) return null
        val encoding = data[start].toInt() and 0xff
        val charset = when (encoding) {
            1 -> Charsets.UTF_16
            2 -> Charsets.UTF_16BE
            3 -> Charsets.UTF_8
            else -> Charsets.ISO_8859_1
        }
        val text = String(data, start + 1, length - 1, charset)
        val separator = text.indexOf('\u0000')
        val description = (if (separator >= 0) text.substring(0, separator) else text).trim()
        val value = (if (separator >= 0) text.substring(separator + 1) else "").trim('\u0000', ' ')
        return description to value
    }

    private fun readFully(input: InputStream, buffer: ByteArray): Boolean {
        var offset = 0
        while (offset < buffer.size) {
            val read = input.read(buffer, offset, buffer.size - offset)
            if (read <= 0) return false
            offset += read
        }
        return true
    }

    private fun skipFully(input: InputStream, count: Long): Boolean {
        var left = count
        val scratch = ByteArray(8192)
        while (left > 0) {
            val read = input.read(scratch, 0, min(left, scratch.size.toLong()).toInt())
            if (read <= 0) return false
            left -= read
        }
        return true
    }

    private fun syncSafe(data: ByteArray, offset: Int): Int =
        ((data[offset].toInt() and 0x7f) shl 21) or
            ((data[offset + 1].toInt() and 0x7f) shl 14) or
            ((data[offset + 2].toInt() and 0x7f) shl 7) or
            (data[offset + 3].toInt() and 0x7f)

    private fun beInt(data: ByteArray, offset: Int): Int =
        ((data[offset].toInt() and 0xff) shl 24) or
            ((data[offset + 1].toInt() and 0xff) shl 16) or
            ((data[offset + 2].toInt() and 0xff) shl 8) or
            (data[offset + 3].toInt() and 0xff)

    private fun leInt(data: ByteArray, offset: Int): Int =
        (data[offset].toInt() and 0xff) or
            ((data[offset + 1].toInt() and 0xff) shl 8) or
            ((data[offset + 2].toInt() and 0xff) shl 16) or
            ((data[offset + 3].toInt() and 0xff) shl 24)

    private fun ascii(data: ByteArray, offset: Int, length: Int): String =
        String(data, offset, length, Charsets.ISO_8859_1)
}
