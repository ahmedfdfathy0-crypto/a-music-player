package com.a.musicplayer

import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.app.Service
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.text.TextUtils
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import org.json.JSONObject
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.sin

/**
 * Floating music island drawn as a system overlay.
 *
 * It is a pure view layer over the single playback engine: all commands go to
 * [PlaybackService]'s ExoPlayer/MediaSession, and the spectrum comes from the
 * same DSP processor. No second player exists.
 */
class MusicIslandService : Service() {

    companion object {
        const val ACTION_REFRESH = "com.a.musicplayer.action.ISLAND_REFRESH"

        const val ACCENT_CRIMSON = "#E10600"
        const val ACCENT_BLACK = "#101014"
        const val ACCENT_GRAPHITE = "#607D8B"
        const val ACCENT_EMERALD = "#00C853"
        const val ACCENT_BLUE = "#2979FF"
        const val ACCENT_PURPLE = "#AA00FF"
        const val ACCENT_GOLD = "#FFB300"

        private const val PREFS = "a_settings"
        private const val KEY_JSON = "island_json"

        /** Keeps the island on screen across a track change or buffering. */
        private const val GRACE_MS = 4_000L

        /** Stops the overlay service when nothing has been visible for a while. */
        private const val HIDDEN_TIMEOUT_MS = 60_000L

        @Volatile private var appVisible = false

        /** Called by the Activity so the "only in background" option can work. */
        fun setAppVisible(visible: Boolean) {
            appVisible = visible
        }

        /** Starts the island when enabled, stops it otherwise. Safe to call often. */
        fun refresh(context: Context) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val settings = IslandSettings.load(prefs)
            val allowed = Settings.canDrawOverlays(context)
            if (!settings.enabled || !allowed) {
                try {
                    context.stopService(Intent(context, MusicIslandService::class.java))
                } catch (_: Exception) {
                }
                return
            }
            try {
                context.startService(
                    Intent(context, MusicIslandService::class.java).setAction(ACTION_REFRESH),
                )
            } catch (_: Exception) {
                // Background start restrictions: the island will appear next time
                // the app or a foreground playback session can start it.
            }
        }

        /** Merges [settings] into the stored JSON, keeping keys owned by the UI (themes). */
        fun persist(prefs: SharedPreferences, settings: IslandSettings) {
            val existing = readJson(prefs)
            val next = settings.toJson()
            for (key in existing.keys()) {
                if (!next.has(key)) next.put(key, existing.get(key))
            }
            prefs.edit().putString(KEY_JSON, next.toString()).apply()
        }

        /** Stores UI-provided values and returns the merged snapshot. */
        fun save(prefs: SharedPreferences, values: Map<*, *>): Map<String, Any> {
            val json = readJson(prefs)
            for ((key, value) in values) {
                if (key is String && value != null) json.put(key, value)
            }
            prefs.edit().putString(KEY_JSON, json.toString()).apply()
            return snapshot(prefs)
        }

        /** All settings with defaults filled in; unknown UI keys pass through untouched. */
        fun snapshot(prefs: SharedPreferences): Map<String, Any> {
            val merged = IslandSettings.load(prefs).toJson()
            val raw = readJson(prefs)
            for (key in raw.keys()) merged.put(key, raw.get(key))
            return merged.keys().asSequence()
                .filter { merged.get(it) != null }
                .associateWith { merged.get(it) as Any }
        }

        private fun readJson(prefs: SharedPreferences): JSONObject = try {
            JSONObject(prefs.getString(KEY_JSON, "{}") ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        }
    }

    private lateinit var windowManager: WindowManager
    private lateinit var prefs: SharedPreferences
    private val mainHandler = Handler(Looper.getMainLooper())
    private val artExecutor = Executors.newSingleThreadExecutor()
    private val artCache = object : android.util.LruCache<String, android.graphics.Bitmap>(8) {}

    private var settings = IslandSettings()
    private var overlayView: View? = null
    private var params: WindowManager.LayoutParams? = null
    private var dismissed = false
    private var lastMediaId: String? = null
    private var requestedArtKey: String? = null
    private var loadingArtKey: String? = null
    private var lastActiveAt = 0L
    private var hiddenSince = 0L
    private var lastPlaying: Boolean? = null
    private var pendingTrackFade = false
    private var nextText: TextView? = null
    private var arabicUi = false
    private var wasPlaying = false
    private lateinit var timeRow: LinearLayout
    private lateinit var mainRow: LinearLayout
    private lateinit var handleIcon: ImageView
    private var modeAnimating = false
    private var hiddenHandle = false

