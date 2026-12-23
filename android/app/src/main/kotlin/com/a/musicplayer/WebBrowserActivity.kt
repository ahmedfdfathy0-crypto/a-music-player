package com.a.musicplayer

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Message
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.webkit.CookieManager
import android.webkit.JavascriptInterface
import android.webkit.PermissionRequest
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.EditText
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast

/**
 * In-app WebView browser for free music platforms (Anghami and friends).
 *
 * It is a plain Android screen so the WebView keeps its media session alive
 * while the Flutter shell is in the background: the page reports audio/video
 * play state through [AndroidMedia], and [WebMediaService] keeps the process
 * in the foreground while something is playing. The site itself can still
 * refuse background streaming; the page explains that.
 */
class WebBrowserActivity : Activity() {
    companion object {
        const val EXTRA_URL = "url"
        const val EXTRA_ACCENT = "accent"
        const val EXTRA_LANG = "lang"
        const val EXTRA_DOWNLOAD_JOB = "downloadJob"
        private const val HOME_URL = "https://play.anghami.com"
        private val AUDIO_EXTENSIONS = setOf("mp3", "m4a", "aac", "ogg", "opus", "flac", "wav")

        private val SITES = listOf(
            "أنغامي" to "https://play.anghami.com",
            "SoundCloud" to "https://soundcloud.com",
            "Bandcamp" to "https://bandcamp.com",
            "Free Music Archive" to "https://freemusicarchive.org",
            "Jamendo" to "https://www.jamendo.com",
            "Audius" to "https://audius.co",
            "Internet Archive" to "https://archive.org/details/audio",
            "Radio Garden" to "https://radio.garden",
        )

        private const val MEDIA_HOOK = """
(function () {
  if (window.__aMediaHook) return;
  window.__aMediaHook = true;
  var lastPlaying = null;
  var lastTitle = '';
  function mediaTitle() {
    try {
      var md = navigator.mediaSession && navigator.mediaSession.metadata;
      if (md) {
        var parts = [];
        if (md.title) parts.push(md.title);
        if (md.artist) parts.push(md.artist);
        if (parts.length) return parts.join(' - ');
      }
    } catch (e) {}
    return document.title || '';
  }
  function scan() {
    var els = document.querySelectorAll('audio,video');
    for (var i = 0; i < els.length; i++) {
      let el = els[i];
      if (el.__aHooked) continue;
      el.__aHooked = true;
      var report = function () {
        try { AndroidMedia.onMediaState(!el.paused && !el.ended && !el.muted, mediaTitle(), location.host); } catch (e) {}
      };
      var events = ['play', 'playing', 'pause', 'ended', 'waiting'];
      for (var j = 0; j < events.length; j++) el.addEventListener(events[j], function () { setTimeout(report, 60); });
    }
  }
  window.__aMediaControl = function (cmd) {
    var els = document.querySelectorAll('audio,video');
    var anyPlaying = false;
    for (var i = 0; i < els.length; i++) {
      if (!els[i].paused && !els[i].ended) { anyPlaying = true; break; }
    }
    for (var i = 0; i < els.length; i++) {
      var el = els[i];
      if (cmd === 'pause' || (cmd === 'toggle' && anyPlaying)) {
        if (!el.paused) el.pause();
      } else if (cmd === 'play' || (cmd === 'toggle' && !anyPlaying)) {
        if (el.paused) { try { el.play(); } catch (e) {} }
        if (cmd === 'toggle') break;
      }
    }
  };
  setInterval(function () {
    scan();
    var playing = false;
    var els = document.querySelectorAll('audio,video');
    for (var i = 0; i < els.length; i++) {
      if (!els[i].paused && !els[i].ended && !els[i].muted) { playing = true; break; }
    }
    try {
      if (!playing && navigator.mediaSession && navigator.mediaSession.playbackState === 'playing') playing = true;
    } catch (e) {}
    var title = mediaTitle();
    if (playing !== lastPlaying || title !== lastTitle) {
      lastPlaying = playing;
      lastTitle = title;
      try { AndroidMedia.onMediaState(playing, title, location.host); } catch (e) {}
    }
  }, 1200);
})();
"""
    }

    private lateinit var webView: WebView
    private lateinit var urlBar: EditText
    private lateinit var progress: ProgressBar
    private val handler = Handler(Looper.getMainLooper())

    private var accent = 0xFF4ADE80.toInt()
    private var arabic = false
    private var mediaPlaying = false
    private var mediaTitle = ""
    private var mediaSite = ""
    private var serviceStarted = false
    private var downloadJob = 0
    private var stopHandle: Runnable? = null

