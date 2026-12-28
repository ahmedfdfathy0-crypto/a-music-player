package com.a.musicplayer

import android.content.Context
import android.net.wifi.WifiManager
import java.net.Inet4Address
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.net.URI
import java.net.URLDecoder
import java.util.concurrent.Executors
import org.json.JSONObject

/**
 * Tiny HTTP remote control: any phone on the same Wi-Fi opens
 * http://<device-ip>:<port>/ and controls playback. No external dependencies.
 */
class RemoteServer(
    private val port: Int,
    private val service: PlaybackService,
) {
    /** Random per-session key: the displayed URL carries it, requests must match. */
    private val token: String = buildToken()
    @Volatile private var running = false
    private var server: ServerSocket? = null
    private val pool = Executors.newFixedThreadPool(4)
    private val wifi by lazy {
        service.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
    }

    val url: String? get() = if (running) localIp()?.let { "http://$it:$port/?k=$token" } else null

    fun start() {
        if (running) return
        Thread {
            try {
                val socket = ServerSocket(port)
                server = socket
                running = true
                while (running) {
                    val client = try { socket.accept() } catch (_: Exception) { break }
                    pool.execute { handle(client) }
                }
            } catch (_: Exception) {
                running = false
            }
        }.apply { isDaemon = true }.start()
    }

    fun stop() {
        running = false
        try { server?.close() } catch (_: Exception) {}
        pool.shutdownNow()
    }

    @Suppress("DEPRECATION")
    private fun localIp(): String? {
        try {
            val ip = wifi.connectionInfo.ipAddress
            if (ip != 0) {
                return "${ip and 0xff}.${ip shr 8 and 0xff}.${ip shr 16 and 0xff}.${ip shr 24 and 0xff}"
            }
        } catch (_: Exception) {
        }
        try {
            val interfaces = NetworkInterface.getNetworkInterfaces()
            while (interfaces.hasMoreElements()) {
                val iface = interfaces.nextElement()
                val addresses = iface.inetAddresses
                while (addresses.hasMoreElements()) {
                    val address = addresses.nextElement()
                    if (!address.isLoopbackAddress && address is Inet4Address) return address.hostAddress
                }
            }
        } catch (_: Exception) {
        }
        return null
    }

    private fun handle(client: Socket) {
        try {
            // Only local-network clients may control playback: the server
            // must not be reachable through a public/mobile-data interface.
            val remote = client.inetAddress
            if (remote != null &&
                !remote.isLoopbackAddress &&
                !remote.isSiteLocalAddress &&
                !remote.isLinkLocalAddress
            ) {
                return
            }
            client.soTimeout = 4000
            val input = client.getInputStream().bufferedReader()
            val requestLine = input.readLine() ?: return
            if (requestLine.length > 4096) return
            val path = requestLine.split(" ").getOrNull(1) ?: "/"
            var headerLines = 0
            while (true) {
                val line = input.readLine() ?: break
                if (line.isEmpty()) break
                headerLines++
                if (headerLines > 40 || line.length > 4096) return
            }
            val (status, contentType, body) = route(path)
            val bytes = body.toByteArray(Charsets.UTF_8)
            val header = "HTTP/1.1 $status\r\nContent-Type: $contentType\r\n" +
                "Content-Length: ${bytes.size}\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n"
            client.getOutputStream().apply {
                write(header.toByteArray(Charsets.UTF_8))
                write(bytes)
                flush()
            }
        } catch (_: Exception) {
        } finally {
            try { client.close() } catch (_: Exception) {}
        }
    }

    private fun route(path: String): Triple<String, String, String> {
        val uri = URI(path)
        val query = parseQuery(uri.rawQuery)
        // The displayed URL carries the session key; every request must match.
        if (query["k"] != token) {
            return Triple("403 Forbidden", "text/plain", "forbidden")
        }
        return when (uri.path) {
            "/" -> Triple("200 OK", "text/html; charset=utf-8", PAGE.replace("__TOKEN__", token))
            "/state" -> Triple("200 OK", "application/json", service.onMain { stateJson() } ?: "{}")
            "/cmd" -> {
                val action = query["action"] ?: ""
                val json = service.onMain {
                    runCommand(action)
                    stateJson()
                } ?: "{}"
                Triple("200 OK", "application/json", json)
            }
            else -> Triple("404 Not Found", "text/plain", "not found")
        }
    }

    private fun parseQuery(raw: String?): Map<String, String> {
        if (raw.isNullOrEmpty()) return emptyMap()
        return raw.split("&").mapNotNull {
            val i = it.indexOf('=')
            if (i <= 0) null
            else it.substring(0, i) to URLDecoder.decode(it.substring(i + 1), "UTF-8")
        }.toMap()
    }

    private fun stateJson(): String {
        val state = service.playerState()
        val json = JSONObject()
        for (field in listOf("trackId", "title", "artist", "isPlaying", "positionMs", "durationMs")) {
            json.put(field, state[field])
        }
        val dsp = service.dspState()
        json.put("bass", dsp["bass"])
        json.put("spatial", dsp["spatial"])
        json.put("eq", dsp["eqEnabled"])
        json.put("shuffle", state["shuffleEnabled"])
        json.put("remoteUrl", service.remoteUrl())
        return json.toString()
    }

    private fun runCommand(action: String) {
        when (action) {
            "toggle" -> service.togglePlay()
            "next" -> service.player.seekToNextMediaItem()
            "prev" -> service.player.seekToPreviousMediaItem()
            "shuffle" -> service.toggleShuffle()
            "repeat" -> service.cycleRepeatMode()
            "bass_up" -> service.nudgeBass(0.25f)
            "bass_down" -> service.nudgeBass(-0.25f)
            "8d" -> service.toggleSpatial()
            "eq" -> service.toggleEqualizer()
            "sleep_off" -> service.setSleepTimer(0, false)
            "sleep_15" -> service.setSleepTimer(15, false)
            "sleep_30" -> service.setSleepTimer(30, false)
            "sleep_60" -> service.setSleepTimer(60, false)
            "sleep_track" -> service.setSleepTimer(0, true)
        }
    }

    companion object {
        private fun buildToken(): String {
            val alphabet = "abcdefghjkmnpqrstuvwxyz23456789"
            val random = java.security.SecureRandom()
            return (0 until 8).joinToString("") { alphabet[random.nextInt(alphabet.length)].toString() }
        }

        private val PAGE = """
<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>A Remote</title>
<style>
 body { margin:0; background:#000; color:#fff; font-family:system-ui,sans-serif; padding:18px; }
 h1 { color:#E10600; font-size:20px; letter-spacing:1px; margin:0 0 12px; }
 .card { background:#111; border:1px solid #222; border-radius:14px; padding:14px; margin-bottom:12px; }
 .title { font-weight:700; font-size:15px; } .sub { color:#888; font-size:12px; margin-top:3px; }
 .bar { height:4px; background:#222; border-radius:2px; margin-top:10px; }
 .bar > i { display:block; height:100%; width:0%; background:#E10600; border-radius:2px; }
 button { background:#1b1b1b; color:#fff; border:1px solid #333; border-radius:12px; padding:14px 6px; font-size:14px; }
 button:active { background:#35100E; border-color:#E10600; }
 button.main { background:#E10600; border-color:#E10600; font-weight:800; }
 .on { background:#35100E; border-color:#E10600; color:#ff8a80; }
 .row { display:flex; gap:8px; margin-top:8px; } .row button { flex:1; }
 .hint { color:#666; font-size:11px; margin-top:10px; line-height:1.5; }
</style>
</head>
<body>
<h1>A Remote</h1>
<div class="card">
  <div class="title" id="title">...</div>
  <div class="sub" id="artist"></div>
  <div class="bar"><i id="progress"></i></div>
  <div class="sub" id="time" style="margin-top:6px"></div>
  <div class="row">
    <button onclick="cmd('prev')">السابق</button>
    <button class="main" onclick="cmd('toggle')" id="play">تشغيل</button>
    <button onclick="cmd('next')">التالي</button>
  </div>
  <div class="row">
    <button onclick="cmd('shuffle')" id="shuffle">عشوائي</button>
    <button onclick="cmd('repeat')">تكرار</button>
  </div>
</div>
<div class="card">
  <div class="title">الصوت</div>
  <div class="row">
    <button onclick="cmd('bass_down')">باس -</button>
    <button onclick="cmd('bass_up')">باس +</button>
    <button onclick="cmd('8d')" id="d8">8D</button>
    <button onclick="cmd('eq')" id="eq">EQ</button>
  </div>
</div>
<div class="card">
  <div class="title">مؤقت النوم</div>
  <div class="row">
    <button onclick="cmd('sleep_15')">15 د</button>
    <button onclick="cmd('sleep_30')">30 د</button>
    <button onclick="cmd('sleep_60')">60 د</button>
    <button onclick="cmd('sleep_track')">نهاية المقطع</button>
    <button onclick="cmd('sleep_off')">إيقاف</button>
  </div>
</div>
<div class="hint">افتح هذا الرابط من أي هاتف على نفس شبكة الواي فاي. يعمل التحكم طالما التطبيق يعمل على الجهاز. الرابط يحتوي مفتاحًا خاصًا بهذه الجلسة، لا تشاركه.</div>
<script>
const K = '__TOKEN__';
async function cmd(action) {
  try { await fetch('/cmd?action=' + action + '&k=' + K); } catch (e) {}
  refresh();
}
function fmt(ms) {
  ms = Math.max(0, ms|0); var s = Math.floor(ms/1000);
  return Math.floor(s/60) + ':' + String(s%60).padStart(2,'0');
}
async function refresh() {
  try {
    const s = await (await fetch('/state?k=' + K)).json();
    document.getElementById('title').textContent = s.title || 'لا يوجد تشغيل';
    document.getElementById('artist').textContent = s.artist || '';
    document.getElementById('progress').style.width = (s.durationMs > 0 ? (100*s.positionMs/s.durationMs) : 0) + '%';
    document.getElementById('time').textContent = fmt(s.positionMs) + ' / ' + fmt(s.durationMs);
    document.getElementById('play').textContent = s.isPlaying ? 'إيقاف' : 'تشغيل';
    document.getElementById('shuffle').className = s.shuffle ? 'on' : '';
    document.getElementById('d8').className = s.spatial ? 'on' : '';
    document.getElementById('eq').className = s.eq ? 'on' : '';
  } catch (e) {}
}
setInterval(refresh, 1000); refresh();
</script>
</body>
</html>
"""
    }
}