    private lateinit var root: LinearLayout
    private lateinit var artwork: ImageView
    private lateinit var infoColumn: LinearLayout
    private lateinit var title: TextView
    private lateinit var artist: TextView
    private lateinit var progress: ProgressBar
    private lateinit var timeText: TextView
    private lateinit var bars: IslandBars
    private lateinit var playButton: ImageButton
    private lateinit var controls: LinearLayout
    private lateinit var controlsPlay: ImageButton

    private val accent: Int get() = parseColor(settings.color)

    private val tick = object : Runnable {
        override fun run() {
            try {
                update()
            } catch (t: Throwable) {
                // A decorative overlay must never take the playback process down.
                if (t is OutOfMemoryError) {
                    artCache.evictAll()
                    removeOverlay()
                }
            }
            val visible = overlayView != null
            val animated = visible && (
                settings.animEqualizer || settings.animWaveform ||
                    settings.animPulse || settings.animBreathing || settings.animArtwork
                )
            // Adaptive tick: fast only while an animated island is visible.
            val delay = when {
                !visible -> 800L
                animated -> 200L
                else -> 500L
            }
            mainHandler.postDelayed(this, delay)
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        settings = IslandSettings.load(prefs)
        arabicUi = prefs.getString("ui_language", "en") == "ar"
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        settings = IslandSettings.load(prefs)
        // Apply live changes from the studio while the island is visible.
        if (overlayView != null) runCatching {
            applyMode()
            applyStyle()
        }
        mainHandler.removeCallbacks(tick)
        mainHandler.post(tick)
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        val view = overlayView ?: return
        val lp = params ?: return
        applySize(lp)
        clamp(lp, view)
        runCatching { windowManager.updateViewLayout(view, lp) }
    }

    override fun onDestroy() {
        removeOverlay()
        mainHandler.removeCallbacksAndMessages(null)
        artExecutor.shutdownNow()
        super.onDestroy()
    }

    // ------------------------------------------------------------------ state

    private fun update() {
        if (!settings.enabled || !Settings.canDrawOverlays(this)) {
            removeOverlay()
            stopSelf()
            return
        }
        val playback = PlaybackService.instance
        val player = playback?.player
        if (player == null) {
            removeOverlay()
            return
        }
        val currentId = player.currentMediaItem?.mediaId
        if (currentId != lastMediaId) {
            lastMediaId = currentId
            dismissed = false
            pendingTrackFade = true
        }
        val playing = player.isPlaying
        // A swipe-dismissed island comes back when playback resumes,
        // not only when the track changes.
        if (playing && !wasPlaying) dismissed = false
        wasPlaying = playing
        // Buffering and track changes briefly report isPlaying=false while
        // playWhenReady stays true: the island must not disappear for that.
        val active = playing || player.playWhenReady
        val now = android.os.SystemClock.elapsedRealtime()
        if (active) lastActiveAt = now
        val withinGrace = now - lastActiveAt < GRACE_MS
        val hasQueue = player.mediaItemCount > 0
        val visible = !dismissed && when (settings.visibility) {
            0 -> active || withinGrace
            1 -> (active || withinGrace) && !appVisible
            2 -> hasQueue
            else -> false
        }
        if (!visible) {
            removeOverlay()
            if (hiddenSince == 0L) hiddenSince = now
            // Never stop while playback is active: the island may be hidden
            // only because the app is visible ("background only" mode) and
            // must come back as soon as the user leaves it.
            else if (now - hiddenSince > HIDDEN_TIMEOUT_MS && !active) stopSelf()
            return
        }
        hiddenSince = 0L
        ensureOverlay()
        updateContent(player)
    }

    // ------------------------------------------------------------------ view

    private fun ensureOverlay() {
        if (overlayView != null) return
        if (!Settings.canDrawOverlays(this)) return
        val view = buildView()
        val lp = buildParams(view)
        try {
            windowManager.addView(view, lp)
        } catch (_: Exception) {
            return
        }
        overlayView = view
        params = lp
        PlaybackService.instance?.setIslandSpectrumEnabled(true)
        applyMode()
        applyStyle()
        // Soft entrance instead of a hard pop.
        view.alpha = 0f
        view.scaleX = 0.9f
        view.scaleY = 0.9f
        view.animate()
            .alpha(1f)
            .scaleX(1f)
            .scaleY(1f)
            .setDuration(260L)
            .setInterpolator(android.view.animation.OvershootInterpolator(0.8f))
            .start()
        root.post {
            clamp(lp, root)
            runCatching { windowManager.updateViewLayout(root, lp) }
        }
    }

    private fun removeOverlay() {
        val view = overlayView ?: return
        overlayView = null
        params = null
        lastPlaying = null
        modeAnimating = false
        hiddenHandle = false
        view.animate().cancel()
        view.scaleX = 1f
        view.scaleY = 1f
        view.alpha = 1f
        PlaybackService.instance?.setIslandSpectrumEnabled(false)
        runCatching { windowManager.removeView(view) }
    }

    private fun buildView(): View {
        val margin = dp(10)
        root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(margin, dp(8), margin, dp(8))
            elevation = dpF((settings.shadow * 12).coerceIn(0f, 1f))
        }
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        mainRow = row
        // Tiny handle shown while the island is hidden by the user.
        handleIcon = ImageView(this).apply {
            setImageResource(R.drawable.ic_stat_a)
            setColorFilter(Color.WHITE)
            visibility = View.GONE
            layoutParams = LinearLayout.LayoutParams(dp(20), dp(20)).apply { gravity = Gravity.CENTER }
        }
        root.addView(handleIcon)
        artwork = ImageView(this).apply {
            scaleType = ImageView.ScaleType.CENTER_CROP
            clipToOutline = true
            outlineProvider = android.view.ViewOutlineProvider.BACKGROUND
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpF(12f)
                setColor(Color.argb(30, 255, 255, 255))
            }
        }
        val info = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(10), 0, dp(8), 0)
        }
        infoColumn = info
        title = TextView(this).apply {
            setTextColor(Color.WHITE)
            setTypeface(typeface, Typeface.BOLD)
            ellipsize = TextUtils.TruncateAt.MARQUEE
            isSingleLine = true
            marqueeRepeatLimit = -1
            isSelected = true
        }
        artist = TextView(this).apply {
            setTextColor(Color.WHITE)
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        nextText = TextView(this).apply {
            setTextColor(Color.WHITE)
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
            textSize = 10f
            visibility = View.GONE
        }
        progress = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 1000
            progressTintList = android.content.res.ColorStateList.valueOf(accent)
            progressBackgroundTintList =
                android.content.res.ColorStateList.valueOf(Color.argb(40, 255, 255, 255))
            minHeight = dp(2)
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(2),
            ).apply { topMargin = dp(4) }
        }
        val timeRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        this.timeRow = timeRow
        timeText = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 10f
        }
        timeRow.addView(timeText)
        // Drag on the progress line to seek inside the current track.
        progress.setOnTouchListener { v, e ->
            val p = PlaybackService.instance?.player ?: return@setOnTouchListener false
            if (p.duration <= 0) return@setOnTouchListener false
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN, MotionEvent.ACTION_MOVE -> {
                    val fraction = (e.x / v.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                    progress.progress = (fraction * 1000).toInt()
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val fraction = (e.x / v.width.coerceAtLeast(1)).coerceIn(0f, 1f)
                    p.seekTo((fraction * p.duration).toLong())
                    haptic()
                    true
                }
                else -> false
            }
        }
        info.addView(title)
        info.addView(artist)
        info.addView(nextText)
        info.addView(progress)
        info.addView(timeRow)
        bars = IslandBars(this)
        bars.setOnClickListener {
            // The equalizer glyph opens the full media card.
            haptic()
            switchMode(2)
        }
        playButton = iconButton(R.drawable.ic_shortcut_play) {
            PlaybackService.instance?.togglePlay()
        }
        val closeButton = iconButton(R.drawable.ic_shortcut_close) {
            if (settings.mode == 2) switchMode(1) else setHandle(true)
        }
        row.addView(
            artwork,
            LinearLayout.LayoutParams(dp(40), dp(40)),
        )
        row.addView(info, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        row.addView(bars, LinearLayout.LayoutParams(dp(30), dp(24)))
        row.addView(playButton, LinearLayout.LayoutParams(dp(36), dp(36)).apply { marginStart = dp(6) })
        row.addView(closeButton, LinearLayout.LayoutParams(dp(30), dp(30)).apply { marginStart = dp(2) })
        controls = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(0, dp(6), 0, 0)
        }
        controls.addView(iconButton(R.drawable.ic_shortcut_prev) {
            PlaybackService.instance?.player?.let { p ->
                if (p.hasPreviousMediaItem()) p.seekToPreviousMediaItem()
            }
        }, LinearLayout.LayoutParams(dp(40), dp(40)))
        controlsPlay = iconButton(R.drawable.ic_shortcut_play) {
            PlaybackService.instance?.togglePlay()
        }
        controls.addView(controlsPlay, LinearLayout.LayoutParams(dp(40), dp(40)))
        controls.addView(iconButton(R.drawable.ic_shortcut_next) {
            PlaybackService.instance?.player?.let { p ->
                if (p.hasNextMediaItem()) p.seekToNextMediaItem()
            }
        }, LinearLayout.LayoutParams(dp(40), dp(40)))
        root.addView(row, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        root.addView(controls, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        root.setOnTouchListener(touchListener)
        applyMode()
        applyStyle()
        return root
    }

    private fun iconButton(iconRes: Int, onClick: () -> Unit): ImageButton =
        ImageButton(this).apply {
            setImageResource(iconRes)
            setBackgroundColor(Color.TRANSPARENT)
            setColorFilter(Color.WHITE)
            scaleType = ImageView.ScaleType.FIT_CENTER
            setOnClickListener { onClick() }
        }

    // ------------------------------------------------------------------ styles

    private fun applyStyle() {
        if (overlayView == null) return
        root.background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dpF(settings.radius.toFloat())
            val alpha = (settings.opacity.coerceIn(0.2f, 1f) * 255).toInt()
            if (settings.animColor && settings.gradient) {
                // Deep black base with a subtle tint of the accent on the right.
                orientation = GradientDrawable.Orientation.LEFT_RIGHT
                setColors(
                    intArrayOf(
                        Color.argb(alpha, 8, 8, 10),
                        Color.argb(
                            alpha,
                            (Color.red(accent) / 4 + 6),
                            (Color.green(accent) / 4 + 6),
                            (Color.blue(accent) / 4 + 6),
                        ),
                    ),
                )
            } else {
                setColor(Color.argb(alpha, 8, 8, 10))
            }
            val strokeWidth = (1 + settings.glow * 3).toInt().coerceAtLeast(1)
            if (settings.border || settings.glow > 0f) {
                setStroke(
                    dp(strokeWidth),
                    Color.argb(
                        (70 + settings.glow * 150).toInt().coerceIn(0, 255),
                        Color.red(accent), Color.green(accent), Color.blue(accent),
                    ),
                )
            }
        }
        root.elevation = dpF((settings.shadow * 12).coerceIn(0f, 1f))
        val card = settings.mode == 2 && settings.cardStyle == 1
        title.textSize = if (card) settings.textSize + 2 else settings.textSize
        title.ellipsize = if (settings.staticTitle) TextUtils.TruncateAt.END else TextUtils.TruncateAt.MARQUEE
        if (bars.levels.size != settings.barCount) bars.levels = FloatArray(settings.barCount)
        artist.textSize = (settings.textSize - 3).coerceAtLeast(9f)
        playButton.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(accent)
        }
        playButton.setColorFilter(Color.BLACK)
        progress.progressTintList = android.content.res.ColorStateList.valueOf(accent)
        bars.accent = accent
        bars.invalidate()
        val lp = params ?: return
        applySize(lp)
        runCatching { windowManager.updateViewLayout(root, lp) }
    }

    private fun applyMode() {
        if (hiddenHandle) {
            handleIcon.visibility = View.VISIBLE
            mainRow.visibility = View.GONE
            controls.visibility = View.GONE
            val lp = params ?: return
            lp.width = dp(64)
            lp.height = dp(36)
            runCatching { windowManager.updateViewLayout(root, lp) }
            return
        }
        handleIcon.visibility = View.GONE
        mainRow.visibility = View.VISIBLE
        val expanded = settings.mode == 2
        val compact = settings.mode == 1
        val card = expanded && settings.cardStyle == 1
        val showControls = expanded || (compact && settings.compactControls)
        controls.visibility = if (showControls) View.VISIBLE else View.GONE
        controls.setPadding(0, if (card) dp(10) else dp(6), 0, if (card) dp(2) else 0)
        progress.visibility = if (expanded) View.VISIBLE else View.GONE
        artist.visibility = if (expanded || card) View.VISIBLE else View.GONE
        infoColumn.visibility = if (settings.mode == 0) View.GONE else View.VISIBLE
        playButton.visibility = if (showControls) View.GONE else View.VISIBLE
        timeRow.visibility = if (expanded && settings.showTime) View.VISIBLE else View.GONE
        val artSize = when {
            card -> settings.artSize.coerceAtLeast(64)
            expanded -> settings.artSize
            compact -> 40
            else -> 22
        }
        artwork.layoutParams = LinearLayout.LayoutParams(dp(artSize), dp(artSize))
        bars.visibility = if (settings.mode == 0 && !settings.animMinimal) View.INVISIBLE else View.VISIBLE
        val lp = params ?: return
        if (lp.height != WindowManager.LayoutParams.WRAP_CONTENT) {
            lp.height = WindowManager.LayoutParams.WRAP_CONTENT
        }
        applySize(lp)
        runCatching { windowManager.updateViewLayout(root, lp) }
    }

    // ------------------------------------------------------------------ layout

    private fun buildParams(view: View): WindowManager.LayoutParams {
        val lp = WindowManager.LayoutParams(
            dp(settings.width),
            WindowManager.LayoutParams.WRAP_CONTENT,
            if (Build.VERSION.SDK_INT >= 26) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            },
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        )
        lp.gravity = Gravity.TOP or Gravity.START
        applySize(lp)
        applyPosition(lp)
        return lp
    }

    private fun applySize(lp: WindowManager.LayoutParams) {
        val screen = resources.displayMetrics.widthPixels
        val wanted = when (settings.mode) {
            2 -> settings.width
            1 -> settings.width.coerceAtMost(280)
            else -> 150
        }
        lp.width = dp(wanted).coerceIn(dp(110), screen)
        applyPosition(lp)
    }

    private fun applyPosition(lp: WindowManager.LayoutParams) {
        val dm = resources.displayMetrics
        val width = if (lp.width > 0) lp.width else dp(settings.width)
        lp.x = when (settings.position) {
            0 -> ((dm.widthPixels - width) / 2).coerceAtLeast(0)
            1 -> dp(8)
            2 -> (dm.widthPixels - width - dp(8)).coerceAtLeast(0)
            else -> settings.offsetX
        }
        lp.y = if (settings.position == 3) settings.offsetY else dp(28)
    }

    private fun clamp(lp: WindowManager.LayoutParams, view: View): WindowManager.LayoutParams {
        val dm = resources.displayMetrics
        val width = if (lp.width > 0) lp.width else view.width.coerceAtLeast(0)
        lp.x = lp.x.coerceIn(0, (dm.widthPixels - width).coerceAtLeast(0))
        lp.y = lp.y.coerceIn(0, (dm.heightPixels - dp(60)).coerceAtLeast(0))
        return lp
    }

    private fun savePosition(lp: WindowManager.LayoutParams) {
        settings = settings.copy(position = 3, offsetX = lp.x, offsetY = lp.y)
        persistSettings()
    }

    private fun persistSettings() = persist(prefs, settings)

    // ------------------------------------------------------------------ content

    private fun updateContent(player: androidx.media3.common.Player) {
        if (overlayView == null) return
        val newTitle = player.mediaMetadata.title ?: "A"
        if (title.text != newTitle) title.text = newTitle
        val newArtist = player.mediaMetadata.artist ?: ""
        if (artist.text != newArtist) artist.text = newArtist
        val duration = player.duration
        val position = player.currentPosition.coerceAtLeast(0L)
        if (duration > 0) {
            val value = ((position * 1000) / duration).toInt().coerceIn(0, 1000)
            if (progress.progress != value) progress.progress = value
            val time = "${clock(position)} / ${clock(duration)}"
            if (timeText.text != time) timeText.text = time
        } else {
            if (progress.progress != 0) progress.progress = 0
            val time = clock(position)
            if (timeText.text != time) timeText.text = time
        }
        val playing = player.isPlaying
        if (lastPlaying != playing) {
            lastPlaying = playing
            playButton.setImageResource(if (playing) R.drawable.ic_shortcut_pause else R.drawable.ic_shortcut_play)
            playButton.setColorFilter(Color.BLACK)
            controlsPlay.setImageResource(if (playing) R.drawable.ic_shortcut_pause else R.drawable.ic_shortcut_play)
            controlsPlay.setColorFilter(Color.WHITE)
        }
        loadArtwork(player.mediaMetadata.artworkUri)
        updateBars()
        val t = (android.os.SystemClock.elapsedRealtime() % 2000L) / 2000f
        if (!modeAnimating) {
            var scale = 1f
            if (settings.animBreathing) scale *= 1f + 0.02f * sin(t * 2 * Math.PI).toFloat()
            if (settings.beatPulse && settings.animPulse) {
                val level = PlaybackService.instance?.bassEnergy()?.coerceIn(0f, 1f) ?: 0f
                scale *= 1f + 0.035f * level
            }
            root.scaleX = scale
            root.scaleY = scale
        }
        if (settings.animPulse) {
            playButton.alpha = 0.75f + 0.25f * (0.5f + 0.5f * sin(t * 2 * Math.PI).toFloat())
        } else {
            playButton.alpha = 1f
        }
        if (settings.animArtwork) {
            artwork.rotation = (t * 360f) % 360f
        } else {
            artwork.rotation = 0f
        }
        // "Up next" line in expanded mode.
        val nextView = nextText
        if (nextView != null) {
            val nextIndex = player.nextMediaItemIndex
            val nextTitle = if (nextIndex >= 0 && nextIndex < player.mediaItemCount) {
                player.getMediaItemAt(nextIndex).mediaMetadata.title?.toString() ?: ""
            } else {
                ""
            }
            if (settings.mode == 2 && settings.showNext && nextTitle.isNotEmpty()) {
                val line = (if (arabicUi) "التالي: " else "Next: ") + nextTitle
                if (nextView.text != line) nextView.text = line
                nextView.visibility = View.VISIBLE
            } else {
                nextView.visibility = View.GONE
            }
        }
        // Soft cross-fade of the texts when the track changes.
        if (pendingTrackFade) {
            pendingTrackFade = false
            title.alpha = 0f
            artist.alpha = 0f
            title.animate().alpha(1f).setDuration(360L).start()
            artist.animate().alpha(1f).setDuration(420L).start()
        }
    }

    private fun updateBars() {
        val spectrum = PlaybackService.instance?.spectrumSnapshot()
        val levels = bars.levels
        var changed = false
        for (i in levels.indices) {
            val target = if (spectrum != null && spectrum.isNotEmpty() && settings.animEqualizer) {
                spectrum.getOrElse(i * spectrum.size / levels.size) { 0f }
            } else if (settings.animWaveform) {
                val t = (android.os.SystemClock.elapsedRealtime() % 900L) / 900f
                (0.5f + 0.5f * sin((t * 2 * Math.PI + i * 0.9).toFloat())).coerceIn(0f, 1f)
            } else {
                0f
            }
            val next = levels[i] * 0.6f + target * 0.4f
            if (abs(next - levels[i]) > 0.004f) changed = true
            levels[i] = next
        }
        if (changed) bars.invalidate()
    }

    private fun loadArtwork(uri: android.net.Uri?) {
        if (uri == null) return // Keep the previous cover instead of flickering.
        val key = uri.toString()
        if (key == requestedArtKey && artwork.drawable != null) return
        requestedArtKey = key
        artCache.get(key)?.let {
            artwork.setImageBitmap(it)
            return
        }
        if (key == loadingArtKey) return
        loadingArtKey = key
        artExecutor.execute {
            val bitmap = runCatching {
                val bounds = android.graphics.BitmapFactory.Options().apply { inJustDecodeBounds = true }
                contentResolver.openInputStream(uri)?.use {
                    android.graphics.BitmapFactory.decodeStream(it, null, bounds)
                }
                if (bounds.outWidth <= 0) return@runCatching null
                var sample = 1
                while (bounds.outWidth / sample > 256) sample *= 2
                val options = android.graphics.BitmapFactory.Options().apply { inSampleSize = sample }
                contentResolver.openInputStream(uri)?.use {
                    android.graphics.BitmapFactory.decodeStream(it, null, options)
                }
            }.getOrNull() ?: return@execute
            artCache.put(key, bitmap)
            mainHandler.post {
                if (loadingArtKey == key) loadingArtKey = null
                if (overlayView != null && requestedArtKey == key) {
                    artwork.setImageBitmap(bitmap)
                    // Soft fade-in instead of an abrupt image swap.
                    artwork.alpha = 0.2f
                    artwork.animate().alpha(1f).setDuration(260L).start()
                }
            }
        }
    }

    // ------------------------------------------------------------------ touch

    private var downX = 0f
    private var downY = 0f
    private var startX = 0
    private var startY = 0
    private var dragging = false
    private var longPressed = false

    private val longPress = Runnable {
        longPressed = true
        try {
            // Consumed by the Flutter UI to open the island studio.
            prefs.edit().putBoolean("island_studio_request", true).apply()
            startActivity(
                Intent(this, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        } catch (_: Exception) {
        }
    }

    private val touchListener = View.OnTouchListener { _, event ->
        val lp = params ?: return@OnTouchListener false
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                downX = event.rawX
                downY = event.rawY
                startX = lp.x
                startY = lp.y
                dragging = false
                longPressed = false
                mainHandler.postDelayed(longPress, 550L)
                true
            }
            MotionEvent.ACTION_MOVE -> {
                val dx = event.rawX - downX
                val dy = event.rawY - downY
                if (abs(dx) > dp(6) || abs(dy) > dp(6)) {
                    dragging = true
                    mainHandler.removeCallbacks(longPress)
                }
                if (dragging) {
                    lp.x = startX + dx.toInt()
                    lp.y = startY + dy.toInt()
                    clamp(lp, root)
                    runCatching { windowManager.updateViewLayout(root, lp) }
                }
                true
            }
            MotionEvent.ACTION_UP -> {
                mainHandler.removeCallbacks(longPress)
                if (!dragging && !longPressed) {
                    val dy = event.rawY - downY
                    if (abs(dy) > dp(48)) {
                        dismissed = true
                        removeOverlay()
                    } else {
                        haptic()
                        if (hiddenHandle) {
                            setHandle(false)
                        } else if (settings.mode == 2) {
                            switchMode(1)
                        } else {
                            setHandle(true)
                        }
                    }
                } else if (dragging) {
                    snapEdges(lp)
                    savePosition(lp)
                }
                true
            }
            MotionEvent.ACTION_CANCEL -> {
                mainHandler.removeCallbacks(longPress)
                true
            }
            else -> false
        }
    }

    /** Light tactile feedback for taps and seeks. */
    private fun haptic() {
        runCatching { root.performHapticFeedback(android.view.HapticFeedbackConstants.VIRTUAL_KEY) }
    }

    /** Snaps the island to the nearest edge only when dragged close to it. */
    private fun snapEdges(lp: WindowManager.LayoutParams) {
        val dm = resources.displayMetrics
        val width = root.width.coerceAtLeast(1)
        val center = lp.x + width / 2
        when {
            center < dm.widthPixels * 0.14f -> lp.x = dp(8)
            center > dm.widthPixels * 0.86f -> lp.x = dm.widthPixels - width - dp(8)
        }
        clamp(lp, root)
        runCatching { windowManager.updateViewLayout(root, lp) }
    }

    /** Expands or collapses with a soft press animation. */
    private fun switchMode(next: Int) {
        val view = overlayView ?: return
        if (settings.mode == next && !hiddenHandle) return
        hiddenHandle = false
        modeAnimating = true
        view.animate().cancel()
        view.animate()
            .scaleX(0.94f)
            .scaleY(0.94f)
            .alpha(0.55f)
            .setDuration(130L)
            .withEndAction {
                settings = settings.copy(mode = next)
                persistSettings()
                applyMode()
                view.animate()
                    .scaleX(1f)
                    .scaleY(1f)
                    .alpha(1f)
                    .setDuration(330L)
                    .setInterpolator(android.view.animation.DecelerateInterpolator())
                    .withEndAction { modeAnimating = false }
                    .start()
            }
            .start()
    }

    /** Hides the island into a tiny handle (or brings it back), with a fade. */
    private fun setHandle(hidden: Boolean) {
        val view = overlayView ?: return
        if (hiddenHandle == hidden) return
        modeAnimating = true
        view.animate().cancel()
        view.animate()
            .alpha(0f)
            .scaleX(0.9f)
            .scaleY(0.9f)
            .setDuration(120L)
            .withEndAction {
                hiddenHandle = hidden
                applyMode()
                view.animate()
                    .alpha(1f)
                    .scaleX(1f)
                    .scaleY(1f)
                    .setDuration(260L)
                    .withEndAction { modeAnimating = false }
                    .start()
            }
            .start()
    }

    // ------------------------------------------------------------------ helpers

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()
    private fun dpF(value: Float): Float = value * resources.displayMetrics.density
    private fun parseColor(hex: String): Int = try { Color.parseColor(hex) } catch (_: Exception) { Color.RED }

    private fun clock(ms: Long): String {
        val total = (ms / 1000).coerceAtLeast(0)
        val m = total / 60
        val s = total % 60
        return "%d:%02d".format(m, s)
    }

    private inner class IslandBars(context: Context) : View(context) {
        var levels = FloatArray(6)
        var accent = Color.RED
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            .apply { style = Paint.Style.FILL }

        override fun onDraw(canvas: Canvas) {
            if (width <= 0 || height <= 0) return
            val n = levels.size
            val gap = width * 0.18f / n
            val barWidth = ((width - gap * (n - 1)) / n).coerceAtLeast(1f)
            for (i in 0 until n) {
                val level = levels[i].coerceIn(0f, 1f)
                val h = (height * (0.12f + 0.88f * level)).coerceAtLeast(barWidth)
                val left = i * (barWidth + gap)
                val top = (height - h) / 2f
                paint.color = Color.argb(
                    (110 + 145 * level).toInt().coerceIn(0, 255),
                    Color.red(accent), Color.green(accent), Color.blue(accent),
                )
                canvas.drawRoundRect(
                    left, top, left + barWidth, top + h,
                    barWidth / 2f, barWidth / 2f, paint,
                )
            }
        }
    }
}
data class IslandSettings(
    val enabled: Boolean = false,
    val visibility: Int = 0,
    val mode: Int = 1,
    val color: String = "#E10600",
    val width: Int = 320,
    val radius: Int = 26,
    val opacity: Float = 0.95f,
    val artSize: Int = 96,
    val textSize: Float = 14f,
    val border: Boolean = true,
    val shadow: Float = 0.5f,
    val glow: Float = 0.4f,
    val position: Int = 0,
    val offsetX: Int = 0,
    val offsetY: Int = 28,
    val animEqualizer: Boolean = true,
    val animWaveform: Boolean = false,
    val animPulse: Boolean = true,
    val animBreathing: Boolean = false,
    val animArtwork: Boolean = false,
    val animColor: Boolean = true,
    val animMinimal: Boolean = false,
    val gradient: Boolean = true,
    val showNext: Boolean = true,
    val showTime: Boolean = true,
    val staticTitle: Boolean = false,
    val barCount: Int = 6,
    val compactControls: Boolean = false,
    val beatPulse: Boolean = true,
    val cardStyle: Int = 0,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("enabled", enabled)
        put("visibility", visibility)
        put("mode", mode)
        put("color", color)
        put("width", width)
        put("radius", radius)
        put("opacity", opacity.toDouble())
        put("artSize", artSize)
        put("textSize", textSize.toDouble())
        put("border", border)
        put("shadow", shadow.toDouble())
        put("glow", glow.toDouble())
        put("position", position)
        put("offsetX", offsetX)
        put("offsetY", offsetY)
        put("animEqualizer", animEqualizer)
        put("animWaveform", animWaveform)
        put("animPulse", animPulse)
        put("animBreathing", animBreathing)
        put("animArtwork", animArtwork)
        put("animColor", animColor)
        put("animMinimal", animMinimal)
        put("gradient", gradient)
        put("showNext", showNext)
        put("showTime", showTime)
        put("staticTitle", staticTitle)
        put("barCount", barCount)
        put("compactControls", compactControls)
        put("beatPulse", beatPulse)
        put("cardStyle", cardStyle)
    }

    companion object {
        fun load(prefs: SharedPreferences): IslandSettings {
            val raw = prefs.getString("island_json", null)
            val o = try {
                if (raw.isNullOrBlank()) JSONObject() else JSONObject(raw)
            } catch (_: Exception) {
                JSONObject()
            }
            return IslandSettings(
                enabled = o.optBoolean("enabled", false),
                visibility = o.optInt("visibility", 0).coerceIn(0, 3),
                mode = o.optInt("mode", 1).coerceIn(0, 2),
                color = o.optString("color", "#E10600"),
                width = o.optInt("width", 320).coerceIn(180, 640),
                radius = o.optInt("radius", 26).coerceIn(0, 48),
                opacity = o.optDouble("opacity", 0.95).toFloat().coerceIn(0.2f, 1f),
                artSize = o.optInt("artSize", 96).coerceIn(48, 180),
                textSize = o.optDouble("textSize", 14.0).toFloat().coerceIn(10f, 22f),
                border = o.optBoolean("border", true),
                shadow = o.optDouble("shadow", 0.5).toFloat().coerceIn(0f, 1f),
                glow = o.optDouble("glow", 0.4).toFloat().coerceIn(0f, 1f),
                position = o.optInt("position", 0).coerceIn(0, 3),
                offsetX = o.optInt("offsetX", 0),
                offsetY = o.optInt("offsetY", 28),
                animEqualizer = o.optBoolean("animEqualizer", true),
                animWaveform = o.optBoolean("animWaveform", false),
                animPulse = o.optBoolean("animPulse", true),
                animBreathing = o.optBoolean("animBreathing", false),
                animArtwork = o.optBoolean("animArtwork", false),
                animColor = o.optBoolean("animColor", true),
                animMinimal = o.optBoolean("animMinimal", false),
                gradient = o.optBoolean("gradient", true),
                showNext = o.optBoolean("showNext", true),
                showTime = o.optBoolean("showTime", true),
                staticTitle = o.optBoolean("staticTitle", false),
                barCount = o.optInt("barCount", 6).coerceIn(3, 10),
                compactControls = o.optBoolean("compactControls", false),
                beatPulse = o.optBoolean("beatPulse", true),
                cardStyle = o.optInt("cardStyle", 0).coerceIn(0, 1),
            )
        }
    }
}