    private fun s(en: String, ar: String): String = if (arabic) ar else en

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        accent = intent.getIntExtra(EXTRA_ACCENT, accent)
        arabic = intent.getStringExtra(EXTRA_LANG) == "ar"
        window.statusBarColor = Color.BLACK
        window.navigationBarColor = Color.BLACK
        if (Build.VERSION.SDK_INT >= 30) {
            window.setDecorFitsSystemWindows(false)
        }

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(0xFF0B0B0D.toInt())
        }

        // Address row.
        val addressRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(10), dp(6), dp(10), dp(2))
        }
        urlBar = EditText(this).apply {
            hint = s("Address", "العنوان")
            setTextColor(Color.WHITE)
            setHintTextColor(0xFF9E9E9E.toInt())
            textSize = 14f
            setSingleLine(true)
            inputType = android.text.InputType.TYPE_CLASS_TEXT or
                android.text.InputType.TYPE_TEXT_VARIATION_URI
            imeOptions = EditorInfo.IME_ACTION_GO
            setBackgroundColor(0xFF141416.toInt())
            setPadding(dp(12), dp(8), dp(12), dp(8))
            setSelectAllOnFocus(true)
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
            setOnEditorActionListener { _, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_GO) {
                    loadFromBar()
                    true
                } else {
                    false
                }
            }
        }
        addressRow.addView(urlBar)
        addressRow.addView(action(s("Go", "انتقال"), accent) { loadFromBar() })
        root.addView(addressRow)

        // Navigation + quick sites row.
        val tools = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        tools.addView(chip("‹", s("Back", "رجوع")) { if (webView.canGoBack()) webView.goBack() })
        tools.addView(chip("›", s("Forward", "تقدّم")) { if (webView.canGoForward()) webView.goForward() })
        tools.addView(chip("⟳", s("Reload", "تحديث")) { webView.reload() })
        tools.addView(chip("↗", s("Open externally", "فتح خارجيًا")) { openExternally() })
        tools.addView(chip("✕", s("Close", "إغلاق")) { finish() })
        for ((label, url) in SITES) {
            tools.addView(chip(label, label) { openUrl(url) })
        }
        val toolsScroll = HorizontalScrollView(this).apply {
            isHorizontalScrollBarEnabled = false
            addView(tools)
        }
        root.addView(toolsScroll)

        root.addView(
            TextView(this).apply {
                text = s(
                    "Some sites stop streaming when you leave the app; background playback depends on the site. Audio downloads go to your music library.",
                    "قد تُوقف بعض المواقع البث عند الخروج من التطبيق؛ التشغيل في الخلفية يعتمد على الموقع. التنزيلات الصوتية تُحفظ في مكتبة الموسيقى.",
                )
                textSize = 10f
                setTextColor(0xFF9E9E9E.toInt())
                setPadding(dp(12), dp(2), dp(12), dp(4))
            },
        )

        progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            progressTintList = ColorStateList.valueOf(accent)
            visibility = View.GONE
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(3),
            )
        }
        root.addView(progress)

        webView = createWebView()
        root.addView(
            webView,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f),
        )
        setContentView(root)

        if (Build.VERSION.SDK_INT >= 21) {
            root.setOnApplyWindowInsetsListener { view, insets ->
                val top: Int
                val bottom: Int
                if (Build.VERSION.SDK_INT >= 30) {
                    val bars = insets.getInsets(WindowInsets.Type.systemBars())
                    top = bars.top
                    bottom = bars.bottom
                } else {
                    @Suppress("DEPRECATION")
                    top = insets.systemWindowInsetTop
                    @Suppress("DEPRECATION")
                    bottom = insets.systemWindowInsetBottom
                }
                view.setPadding(0, top, 0, bottom)
                insets
            }
            root.requestApplyInsets()
        }

        WebMediaService.commandListener = { command ->
            runOnUiThread {
                webView.evaluateJavascript(
                    "window.__aMediaControl && window.__aMediaControl('$command')",
                    null,
                )
            }
        }

        openUrl(intent.getStringExtra(EXTRA_URL) ?: HOME_URL)
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    private fun rounded(fill: Int, stroke: Int? = null): GradientDrawable =
        GradientDrawable().apply {
            cornerRadius = dp(18).toFloat()
            setColor(fill)
            if (stroke != null) setStroke(dp(1), stroke)
        }

    private fun action(label: String, color: Int, onClick: () -> Unit): TextView =
        TextView(this).apply {
            text = label
            textSize = 13f
            setTextColor(color)
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(9), dp(14), dp(9))
            setBackground(rounded(0xFF141416.toInt()))
            setOnClickListener { onClick() }
        }

    private fun chip(label: String, tooltip: String, onClick: () -> Unit): TextView =
        TextView(this).apply {
            text = label
            textSize = 12f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            contentDescription = tooltip
            setPadding(dp(12), dp(6), dp(12), dp(6))
            setBackground(rounded(0xFF141416.toInt(), 0x33FFFFFF))
            val lp = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            )
            lp.marginEnd = dp(6)
            layoutParams = lp
            setOnClickListener { onClick() }
        }

    @SuppressLint("SetJavaScriptEnabled")
    private fun createWebView(): WebView {
        val view = WebView(this)
        view.setBackgroundColor(Color.BLACK)
        val settings = view.settings
        settings.javaScriptEnabled = true
        settings.domStorageEnabled = true
        settings.databaseEnabled = true
        settings.mediaPlaybackRequiresUserGesture = false
        settings.javaScriptCanOpenWindowsAutomatically = true
        settings.setSupportMultipleWindows(true)
        settings.loadsImagesAutomatically = true
        settings.useWideViewPort = true
        settings.loadWithOverviewMode = true
        settings.mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE
        // Many players refuse the default WebView user agent ("; wv").
        settings.userAgentString?.let { settings.userAgentString = it.replace("; wv", "") }
        CookieManager.getInstance().setAcceptCookie(true)
        CookieManager.getInstance().setAcceptThirdPartyCookies(view, true)

        view.addJavascriptInterface(AndroidMedia(), "AndroidMedia")
        view.setDownloadListener { url, _, contentDisposition, mimeType, _ ->
            handleDownload(url, contentDisposition, mimeType)
        }

        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(
                webView: WebView,
                request: WebResourceRequest,
            ): Boolean = handleUri(request.url)

            override fun onPageStarted(webView: WebView, url: String?, favicon: android.graphics.Bitmap?) {
                progress.visibility = View.VISIBLE
                if (!urlBar.hasFocus()) urlBar.setText(url.orEmpty())
            }

            override fun onPageFinished(webView: WebView, url: String?) {
                progress.visibility = View.GONE
                if (!urlBar.hasFocus() && !url.isNullOrBlank()) urlBar.setText(url)
                injectMediaHook(webView)
            }

            override fun onReceivedError(
                webView: WebView,
                request: WebResourceRequest,
                error: android.webkit.WebResourceError,
            ) {
                if (request.isForMainFrame) {
                    progress.visibility = View.GONE
                    Toast.makeText(
                        this@WebBrowserActivity,
                        s("Could not load the page.", "تعذّر تحميل الصفحة."),
                        Toast.LENGTH_SHORT,
                    ).show()
                }
            }
        }

        view.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(webView: WebView, newProgress: Int) {
                progress.progress = newProgress
            }

            override fun onPermissionRequest(request: PermissionRequest) {
                // The browser only plays audio; camera and microphone stay off.
                request.deny()
            }

            override fun onCreateWindow(
                webView: WebView?,
                isDialog: Boolean,
                isUserGesture: Boolean,
                resultMsg: Message?,
            ): Boolean {
                // Links with target=_blank open in the same view instead of a popup.
                val popup = WebView(this@WebBrowserActivity)
                popup.webViewClient = object : WebViewClient() {
                    override fun shouldOverrideUrlLoading(
                        popupView: WebView,
                        request: WebResourceRequest,
                    ): Boolean {
                        openUrl(request.url.toString())
                        popupView.destroy()
                        return true
                    }
                }
                val message = resultMsg ?: return false
                val transport = message.obj as? WebView.WebViewTransport ?: return false
                transport.webView = popup
                message.sendToTarget()
                return true
            }
        }
        return view
    }

    private fun injectMediaHook(view: WebView) {
        view.evaluateJavascript(MEDIA_HOOK, null)
    }

    private fun loadFromBar() {
        var text = urlBar.text.toString().trim()
        if (text.isEmpty()) return
        if (!text.contains("://")) text = "https://$text"
        val uri = Uri.parse(text)
        if (uri.scheme !in setOf("http", "https")) {
            if (!handleUri(uri)) urlBar.setText(webView.url ?: "")
            return
        }
        openUrl(text)
    }

    private fun openUrl(url: String) {
        urlBar.setText(url)
        if (!urlBar.hasFocus()) {
            (getSystemService(INPUT_METHOD_SERVICE) as? InputMethodManager)
                ?.hideSoftInputFromWindow(urlBar.windowToken, 0)
        }
        webView.loadUrl(url)
    }

    /** true when the URI was handled outside the WebView. */
    private fun handleUri(uri: Uri): Boolean {
        val scheme = uri.scheme?.lowercase() ?: return false
        if (scheme in setOf("http", "https", "about", "file")) return false
        return try {
            val intent = if (scheme == "intent") {
                Intent.parseUri(uri.toString(), Intent.URI_INTENT_SCHEME)
            } else {
                Intent(Intent.ACTION_VIEW, uri)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            true
        }
    }

    private fun openExternally() {
        val url = webView.url ?: return
        try {
            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
        } catch (_: Exception) {}
    }

    /**
     * Saves a download tapped in the page into the music library. Direct
     * audio links go through AudioDownloader (MediaStore, Music/A), with the
     * page cookies so downloads behind a login work too.
     */
    private fun handleDownload(url: String, contentDisposition: String?, mimeType: String?) {
        if (!url.startsWith("http")) {
            Toast.makeText(
                this,
                s(
                    "This download cannot be saved to the library.",
                    "لا يمكن حفظ هذا التنزيل في المكتبة.",
                ),
                Toast.LENGTH_SHORT,
            ).show()
            return
        }
        val fileName = dispositionName(contentDisposition)
        val title = downloadTitle(url, fileName)
        val audio = mimeType?.startsWith("audio/") == true ||
            isAudioName(url) ||
            isAudioName(fileName.orEmpty())
        if (!audio) {
            Toast.makeText(
                this,
                s(
                    "Only audio files are saved to the library.",
                    "تُحفظ الملفات الصوتية فقط في المكتبة.",
                ),
                Toast.LENGTH_SHORT,
            ).show()
            return
        }
        if (AudioDownloader.state()["status"] == "downloading") {
            Toast.makeText(
                this,
                s("Another download is running.", "يوجد تنزيل آخر قيد التشغيل."),
                Toast.LENGTH_SHORT,
            ).show()
            return
        }
        AudioDownloader.start(this, url, title, CookieManager.getInstance().getCookie(url))
        downloadJob = (AudioDownloader.state()["job"] as? Number)?.toInt() ?: 0
        // Report the download now: some system finish paths skip finish().
        if (downloadJob > 0) {
            setResult(RESULT_OK, Intent().putExtra(EXTRA_DOWNLOAD_JOB, downloadJob))
        }
        Toast.makeText(
            this,
            "${s("Saving to the library", "جارٍ الحفظ في المكتبة")}: $title",
            Toast.LENGTH_SHORT,
        ).show()
    }

    /** Extension of a file name or URL, ignoring a query string and a fragment. */
    private fun extensionOf(nameOrUrl: String): String {
        val path = nameOrUrl.substringBefore('#').substringBefore('?').substringAfterLast('/')
        return path.substringAfterLast('.', "").lowercase()
    }

    private fun isAudioName(nameOrUrl: String): Boolean =
        extensionOf(nameOrUrl) in AUDIO_EXTENSIONS

    private fun dispositionName(contentDisposition: String?): String? = contentDisposition
        ?.substringAfter("filename=", "")
        ?.substringBefore(';')
        ?.trim()
        ?.trim('"')
        ?.takeIf { it.isNotEmpty() }

    private fun downloadTitle(url: String, dispositionName: String?): String {
        val raw = dispositionName
            ?: url.substringBefore('#').substringBefore('?').substringAfterLast('/')
        val decoded = try {
            Uri.decode(raw)
        } catch (_: Exception) {
            raw
        }
        // AudioDownloader appends its own extension.
        val extension = extensionOf(decoded)
        val base = if (extension in AUDIO_EXTENSIONS) {
            decoded.dropLast(extension.length + 1)
        } else {
            decoded
        }
        return base.ifBlank { "audio" }
    }

    override fun finish() {
        setResult(
            if (downloadJob > 0) RESULT_OK else RESULT_CANCELED,
            Intent().putExtra(EXTRA_DOWNLOAD_JOB, downloadJob),
        )
        super.finish()
    }

    private inner class AndroidMedia {
        @JavascriptInterface
        fun onMediaState(playing: Boolean, title: String, site: String) {
            runOnUiThread { handleMediaState(playing, title, site) }
        }
    }

    private fun handleMediaState(playing: Boolean, title: String, site: String) {
        if (title.isNotBlank()) mediaTitle = title
        if (site.isNotBlank()) mediaSite = site
        if (playing) {
            stopHandle?.let { handler.removeCallbacks(it) }
            stopHandle = null
            mediaPlaying = true
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            try {
                WebMediaService.start(this, mediaTitle, mediaSite)
                serviceStarted = true
            } catch (_: Exception) {
                // Background start restrictions: the WebView keeps playing anyway.
            }
        } else if (mediaPlaying) {
            mediaPlaying = false
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            if (serviceStarted) {
                WebMediaService.update(this, mediaTitle, false)
                val stop = Runnable {
                    WebMediaService.stop(this)
                    serviceStarted = false
                }
                stopHandle = stop
                handler.postDelayed(stop, 120_000)
            }
        }
    }

    override fun onBackPressed() {
        if (this::webView.isInitialized && webView.canGoBack()) {
            webView.goBack()
        } else {
            super.onBackPressed()
        }
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        WebMediaService.commandListener = null
        if (serviceStarted) WebMediaService.stop(this)
        if (this::webView.isInitialized) {
            webView.onPause()
            webView.destroy()
        }
        super.onDestroy()
    }

}
