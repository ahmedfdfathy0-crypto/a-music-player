part of '../main.dart';

// ---------------------------------------------------------------------------
// Home
// ---------------------------------------------------------------------------

/// Normalizes a library search query for matching (Phase 02 search contract).
///
/// - lowercases and trims,
/// - collapses runs of whitespace to a single space,
/// - strips Arabic diacritics/diacritic-like characters,
/// - folds common Arabic letter variants for ASCII/English search matching.
String normalizeSearchQuery(String input) {
  var x = input.toLowerCase().trim();
  x = x.replaceAll(RegExp(r'\s+'), ' ');
  // Safe Arabic fold for search matching.
  x = x
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp('[إأآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');
  return x;
}

/// Returns whether [track] matches the search [query] (the query is
/// normalized here; an empty query matches all tracks).
bool trackMatchesSearchQuery(String query, Track track) {
  final q = normalizeSearchQuery(query);
  if (q.isEmpty) return true;
  return normalizeSearchQuery(track.title).contains(q) ||
      normalizeSearchQuery(track.artist).contains(q) ||
      normalizeSearchQuery(track.album).contains(q);
}

/// Compares two [Track]s for a library sort mode (mirrors the historical
/// `_visible` sort switch: 1 artist asc, 2 album asc, 3 duration desc,
/// 4 dateAdded desc, 5 rating desc, 6 play count desc, 7 recency, default title).
int compareTracksForSortMode(
  Track a,
  Track b,
  int sortMode, {
  Map<String, int> playCounts = const {},
  Map<String, int> ratings = const {},
  List<Map<String, dynamic>> recent = const [],
}) {
  switch (sortMode) {
    case 1:
      return a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
    case 2:
      return a.album.toLowerCase().compareTo(b.album.toLowerCase());
    case 3:
      return b.durationMs.compareTo(a.durationMs);
    case 4:
      return b.dateAdded.compareTo(a.dateAdded);
    case 5:
      return (ratings[b.id] ?? 0).compareTo(ratings[a.id] ?? 0);
    case 6:
      return (playCounts[b.id] ?? 0).compareTo(playCounts[a.id] ?? 0);
    case 7: {
      final order = {
        for (var i = 0; i < recent.length; i++) '${recent[i]['id']}': i
      };
      return (order[a.id] ?? 1 << 30).compareTo(order[b.id] ?? 1 << 30);
    }
    default:
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }
}

/// Returns whether [track] passes the library list [filter] (0=All,
/// 1=Favorites only, 2=Recently played only, 3=Played only).
bool trackPassesLibraryFilter(
  int filter,
  Track track, {
  Set<String> favorites = const {},
  Set<String> recentIds = const {},
  Map<String, int> playCounts = const {},
}) {
  if (filter == 1 && !favorites.contains(track.id)) return false;
  if (filter == 2 && !recentIds.contains(track.id)) return false;
  if (filter == 3 && (playCounts[track.id] ?? 0) == 0) return false;
  return true;
}

/// Resolves the Now Playing display duration: prefer a positive duration
/// from the authoritative playback state, otherwise use the track duration.
int resolveNowPlayingDuration(int? stateDurationMs, int trackDurationMs) {
  final d = stateDurationMs ?? 0;
  return d > 0 ? d : trackDurationMs;
}

/// Clamps a seek/position value into the display range for the given
/// duration (upper bound falls back to 1.0 when the duration is not positive).
double clampNowPlayingPosition(double position, int duration) {
  return position.clamp(0.0, nowPlayingSliderMax(duration));
}

/// Returns the slider upper bound for a duration (1.0 when unknown/non-positive).
double nowPlayingSliderMax(int duration) => duration > 0 ? duration.toDouble() : 1.0;


class PlayerHome extends StatefulWidget {
  const PlayerHome({super.key, required this.settings});
  final SettingsController settings;

  @override
  State<PlayerHome> createState() => _PlayerHomeState();
}

class _PlayerHomeState extends State<PlayerHome> with WidgetsBindingObserver {
  final _search = TextEditingController();
  static final Map<String, Future<Uint8List?>> _artCache = {};

  List<Track> _tracks = [];
  List<Track> _rawTracks = [];
  String _lastTagOverrideSource = '';
  Map<dynamic, dynamic> _state = {};
  int _tab = 0;
  bool _isTv = false;
  bool _vinyl = false;
  bool? _tvOverride;
  // Desktop (foobar-style) shell state.
  String _desktopPlaylist = '';
  String _desktopSortId = 'title';
  bool _desktopSortAsc = true;
  String _desktopPanel = 'properties';
  bool _desktopRightOpen = true;
  bool _desktopLeftOpen = true;
  String _desktopMode = 'custom';
  List<Track> _desktopSelection = const [];
  Set<String> _desktopHiddenColumns = const {};
  Set<String> _desktopClosedTabs = const {};
  Map<String, double> _desktopColumnWidths = const {};
  Timer? _desktopSaveTimer;
  final FocusNode _desktopSearchFocus = FocusNode(debugLabel: 'desktop-search');
  bool _loading = true;
  String? _error;
  String? _lastPlayerError;
  String _lastTrackId = '';
  final Map<String, int> _bookPositionsLive = {};
  bool _wasPlaying = false;
  int _filter = 0;
  // Advanced search: 0/'' means "any".
  int _advDuration = 0;
  String _advFormat = '';
  int _advBitrate = 0;
  int _advYear = 0;
  List<Map<String, dynamic>> _recent = [];
  Map<String, int> _playCounts = {};
  Map<String, int> _dailyPlays = {};
  int _listenedMs = 0;
  Timer? _ticker;
  Timer? _updateTimer;
  Map<String, dynamic>? _availableUpdate;
  Map<String, dynamic> _updateState = {};
  Timer? _updatePoll;
  Timer? _updateInterval;
  Timer? _lyricsTimer;
  DateTime? _lastUpdateCheck;
  DateTime? _lastDownloadAt;
  int _lastDownloadedBytes = 0;
  int? _etaSeconds;
  double? _seekDrag;
  double? _volumeDrag;
  IslandSettings _islandSettings = const IslandSettings();
  bool _islandStudioOpen = false;
  bool _islandPressed = false;
  bool _islandExpanded = false;
  bool _welcomeShown = false;
  bool _focusMode = false;
  bool _lyricsOnArt = false;
  bool _downloadingAllLyrics = false;
  bool _lyricsCancel = false;
  int _lyricsDone = 0;
  int _lyricsTotal = 0;
  Map<String, dynamic> _output = {};
  String? _lastAutoOutput;
  String? _lastOutputKey;
  Color? _moodColor;
  Map<String, dynamic> _dsp = {
    'processed': false,
    'mode': 'airpods',
    'bass': 0.0,
    'clarity': 0.35,
    'spatial': false,
    'orbitSpeed': 1.0,
    'orbitDepth': 0.6,
    'orbitDirection': 1,
    'eqEnabled': false,
    'eqGains': <double>[0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'eqPreamp': 0.0,
    'resample96k': false,
    'upmix71': false,
    'bassMono': false,
    'stereoWidth': 1.0,
    'karaoke': false,
    'karaokeAmount': 0.8,
    'subBass': 0.0,
    'noiseGate': 0.0,
    'denoise': 0.0,
    'crossfeed': 0.0,
    'nightMode': false,
    'skipSilence': false,
    'crossfadeMs': 0,
    'gapless': true,
    'replayGain': false,
    'replayGainAlbum': false,
    'bassFrequency': 105.0,
    'bassHarmonics': 0.0,
    'balance': 0.0,
    'outputRate': 0,
    'masterGainDb': 0.0,
    'lookaheadLimiter': false,
    'engineQuality': 1,
    'engineInputRate': 0,
    'engineOutputRate': 0,
    'engineChannels': 0,
    'engineEncoding': '',
    'engineResampling': false,
    'engineTaps': 0,
    'speed': 1.0,
    'lockPitch': true,
  };
  bool _dspSending = false;
  Map<String, dynamic>? _dspPending;

  AppSettings get _settings => widget.settings.value;

  /// Chosen layout: explicit phone/tablet choice, otherwise automatic.
  /// Uses Android's own tablet rule (smallest width >= 600dp), which is
  /// accurate for phones in landscape and for foldables too.
  bool get _wideLayout {
    if (_settings.deviceLayout == 1) return false;
    if (_settings.deviceLayout == 2) return true;
    return MediaQuery.sizeOf(context).shortestSide >= 600;
  }

  /// Runs on a desktop host: the lib/desktop bridge is registered and the
  /// foobar-style shell replaces the mobile chrome.
  bool get _isDesktop => desktopPlatform != null;

  /// Active performance profile: 0 saver, 1 balanced, 2 visual.
  /// Adaptive mode falls back to the saver profile on system power save or low battery.
  int get _effectiveProfile {
    if (!_settings.adaptivePerformance) return _settings.performanceProfile;
    final powerSave = _state['powerSaveMode'] == true;
    final battery = (_state['batteryPct'] as num?)?.toInt() ?? 100;
    if (powerSave || battery <= 15) return 0;
    return _settings.performanceProfile;
  }

  String _t(String en) =>
      _settings.language == 'ar' ? (_arabic[en] ?? en) : en;
  Set<String> get _favorites => _settings.favorites;

  @override
  void initState() {
    super.initState();
    final s = _settings;
    _advDuration = s.advDuration;
    _advFormat = s.advFormat;
    _advBitrate = s.advBitrate;
    _advYear = s.advYear;
    _loadLibrary();
    if (_isDesktop) _restoreDesktopLayout();
    _refreshState();
    _refreshDsp();
    _loadIsland();
    _detectOutput();
    _lastTagOverrideSource = _settings.tagOverrides;
    widget.settings.addListener(_onSettingsChanged);
    WidgetsBinding.instance.addObserver(this);
    _startTicker();
    _loadTvMode();
    _updateTimer = Timer(const Duration(seconds: 4), _maybeAutoUpdateCheck);
    _updateInterval = Timer.periodic(const Duration(hours: 6), (_) => _maybeAutoUpdateCheck());
    _loadAppVersion();
    // Settings load asynchronously: check the auto-lyrics flag a bit later.
    _lyricsTimer = Timer(const Duration(seconds: 8), () {
      if (mounted && _settings.autoLyrics && _tracks.isNotEmpty) {
        _downloadAllLyrics(auto: true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowWelcome());
  }

  Future<void> _loadTvMode() async {
    try {
      final tv = await _settingsChannel.invokeMethod<bool>('isTelevision');
      if (mounted && tv != null) setState(() => _isTv = tv);
    } catch (_) {}
  }

  void _startTicker() {
    _ticker?.cancel();
    var skip = 0;
    final intervalMs = switch (_effectiveProfile) {
      0 => 1500,
      2 => 400,
      _ => 700,
    };
    _ticker = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      // Poll fast while playing; back off while paused to save battery.
      if (_state['isPlaying'] != true && skip++ % 3 != 0) return;
      _refreshState();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshState();
      _startTicker();
      _maybeAutoUpdateCheck();
      _detectOutput();
      // Re-read system statuses (battery exemption, notifications, overlay)
      // and island settings, which the overlay may have changed by dragging.
      widget.settings.load();
      _loadIsland();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // No polling while the UI is in the background: the native session
      // keeps playing, and the UI catches up on resume.
      if (_settings.audiobookMode) _persistBookPositions();
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettingsChanged);
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _updateTimer?.cancel();
    _updatePoll?.cancel();
    _updateInterval?.cancel();
    _lyricsTimer?.cancel();
    _dspPending = null;
    _dspSending = false;
    _search.dispose();
    _desktopSearchFocus.dispose();
    _desktopSaveTimer?.cancel();
    super.dispose();
  }

  // -- data ----------------------------------------------------------------

  Future<void> _loadLibrary({bool force = false}) async {
    if (_tracks.isEmpty) setState(() => _loading = true);
    setState(() => _error = null);
    try {
      final rows = await _playerChannel.invokeMethod<List<dynamic>>(
            'getTracks',
            {'forceRescan': force},
          ) ??
          [];
      if (!mounted) return;
      setState(() {
        _rawTracks = rows.map((e) => Track.fromMap(e as Map)).toList();
        _tracks = _applyTagOverrides(_rawTracks);
        _loading = false;
      });
      _refreshHistory();
    } on PlatformException catch (e) {
      if (!mounted) return;
      final message = e.message ?? 'Could not scan audio files.';
      setState(() {
        _loading = false;
        // Keep existing content visible on refresh failure.
        _error = _tracks.isEmpty ? message : null;
      });
      if (_tracks.isNotEmpty) _reportError(message);
    } on MissingPluginException {
      if (!mounted) return;
      const message = 'Native audio module is not ready.';
      setState(() {
        _loading = false;
        _error = _tracks.isEmpty ? message : null;
      });
      if (_tracks.isNotEmpty) _reportError(message);
    }
  }

  Future<void> _refreshState() async {
    try {
      final s = await _playerChannel.invokeMapMethod<dynamic, dynamic>(
        'getState',
      );
      if (!mounted || s == null) return;
      // Pull native transition diagnostics (bounded, sanitized, best-effort).
      await _drainNativeDiagnostics();
      final error = s['error']?.toString();
      final trackId = '${s['trackId'] ?? ''}';
      final playing = s['isPlaying'] == true;
      // Prevent restoring a track that no longer exists in the library.
      if (trackId.isNotEmpty && !_tracks.any((t) => t.id == trackId)) {
        // Keep current track if the saved one is missing; do not reset to index 0
        // unless the queue is empty.
        if (_tracks.isNotEmpty && _state['trackId']?.isNotEmpty == true) {
          // intentionally stay on current track; do not force index reset
        }
      }
      if (_settings.audiobookMode) {
        final oldId = '${_state['trackId'] ?? ''}';
        final oldPos = (_state['positionMs'] as num?)?.toInt() ?? 0;
        if (oldId.isNotEmpty && oldPos > 0) _bookPositionsLive[oldId] = oldPos;
        if (_wasPlaying && !playing) _persistBookPositions();
      }
      _wasPlaying = playing;
      // Skip the rebuild when nothing changed (typical while paused).
      if (!_sameState(_state, s)) {
        final prevError = '${_state['error'] ?? ''}';
        final nextError = '${s['error'] ?? ''}';
        if (nextError.isNotEmpty && nextError != prevError) {
          _diagnostics.recordSimple(
            severity: DiagnosticSeverity.error,
            category: DiagnosticCategory.playback,
            title: 'Playback error',
            message: nextError,
            subsystem: 'playback',
            operation: 'refreshState',
            safeContext: <String, Object?>{
              'trackId': '${s['trackId'] ?? ''}',
              'isPlaying': s['isPlaying'] == true,
              'isReady': s['isReady'] == true,
              'positionMs': (s['positionMs'] as num?)?.toInt() ?? 0,
              'durationMs': (s['durationMs'] as num?)?.toInt() ?? 0,
            },
          );
        }
        setState(() => _state = s);
      }
      if (s['islandStudioRequest'] == true && !_islandStudioOpen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openIslandStudio();
        });
      }
      if (trackId != _lastTrackId) {
        _lastTrackId = trackId;
        if (_settings.audiobookMode) _persistBookPositions();
        _refreshHistory();
        _loadMood();
        if (_settings.audiobookMode) _restoreBookPosition(trackId);
      }
      if (error != null && error.isNotEmpty && error != _lastPlayerError) {
        _lastPlayerError = error;
        _reportError('${_t('Playback')}: $error');
      }
    } catch (_) {}
  }

  /// Map equality: avoids rebuilding the whole UI when the player state is unchanged.
  bool _sameState(Map<dynamic, dynamic> a, Map<dynamic, dynamic> b) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || a[key] != b[key]) return false;
    }
    return true;
  }

  Future<void> _refreshHistory() async {
    try {
      final map = await _playerChannel.invokeMapMethod<String, dynamic>('getHistory');
      if (!mounted || map == null) return;
      final recent = jsonDecode('${map['recent'] ?? '[]'}') as List<dynamic>;
      final counts = jsonDecode('${map['counts'] ?? '{}'}') as Map<String, dynamic>;
      final daily = jsonDecode('${map['daily'] ?? '{}'}') as Map<String, dynamic>;
      setState(() {
        _recent = recent
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _playCounts = counts.map((k, v) => MapEntry(k, (v as num).toInt()));
        _dailyPlays = daily.map((k, v) => MapEntry(k, (v as num).toInt()));
        _listenedMs = (map['listenedMs'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _checkForUpdates() async {
    try {
      return await _settingsChannel.invokeMapMethod<String, dynamic>('checkForUpdates');
    } catch (_) {
      return null;
    }
  }

  bool _isNewer(String latest, String current) {
    final a = latest.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final b = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  Future<void> _showUpdateCheck() async {
    _lastUpdateCheck = DateTime.now();
    final info = await _checkForUpdates();
    if (!mounted) return;
    final latest = '${info?['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    if (info == null || info['error'] != null || latest.isEmpty) {
      _reportError(_t('Could not check for updates. Check your internet connection.'));
      return;
    }
    final hasNew = _isNewer(latest, _appVersion);
    if (hasNew) {
      setState(() => _availableUpdate = info);
      _rememberUpdate(info);
    }
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _panel,
        title: Text(hasNew ? _t('Update available') : _t('Up to date')),
        content: Text(
          hasNew ? 'v$_appVersion → v$latest' : 'v$_appVersion',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(_t('Later')),
          ),
          if (hasNew)
            TextButton(
              onPressed: () {
                Navigator.of(dialog).pop();
                setState(() => _availableUpdate = info);
                _downloadUpdate();
              },
              child: Text(_t('Download')),
            ),
        ],
      ),
    );
  }

  /// One-time thank-you screen on the first app open.
  Future<void> _maybeShowWelcome() async {
    if (_welcomeShown) return;
    try {
      final seen = await _settingsChannel.invokeMethod<bool>('isWelcomeSeen');
      if (seen == true || !mounted) return;
      _welcomeShown = true;
      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierLabel: 'welcome',
        barrierColor: Colors.black.withValues(alpha: .82),
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (dialogContext, _, __) => _WelcomeOverlay(
          accent: _settings.accent,
          tr: _t,
          onDone: () => Navigator.of(dialogContext).pop(),
        ),
      );
      try {
        await _settingsChannel.invokeMethod('setWelcomeSeen');
      } catch (_) {}
    } catch (_) {}
  }

  void _showDiagnostics() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DiagnosticsScreen(
          recorder: _PlayerHomeState._diagnostics,
          finalDrain: finalDrainDiagnosticsForReport,
          snapshotProvider: () => <String, Object?>{
            'trackId': '${_state['trackId'] ?? ''}',
            'title': '${_state['title'] ?? ''}',
            'isPlaying': _state['isPlaying'] == true,
            'playWhenReady': _state['playWhenReady'] == true,
            'playbackState': (_state['playbackState'] as num?)?.toInt() ?? -1,
            'playbackSuppressionReason': (_state['playbackSuppressionReason'] as num?)?.toInt() ?? -1,
            'isReady': _state['isReady'] == true,
            'hasQueue': _state['hasQueue'] == true,
            'positionMs': (_state['positionMs'] as num?)?.toInt() ?? 0,
            'durationMs': (_state['durationMs'] as num?)?.toInt() ?? 0,
            'repeatMode': (_state['repeatMode'] as num?)?.toInt() ?? 0,
            'shuffleEnabled': _state['shuffleEnabled'] == true,
            'lastError': '${_state['error'] ?? ''}',
            'sleepActive': _state['sleepActive'] == true,
            'crossfadeMs': ((_dsp['crossfadeMs'] as num?)?.toInt() ?? 0),
            'gapless': _dsp['gapless'] != false,
            'skipSilence': _dsp['skipSilence'] == true,
            'audibleOutput': 'unknown',
          },
        ),
      ),
    );
  }

  Future<void> _showCrashLog() async {
    String? log;
    try {
      log = await _playerChannel.invokeMethod<String>('getCrashLog');
    } catch (_) {}
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Crash log'), style: const TextStyle(fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              (log == null || log.trim().isEmpty) ? _t('No crash was recorded.') : log,
              style: const TextStyle(fontSize: 11, fontFamily: 'monospace', height: 1.4),
            ),
          ),
        ),
        actions: [
          if (log != null && log.trim().isNotEmpty)
            TextButton(
              onPressed: () async {
                try {
                  await _playerChannel.invokeMethod('clearCrashLog');
                } catch (_) {}
                if (dialog.mounted) Navigator.pop(dialog);
              },
              child: Text(_t('Clear')),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(_t('Close')),
          ),
        ],
      ),
    );
  }

  Future<void> _loadAppVersion() async {
    try {
      final v = await _settingsChannel.invokeMapMethod<String, dynamic>('getAppVersion');
      final name = '${v?['versionName'] ?? ''}';
      if (mounted && name.isNotEmpty) setState(() => _appVersion = name);
    } catch (_) {}
  }

  /// Auto-check at most every 30 minutes, on start and on resume.
  void _maybeAutoUpdateCheck() {
    final last = _lastUpdateCheck;
    if (last != null && DateTime.now().difference(last) < const Duration(minutes: 30)) {
      return;
    }
    _silentUpdateCheck();
  }

  String _lastCheckLabel() {
    final last = _lastUpdateCheck;
    if (last == null) return _t('Never');
    final diff = DateTime.now().difference(last);
    if (diff.inMinutes < 1) return _t('Just now');
    if (diff.inHours < 1) return '${diff.inMinutes} ${_t('min ago')}';
    if (diff.inDays < 1) return '${diff.inHours} ${_t('h ago')}';
    return '${diff.inDays} ${_t('d ago')}';
  }

  Future<void> _silentUpdateCheck() async {
    if (!mounted) return;
    _lastUpdateCheck = DateTime.now();
    final info = await _checkForUpdates();
    if (!mounted || info == null || info['error'] != null) return;
    final latest = '${info['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    final current = '${info['currentVersion'] ?? _appVersion}'.replaceFirst(RegExp(r'^v'), '');
    if (latest.isEmpty || !_isNewer(latest, current)) return;
    final skipped = _settings.skippedUpdate.replaceFirst(RegExp(r'^v'), '');
    if (skipped.isNotEmpty && latest == skipped) return;
    setState(() => _availableUpdate = info);
    _rememberUpdate(info);
    _showUpdateBanner(info);
    _showUpdateNotification(info);
    if (_settings.autoDownloadUpdates) _downloadUpdate();
  }

  /// System notification with a short changelog summary and a download action.
  Future<void> _showUpdateNotification(Map<String, dynamic> info) async {
    try {
      await _settingsChannel.invokeMethod('showUpdateNotification', {
        'version': '${info['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), ''),
        'summary': _updateSummary(info),
        'apkUrl': '${info['apkUrl'] ?? ''}',
      });
    } catch (_) {}
  }

  String _updateSummary(Map<String, dynamic> info) {
    final notes = '${info['notes'] ?? ''}'.trim();
    if (notes.isEmpty) return _t('Improvements and fixes.');
    final lines = notes
        .split('\n')
        .map((l) => l.replaceFirst(RegExp(r'^[#*\-\s]+'), '').trim())
        .where((l) => l.isNotEmpty && !l.startsWith('>'))
        .take(3)
        .join(' • ');
    return lines.length > 240 ? '${lines.substring(0, 240)}…' : lines;
  }

  void _showUpdateBanner(Map<String, dynamic> info) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentMaterialBanner();
    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: _panelHigh,
        leading: Icon(Icons.system_update_alt_rounded, color: _settings.accent),
        content: Text('${_t('Update available')}: v${info['latest']}'),
        actions: [
          TextButton(
            onPressed: () {
              messenger.hideCurrentMaterialBanner();
              _downloadUpdate();
            },
            child: Text(_t('Download')),
          ),
          TextButton(
            onPressed: () => messenger.hideCurrentMaterialBanner(),
            child: Text(_t('Later')),
          ),
        ],
      ),
    );
  }

  /// Desktop: the update file is ready - offer a one-tap restart instead of
  /// installing behind the user's back.
  void _showUpdateReadyBanner() {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentMaterialBanner();
    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: _panelHigh,
        leading: Icon(Icons.system_update_alt_rounded, color: _settings.accent),
        content: Text(
          '${_t('Update ready to install')}: v${_availableUpdate?['latest'] ?? ''}',
        ),
        actions: [
          TextButton(
            onPressed: () {
              messenger.hideCurrentMaterialBanner();
              _installUpdate();
            },
            child: Text(_t('Restart and update')),
          ),
          TextButton(
            onPressed: () => messenger.hideCurrentMaterialBanner(),
            child: Text(_t('Later')),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadUpdate() async {
    final info = _availableUpdate;
    final url = '${info?['apkUrl'] ?? ''}';
    if (url.isEmpty) {
      _reportError(_t('No APK is attached to this release.'));
      return;
    }
    _lastDownloadedBytes = 0;
    _lastDownloadAt = null;
    _etaSeconds = null;
    _setInboxStatus('${info?['latest'] ?? ''}', 'downloading');
    try {
      final state = await _settingsChannel.invokeMapMethod<String, dynamic>(
        'downloadUpdate',
        {'url': url, 'version': '${info?['latest'] ?? ''}'},
      );
      if (mounted && state != null) setState(() => _updateState = state);
      _updatePoll?.cancel();
      _updatePoll = Timer.periodic(
        const Duration(milliseconds: 600),
        (_) => _pollUpdateState(),
      );
    } catch (e) {
      _reportError('$e');
    }
  }

  Future<void> _pollUpdateState() async {
    try {
      final state = await _settingsChannel.invokeMapMethod<String, dynamic>('getUpdateState');
      if (!mounted || state == null) return;
      _trackDownloadSpeed(state);
      setState(() => _updateState = state);
      final status = '${state['status'] ?? ''}';
      if (status == 'uptodate') {
        _updatePoll?.cancel();
        _etaSeconds = null;
        final latest = '${state['latest'] ?? _availableUpdate?['latest'] ?? ''}'
            .replaceFirst(RegExp(r'^v'), '');
        setState(() => _availableUpdate = null);
        // Remember it: the check compares version names, so without this the
        // same release would be offered again and loop forever.
        if (latest.isNotEmpty) {
          _updateSettings(_settings.copyWith(skippedUpdate: latest));
        }
        _reportError(_t('You are already on the latest version.'));
      } else if (status == 'ready' || status == 'error' || status == 'idle') {
        _updatePoll?.cancel();
        _etaSeconds = null;
        // Android hands over to the system installer as soon as the APK is
        // complete. On Windows the app restarts to apply the ZIP, so it either
        // follows the auto-install setting or asks the user first.
        if (status == 'ready') {
          _setInboxStatus('${_availableUpdate?['latest'] ?? ''}', 'ready');
          if (Platform.isAndroid || _settings.autoInstallUpdates) {
            _installUpdate();
          } else {
            _showUpdateReadyBanner();
          }
        }
      }
    } catch (_) {}
  }

  /// Estimates the remaining time from the bytes received between polls.
  void _trackDownloadSpeed(Map<String, dynamic> state) {
    final downloaded = (state['downloadedBytes'] as num?)?.toInt() ?? 0;
    final total = (state['totalBytes'] as num?)?.toInt() ?? 0;
    final now = DateTime.now();
    if (total > 0 && downloaded > 0 && _lastDownloadAt != null && _lastDownloadedBytes > 0) {
      final dt = now.difference(_lastDownloadAt!).inMilliseconds;
      final db = downloaded - _lastDownloadedBytes;
      if (dt > 250 && db > 0) {
        final perMs = db / dt;
        _etaSeconds = ((total - downloaded) / perMs / 1000).round().clamp(0, 86400);
      }
    }
    _lastDownloadedBytes = downloaded;
    _lastDownloadAt = now;
  }

  Future<void> _cancelUpdate() async {
    try {
      final state = await _settingsChannel.invokeMapMethod<String, dynamic>('cancelUpdate');
      if (mounted && state != null) setState(() => _updateState = state);
    } catch (_) {}
  }

  void _skipUpdate() {
    final latest = '${_availableUpdate?['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    setState(() => _availableUpdate = null);
    _settingsChannel.invokeMethod('hideUpdateNotification').catchError((_) => null);
    if (latest.isNotEmpty) {
      _updateSettings(_settings.copyWith(skippedUpdate: latest));
    }
  }

  Future<void> _showReleaseNotes(Map<String, dynamic> info) async {
    final notes = '${info['notes'] ?? ''}'.trim();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _panel,
        title: Text(
          '${_t('Release notes')} · v${info['latest']}',
          style: const TextStyle(fontSize: 16),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              notes.isEmpty ? _t('No notes for this release.') : notes,
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(_t('Close')),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialog);
              _downloadUpdate();
            },
            child: Text(_t('Download')),
          ),
        ],
      ),
    );
  }

  Future<void> _installUpdate() async {
    try {
      final res = await _settingsChannel.invokeMapMethod<String, dynamic>('installUpdate');
      if (res?['needsPermission'] == true) {
        _reportError(_t('Allow "Install unknown apps" for A, then tap Install again.'));
      } else if (res?['uptodate'] == true) {
        setState(() => _availableUpdate = null);
        _reportError(_t('You are already on the latest version.'));
      } else if (res?['error'] != null) {
        _reportError('${res?['error']}');
      }
    } catch (e) {
      _reportError('$e');
    }
  }

  /// Persistent in-app notification for a pending update.
  // -- update inbox --------------------------------------------------------

  List<Map<String, dynamic>> _inbox() {
    try {
      final decoded = jsonDecode(_settings.updateInbox);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => e.map((k, v) => MapEntry('$k', v)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  int get _unreadUpdates => _inbox().where((e) => e['read'] != true).length;

  void _saveInbox(List<Map<String, dynamic>> entries) {
    _updateSettings(
      _settings.copyWith(updateInbox: jsonEncode(entries.take(30).toList())),
    );
  }

  /// Records an update in the bell center; stays even when it auto-downloads.
  void _rememberUpdate(Map<String, dynamic> info, {String status = 'available'}) {
    final version = '${info['latest'] ?? ''}'.replaceFirst(RegExp(r'^v'), '');
    if (version.isEmpty) return;
    final entries = _inbox();
    final index = entries.indexWhere((e) => '${e['version']}' == version);
    final entry = <String, dynamic>{
      'version': version,
      'summary': _updateSummary(info),
      'notes': '${info['notes'] ?? ''}',
      'url': '${info['url'] ?? ''}',
      'apkUrl': '${info['apkUrl'] ?? ''}',
      'at': DateTime.now().millisecondsSinceEpoch,
      'status': status,
      'read': false,
    };
    if (index >= 0) {
      entries[index] = {...entries[index], ...entry};
    } else {
      entries.insert(0, entry);
    }
    _saveInbox(entries);
  }

  void _setInboxStatus(String version, String status) {
    final clean = version.replaceFirst(RegExp(r'^v'), '');
    if (clean.isEmpty) return;
    final entries = _inbox();
    final index = entries.indexWhere((e) => '${e['version']}' == clean);
    if (index < 0) return;
    entries[index] = {...entries[index], 'status': status};
    _saveInbox(entries);
  }

  void _markInboxRead() {
    final entries = _inbox();
    if (entries.every((e) => e['read'] == true)) return;
    _saveInbox(entries.map((e) => {...e, 'read': true}).toList());
  }

  Future<void> _shareTrack(Track track) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ShareTrackSheet(
        track: track,
        accent: _settings.accent,
        tr: _t,
        art: _albumArt,
      ),
    );
  }

  Future<void> _openFullLyrics(Track track) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullLyricsScreen(
          track: track,
          accent: _settings.accent,
          tr: _t,
          art: _albumArt,
          offsetMs: _settings.lyricsOffsetMs,
          onOffsetChanged: (v) =>
              _updateSettings(_settings.copyWith(lyricsOffsetMs: v)),
        ),
      ),
    );
  }

  Future<void> _openCarMode(Track track) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _CarModeScreen(
          track: track,
          accent: _settings.accent,
          tr: _t,
          art: _albumArt,
        ),
      ),
    );
    _refreshState();
  }

  Future<void> _openUpdateInbox() async {
    _markInboxRead();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: _UpdateInbox(
          entries: _inbox(),
          accent: _settings.accent,
          tr: _t,
          onDownload: (entry) {
            Navigator.pop(sheet);
            setState(() => _availableUpdate = {
              'latest': entry['version'],
              'apkUrl': entry['apkUrl'],
              'notes': entry['notes'],
              'url': entry['url'],
            });
            _downloadUpdate();
          },
          onInstall: () {
            Navigator.pop(sheet);
            _installUpdate();
          },
        ),
      ),
    );
  }

  Widget _updateStrip() {
    final info = _availableUpdate;
    if (info == null) return const SizedBox.shrink();
    final accent = _settings.accent;
    final status = '${_updateState['status'] ?? 'available'}';
    final progress = (_updateState['progress'] as num?)?.toInt() ?? 0;
    final downloaded = (_updateState['downloadedBytes'] as num?)?.toInt() ?? 0;
    final total = (_updateState['totalBytes'] as num?)?.toInt() ?? 0;
    final sizeText = total > 0
        ? '${(downloaded / 1048576).toStringAsFixed(1)} / ${(total / 1048576).toStringAsFixed(1)} MB'
        : '';
    final etaText = _etaSeconds != null && _etaSeconds! > 0
        ? '${_t('remaining')} ${_etaSeconds! >= 60 ? '${(_etaSeconds! / 60).ceil()} ${_t('min')}' : '${_etaSeconds!} s'}'
        : '';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Icon(Icons.system_update_alt_rounded, color: accent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_t('Update available')} · v${info['latest']}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                if (status == 'downloading')
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LinearProgressIndicator(
                          value: progress > 0 ? progress / 100 : null,
                          minHeight: 3,
                          color: accent,
                          backgroundColor: Colors.white10,
                        ),
                        if (sizeText.isNotEmpty || etaText.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              [sizeText, etaText].where((e) => e.isNotEmpty).join(' · '),
                              style: TextStyle(fontSize: 9, color: accent),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (status == 'error')
                  Text(
                    '${_updateState['error'] ?? ''}',
                    style: const TextStyle(fontSize: 11, color: Colors.redAccent),
                  ),
              ],
            ),
          ),
          if (status == 'downloading')
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$progress%', style: TextStyle(fontSize: 11, color: accent)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: _cancelUpdate,
                  tooltip: _t('Cancel download'),
                  icon: const Icon(Icons.stop_circle_outlined, size: 18),
                ),
              ],
            )
          else if (status == 'ready')
            TextButton(onPressed: _installUpdate, child: Text(_t('Install')))
          else ...[
            TextButton(onPressed: _downloadUpdate, child: Text(_t('Download'))),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _skipUpdate,
              tooltip: _t('Skip'),
              icon: const Icon(Icons.visibility_off_outlined, size: 17),
            ),
          ],
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _showReleaseNotes(info),
            tooltip: _t('Details'),
            icon: const Icon(Icons.info_outline_rounded, size: 17),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _availableUpdate = null),
            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Future<void> _refreshDsp() async {
    // Don't overwrite optimistic/in-flight user changes.
    if (_dspSending || _dspPending != null) return;
    try {
      final values = await _dspChannel.invokeMapMethod<String, dynamic>(
        'getDspState',
      );
      if (mounted && values != null && !_dspSending && _dspPending == null) {
        setState(() => _dsp = values);
      }
    } catch (_) {}
  }

  Future<void> _setDsp(Map<String, dynamic> changes) async {
    final next = Map<String, dynamic>.from(_dsp)..addAll(changes);
    setState(() => _dsp = next);
    // Slider drags fire constantly: coalesce to the latest value and send
    // one channel call at a time instead of one per tick. A stale reply
    // never overwrites a newer optimistic value.
    _dspPending = next;
    if (_dspSending) return;
    _dspSending = true;
    try {
      while (_dspPending != null) {
        final send = _dspPending!;
        _dspPending = null;
        final values = await _dspChannel.invokeMapMethod<String, dynamic>(
          'setDsp',
          send,
        );
        if (!mounted) return;
        // Apply the authoritative native state when nothing newer is queued.
        if (values != null && _dspPending == null) {
          setState(() => _dsp = values);
        }
      }
    } catch (_) {
      _dspPending = null;
    } finally {
      _dspSending = false;
    }
  }

  static const _eqBandFrequencies = <double>[31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

  /// Evaluates peaking filters at the 10 graphic-EQ band centers, so a
  /// parametric profile can drive the existing 10-band DSP chain.
  List<double> _parametricGains(List<({double fc, double gain, double q})> filters) {
    final gains = <double>[];
    for (final f in _eqBandFrequencies) {
      var db = 0.0;
      for (final filter in filters) {
        final a = pow(10, filter.gain / 40).toDouble();
        final w0 = filter.fc;
        final sq = w0 * w0 - f * f;
        final numTerm = (sq * sq + pow(a * w0 * f / filter.q, 2)).toDouble();
        final denTerm = (sq * sq + pow(w0 * f / (a * filter.q), 2)).toDouble();
        if (denTerm <= 0) continue;
        db += 10 * log(numTerm / denTerm) / ln10;
      }
      gains.add(db.clamp(-12.0, 12.0));
    }
    return gains;
  }

  /// Applies an AutoEQ/APO parametric profile to the 10-band graphic EQ by
  /// evaluating the parametric magnitude response at each band frequency.
  List<double>? _autoEqGains(String text) {
    final reg = RegExp(
      r'Filter\s*\d+:\s*(ON|OFF)\s+(\w+)\s+Fc\s+([\d.]+)\s*Hz\s+Gain\s+(-?[\d.]+)\s*dB(?:\s+Q\s+([\d.]+))?',
      caseSensitive: false,
    );
    final filters = <({double fc, double gain, double q})>[];
    for (final line in text.split('\n')) {
      final m = reg.firstMatch(line.trim());
      if (m == null || m.group(1)!.toUpperCase() == 'OFF') continue;
      filters.add((
        fc: double.parse(m.group(3)!),
        gain: double.parse(m.group(4)!),
        q: double.parse(m.group(5) ?? '0.7'),
      ));
    }
    if (filters.isEmpty) return null;
    return _parametricGains(filters);
  }

  List<({double fc, double gain, double q})> _parametricBands() {
    try {
      final decoded = jsonDecode(_settings.parametricEq);
      if (decoded is List) {
        return [
          for (final band in decoded.whereType<Map>())
            (
              fc: ((band['freq'] as num?)?.toDouble() ?? 1000).clamp(20.0, 20000.0),
              gain: ((band['gain'] as num?)?.toDouble() ?? 0).clamp(-12.0, 12.0),
              q: ((band['q'] as num?)?.toDouble() ?? 1).clamp(0.3, 10.0),
            ),
        ];
      }
    } catch (_) {}
    return [];
  }

  String _hz(double value) => value >= 1000
      ? '${(value / 1000).toStringAsFixed(value >= 10000 ? 0 : 1)} kHz'
      : '${value.round()} Hz';

  Future<void> _openParametricEq() async {
    var bands = _parametricBands();
    final accent = _settings.accent;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          final gains = _parametricGains(bands);
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.8,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 8, 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t('PARAMETRIC EQ'),
                          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                        ),
                      ),
                      IconButton(
                        tooltip: _t('Add band'),
                        onPressed: () => setSheet(() {
                          bands = [...bands, (fc: 1000.0, gain: 0.0, q: 1.0)];
                        }),
                        icon: const Icon(Icons.add_rounded, size: 20),
                      ),
                      IconButton(
                        tooltip: _t('Reset bands'),
                        onPressed: () => setSheet(() => bands = []),
                        icon: const Icon(Icons.restart_alt_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      for (final g in gains)
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            height: 6 + 30 * ((g + 12) / 24),
                            decoration: BoxDecoration(
                              color: g == 0 ? Colors.white12 : accent.withValues(alpha: .75),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: bands.isEmpty
                      ? Center(
                          child: Text(
                            _t('No bands. Add one to start.'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                          itemCount: bands.length,
                          itemBuilder: (_, i) {
                            final band = bands[i];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                              decoration: BoxDecoration(
                                color: _panel,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${_hz(band.fc)} · ${band.gain >= 0 ? '+' : ''}${band.gain.toStringAsFixed(1)} dB · Q ${band.q.toStringAsFixed(2)}',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.close_rounded, size: 16),
                                        onPressed: () => setSheet(() {
                                          bands = [...bands]..removeAt(i);
                                        }),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 64,
                                        child: Text(_t('Frequency'),
                                            style: const TextStyle(fontSize: 10, color: Colors.white)),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value: (log(band.fc / 20) / log(1000)).clamp(0.0, 1.0),
                                          onChanged: (v) => setSheet(() {
                                            bands = [...bands]..[i] = (
                                              fc: (20 * pow(1000, v)).toDouble(),
                                              gain: band.gain,
                                              q: band.q,
                                            );
                                          }),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 64,
                                        child: Text(_t('Gain'),
                                            style: const TextStyle(fontSize: 10, color: Colors.white)),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value: band.gain,
                                          min: -12,
                                          max: 12,
                                          onChanged: (v) => setSheet(() {
                                            bands = [...bands]..[i] = (
                                              fc: band.fc,
                                              gain: v,
                                              q: band.q,
                                            );
                                          }),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      SizedBox(
                                        width: 64,
                                        child: Text(_t('Q width'),
                                            style: const TextStyle(fontSize: 10, color: Colors.white)),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value: band.q,
                                          min: 0.3,
                                          max: 10,
                                          onChanged: (v) => setSheet(() {
                                            bands = [...bands]..[i] = (
                                              fc: band.fc,
                                              gain: band.gain,
                                              q: v,
                                            );
                                          }),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _t('Bands are mapped onto the 10-band equalizer.'),
                            style: const TextStyle(fontSize: 10, color: Colors.white, height: 1.3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: bands.isEmpty
                              ? null
                              : () async {
                                  await _setDsp({
                                    'eqGains': _parametricGains(bands),
                                    'eqEnabled': true,
                                    'processed': true,
                                  });
                                  _updateSettings(
                                    _settings.copyWith(
                                      parametricEq: jsonEncode([
                                        for (final b in bands)
                                          {'freq': b.fc, 'gain': b.gain, 'q': b.q},
                                      ]),
                                    ),
                                  );
                                  if (sheet.mounted) Navigator.pop(sheet);
                                },
                          icon: const Icon(Icons.tune_rounded, size: 16),
                          label: Text(_t('Apply to EQ')),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _importAutoEq() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Import AutoEQ'), style: const TextStyle(fontSize: 16)),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: controller,
            maxLines: 8,
            style: const TextStyle(fontSize: 11),
            decoration: const InputDecoration(
              hintText: 'Filter 1: ON PK Fc 105 Hz Gain -3.5 dB Q 0.70',
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(_t('Apply')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || text.trim().isEmpty) return;
    final gains = _autoEqGains(text);
    if (gains == null) {
      _reportError(_t('No parametric filters found.'));
      return;
    }
    await _setDsp({'eqGains': gains, 'eqEnabled': true, 'processed': true});
    _reportError(_t('AutoEQ applied to the 10-band equalizer.'));
  }

  Future<void> _setSkipSilence(bool value) async {
    setState(() => _dsp = {..._dsp, 'skipSilence': value});
    try {
      await _dspChannel.invokeMethod('setSkipSilence', value);
      await _refreshDsp();
    } catch (_) {}
  }

  Future<void> _setPlayback(Map<String, dynamic> changes) async {
    final next = Map<String, dynamic>.from(_dsp)..addAll(changes);
    setState(() => _dsp = next);
    try {
      final values = await _dspChannel.invokeMapMethod<String, dynamic>(
        'setPlayback',
        next,
      );
      if (mounted && values != null) setState(() => _dsp = values);
    } catch (_) {}
  }

  Future<void> _setSleepTimer(
    int minutes, {
    bool endOfTrack = false,
    int afterTracks = 0,
    bool endOfAlbum = false,
  }) async {
    try {
      await _playerChannel.invokeMethod('setSleepTimer', {
        'minutes': minutes,
        'endOfTrack': endOfTrack,
        'afterTracks': afterTracks,
        'endOfAlbum': endOfAlbum,
      });
      await _refreshState();
    } catch (_) {}
  }

  Future<void> _play(Track track, {int attempt = 0}) async {
    /// Player state consistency: the native PlaybackService remains authoritative
    /// for actual playback state. Flutter UI reflects real native state via
    /// [getState] / [onMediaItemTransition]. Transitions (auto-next, manual next/prev)
    /// are validated against the [dspProcessor.transitionGain] and volume state.
    HapticFeedback.selectionClick();
    final queue = _visible;
    final index = queue.indexOf(track);
    if (index < 0) return;
    try {
      await _playerChannel.invokeMethod('playQueue', {
        'tracks': queue.map((t) => t.toMap()).toList(),
        'index': index < 0 ? 0 : index,
      });
      await _refreshState();
    } on PlatformException catch (e) {
      if (e.code == 'PLAYER_NOT_READY' && attempt < 5) {
        await Future<void>.delayed(Duration(milliseconds: 400 * (attempt + 1)));
        return _play(track, attempt: attempt + 1);
      }
      _reportError(e.message ?? _t('Could not start playback.'));
    } on MissingPluginException {
      _reportError(_t('Native audio module is not ready.'));
    }
  }

  Future<void> _playAll({bool shuffle = false}) async {
    final list = _visible;
    if (list.isEmpty) return;
    if (shuffle) {
      if (_state['shuffleEnabled'] != true) await _control('toggleShuffle');
      if (!mounted) return;
      HapticFeedback.selectionClick();
      await _play(list[Random().nextInt(list.length)]);
      return;
    }
    await _play(list.first);
  }

  /// Plays an explicit list (smart lists, assistant) instead of the visible list.
  Future<void> _playTracks(List<Track> tracks, int index) async {
    if (tracks.isEmpty) return;
    HapticFeedback.selectionClick();
    try {
      await _playerChannel.invokeMethod('playQueue', {
        'tracks': tracks.map((t) => t.toMap()).toList(),
        'index': index.clamp(0, tracks.length - 1),
      });
      await _refreshState();
    } catch (_) {
      _reportError(_t('Could not start playback.'));
    }
  }

  // -- smart library -------------------------------------------------------

  List<MapEntry<String, List<Track>>> _smartPlaylists() {
    final counts = _playCounts;
    final mostPlayed = _tracks.where((t) => (counts[t.id] ?? 0) > 0).toList()
      ..sort((a, b) => (counts[b.id] ?? 0).compareTo(counts[a.id] ?? 0));
    final forgotten = _tracks.where((t) => (counts[t.id] ?? 0) == 0).toList()..shuffle();
    final long = _tracks.where((t) => t.durationMs >= 6 * 60 * 1000).toList()
      ..sort((a, b) => b.durationMs.compareTo(a.durationMs));
    final books = _tracks.where((t) => t.durationMs >= 15 * 60 * 1000).toList()
      ..sort((a, b) => b.durationMs.compareTo(a.durationMs));
    final seen = <String>{};
    final duplicates = <Track>[];
    for (final t in _tracks) {
      final key = '${t.title.toLowerCase()}|${t.artist.toLowerCase()}';
      if (!seen.add(key)) duplicates.add(t);
    }
    final missing = _tracks.where((t) => t.albumId <= 0 || t.album.trim().isEmpty).toList();
    final favorites = _tracks.where((t) => _favorites.contains(t.id)).toList();
    final ratings = _ratingMap();
    final rated = _tracks.where((t) => (ratings[t.id] ?? 0) > 0).toList()
      ..sort((a, b) => (ratings[b.id] ?? 0).compareTo(ratings[a.id] ?? 0));
    return [
      MapEntry('Most played', mostPlayed),
      MapEntry('Forgotten', forgotten),
      MapEntry('Long tracks', long),
      MapEntry('Books', books),
      MapEntry('Duplicates', duplicates),
      MapEntry('Missing album', missing),
      MapEntry('Favorites', favorites),
      MapEntry('Rated', rated),
    ];
  }

  Future<void> _openSmartList(String name, List<Track> tracks) async {
    final totalMs = tracks.fold<int>(0, (s, t) => s + (t.durationMs > 0 ? t.durationMs : 0));
    final artId = tracks.isEmpty ? 0 : tracks.first.albumId;
    final accent = _settings.accent;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: _Artwork(albumId: artId, size: 72, art: _albumArt),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.2),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${tracks.length} ${_t('tracks')}${totalMs > 0 ? ' · ${_time(totalMs)}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        if (tracks.isNotEmpty)
                          Row(
                            children: [
                              FilledButton.icon(
                                onPressed: () {
                                  Navigator.pop(sheetContext);
                                  _playTracks(tracks, 0);
                                },
                                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                                label: Text(_t('Play all')),
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.black,
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(sheetContext);
                                  final shuffled = List<Track>.from(tracks)..shuffle();
                                  _playTracks(shuffled, 0);
                                },
                                icon: const Icon(Icons.shuffle_rounded, size: 18),
                                label: Text(_t('Shuffle')),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: tracks.isEmpty
                  ? Center(
                      child: Text(
                        _t('Nothing here yet.'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    )
                  : ListView.builder(
                      itemCount: tracks.length,
                      itemBuilder: (_, i) {
                        final t = tracks[i];
                        final active = t.id == '${_state['trackId'] ?? ''}';
                        return ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: _Artwork(albumId: t.albumId, size: 42, art: _albumArt),
                            ),
                          ),
                          title: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: active ? accent : Colors.white),
                          ),
                          subtitle: Text(
                            t.artist.trim().isEmpty ? _t('Unknown artist') : t.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.white70),
                          ),
                          trailing: Text(_time(t.durationMs), style: const TextStyle(fontSize: 11, color: Colors.white54)),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _playTracks(tracks, i);
                          },
                          onLongPress: () => _showTrackActions(t),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // -- local assistant -----------------------------------------------------

  /// Online Quran page with the in-app browser for free music platforms.
  Future<void> _openOnlineSearch() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OnlineMusicScreen(
          tr: _t,
          accent: _settings.accent,
          initialQuery: _search.text.trim(),
          language: _settings.language,
          onDownloaded: () => _loadLibrary(force: true),
          onPlayed: () => _refreshState(),
        ),
      ),
    );
  }

  Future<void> _openAssistant() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: _AssistantSheet(
          accent: _settings.accent,
          tr: _t,
          run: _assistantRun,
        ),
      ),
    );
  }

  /// Local-first assistant: plain command parsing over the on-device library.
  String _assistantRun(String input) {
    final text = input.trim();
    final lower = text.toLowerCase();
    if (lower.isEmpty) return _t('Type a command.');

    String? after(List<String> prefixes) {
      for (final p in prefixes) {
        if (lower.startsWith(p)) return text.substring(p.length).trim();
      }
      return null;
    }

    final playQuery = after(['play ', 'شغل ', 'شغّل ']);
    if (playQuery != null) {
      if (playQuery.isEmpty) {
        _playAll();
        return _t('Playing all tracks.');
      }
      final q = playQuery.toLowerCase();
      final matches = _tracks
          .where(
            (t) =>
                t.title.toLowerCase().contains(q) ||
                t.artist.toLowerCase().contains(q) ||
                t.album.toLowerCase().contains(q),
          )
          .toList();
      if (matches.isEmpty) return '${_t('No match for')} "$playQuery".';
      _playTracks(matches, 0);
      return '${_t('Playing')} ${matches.first.title}';
    }

    if (lower == 'shuffle' || lower == 'عشوائي') {
      _playAll(shuffle: true);
      return _t('Shuffling all tracks.');
    }
    if (lower == 'next' || lower == 'التالي') {
      _control('next');
      return _t('Next track.');
    }
    if (lower == 'previous' || lower == 'السابق') {
      _control('previous');
      return _t('Previous track.');
    }
    if (lower == 'pause' || lower == 'play' || lower == 'إيقاف' || lower == 'تشغيل') {
      _control('togglePlay');
      return _t('Toggled playback.');
    }

    if (lower.startsWith('bass ') || lower.startsWith('باس ')) {
      final up = lower.contains('up') ||
          lower.contains('+') ||
          lower.contains('زيد') ||
          lower.contains('فوق');
      final current = ((_dsp['bass'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
      final next = (current + (up ? .25 : -.25)).clamp(0.0, 1.0);
      _setDsp({'bass': next, 'processed': true});
      return '${_t('Bass')}: ${(next * 100).round()}%';
    }

    if (lower.startsWith('sleep ') || lower.startsWith('نوم ')) {
      final minutes = int.tryParse(lower.replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;
      _setSleepTimer(minutes);
      return '${_t('Sleep timer')}: $minutes ${_t('minutes')}';
    }

    if (lower.startsWith('find ') || lower.startsWith('ابحث ')) {
      final q = text.substring(text.indexOf(' ') + 1).trim();
      _search.text = q;
      setState(() {});
      return '${_t('Filtering library for')} "$q".';
    }

    if (lower == 'stats' || lower == 'إحصائيات') {
      final plays = _playCounts.values.fold<int>(0, (sum, v) => sum + v);
      return '${_t('Tracks')}: ${_tracks.length} · ${_t('Plays')}: $plays';
    }

    return _t('Try: play <name>, shuffle, next, pause, bass up, sleep 15, find <text>.');
  }

  // -- sound profiles ------------------------------------------------------

  Map<String, dynamic> _soundProfileMap() {
    try {
      final decoded = jsonDecode(_settings.soundProfiles);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', v));
    } catch (_) {}
    return {};
  }

  Future<void> _saveSoundProfile() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Save sound profile'), style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: _t('Profile name')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(_t('Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    final profiles = _soundProfileMap()..[name] = Map<String, dynamic>.from(_dsp);
    _updateSettings(_settings.copyWith(soundProfiles: jsonEncode(profiles)));
    _reportError('${_t('Saved')}: $name');
  }

  void _applySoundProfile(String name) {
    final profile = _soundProfileMap()[name];
    if (profile is Map) {
      _setDsp(profile.map((k, v) => MapEntry('$k', v)));
    }
  }

  void _deleteSoundProfile(String name) {
    final profiles = _soundProfileMap()..remove(name);
    _updateSettings(_settings.copyWith(soundProfiles: jsonEncode(profiles)));
  }

  // -- output / headphone profiles ----------------------------------------

  static const _deviceProfiles = <String, Map<String, dynamic>>{
    'Phone speaker': {
      'bass': .10,
      'clarity': .60,
      'spatial': false,
      'eqEnabled': true,
      'eqGains': <double>[-2, -1, 0, 1, 2, 2, 1, 0, -1, -2],
      'stereoWidth': 1.0,
    },
    'In-ear': {
      'bass': .35,
      'clarity': .45,
      'spatial': false,
      'eqEnabled': true,
      'eqGains': <double>[3, 2, 1, 0, 0, 1, 1, 0, -1, -2],
      'stereoWidth': 1.05,
    },
    'Over-ear': {
      'bass': .30,
      'clarity': .50,
      'spatial': true,
      'orbitDepth': .5,
      'eqEnabled': true,
      'eqGains': <double>[2, 1, 0, 0, 0, 0, 1, 1, 1, 0],
      'stereoWidth': 1.10,
    },
    'AirPods / TWS': {
      'bass': .28,
      'clarity': .50,
      'spatial': false,
      'eqEnabled': true,
      'eqGains': <double>[1, 1, 0, 0, 1, 1, 0, 0, 0, 0],
      'stereoWidth': 1.0,
    },
    'Galaxy Buds': {
      'bass': .40,
      'clarity': .50,
      'eqEnabled': true,
      'eqGains': <double>[2, 2, 1, 0, -1, 1, 2, 1, 0, -1],
      'stereoWidth': 1.05,
    },
    'Sony WH / XM': {
      'bass': .45,
      'clarity': .40,
      'eqEnabled': true,
      'eqGains': <double>[1, 1, 0, -1, 0, 1, 2, 2, 1, 0],
      'stereoWidth': 1.15,
    },
    'Car / Bluetooth': {
      'bass': .30,
      'clarity': .60,
      'spatial': true,
      'eqEnabled': true,
      'eqGains': <double>[2, 1, 0, 1, 2, 1, 0, -1, 0, 1],
      'stereoWidth': 1.0,
    },
  };

  Future<void> _detectOutput() async {
    try {
      final map = await _playerChannel.invokeMapMethod<String, dynamic>('getAudioOutput');
      if (!mounted || map == null) return;
      setState(() => _output = map);
      _applyOutputMemory();
    } catch (_) {}
  }

  void _maybeAutoProfile() {
    if (_settings.deviceProfile != 'Automatic') return;
    final key = _matchDeviceProfile(
      '${_output['type'] ?? ''}',
      '${_output['name'] ?? ''}'.toLowerCase(),
    );
    if (key == _lastAutoOutput) return;
    _lastAutoOutput = key;
    _applyDeviceProfile(key);
  }

  String _matchDeviceProfile(String type, String name) {
    if (type == 'speaker' || type == 'unknown') return 'Phone speaker';
    if (name.contains('airpod') || name.contains('buds') || name.contains('tws')) {
      return name.contains('galaxy') || name.contains('samsung') ? 'Galaxy Buds' : 'AirPods / TWS';
    }
    if (name.contains('sony') || name.contains('wh-') || name.contains('xm')) return 'Sony WH / XM';
    if (type == 'bluetooth' || type == 'usb') return 'Over-ear';
    return 'In-ear';
  }

  void _applyDeviceProfile(String name) {
    final profile = _deviceProfiles[name];
    if (profile == null) return;
    _setDsp({...profile, 'processed': true});
  }

  String get _outputKey => '${_output['type'] ?? ''}:${_output['name'] ?? ''}';

  Map<String, dynamic> _outputMemoryMap() {
    try {
      final decoded = jsonDecode(_settings.outputDspMemory);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', v));
    } catch (_) {}
    return {};
  }

  /// Each output (speaker, each headphone model) remembers its own DSP state.
  void _applyOutputMemory() {
    final key = _outputKey;
    if (key == ':' || key == _lastOutputKey) return;
    final memory = _outputMemoryMap();
    if (_lastOutputKey != null) {
      memory[_lastOutputKey!] = Map<String, dynamic>.from(_dsp);
    }
    _lastOutputKey = key;
    final saved = memory[key];
    _updateSettings(_settings.copyWith(outputDspMemory: jsonEncode(memory)));
    if (saved is Map) {
      _setDsp(saved.map((k, v) => MapEntry('$k', v)));
    } else {
      _maybeAutoProfile();
    }
  }

  // -- bulk lyrics download -----------------------------------------------

  /// Downloads lyrics for every track (manual) or only for tracks never
  /// attempted before (auto). Skips tracks that already have lyrics saved.
  Future<void> _downloadAllLyrics({bool auto = false}) async {
    if (_downloadingAllLyrics || _tracks.isEmpty) return;
    final known = _settings.lyricsKnown.split(',').where((e) => e.isNotEmpty).toSet();
    final queue = _tracks.where((t) => !auto || !known.contains(t.id)).toList();
    if (queue.isEmpty) {
      if (!auto) _reportError(_t('No new tracks for lyrics.'));
      return;
    }
    setState(() {
      _downloadingAllLyrics = true;
      _lyricsCancel = false;
      _lyricsDone = 0;
      _lyricsTotal = queue.length;
    });
    var found = 0;
    for (final track in queue) {
      if (_lyricsCancel) break;
      try {
        final existing = await _settingsChannel.invokeMethod<String>('getLyrics', track.uri);
        if (existing == null || existing.trim().isEmpty) {
          final text = await _settingsChannel
              .invokeMethod<String>('fetchLyrics', {
                'title': track.title,
                'artist': track.artist,
                'durationMs': track.durationMs,
              })
              .timeout(const Duration(seconds: 25), onTimeout: () => null);
          if (text != null && text.startsWith('__err__:')) {
            _reportError(_t('No internet connection.'));
            break;
          }
          if (text != null && text.trim().isNotEmpty) {
            await _settingsChannel.invokeMethod('saveLyrics', {
              'uri': track.uri,
              'text': text,
            });
            found++;
          }
        }
      } catch (_) {}
      known.add(track.id);
      if (mounted) setState(() => _lyricsDone++);
      // Be gentle with the public lyrics APIs.
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    _updateSettings(_settings.copyWith(lyricsKnown: known.join(',')));
    if (mounted) {
      setState(() => _downloadingAllLyrics = false);
      if (!auto) _reportError('${_t('Downloaded lyrics')}: $found / ${queue.length}');
    }
  }

  // -- named themes --------------------------------------------------------

  Map<String, dynamic> _themePresetMap() {
    try {
      final decoded = jsonDecode(_settings.themePresets);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', v));
    } catch (_) {}
    return {};
  }

  Future<void> _saveThemePreset() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Save theme'), style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: _t('Theme name')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(_t('Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    final presets = _themePresetMap()
      ..[name] = {
        'accentIndex': _settings.accentIndex,
        'blend': _settings.blend,
        'pureBlack': _settings.pureBlack,
        'fontScale': _settings.fontScale,
        'moodTheme': _settings.moodTheme,
      };
    _updateSettings(_settings.copyWith(themePresets: jsonEncode(presets)));
    _reportError('${_t('Saved')}: $name');
  }

  void _applyThemePreset(String name) {
    final preset = _themePresetMap()[name];
    if (preset is! Map) return;
    _updateSettings(
      _settings.copyWith(
        accentIndex: (preset['accentIndex'] as num?)?.toInt() ?? _settings.accentIndex,
        blend: (preset['blend'] as num?)?.toDouble() ?? _settings.blend,
        pureBlack: preset['pureBlack'] == true,
        fontScale: (preset['fontScale'] as num?)?.toDouble() ?? _settings.fontScale,
        moodTheme: preset['moodTheme'] == true,
      ),
    );
  }

  void _deleteThemePreset(String name) {
    final presets = _themePresetMap()..remove(name);
    _updateSettings(_settings.copyWith(themePresets: jsonEncode(presets)));
  }

  Future<void> _setAb(int a, int b) async {
    try {
      await _playerChannel.invokeMethod('setAbRepeat', {'a': a, 'b': b});
      await _refreshState();
    } catch (_) {}
  }

  /// Seeks by [deltaMs] (e.g. ±10 s) inside the current track.
  Future<void> _seekBy(int deltaMs) async {
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final duration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    var target = position + deltaMs;
    if (target < 0) target = 0;
    if (duration > 0 && target > duration) target = duration;
    await _control('seekTo', target);
  }

  Future<void> _control(String method, [dynamic args]) async {
    // Optimistic feedback only for continuous controls (seek/volume).
    // Playback play/pause is authoritative: do not fabricate isPlaying.
    if (mounted) {
      if (method == 'seekTo' && args is num) {
        setState(() => _state = {..._state, 'positionMs': args.toInt()});
      } else if (method == 'setVolume' && args is num) {
        setState(() => _state = {..._state, 'volume': args.toDouble()});
      }
    }
    try {
      await _playerChannel.invokeMethod(method, args);
      await _refreshState();
    } on PlatformException catch (e) {
      // Refresh authoritative state so UI does not stay stale after failure.
      await _refreshState();
      _reportError(e.message ?? _t('Playback command failed.'));
    } catch (_) {
      await _refreshState();
    }
  }

  static final DiagnosticsRecorder _diagnostics = DiagnosticsRecorder();
  Future<DiagnosticsDrainStatus>? _drainInFlight;

  Future<DiagnosticsDrainStatus> _drainNativeDiagnostics({
    bool forFinalExport = false,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final inFlight = _drainInFlight;
    if (inFlight != null) {
      final prior = await inFlight.catchError((_) => DiagnosticsDrainStatus.failed);
      if (!forFinalExport) return prior;
      // For final export, perform a fresh drain after the in-flight one so the
      // report includes events that arrived during/after that drain.
    }

    final future = _drainNativeDiagnosticsImpl(forFinalExport: forFinalExport, timeout: timeout);
    _drainInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_drainInFlight, future)) {
        _drainInFlight = null;
      }
    }
  }

  Future<DiagnosticsDrainStatus> _drainNativeDiagnosticsImpl({
    required bool forFinalExport,
    required Duration timeout,
  }) async {
    _diagnostics.collection.noteDrainAttempt();
    try {
      final rows = await _playerChannel
          .invokeMethod<List<dynamic>>('getPlaybackDiagnostics')
          .timeout(timeout);
      final safeRows = rows ?? const <dynamic>[];
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(_diagnostics, safeRows);
      final status = safeRows.isEmpty ? DiagnosticsDrainStatus.empty : DiagnosticsDrainStatus.success;
      _diagnostics.collection.noteDrainResult(
        status: status,
        nativeEventsDrainedDelta: result.received,
        mappedDelta: result.mapped,
        ignoredDelta: result.ignored,
        forFinalExport: forFinalExport,
      );
      return status;
    } on TimeoutException {
      _diagnostics.collection.noteDrainResult(
        status: DiagnosticsDrainStatus.timeout,
        nativeEventsDrainedDelta: 0,
        mappedDelta: 0,
        ignoredDelta: 0,
        error: 'timeout',
        forFinalExport: forFinalExport,
      );
      return DiagnosticsDrainStatus.timeout;
    } on MissingPluginException catch (e) {
      _diagnostics.collection.noteDrainResult(
        status: DiagnosticsDrainStatus.bridgeUnavailable,
        nativeEventsDrainedDelta: 0,
        mappedDelta: 0,
        ignoredDelta: 0,
        error: '$e',
        forFinalExport: forFinalExport,
      );
      return DiagnosticsDrainStatus.bridgeUnavailable;
    } on PlatformException catch (e) {
      _diagnostics.collection.noteDrainResult(
        status: DiagnosticsDrainStatus.failed,
        nativeEventsDrainedDelta: 0,
        mappedDelta: 0,
        ignoredDelta: 0,
        error: '${e.code}:${e.message ?? ''}',
        forFinalExport: forFinalExport,
      );
      return DiagnosticsDrainStatus.failed;
    } catch (e) {
      _diagnostics.collection.noteDrainResult(
        status: DiagnosticsDrainStatus.failed,
        nativeEventsDrainedDelta: 0,
        mappedDelta: 0,
        ignoredDelta: 0,
        error: '$e',
        forFinalExport: forFinalExport,
      );
      return DiagnosticsDrainStatus.failed;
    }
  }

  Future<DiagnosticsDrainStatus> finalDrainDiagnosticsForReport() async {
    return _drainNativeDiagnostics(forFinalExport: true, timeout: const Duration(seconds: 2));
  }

  void _reportError(String message) {
    if (!mounted) return;
    _diagnostics.recordSimple(
      severity: DiagnosticSeverity.error,
      category: DiagnosticCategory.application,
      title: 'User-visible error',
      message: message,
      subsystem: 'ui',
      operation: 'reportError',
    );
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF2A0B0A),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Tints the playing screen with the average color of the album art.
  Future<void> _loadMood() async {
    if (!_settings.moodTheme) return;
    final trackId = '${_state['trackId'] ?? ''}';
    final matches = _tracks.where((t) => t.id == trackId).toList();
    if (matches.isEmpty || matches.first.albumId <= 0) return;
    try {
      final value = await _playerChannel.invokeMethod<int>(
        'getAlbumMood',
        {'albumId': matches.first.albumId},
      );
      if (mounted && value != null) {
        setState(() => _moodColor = Color(value & 0xFFFFFFFF));
      }
    } catch (_) {}
  }

  /// Builds a queue from the current track's artist/album, most played first.
  Future<void> _smartQueue() async {
    final trackId = '${_state['trackId'] ?? ''}';
    final matches = _tracks.where((t) => t.id == trackId).toList();
    if (matches.isEmpty) {
      _reportError(_t('Play a track first.'));
      return;
    }
    final current = matches.first;
    final pool = _tracks
        .where(
          (t) =>
              t.id != current.id &&
              (t.artist == current.artist ||
                  (current.albumId > 0 && t.albumId == current.albumId)),
        )
        .toList()
      ..sort((a, b) => (_playCounts[b.id] ?? 0).compareTo(_playCounts[a.id] ?? 0));
    if (pool.isEmpty) {
      _reportError(_t('No similar tracks found.'));
      return;
    }
    await _playTracks([current, ...pool], 0);
  }

  void _updateSettings(AppSettings next) {
    final old = _settings;
    final restartTicker = next.performanceProfile != old.performanceProfile ||
        next.adaptivePerformance != old.adaptivePerformance;
    widget.settings.update(next);
    if (restartTicker) _startTicker();
    if (next.moodTheme != old.moodTheme) _loadMood();
  }

  // -- music island --------------------------------------------------------

  Future<void> _loadIsland() async {
    try {
      final map = await _settingsChannel
          .invokeMapMethod<String, dynamic>('getIslandSettings');
      if (map != null && mounted) {
        setState(() => _islandSettings = IslandSettings.fromMap(map));
      }
    } catch (_) {}
  }

  Future<void> _saveIsland() async {
    try {
      final map = await _settingsChannel.invokeMapMethod<String, dynamic>(
        'setIslandSettings',
        _islandSettings.toMap(),
      );
      if (map != null && mounted) {
        setState(() => _islandSettings = IslandSettings.fromMap(map));
      }
    } catch (_) {}
  }

  Future<void> _setIslandEnabled(bool value) async {
    if (value && !_settings.overlayPermission) {
      try {
        await _settingsChannel.invokeMethod('openOverlaySettings');
      } catch (_) {}
      _reportError(_t('Allow "Display over other apps" for A, then enable the island.'));
      return;
    }
    setState(() => _islandSettings = _islandSettings.copyWith(enabled: value));
    _saveIsland();
  }

  // -- lyrics on the artwork ----------------------------------------------

  Map<String, dynamic> _lyricsArtStyleMap() {
    try {
      final decoded = jsonDecode(_settings.lyricsArtStyle);
      if (decoded is Map) return decoded.map((k, v) => MapEntry('$k', v));
    } catch (_) {}
    return {'shape': 0, 'color': 0, 'font': 20.0};
  }

  Future<void> _openLyricsArtStyle() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _LyricsArtStyleSheet(
        initial: _lyricsArtStyleMap(),
        accent: _settings.accent,
        tr: _t,
      ),
    );
    if (result != null) {
      _updateSettings(_settings.copyWith(lyricsArtStyle: jsonEncode(result)));
    }
  }

  Future<void> _openIslandStudio() async {
    if (_islandStudioOpen) return;
    _islandStudioOpen = true;
    // Re-read first: dragging the island on screen updates the native side.
    await _loadIsland();
    if (!mounted) {
      _islandStudioOpen = false;
      return;
    }
    final result = await showModalBottomSheet<IslandSettings>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.92,
        child: _IslandStudio(initial: _islandSettings, tr: _t),
      ),
    );
    _islandStudioOpen = false;
    if (result != null && mounted) {
      setState(() => _islandSettings = result);
      _saveIsland();
    }
  }

  void _toggleFavorite(Track track) {
    final next = Set<String>.from(_favorites);
    if (!next.remove(track.id)) next.add(track.id);
    _updateSettings(_settings.copyWith(favorites: next));
  }

  Map<String, int> _ratingMap() {
    try {
      final decoded = jsonDecode(_settings.ratings);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry('$k', (v as num?)?.toInt() ?? 0));
      }
    } catch (_) {}
    return {};
  }

  void _setRating(Track track, int value) {
    final map = _ratingMap();
    if (value <= 0) {
      map.remove(track.id);
    } else {
      map[track.id] = value;
    }
    _updateSettings(_settings.copyWith(ratings: jsonEncode(map)));
  }

  Future<void> _showRatingDialog(Track track) async {
    var rating = _ratingMap()[track.id] ?? 0;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: _panel,
          title: Text(_t('Rating'), style: const TextStyle(fontSize: 16)),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: () {
                    setDialogState(() => rating = rating == i ? 0 : i);
                    _setRating(track, rating);
                  },
                  icon: Icon(
                    i <= rating ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 30,
                    color: i <= rating ? _settings.accent : Colors.white,
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Done'))),
          ],
        ),
      ),
    );
  }

  // -- playlists, saved queues, browsing and recap -------------------------

  void _onSettingsChanged() {
    _loadAdvFiltersFromSettings();
    final source = _settings.tagOverrides;
    if (source == _lastTagOverrideSource) return;
    _lastTagOverrideSource = source;
    if (!mounted || _rawTracks.isEmpty) return;
    setState(() => _tracks = _applyTagOverrides(_rawTracks));
  }

  void _loadAdvFiltersFromSettings() {
    final s = _settings;
    if (_advDuration == s.advDuration &&
        _advFormat == s.advFormat &&
        _advBitrate == s.advBitrate &&
        _advYear == s.advYear) {
      return;
    }
    if (!mounted) {
      _advDuration = s.advDuration;
      _advFormat = s.advFormat;
      _advBitrate = s.advBitrate;
      _advYear = s.advYear;
      return;
    }
    setState(() {
      _advDuration = s.advDuration;
      _advFormat = s.advFormat;
      _advBitrate = s.advBitrate;
      _advYear = s.advYear;
    });
  }

  void _saveAdvFilters() {
    _updateSettings(_settings.copyWith(
      advDuration: _advDuration,
      advFormat: _advFormat,
      advBitrate: _advBitrate,
      advYear: _advYear,
    ));
  }

  Map<String, Map<String, String>> _tagOverrideMap() {
    try {
      final decoded = jsonDecode(_settings.tagOverrides);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            if (entry.value is Map)
              '${entry.key}': {
                for (final value in (entry.value as Map).entries)
                  '${value.key}': '${value.value}',
              },
        };
      }
    } catch (_) {}
    return {};
  }

  Map<String, String> _coverOverrideMap() {
    try {
      final decoded = jsonDecode(_settings.coverOverrides);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries) '${entry.key}': '${entry.value}',
        };
      }
    } catch (_) {}
    return {};
  }

  List<Track> _applyTagOverrides(List<Track> tracks) {
    final overrides = _tagOverrideMap();
    if (overrides.isEmpty) return tracks;
    return tracks.map((track) {
      final override = overrides[track.id];
      if (override == null) return track;
      String? clean(String key) {
        final value = override[key]?.trim() ?? '';
        return value.isEmpty ? null : value;
      }
      return track.withTags(
        title: clean('title'),
        artist: clean('artist'),
        album: clean('album'),
      );
    }).toList();
  }

  Future<void> _editTags(Track track) async {
    final title = TextEditingController(text: track.title);
    final artist = TextEditingController(text: track.artist);
    final album = TextEditingController(text: track.album);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Edit tags'), style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: InputDecoration(labelText: _t('Title')),
              ),
              TextField(
                controller: artist,
                decoration: InputDecoration(labelText: _t('Artist')),
              ),
              TextField(
                controller: album,
                decoration: InputDecoration(labelText: _t('Album')),
              ),
              const SizedBox(height: 8),
              Text(
                _t('Save keeps the change inside A; Save to library writes title, artist and album to the media database.'),
                style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'reset'),
            child: Text(_t('Reset')),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: Text(_t('Save')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'library'),
            child: Text(_t('Save to library')),
          ),
        ],
      ),
    );
    final values = {
      'title': title.text.trim(),
      'artist': artist.text.trim(),
      'album': album.text.trim(),
    };
    title.dispose();
    artist.dispose();
    album.dispose();
    if (result == null || !mounted) return;
    if (result == 'library') {
      try {
        final outcome = await _settingsChannel.invokeMethod<String>(
          'updateMediaTags',
          {
            'uri': track.uri,
            'title': values['title'],
            'artist': values['artist'],
            'album': values['album'],
          },
        );
        if (!mounted) return;
        if (outcome == 'ok' || outcome == 'unchanged') {
          final overrides = _tagOverrideMap()..remove(track.id);
          _updateSettings(_settings.copyWith(tagOverrides: jsonEncode(overrides)));
          await _loadLibrary(force: true);
          _reportError(_t('Tags updated in the library'));
        } else {
          _reportError(_t('No changes were made.'));
        }
      } catch (_) {
        _reportError(_t('Could not update tags.'));
      }
      return;
    }
    final overrides = _tagOverrideMap();
    if (result == 'reset') {
      overrides.remove(track.id);
    } else {
      final original = _rawTracks.where((t) => t.id == track.id).toList();
      final base = original.isEmpty ? track : original.first;
      final entry = <String, String>{};
      if (values['title'] != base.title) entry['title'] = values['title']!;
      if (values['artist'] != base.artist) entry['artist'] = values['artist']!;
      if (values['album'] != base.album) entry['album'] = values['album']!;
      if (entry.isEmpty) {
        overrides.remove(track.id);
      } else {
        overrides[track.id] = entry;
      }
    }
    _updateSettings(_settings.copyWith(tagOverrides: jsonEncode(overrides)));
  }

  Future<void> _changeCover(Track track) async {
    try {
      final path = await _settingsChannel.invokeMethod<String>('pickCoverImage');
      if (path == null || path.isEmpty || !mounted) return;
      final covers = _coverOverrideMap();
      covers['${track.albumId}'] = path;
      _artCache.clear();
      _updateSettings(_settings.copyWith(coverOverrides: jsonEncode(covers)));
      setState(() {});
      _reportError(_t('Cover updated'));
    } catch (_) {}
  }

  Future<void> _trimExport(Track track) async {
    final duration = track.durationMs > 0
        ? track.durationMs
        : (_state['durationMs'] as num?)?.toInt() ?? 0;
    if (duration < 1000) {
      _reportError(_t('Duration unknown for this track.'));
      return;
    }
    var range = RangeValues(0, duration.toDouble());
    var format = 'm4a';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final start = range.start.round();
          final end = range.end.round();
          return AlertDialog(
            backgroundColor: _panel,
            title: Text(_t('Trim and export'), style: const TextStyle(fontSize: 16)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_time(start)} – ${_time(end)} · ${_time(end - start)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  RangeSlider(
                    values: range,
                    min: 0,
                    max: duration.toDouble(),
                    onChanged: (v) => setDialog(() => range = v),
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('M4A'),
                        selected: format == 'm4a',
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setDialog(() => format = 'm4a'),
                      ),
                      ChoiceChip(
                        label: const Text('WAV'),
                        selected: format == 'wav',
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setDialog(() => format = 'wav'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _t('M4A keeps the original quality when the source is AAC; otherwise the clip is exported as WAV.'),
                    style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_t('Export'))),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final path = await _playerChannel.invokeMethod<String>('trimAudio', {
        'uri': track.uri,
        'startMs': range.start.round(),
        'endMs': range.end.round(),
        'format': format,
      });
      if (path == null || !mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _panel,
          title: Text(_t('Exported'), style: const TextStyle(fontSize: 16)),
          content: SelectableText(path, style: const TextStyle(fontSize: 11)),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _playerChannel.invokeMethod('shareFile', path);
              },
              child: Text(_t('Share')),
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Close'))),
          ],
        ),
      );
    } catch (_) {
      _reportError(_t('Could not export the clip.'));
    }
  }

  Future<void> _deleteTrack(Track track) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Delete song'), style: const TextStyle(fontSize: 16)),
        content: Text(
          '${_t('This removes the file from your device.')}\n\n${track.title}',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t('Delete'), style: const TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (track.id == '${_state['trackId'] ?? ''}' && _state['isPlaying'] == true) {
      await _control('togglePlay');
    }
    try {
      final deleted = await _playerChannel.invokeMethod<bool>('deleteTrack', track.uri);
      if (deleted == true) {
        _reportError(_t('Song deleted'));
        await _loadLibrary(force: true);
      } else {
        _reportError(_t('Delete cancelled.'));
      }
    } catch (_) {
      _reportError(_t('Could not delete the song.'));
    }
  }

  Future<void> _removeCover(Track track) async {
    final covers = _coverOverrideMap();
    if (covers.remove('${track.albumId}') == null) return;
    _artCache.clear();
    _updateSettings(_settings.copyWith(coverOverrides: jsonEncode(covers)));
    setState(() {});
  }

  List<Map<String, dynamic>> _playlistList() {
    try {
      final decoded = jsonDecode(_settings.playlists);
      if (decoded is List) {
        return [
          for (final e in decoded.whereType<Map>())
            if ('${e['name'] ?? ''}'.trim().isNotEmpty)
              {
                'name': '${e['name']}',
                'ids': [for (final id in (e['ids'] as List? ?? const [])) '$id'],
              },
        ];
      }
    } catch (_) {}
    return [];
  }

  void _savePlaylists(List<Map<String, dynamic>> list) =>
      _updateSettings(_settings.copyWith(playlists: jsonEncode(list)));

  List<Track> _playlistTracks(Map<String, dynamic> playlist) {
    final byId = {for (final t in _tracks) t.id: t};
    return [
      for (final id in (playlist['ids'] as List? ?? const []))
        if (byId['$id'] != null) byId['$id']!,
    ];
  }

  List<Map<String, dynamic>> _namedQueueList() {
    try {
      final decoded = jsonDecode(_settings.namedQueues);
      if (decoded is List) {
        return [
          for (final e in decoded.whereType<Map>())
            if ('${e['name'] ?? ''}'.trim().isNotEmpty)
              {
                'name': '${e['name']}',
                'tracks': [
                  for (final row in (e['tracks'] as List? ?? const []))
                    if (row is Map) Map<String, dynamic>.from(row),
                ],
              },
        ];
      }
    } catch (_) {}
    return [];
  }

  void _saveNamedQueues(List<Map<String, dynamic>> list) =>
      _updateSettings(_settings.copyWith(namedQueues: jsonEncode(list)));

  Future<String?> _askName(String title, {String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: _t('Name')),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, controller.text), child: Text(_t('Save'))),
        ],
      ),
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _addToPlaylist(Track track) async {
    final playlists = _playlistList();
    String? choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              dense: true,
              title: Text(_t('Add to playlist'), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final playlist in playlists)
              ListTile(
                dense: true,
                leading: const Icon(Icons.queue_music_rounded),
                title: Text('${playlist['name']}'),
                subtitle: Text(
                  '${(playlist['ids'] as List).length} ${_t('tracks')}',
                  style: const TextStyle(fontSize: 11),
                ),
                onTap: () => Navigator.pop(sheet, '${playlist['name']}'),
              ),
            ListTile(
              dense: true,
              leading: Icon(Icons.add_rounded, color: _settings.accent),
              title: Text(_t('New playlist')),
              onTap: () => Navigator.pop(sheet, '__new__'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    var list = _playlistList();
    if (choice == '__new__') {
      final name = await _askName(_t('New playlist'));
      if (name == null || !mounted) return;
      if (list.any((p) => '${p['name']}'.toLowerCase().trim() == name.toLowerCase().trim())) {
        _reportError(_t('A playlist with this name already exists.'));
        return;
      }
      choice = name;
      list.add({'name': name, 'ids': <String>[]});
    }
    final index = list.indexWhere((p) => p['name'] == choice);
    if (index < 0) return;
    final ids = List<String>.from(list[index]['ids'] as List);
    if (ids.contains(track.id)) {
      _reportError('${_t('Already in playlist')}: $choice');
      return;
    }
    ids.add(track.id);
    list[index] = {'name': choice, 'ids': ids};
    _savePlaylists(list);
    _reportError('${_t('Added to')} $choice');
  }

  Future<void> _openPlaylists() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          var playlists = _playlistList();
          var queues = _namedQueueList();
          Future<void> saveCurrentQueue() async {
            List<dynamic> rows = [];
            try {
              rows = await _playerChannel.invokeMethod<List<dynamic>>('getQueue') ?? [];
            } catch (_) {}
            if (rows.isEmpty) {
              _reportError(_t('Empty queue.'));
              return;
            }
            final name = await _askName(_t('Save queue as'));
            if (name == null || !mounted) return;
            final byId = {for (final t in _tracks) t.id: t};
            final tracks = [
              for (final row in rows)
                if (row is Map)
                  byId['${row['id']}']?.toMap() ?? Map<String, dynamic>.from(row),
            ];
            queues = _namedQueueList()..removeWhere((q) => q['name'] == name);
            queues.insert(0, {'name': name, 'tracks': tracks});
            _saveNamedQueues(queues);
            setSheet(() {});
          }

          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t('PLAYLISTS'),
                          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                        ),
                      ),
                      IconButton(
                        tooltip: _t('New playlist'),
                        onPressed: () async {
                          final name = await _askName(_t('New playlist'));
                          if (name == null || !mounted) return;
                          final list = _playlistList();
                          if (list.any((p) => '${p['name']}'.toLowerCase().trim() == name.toLowerCase().trim())) {
                            _reportError(_t('A playlist with this name already exists.'));
                            return;
                          }
                          list.add({'name': name, 'ids': <String>[]});
                          _savePlaylists(list);
                          setSheet(() {});
                        },
                        icon: const Icon(Icons.add_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 20),
                    children: [
                      if (playlists.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          child: Text(
                            _t('No playlists yet. Create one and add tracks from a track menu.'),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                      for (final playlist in playlists)
                        Builder(builder: (_) {
                          final tracks = _playlistTracks(playlist);
                          final artId = tracks.isEmpty ? 0 : tracks.first.albumId;
                          final count = (playlist['ids'] as List).length;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: artId > 0
                                    ? _Artwork(albumId: artId, size: 48, art: _albumArt)
                                    : Container(
                                        color: _settings.accent.withValues(alpha: .14),
                                        child: Icon(Icons.queue_music_rounded, color: _settings.accent),
                                      ),
                              ),
                            ),
                            title: Text('${playlist['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text(
                              '$count ${_t('tracks')}',
                              style: const TextStyle(fontSize: 11, color: Colors.white70),
                            ),
                            onTap: () async {
                              await _openPlaylistDetail('${playlist['name']}');
                              if (mounted) setSheet(() {});
                            },
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: _t('Play all'),
                                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                                  onPressed: () {
                                    if (tracks.isEmpty) {
                                      _reportError(_t('Playlist is empty or its tracks are gone.'));
                                      return;
                                    }
                                    Navigator.pop(sheet);
                                    _playTracks(tracks, 0);
                                  },
                                ),
                                IconButton(
                                  tooltip: _t('Shuffle'),
                                  icon: const Icon(Icons.shuffle_rounded, size: 20),
                                  onPressed: () {
                                    if (tracks.isEmpty) {
                                      _reportError(_t('Playlist is empty or its tracks are gone.'));
                                      return;
                                    }
                                    final shuffled = List<Track>.from(tracks)..shuffle();
                                    Navigator.pop(sheet);
                                    _playTracks(shuffled, 0);
                                  },
                                ),
                                PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert_rounded, size: 18),
                                  onSelected: (action) async {
                                  final list = _playlistList();
                                  final i = list.indexWhere((p) => p['name'] == playlist['name']);
                                  if (i < 0) return;
                                  if (action == 'rename') {
                                    final name = await _askName(
                                      _t('Rename playlist'),
                                      initial: '${playlist['name']}',
                                    );
                                    if (name == null || !mounted) return;
                                    if (list.any((p) => p != list[i] && '${p['name']}'.toLowerCase().trim() == name.toLowerCase().trim())) {
                                      _reportError(_t('A playlist with this name already exists.'));
                                      return;
                                    }
                                    list[i] = {'name': name, 'ids': list[i]['ids']};
                                  } else if (action == 'delete') {
                                    final ok = await _confirm(_t('Delete playlist?'));
                                    if (!ok || !mounted) return;
                                    list.removeAt(i);
                                  }
                                  _savePlaylists(list);
                                  setSheet(() {});
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(value: 'rename', child: Text(_t('Rename'))),
                                  PopupMenuItem(value: 'delete', child: Text(_t('Delete'))),
                                ],
                              ),
                            ],
                          ),
                        );
                        }),
                      const Divider(height: 18, color: Colors.white12),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 8, 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _t('SAVED QUEUES'),
                                style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                              ),
                            ),
                            IconButton(
                              tooltip: _t('Save queue as'),
                              onPressed: saveCurrentQueue,
                              icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                            ),
                          ],
                        ),
                      ),
                      if (queues.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                          child: Text(
                            _t('Save the current queue to come back to it later.'),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ),
                      for (final queue in queues)
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.bookmarks_outlined),
                          title: Text('${queue['name']}'),
                          subtitle: Text(
                            '${(queue['tracks'] as List).length} ${_t('tracks')}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            final tracks = (queue['tracks'] as List).cast<Map<String, dynamic>>();
                            if (tracks.isEmpty) return;
                            Navigator.pop(sheet);
                            _playTracksRaw(tracks);
                          },
                          trailing: PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert_rounded, size: 18),
                            onSelected: (action) async {
                              if (action == 'rename') {
                                final name = await _askName(
                                  _t('Rename'),
                                  initial: '${queue['name']}',
                                );
                                if (name == null || !mounted) return;
                                final list = _namedQueueList();
                                final i = list.indexWhere((q) => q['name'] == queue['name']);
                                if (i < 0) return;
                                list[i] = {'name': name, 'tracks': list[i]['tracks']};
                                _saveNamedQueues(list);
                              } else {
                                final ok = await _confirm(_t('Delete saved queue?'));
                                if (!ok || !mounted) return;
                                final list = _namedQueueList()
                                  ..removeWhere((q) => q['name'] == queue['name']);
                                _saveNamedQueues(list);
                              }
                              setSheet(() {});
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'rename', child: Text(_t('Rename'))),
                              PopupMenuItem(value: 'delete', child: Text(_t('Delete'))),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPlaylistDetail(String name) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          final list = _playlistList();
          final index = list.indexWhere((p) => p['name'] == name);
          if (index < 0) return const SizedBox.shrink();
          final ids = List<String>.from(list[index]['ids'] as List);
          final byId = {for (final t in _tracks) t.id: t};
          final playable = [for (final id in ids) if (byId[id] != null) byId[id]!];
          final missing = ids.length - playable.length;
          final totalMs = playable.fold<int>(0, (s, t) => s + (t.durationMs > 0 ? t.durationMs : 0));
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${ids.length} ${_t('tracks')}'
                              '${totalMs > 0 ? ' · ${_time(totalMs)}' : ''}'
                              '${missing > 0 ? ' · $missing ${_t('missing')}' : ''}',
                              style: const TextStyle(fontSize: 11, color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _t('Add songs'),
                        onPressed: () async {
                          final existing = Set<String>.from(ids);
                          final picked = await showModalBottomSheet<List<String>>(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: const Color(0xFF0B0B0D),
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                            ),
                            builder: (ctx) {
                              var q = '';
                              final selected = <String>{};
                              return StatefulBuilder(builder: (ctx, setPick) {
                                final filtered = _tracks.where((t) {
                                  if (existing.contains(t.id)) return false;
                                  if (q.trim().isEmpty) return true;
                                  final nq = _normSearch(q);
                                  return _normSearch(t.title).contains(nq) || _normSearch(t.artist).contains(nq);
                                }).toList();
                                return SizedBox(
                                  height: MediaQuery.of(context).size.height * 0.78,
                                  child: Column(children: [
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(18, 14, 8, 8),
                                      child: Row(children: [
                                        Expanded(child: Text(_t('Add songs'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                                        TextButton(
                                          onPressed: selected.isEmpty ? null : () => Navigator.pop(ctx, selected.toList()),
                                          child: Text('${_t('Add')} (${selected.length})'),
                                        ),
                                      ]),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                                      child: TextField(
                                        onChanged: (v) => setPick(() => q = v),
                                        decoration: InputDecoration(
                                          prefixIcon: const Icon(Icons.search, size: 18),
                                          hintText: _t('Search tracks, artists, albums'),
                                          isDense: true,
                                          filled: true,
                                          fillColor: _panel,
                                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: filtered.isEmpty
                                          ? Center(child: Text(_t('No matching tracks.'), style: const TextStyle(color: Colors.white70)))
                                          : ListView.builder(
                                              itemCount: filtered.length,
                                              itemBuilder: (_, i) {
                                                final t = filtered[i];
                                                final sel = selected.contains(t.id);
                                                return CheckboxListTile(
                                                  value: sel,
                                                  onChanged: (_) => setPick(() { if (sel) { selected.remove(t.id); } else { selected.add(t.id); } }),
                                                  dense: true,
                                                  secondary: _Artwork(albumId: t.albumId, size: 36, art: _albumArt),
                                                  title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                                  subtitle: Text(t.artist.trim().isEmpty ? _t('Unknown artist') : t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
                                                );
                                              },
                                            ),
                                    ),
                                  ]),
                                );
                              });
                            },
                          );
                          if (picked == null || picked.isEmpty || !mounted) return;
                          final updated = _playlistList();
                          final j = updated.indexWhere((p) => p['name'] == name);
                          if (j < 0) return;
                          final next = List<String>.from(updated[j]['ids'] as List);
                          for (final id in picked) {
                            if (!next.contains(id)) next.add(id);
                          }
                          updated[j] = {'name': name, 'ids': next};
                          _savePlaylists(updated);
                          setSheet(() {});
                        },
                        icon: const Icon(Icons.playlist_add_rounded, size: 20),
                      ),
                      IconButton(
                        tooltip: _t('Export M3U'),
                        onPressed: playable.isEmpty
                            ? null
                            : () async {
                                try {
                                  await _settingsChannel.invokeMethod(
                                    'shareText',
                                    _m3uText(playable),
                                  );
                                } catch (_) {}
                              },
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                      ),
                      if (playable.isNotEmpty)
                        IconButton(
                          tooltip: _t('Shuffle'),
                          onPressed: () {
                            Navigator.pop(sheet);
                            final shuffled = List<Track>.from(playable)..shuffle();
                            _playTracks(shuffled, 0);
                          },
                          icon: const Icon(Icons.shuffle_rounded, size: 20),
                        ),
                      if (playable.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pop(sheet);
                            _playTracks(playable, 0);
                          },
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(_t('Play all')),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ids.isEmpty
                      ? Center(
                          child: Text(
                            _t('Playlist is empty or its tracks are gone.'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : ReorderableListView.builder(
                          buildDefaultDragHandles: false,
                          padding: const EdgeInsets.only(bottom: 20),
                          itemCount: ids.length,
                          onReorderItem: (from, to) {
                            final updated = _playlistList();
                            final j = updated.indexWhere((p) => p['name'] == name);
                            if (j < 0) return;
                            final next = List<String>.from(updated[j]['ids'] as List);
                            if (to > from) to -= 1;
                            final item = next.removeAt(from);
                            next.insert(to.clamp(0, next.length), item);
                            updated[j] = {'name': name, 'ids': next};
                            _savePlaylists(updated);
                            setSheet(() {});
                          },
                          itemBuilder: (_, i) {
                            final id = ids[i];
                            final track = byId[id];
                            return ListTile(
                              key: ValueKey(id),
                              dense: true,
                              leading: ReorderableDragStartListener(
                                index: i,
                                child: const Icon(
                                  Icons.drag_handle_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                track?.title ?? _t('Missing track'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: track == null ? Colors.white54 : Colors.white,
                                ),
                              ),
                              subtitle: Text(
                                track?.artist ?? id,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onTap: track == null
                                  ? null
                                  : () {
                                      Navigator.pop(sheet);
                                      _playTracks(playable, playable.indexOf(track));
                                    },
                              trailing: IconButton(
                                icon: const Icon(Icons.remove_circle_outline_rounded, size: 18),
                                onPressed: () {
                                  final updated = _playlistList();
                                  final j = updated.indexWhere((p) => p['name'] == name);
                                  if (j < 0) return;
                                  final next = List<String>.from(updated[j]['ids'] as List)
                                    ..remove(id);
                                  updated[j] = {'name': name, 'ids': next};
                                  _savePlaylists(updated);
                                  setSheet(() {});
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _size(int bytes) {
    if (bytes >= 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
    return '$bytes B';
  }

  Future<void> _manageCaches() async {
    Map<String, dynamic> info = {};
    try {
      info = await _settingsChannel.invokeMapMethod<String, dynamic>('getCacheInfo') ?? {};
    } catch (_) {}
    if (!mounted) return;
    final lyricsBytes = (info['lyricsBytes'] as num?)?.toInt() ?? 0;
    final lyricsCount = (info['lyricsCount'] as num?)?.toInt() ?? 0;
    final libraryBytes = (info['libraryBytes'] as num?)?.toInt() ?? 0;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.cleaning_services_outlined),
              title: Text(_t('Storage & cache')),
              subtitle: Text(
                '${_t('Lyrics')}: $lyricsCount · ${_size(lyricsBytes)}\n'
                '${_t('Library cache')}: ${_size(libraryBytes)}',
                style: const TextStyle(fontSize: 11),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(_t('Clear caches')),
              subtitle: Text(
                _t('Lyrics and library cache are rebuilt automatically.'),
                style: const TextStyle(fontSize: 11),
              ),
              onTap: () async {
                try {
                  await _settingsChannel.invokeMethod('clearCaches');
                } catch (_) {}
                if (sheet.mounted) Navigator.pop(sheet);
                await _loadLibrary(force: true);
                if (mounted) _reportError(_t('Caches cleared.'));
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _manageLibraryFolders() async {
    List<String> folders = const [];
    Future<void> reload() async {
      try {
        final rows = await _settingsChannel.invokeMethod<List<dynamic>>('getLibraryFolders') ?? [];
        folders = rows.map((e) => '$e').toList();
      } catch (_) {
        folders = const [];
      }
    }

    await reload();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.folder_open_rounded),
                title: Text(_t('Music folders')),
                subtitle: Text(
                  _t('Folders scanned for local music'),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              if (folders.isEmpty)
                ListTile(
                  dense: true,
                  title: Text(_t('No folders yet'), style: const TextStyle(fontSize: 12)),
                ),
              for (final folder in folders)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.folder_outlined, size: 18),
                  title: Text(folder, style: const TextStyle(fontSize: 12)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () async {
                      try {
                        final rows = await _settingsChannel.invokeMethod<List<dynamic>>(
                              'removeLibraryFolder',
                              folder,
                            ) ??
                            [];
                        folders = rows.map((e) => '$e').toList();
                      } catch (_) {}
                      await _loadLibrary(force: true);
                      if (sheet.mounted) setSheetState(() {});
                    },
                  ),
                ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.create_new_folder_outlined, size: 18),
                title: Text(_t('Add folder'), style: const TextStyle(fontSize: 13)),
                onTap: () async {
                  try {
                    final rows = await _settingsChannel.invokeMethod<List<dynamic>>('addLibraryFolder') ?? [];
                    folders = rows.map((e) => '$e').toList();
                  } catch (_) {}
                  await _loadLibrary(force: true);
                  if (sheet.mounted) setSheetState(() {});
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _playTracksRaw(List<Map<String, dynamic>> tracks) async {    try {
      await _playerChannel.invokeMethod('playQueue', {
        'tracks': tracks,
        'startIndex': 0,
      });
      await _refreshState();
    } catch (_) {}
  }

  Future<bool> _confirm(String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _panel,
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_t('Delete'))),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<List<Map<String, dynamic>>> _loadGenres() async {
    try {
      final rows = await _playerChannel.invokeMethod<List<dynamic>>('getGenres') ?? [];
      return [
        for (final row in rows)
          if (row is Map) Map<String, dynamic>.from(row),
      ];
    } catch (_) {
      return [];
    }
  }

  // -- CUE albums ---------------------------------------------------------

  List<Map<String, dynamic>> _cueAlbumList() {
    try {
      final decoded = jsonDecode(_settings.cueAlbums);
      if (decoded is List) {
        return [
          for (final row in decoded.whereType<Map>()) Map<String, dynamic>.from(row),
        ];
      }
    } catch (_) {}
    return [];
  }

  void _saveCueAlbums(List<Map<String, dynamic>> list) =>
      _updateSettings(_settings.copyWith(cueAlbums: jsonEncode(list)));

  Track _cueTrack(Track base, Map<String, dynamic> album, Map<String, dynamic> entry) {
    final start = (entry['startMs'] as num?)?.toInt() ?? 0;
    final end = (entry['endMs'] as num?)?.toInt() ?? -1;
    final duration = end > start
        ? end - start
        : (base.durationMs > start ? base.durationMs - start : 0);
    final title = '${entry['title'] ?? ''}'.trim();
    final performer = '${entry['performer'] ?? ''}'.trim();
    return Track(
      id: '${base.id}#cue=${entry['number'] ?? start}',
      title: title.isEmpty ? base.title : title,
      artist: performer.isEmpty ? base.artist : performer,
      uri: base.uri,
      durationMs: duration,
      album: '${album['name'] ?? base.album}',
      albumId: base.albumId,
      mimeType: base.mimeType,
      bitrateBps: base.bitrateBps,
      dateAdded: base.dateAdded,
      folder: base.folder,
      year: base.year,
      fileName: base.fileName,
      cueStartMs: start,
      cueEndMs: end,
    );
  }

  /// Imports .cue sheets picked by the user and matches each FILE entry to a
  /// library track by file name.
  Future<void> _importCue() async {
    List<dynamic> rows = [];
    try {
      rows = await _settingsChannel.invokeMethod<List<dynamic>>('pickCueFiles') ?? [];
    } catch (_) {}
    if (rows.isEmpty || !mounted) return;
    final byFileName = <String, Track>{};
    for (final track in _tracks) {
      final name = track.fileName.trim().toLowerCase();
      if (name.isEmpty) continue;
      byFileName.putIfAbsent(name, () => track);
      final base = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
      byFileName.putIfAbsent(base, () => track);
    }
    final albums = _cueAlbumList();
    var matched = 0;
    for (final row in rows.whereType<Map>()) {
      final text = '${row['text'] ?? ''}';
      if (text.trim().isEmpty) continue;
      for (final sheet in parseCue(text)) {
        final file = sheet.fileName.split(RegExp(r'[\\/]')).last.toLowerCase();
        final base = byFileName[file] ??
            byFileName[file.contains('.') ? file.substring(0, file.lastIndexOf('.')) : file];
        if (base == null) continue;
        final name = sheet.album.trim().isEmpty
            ? (base.album.trim().isEmpty ? base.title : base.album)
            : sheet.album;
        albums.removeWhere(
          (album) => '${album['baseId']}' == base.id && '${album['fileName']}' == file,
        );
        albums.add({
          'name': name,
          'performer': sheet.performer,
          'baseId': base.id,
          'fileName': file,
          'tracks': [
            for (final track in sheet.tracks)
              {
                'number': track.number,
                'title': track.title,
                'performer': track.performer,
                'startMs': track.startMs,
                'endMs': track.endMs,
              },
          ],
        });
        matched++;
      }
    }
    if (matched == 0) {
      _reportError(_t('No CUE album matched your library files.'));
      return;
    }
    _saveCueAlbums(albums);
    _reportError('${_t('Imported')} $matched · ${albums.length}');
  }

  Future<void> _openBrowse() async {
    var mode = 0; // 0 folders, 1 years, 2 genres, 3 albums, 4 artists, 5 CUE
    final genres = await _loadGenres();
    if (!mounted) return;
    // MediaStore ids are the last segment of every track URI.
    final byMediaId = <String, Track>{
      for (final t in _tracks)
        if (t.uri.split('/').last.isNotEmpty) t.uri.split('/').last: t,
    };
    final genreGroups = <String, List<Track>>{};
    for (final genre in genres) {
      final tracks = [
        for (final id in (genre['ids'] as List? ?? const []))
          if (byMediaId['$id'] != null) byMediaId['$id']!,
      ];
      if (tracks.isNotEmpty) genreGroups['${genre['name']}'] = tracks;
    }
    // Albums keep tracks together by MediaStore album id (name otherwise).
    final albumGroups = <String, List<Track>>{};
    for (final t in _tracks) {
      final key = t.albumId > 0
          ? 'id:${t.albumId}'
          : 'name:${t.album.trim().isEmpty ? '?' : t.album.toLowerCase()}';
      albumGroups.putIfAbsent(key, () => []).add(t);
    }
    final albums = albumGroups.values.toList()
      ..sort((a, b) {
        final an = a.first.album.trim().isEmpty ? '?' : a.first.album.toLowerCase();
        final bn = b.first.album.trim().isEmpty ? '?' : b.first.album.toLowerCase();
        return an.compareTo(bn);
      });
    final artistGroups = <String, List<Track>>{};
    for (final t in _tracks) {
      artistGroups.putIfAbsent(t.artist.trim(), () => []).add(t);
    }
    final artists = artistGroups.entries.toList()
      ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase()));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          final groups = <String, List<Track>>{};
          if (mode == 1) {
            for (final t in _tracks) {
              if (t.year > 0) groups.putIfAbsent('$t.year', () => []).add(t);
            }
          } else if (mode == 2) {
            groups.addAll(genreGroups);
          } else if (mode == 0) {
            for (final t in _tracks) {
              final folder = t.folder.trim().isEmpty ? _t('Unknown folder') : t.folder;
              groups.putIfAbsent(folder, () => []).add(t);
            }
          }
          final entries = groups.entries.toList()
            ..sort((a, b) => mode == 1
                ? b.key.compareTo(a.key)
                : a.key.toLowerCase().compareTo(b.key.toLowerCase()));
          Widget emptyState() => Center(
            child: Text(
              _t('Nothing here yet.'),
              style: const TextStyle(color: Colors.white),
            ),
          );
          Widget albumGrid() => albums.isEmpty
              ? emptyState()
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 5 : 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.75,
                  ),
                  itemCount: albums.length,
                  itemBuilder: (_, i) {
                    final tracks = albums[i];
                    final first = tracks.first;
                    final name = first.album.trim().isEmpty ? _t('Unknown album') : first.album;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.pop(sheet);
                        _openSmartList(name, tracks);
                      },
                      onLongPress: () {
                        Navigator.pop(sheet);
                        _playTracks(tracks, 0);
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final size = min(constraints.maxWidth, constraints.maxHeight);
                                return Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: SizedBox(
                                      width: size,
                                      height: size,
                                      child: _Artwork(albumId: first.albumId, size: size, art: _albumArt),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${tracks.length} ${_t('tracks')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: Colors.white70),
                          ),
                        ],
                      ),
                    );
                  },
                );
          Widget artistList() => artists.isEmpty
              ? emptyState()
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 20),
                  itemCount: artists.length,
                  itemBuilder: (_, i) {
                    final entry = artists[i];
                    final name = entry.key.trim().isEmpty ? _t('Unknown artist') : entry.key;
                    final albumCount = {
                      for (final t in entry.value)
                        t.albumId > 0 ? 'id:${t.albumId}' : 'name:${t.album}',
                    }.length;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                      leading: CircleAvatar(
                        radius: 20,
                        backgroundColor: _settings.accent.withValues(alpha: .16),
                        child: Text(
                          name.substring(0, 1).toUpperCase(),
                          style: TextStyle(
                            fontSize: 14,
                            color: _settings.accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${entry.value.length} ${_t('tracks')} · $albumCount ${_t('Albums')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                      onTap: () {
                        Navigator.pop(sheet);
                        _openSmartList(name, entry.value);
                      },
                      trailing: IconButton(
                        icon: const Icon(Icons.play_arrow_rounded),
                        onPressed: () {
                          Navigator.pop(sheet);
                          _playTracks(entry.value, 0);
                        },
                      ),
                    );
                  },
                );
          Widget cueList() {
            final cueAlbums = _cueAlbumList();
            final byTrackId = {for (final t in _tracks) t.id: t};
            return cueAlbums.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        _t('No CUE albums yet. Import a .cue file next to its audio file.'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 20),
                    itemCount: cueAlbums.length,
                    itemBuilder: (_, i) {
                      final album = cueAlbums[i];
                      final base = byTrackId['${album['baseId']}'];
                      final tracks = base == null
                          ? <Track>[]
                          : [
                              for (final entry in (album['tracks'] as List? ?? const []))
                                if (entry is Map)
                                  _cueTrack(base, album, Map<String, dynamic>.from(entry)),
                            ];
                      final performer = '${album['performer'] ?? ''}'.trim();
                      return ListTile(
                        dense: true,
                        leading: base == null
                            ? const Icon(Icons.error_outline_rounded)
                            : _Artwork(albumId: base.albumId, size: 36, art: _albumArt),
                        title: Text(
                          '${album['name'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${performer.isEmpty ? '' : '$performer · '}'
                          '${tracks.length} ${_t('tracks')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                        onTap: tracks.isEmpty
                            ? null
                            : () {
                                Navigator.pop(sheet);
                                _openSmartList('${album['name']}', tracks);
                              },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.play_arrow_rounded),
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () {
                                      Navigator.pop(sheet);
                                      _playTracks(tracks, 0);
                                    },
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 16),
                              onPressed: () {
                                final list = _cueAlbumList()..removeAt(i);
                                _saveCueAlbums(list);
                                setSheet(() {});
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  );
          }
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _t('BROWSE'),
                          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                        ),
                      ),
                      if (mode == 5)
                        IconButton(
                          tooltip: _t('Import CUE'),
                          onPressed: () async {
                            await _importCue();
                            if (mounted) setSheet(() {});
                          },
                          icon: const Icon(Icons.playlist_add_rounded, size: 20),
                        ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: SegmentedButton<int>(
                    segments: [
                      ButtonSegment(value: 0, label: Text(_t('Folders'))),
                      ButtonSegment(value: 1, label: Text(_t('Years'))),
                      ButtonSegment(value: 2, label: Text(_t('Genres'))),
                      ButtonSegment(value: 3, label: Text(_t('Albums'))),
                      ButtonSegment(value: 4, label: Text(_t('Artists'))),
                      ButtonSegment(value: 5, label: Text(_t('CUE'))),
                    ],
                    selected: {mode},
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      selectedBackgroundColor: _settings.accent.withValues(alpha: .22),
                    ),
                    onSelectionChanged: (v) => setSheet(() => mode = v.first),
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: mode == 5
                      ? cueList()
                      : mode == 3
                      ? albumGrid()
                      : mode == 4
                      ? artistList()
                      : entries.isEmpty
                      ? Center(
                          child: Text(
                            _t('Nothing here yet.'),
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 20),
                          itemCount: entries.length,
                          itemBuilder: (_, i) {
                            final entry = entries[i];
                            final label = mode == 0
                                ? (entry.key.split('/').last.isEmpty
                                    ? entry.key
                                    : entry.key.split('/').last)
                                : entry.key;
                            final parent = mode != 0 || !entry.key.contains('/')
                                ? ''
                                : entry.key.substring(0, entry.key.lastIndexOf('/'));
                            return ListTile(
                              dense: true,
                              leading: Icon(
                                mode == 1
                                    ? Icons.calendar_month_rounded
                                    : mode == 2
                                    ? Icons.category_rounded
                                    : Icons.folder_rounded,
                                color: _settings.accent,
                              ),
                              title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                parent.isEmpty
                                    ? '${entry.value.length} ${_t('tracks')}'
                                    : '$parent · ${entry.value.length} ${_t('tracks')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onTap: () {
                                Navigator.pop(sheet);
                                _openSmartList(label, entry.value);
                              },
                              trailing: IconButton(
                                icon: const Icon(Icons.play_arrow_rounded),
                                onPressed: () {
                                  Navigator.pop(sheet);
                                  _playTracks(entry.value, 0);
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openRecap() async {
    final counts = _playCounts;
    final totalPlays = counts.values.fold<int>(0, (sum, v) => sum + v);
    final listenedMs = _listenedMs;
    final byId = {for (final t in _tracks) t.id: t};
    final artists = <String, int>{};
    final albums = <String, int>{};
    for (final entry in counts.entries) {
      final track = byId[entry.key];
      if (track == null) continue;
      artists.update(track.artist, (v) => v + entry.value, ifAbsent: () => entry.value);
      if (track.album.trim().isNotEmpty) {
        albums.update(track.album, (v) => v + entry.value, ifAbsent: () => entry.value);
      }
    }
    List<MapEntry<String, int>> top(Map<String, int> map) =>
        (map.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(5).toList();
    final topTracks = (counts.entries.where((e) => byId.containsKey(e.key)).toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(5)
        .toList();
    final hours = <int, int>{};
    for (final row in _recent) {
      final at = (row['at'] as num?)?.toInt() ?? 0;
      if (at <= 0) continue;
      final hour = DateTime.fromMillisecondsSinceEpoch(at).hour;
      hours.update(hour, (v) => v + 1, ifAbsent: () => 1);
    }
    final topHour = hours.entries.isEmpty
        ? null
        : hours.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final today = DateTime.now();
    final onThisDay = _recent.where((row) {
      final at = (row['at'] as num?)?.toInt() ?? 0;
      if (at <= 0) return false;
      final d = DateTime.fromMillisecondsSinceEpoch(at);
      return d.month == today.month && d.day == today.day && d.year < today.year;
    }).toList();
    final days = <String, int>{};
    for (var i = 13; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      days[key] = _dailyPlays[key] ?? 0;
    }
    final maxDay = days.values.fold<int>(1, (m, v) => v > m ? v : m);
    final years = <String, int>{};
    for (final entry in _dailyPlays.entries) {
      final year = entry.key.length >= 4 ? entry.key.substring(0, 4) : entry.key;
      years.update(year, (v) => v + entry.value, ifAbsent: () => entry.value);
    }
    final yearRows = years.entries.toList()..sort((a, b) => b.key.compareTo(a.key));
    final libraryShare = _tracks.isEmpty ? 0.0 : counts.length / _tracks.length;
    final achievements = <MapEntry<String, bool>>[
      MapEntry(_t('First play'), totalPlays > 0),
      MapEntry(_t('100 plays'), totalPlays >= 100),
      MapEntry(_t('500 plays'), totalPlays >= 500),
      MapEntry(_t('One hour'), listenedMs >= 3600000),
      MapEntry(_t('10 hours'), listenedMs >= 36000000),
      MapEntry(_t('10 artists'), artists.length >= 10),
      MapEntry(_t('Half the library'), libraryShare >= 0.5),
      MapEntry(_t('Night owl'), topHour != null && (topHour >= 22 || topHour < 5)),
    ];
    final accent = _settings.accent;
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
      child: Text(
        title,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accent, letterSpacing: 1.1),
      ),
    );
    Widget statRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
    Widget ranked(String title, List<MapEntry<String, int>> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w800),
                  ),
                ),
                Expanded(
                  child: Text(title == 'tracks' ? (byId[rows[i].key]?.title ?? rows[i].key) : rows[i].key,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                ),
                Text('${rows[i].value}', style: const TextStyle(fontSize: 12, color: Colors.white)),
              ],
            ),
          ),
      ],
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0B0B0D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          children: [
            Row(
              children: [
                Icon(Icons.insights_rounded, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _t('LISTENING RECAP'),
                    style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.2),
                  ),
                ),
                IconButton(
                  tooltip: _t('Clear history'),
                  onPressed: () async {
                    final ok = await _confirm(_t('Clear listening history?'));
                    if (!ok || !mounted) return;
                    try {
                      await _playerChannel.invokeMethod('clearHistory');
                    } catch (_) {}
                    await _refreshHistory();
                    if (sheet.mounted) Navigator.pop(sheet);
                    if (mounted) _openRecap();
                  },
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                ),
              ],
            ),
            section(_t('OVERVIEW')),
            statRow(_t('Total plays'), '$totalPlays'),
            statRow(_t('Tracks played'), '${counts.length} / ${_tracks.length}'),
            statRow(_t('Listening time'), _duration(listenedMs)),
            if (topHour != null) statRow(_t('Favorite hour'), '${topHour.toString().padLeft(2, '0')}:00'),
            if (yearRows.isNotEmpty) ...[
              section(_t('BY YEAR')),
              for (final row in yearRows) statRow(row.key, '${row.value}'),
            ],
            section(_t('ACHIEVEMENTS')),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final achievement in achievements)
                  Chip(
                    avatar: Icon(
                      achievement.value ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                      size: 15,
                      color: achievement.value ? accent : Colors.white,
                    ),
                    label: Text(
                      achievement.key,
                      style: TextStyle(
                        fontSize: 11,
                        color: achievement.value ? Colors.white : Colors.white70,
                      ),
                    ),
                    backgroundColor: achievement.value
                        ? accent.withValues(alpha: .18)
                        : Colors.white10,
                    side: BorderSide.none,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (onThisDay.isNotEmpty) ...[
              section(_t('ON THIS DAY')),
              for (final row in onThisDay)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '${row['title'] ?? ''} · ${DateTime.fromMillisecondsSinceEpoch((row['at'] as num).toInt()).year}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
            ],
            section(_t('LAST 14 DAYS')),
            SizedBox(
              height: 56,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final entry in days.entries)
                    Expanded(
                      child: Tooltip(
                        message: '${entry.key} · ${entry.value}',
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          height: 8 + 44 * (entry.value / maxDay),
                          decoration: BoxDecoration(
                            color: entry.value == 0 ? Colors.white12 : accent.withValues(alpha: .8),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (topTracks.isNotEmpty) ...[
              section(_t('TOP TRACKS')),
              ranked('tracks', [for (final e in topTracks) MapEntry(e.key, e.value)]),
            ],
            if (artists.isNotEmpty) ...[
              section(_t('TOP ARTISTS')),
              ranked('artists', top(artists)),
            ],
            if (albums.isNotEmpty) ...[
              section(_t('TOP ALBUMS')),
              ranked('albums', top(albums)),
            ],
          ],
        ),
      ),
    );
  }

  String _duration(int milliseconds) {
    final d = Duration(milliseconds: milliseconds.clamp(0, 1 << 31).toInt());
    if (d.inHours > 0) return '${d.inHours} h ${d.inMinutes % 60} min';
    if (d.inMinutes > 0) return '${d.inMinutes} min';
    return '${d.inSeconds} s';
  }

  // -- audiobook memory ----------------------------------------------------

  Map<String, int> _bookMap() {
    final map = <String, int>{};
    try {
      final decoded = jsonDecode(_settings.bookPositions);
      if (decoded is Map) {
        map.addAll(decoded.map((k, v) => MapEntry('$k', (v as num?)?.toInt() ?? 0)));
      }
    } catch (_) {}
    map.addAll(_bookPositionsLive);
    return map;
  }

  void _persistBookPositions() {
    final map = _bookMap();
    _updateSettings(_settings.copyWith(bookPositions: jsonEncode(map)));
  }

  Future<void> _restoreBookPosition(String trackId) async {
    if (trackId.isEmpty) return;
    final saved = _bookMap()[trackId] ?? 0;
    final current = (_state['positionMs'] as num?)?.toInt() ?? 0;
    if (saved <= 5000 || current > 3000) return;
    try {
      await _playerChannel.invokeMethod('seekTo', saved);
      _reportError('${_t('Resumed at')} ${_time(saved)}');
    } catch (_) {}
  }

  Future<Uint8List?> _albumArt(int albumId) {
    final override = _coverOverrideMap()['$albumId'];
    final key = '$albumId:${override ?? ''}';
    final existing = _artCache[key];
    if (existing != null) return existing;
    if (_artCache.length > 80) _artCache.clear();
    final future = () async {
      if (albumId <= 0) return null;
      if (override != null) {
        try {
          return await File(override).readAsBytes();
        } catch (_) {}
      }
      try {
        return await _playerChannel.invokeMethod<Uint8List>(
          'getAlbumArt',
          {'albumId': albumId},
        );
      } catch (_) {
        return null;
      }
    }();
    _artCache[key] = future;
    return future;
  }

  // -- derived -------------------------------------------------------------

  String _time(int milliseconds) {
    final d = Duration(milliseconds: milliseconds.clamp(0, 1 << 31).toInt());
    return '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  Track? get _current {
    final id = '${_state['trackId'] ?? ''}';
    if (id.isEmpty) return null;
    for (final t in _tracks) {
      if (t.id == id) return t;
    }
    // Restored queue or a file opened from outside: the library may not
    // contain it yet. Show what the playback service reports instead of
    // pretending nothing is playing.
    final title = '${_state['title'] ?? ''}';
    final artist = '${_state['artist'] ?? ''}';
    if (title.isEmpty && artist.isEmpty) return null;
    return Track(
      id: id,
      title: title,
      artist: artist,
      uri: id,
      durationMs: (_state['durationMs'] as num?)?.toInt() ?? 0,
    );
  }

  Set<String> get _recentIds => _recent.map((e) => '${e['id']}').toSet();

  int get _advActive =>
      (_advDuration > 0 ? 1 : 0) +
      (_advFormat.isNotEmpty ? 1 : 0) +
      (_advBitrate > 0 ? 1 : 0) +
      (_advYear > 0 ? 1 : 0);

  static String _formatLabel(String mime) {
    final m = mime.toLowerCase();
    if (m.contains('mpeg') || m.contains('mp3')) return 'MP3';
    if (m.contains('flac')) return 'FLAC';
    if (m.contains('opus')) return 'Opus';
    if (m.contains('ogg') || m.contains('vorbis')) return 'OGG';
    if (m.contains('wav')) return 'WAV';
    if (m.contains('aac') || m.contains('mp4a') || m.contains('m4a')) return 'AAC';
    if (m.isEmpty) return 'Other';
    return 'Other';
  }

  bool _matchesAdvanced(Track t) {
    final ms = t.durationMs;
    switch (_advDuration) {
      case 1:
        if (ms >= 120000) return false;
        break;
      case 2:
        if (ms < 120000 || ms >= 300000) return false;
        break;
      case 3:
        if (ms < 300000 || ms >= 600000) return false;
        break;
      case 4:
        if (ms < 600000) return false;
        break;
    }
    if (_advFormat.isNotEmpty && _formatLabel(t.mimeType) != _advFormat) return false;
    final bps = t.bitrateBps;
    switch (_advBitrate) {
      case 1:
        if (bps >= 128000) return false;
        break;
      case 2:
        if (bps < 128000 || bps >= 256000) return false;
        break;
      case 3:
        if (bps < 256000 || bps >= 320000) return false;
        break;
      case 4:
        if (bps < 320000) return false;
        break;
    }
    final year = t.year;
    switch (_advYear) {
      case 1:
        if (year == 0 || year >= 1990) return false;
        break;
      case 2:
        if (year < 1990 || year >= 2010) return false;
        break;
      case 3:
        if (year < 2010 || year >= 2020) return false;
        break;
      case 4:
        if (year < 2020) return false;
        break;
    }
    return true;
  }

  String _normSearch(String input) => normalizeSearchQuery(input);

  List<Track> get _visible {
    final q = _normSearch(_search.text);
    final list = _tracks.where((t) {
      if (!trackPassesLibraryFilter(_filter, t,
          favorites: _favorites, recentIds: _recentIds, playCounts: _playCounts)) {
        return false;
      }
      if (!_matchesAdvanced(t)) return false;
      return trackMatchesSearchQuery(q, t);
    }).toList();
    if (_filter == 2) {
      final order = {for (var i = 0; i < _recent.length; i++) '${_recent[i]['id']}': i};
      list.sort((a, b) => (order[a.id] ?? 1 << 30).compareTo(order[b.id] ?? 1 << 30));
      return list;
    }
    if (_filter == 3) {
      list.sort((a, b) => (_playCounts[b.id] ?? 0).compareTo(_playCounts[a.id] ?? 0));
      return list;
    }
    final ratings = _ratingMap();
    list.sort((a, b) => compareTracksForSortMode(a, b, _settings.sortMode,
        playCounts: _playCounts, ratings: ratings, recent: _recent));
    return list;
  }

  Future<void> _openAdvancedSearch() async {
    var duration = _advDuration;
    var format = _advFormat;
    var bitrate = _advBitrate;
    var year = _advYear;
    final formats = <String>{for (final t in _tracks) _formatLabel(t.mimeType)}.toList()..sort();
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Widget group(String title, List<Widget> chips) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                ),
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 6, children: chips),
              ],
            ),
          );
          Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
            label: Text(label),
            selected: selected,
            selectedColor: _settings.accent.withValues(alpha: .25),
            visualDensity: VisualDensity.compact,
            onSelected: (_) => onTap(),
          );
          void clearAll() => setSheet(() {
            duration = 0;
            format = '';
            bitrate = 0;
            year = 0;
          });
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _t('Advanced search'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      _t('Narrows the track list below.'),
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    group(_t('Duration'), [
                      chip(_t('Any'), duration == 0, () => setSheet(() => duration = 0)),
                      chip(_t('Under 2 min'), duration == 1, () => setSheet(() => duration = 1)),
                      chip('2–5 ${_t('min')}', duration == 2, () => setSheet(() => duration = 2)),
                      chip('5–10 ${_t('min')}', duration == 3, () => setSheet(() => duration = 3)),
                      chip('${_t('Over')} 10 ${_t('min')}', duration == 4, () => setSheet(() => duration = 4)),
                    ]),
                    group(_t('Format'), [
                      chip(_t('Any'), format.isEmpty, () => setSheet(() => format = '')),
                      for (final f in formats)
                        chip(f, format == f, () => setSheet(() => format = f)),
                    ]),
                    group(_t('Bitrate'), [
                      chip(_t('Any'), bitrate == 0, () => setSheet(() => bitrate = 0)),
                      chip('< 128 kbps', bitrate == 1, () => setSheet(() => bitrate = 1)),
                      chip('128–256 kbps', bitrate == 2, () => setSheet(() => bitrate = 2)),
                      chip('256–320 kbps', bitrate == 3, () => setSheet(() => bitrate = 3)),
                      chip('> 320 kbps', bitrate == 4, () => setSheet(() => bitrate = 4)),
                    ]),
                    group(_t('Year'), [
                      chip(_t('Any'), year == 0, () => setSheet(() => year = 0)),
                      chip('${_t('Before')} 1990', year == 1, () => setSheet(() => year = 1)),
                      chip('1990–2009', year == 2, () => setSheet(() => year = 2)),
                      chip('2010–2019', year == 3, () => setSheet(() => year = 3)),
                      chip('2020+', year == 4, () => setSheet(() => year = 4)),
                    ]),
                    Row(
                      children: [
                        TextButton(
                          onPressed: clearAll,
                          child: Text(_t('Clear filters')),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(_t('Apply')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (applied != true || !mounted) return;
    setState(() {
      _advDuration = duration;
      _advFormat = format;
      _advBitrate = bitrate;
      _advYear = year;
    });
    _saveAdvFilters();
  }

  static const _sortNames = ['Title', 'Artist', 'Album', 'Longest', 'Newest', 'Rating', 'Most played', 'Recent first'];
  // Verified public streams (tap to play; no FM frequencies involved).
  static const _radioPresets = <String, String>{
    'القرآن - الشارقة': 'https://l3.itworkscdn.net/smcquranlive/quranradiolive/icecast.audio',
    'القرآن - زينو': 'https://stream.zeno.fm/pyc8kax6f2zuv',
  };

  static const _themePresets = <String, List<double>>{
    'OLED Black': [0, 0, 1],
    'Crimson': [0, .45, 0],
    'Scarlet': [1, .55, 0],
    'Ember': [2, .4, 0],
    'Midnight': [6, .3, 0],
    'Ocean': [13, .35, 0],
    'Emerald': [8, .3, 0],
    'Violet': [5, .42, 0],
    'Amber': [7, .35, 0],
    'Mono': [17, .18, 1],
  };

  // -- build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final playing = PlaybackPresentation.fromState(_state).showPause;
    final current = _current;
    final accent = _settings.accent;
    final desktop = _isDesktop;
    return AppBackground(
      settings: _settings,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: desktop
            ? null
            : AppBar(
          backgroundColor: Colors.transparent,
          titleSpacing: 20,
          title: Row(
            children: [
              _Logo(size: 30, glow: _state['isPlaying'] == true),
              const SizedBox(width: 11),
              Text(
                'A',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  fontSize: 20,
                ),
              ),
              const Spacer(),
              if (_state['isPlaying'] == true)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _PulseDot(color: accent),
                ),
              IconButton(
                onPressed: () => _loadLibrary(force: true),
                icon: const Icon(Icons.refresh_rounded),
                tooltip: _t('Rescan library'),
              ),
            ],
          ),
        ),
        body: SafeArea(
          child: desktop
              ? _desktopShell()
              : _withTvShell(
            Column(
            children: [
              if (current != null && _tab != 1) _island(current, playing),
              _updateStrip(),
              Expanded(
                // Only the visible tab is built: less RAM and no offstage
                // rebuilds on every player tick.
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, .035),
                        end: Offset.zero,
                      ).animate(
                        CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
                      ),
                      child: child,
                    ),
                  ),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      // Battery saver turns off continuous decorative animations.
                      disableAnimations: _effectiveProfile == 0,
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: switch (_tab) {
                        0 => _libraryView(),
                        1 => _nowPlayingView(current, playing),
                        2 => _soundView(),
                        _ => _settingsView(),
                      },
                    ),
                  ),
                ),
              ),
              if (current != null) _miniPlayer(current, playing),
            ],
          ),
          ),
        ),
        bottomNavigationBar: (desktop || _focusMode || (_tvOverride ?? _isTv) || _wideLayout) ? null : NavigationBar(
          height: 66,
          backgroundColor: Colors.black,
          indicatorColor: accent.withValues(alpha: .16),
          selectedIndex: _tab,
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            if (i == 4) {
              _openOnlineSearch();
              return;
            }
            setState(() => _tab = i);
            if (i == 2) { _refreshDsp(); _detectOutput(); }
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.library_music_outlined),
              selectedIcon: const Icon(Icons.library_music),
              label: _t('Library'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.album_outlined),
              selectedIcon: const Icon(Icons.album),
              label: _t('Playing'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.graphic_eq_outlined),
              selectedIcon: const Icon(Icons.graphic_eq),
              label: _t('Sound'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.tune_outlined),
              selectedIcon: const Icon(Icons.tune),
              label: _t('Settings'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.travel_explore_rounded),
              label: _t('Online'),
            ),
          ],
        ),
      ),
    );
  }

  // -- TV shell ------------------------------------------------------------

  Widget _withTvShell(Widget content) {
    if (_focusMode) return content;
    // Wide screens (tablets) get the same side rail as TV, keeping the list clear.
    final isTv = (_tvOverride ?? _isTv) || _wideLayout;
    if (!isTv) return content;
    final accent = _settings.accent;
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.space): _TogglePlayIntent(),
        SingleActivator(LogicalKeyboardKey.mediaPlayPause): _TogglePlayIntent(),
        SingleActivator(LogicalKeyboardKey.mediaTrackNext): _NextIntent(),
        SingleActivator(LogicalKeyboardKey.mediaTrackPrevious): _PreviousIntent(),
        SingleActivator(LogicalKeyboardKey.arrowRight): _SeekIntent(10000),
        SingleActivator(LogicalKeyboardKey.arrowLeft): _SeekIntent(-10000),
      },
      child: Actions(
        actions: {
          _TogglePlayIntent: CallbackAction<_TogglePlayIntent>(
            onInvoke: (_) {
              _control('togglePlay');
              return null;
            },
          ),
          _NextIntent: CallbackAction<_NextIntent>(
            onInvoke: (_) {
              _control('next');
              return null;
            },
          ),
          _PreviousIntent: CallbackAction<_PreviousIntent>(
            onInvoke: (_) {
              _control('previous');
              return null;
            },
          ),
          _SeekIntent: CallbackAction<_SeekIntent>(
            onInvoke: (intent) {
              final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
              _control('seekTo', max(0, position + intent.deltaMs));
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Row(
            children: [
              NavigationRail(
                extended: true,
                backgroundColor: Colors.black,
                selectedIndex: _tab,
                indicatorColor: accent.withValues(alpha: .18),
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Row(
                    children: [
                      const _Logo(size: 34),
                      const SizedBox(width: 10),
                      const Text(
                        'A',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2),
                      ),
                    ],
                  ),
                ),
                onDestinationSelected: (i) {
                  HapticFeedback.selectionClick();
                  if (i == 4) {
                    _openOnlineSearch();
                    return;
                  }
                  setState(() => _tab = i);
                  if (i == 2) { _refreshDsp(); _detectOutput(); }
                },
                destinations: [
                  NavigationRailDestination(
                    icon: const Icon(Icons.library_music_outlined),
                    selectedIcon: const Icon(Icons.library_music),
                    label: Text(_t('Library')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.album_outlined),
                    selectedIcon: const Icon(Icons.album),
                    label: Text(_t('Playing')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.graphic_eq_outlined),
                    selectedIcon: const Icon(Icons.graphic_eq),
                    label: Text(_t('Sound')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.tune_outlined),
                    selectedIcon: const Icon(Icons.tune),
                    label: Text(_t('Settings')),
                  ),
                  NavigationRailDestination(
                    icon: const Icon(Icons.travel_explore_rounded),
                    label: Text(_t('Online')),
                  ),
                ],
              ),
              const VerticalDivider(width: 1, color: Colors.white12),
              Expanded(
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.12),
                  ),
                  child: content,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -- desktop shell --------------------------------------------------------

  Widget _desktopShell() {
    if (_focusMode) {
      return Stack(
        children: [
          Positioned.fill(child: _desktopCenter()),
          Positioned(
            top: 6,
            right: 6,
            child: IconButton(
              tooltip: _t('Show controls'),
              onPressed: () => setState(() => _focusMode = false),
              icon: const Icon(Icons.visibility_outlined),
            ),
          ),
        ],
      );
    }
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openCommandPalette,
        const SingleActivator(LogicalKeyboardKey.space, control: true): () =>
            _control('togglePlay'),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _desktopSearchFocus.requestFocus(),
        const SingleActivator(LogicalKeyboardKey.keyO, control: true):
            _openBrowse,
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            setState(() => _tab = 3),
        const SingleActivator(LogicalKeyboardKey.f5): () =>
            _loadLibrary(force: true),
      },
      child: DesktopShell(
        menuBar: _desktopMenuBar(),
        toolbar: _desktopToolbar(),
        left: _desktopLeftOpen ? _desktopSourcesPanel() : null,
        right: _desktopRightOpen ? _desktopSidePanel() : null,
        body: _desktopCenter(),
        statusBar: _desktopStatusBar(),
      ),
    );
  }

  Widget _desktopCenter() {
    final content = switch (_tab) {
      0 => _desktopLibraryView(),
      1 => _nowPlayingView(_current, _state['isPlaying'] == true),
      2 => _soundView(),
      _ => _settingsView(),
    };
    return Column(
      children: [
        _updateStrip(),
        Expanded(child: content),
      ],
    );
  }

  Widget _desktopMenuBar() {
    return DesktopMenuBar(
      accent: _settings.accent,
      menus: [
        DesktopMenu(
          label: _t('File'),
          entries: [
            DesktopMenuEntry(
              label: _t('Browse files'),
              icon: Icons.folder_open_rounded,
              shortcut: 'Ctrl+O',
              onSelected: _openBrowse,
            ),
            DesktopMenuEntry(
              label: _t('Import M3U'),
              icon: Icons.playlist_add_rounded,
              onSelected: _importM3u,
            ),
            DesktopMenuEntry(
              label: _t('Export M3U'),
              icon: Icons.playlist_play_rounded,
              onSelected: _exportM3u,
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Export backup'),
              icon: Icons.backup_outlined,
              onSelected: _exportBackup,
            ),
            DesktopMenuEntry(
              label: _t('Import backup'),
              icon: Icons.restore_rounded,
              onSelected: _importBackup,
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Settings'),
              icon: Icons.tune_rounded,
              shortcut: 'Ctrl+,',
              onSelected: () => setState(() => _tab = 3),
            ),
          ],
        ),
        DesktopMenu(
          label: _t('Playback'),
          entries: [
            DesktopMenuEntry(
              label: _t('Play / Pause'),
              icon: Icons.play_arrow_rounded,
              shortcut: 'Ctrl+Space',
              onSelected: () => _control('togglePlay'),
            ),
            DesktopMenuEntry(
              label: _t('Next'),
              icon: Icons.skip_next_rounded,
              onSelected: () => _control('next'),
            ),
            DesktopMenuEntry(
              label: _t('Previous'),
              icon: Icons.skip_previous_rounded,
              onSelected: () => _control('previous'),
            ),
            DesktopMenuEntry(
              label: _t('Stop'),
              icon: Icons.stop_rounded,
              onSelected: () => _control('stop'),
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Shuffle'),
              icon: Icons.shuffle_rounded,
              onSelected: () => _control('toggleShuffle'),
            ),
            DesktopMenuEntry(
              label: _t('Repeat'),
              icon: Icons.repeat_rounded,
              onSelected: () => _control('cycleRepeat'),
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Equalizer'),
              icon: Icons.equalizer_rounded,
              onSelected: _openParametricEq,
            ),
            DesktopMenuEntry(
              label: _t('Sleep timer'),
              icon: Icons.bedtime_outlined,
              onSelected: _openSleepTimerSheet,
            ),
          ],
        ),
        DesktopMenu(
          label: _t('Library'),
          entries: [
            DesktopMenuEntry(
              label: _t('Rescan library'),
              icon: Icons.refresh_rounded,
              shortcut: 'F5',
              onSelected: () => _loadLibrary(force: true),
            ),
            DesktopMenuEntry(
              label: _t('Playlists'),
              icon: Icons.queue_music_rounded,
              onSelected: _openPlaylists,
            ),
            DesktopMenuEntry(
              label: _t('Browse'),
              icon: Icons.folder_open_rounded,
              onSelected: _openBrowse,
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Import CUE'),
              icon: Icons.album_outlined,
              onSelected: _importCue,
            ),
            DesktopMenuEntry(
              label: _t('Manage folders'),
              icon: Icons.create_new_folder_outlined,
              onSelected: _manageLibraryFolders,
            ),
            DesktopMenuEntry(
              label: _t('Clear caches'),
              icon: Icons.cleaning_services_outlined,
              onSelected: _manageCaches,
            ),
            DesktopMenuEntry(
              label: _t('Recap'),
              icon: Icons.insights_rounded,
              onSelected: _openRecap,
            ),
          ],
        ),
        DesktopMenu(
          label: _t('View'),
          entries: [
            DesktopMenuEntry(
              label: _t('Command palette'),
              icon: Icons.bolt_rounded,
              shortcut: 'Ctrl+K',
              onSelected: _openCommandPalette,
            ),
            DesktopMenuEntry(
              label: _t('Columns'),
              icon: Icons.view_column_rounded,
              onSelected: _openColumnPicker,
            ),
            DesktopMenuEntry(
              label: _desktopRightOpen
                  ? _t('Hide side panel')
                  : _t('Show side panel'),
              icon: Icons.view_sidebar_rounded,
              onSelected: () {
                setState(() => _desktopRightOpen = !_desktopRightOpen);
                _saveDesktopLayout();
              },
            ),
            DesktopMenuEntry(
              label: _desktopLeftOpen
                  ? _t('Hide sources panel')
                  : _t('Show sources panel'),
              icon: Icons.view_list_rounded,
              onSelected: () {
                setState(() => _desktopLeftOpen = !_desktopLeftOpen);
                _saveDesktopLayout();
              },
            ),
            DesktopMenuEntry(
              label: _t('Focus mode'),
              icon: Icons.visibility_off_outlined,
              onSelected: () => setState(() => _focusMode = !_focusMode),
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Listener mode'),
              icon: Icons.headphones_rounded,
              onSelected: () => _applyDesktopMode('listener'),
            ),
            DesktopMenuEntry(
              label: _t('Studio mode'),
              icon: Icons.equalizer_rounded,
              onSelected: () => _applyDesktopMode('studio'),
            ),
            DesktopMenuEntry(
              label: _t('Party mode'),
              icon: Icons.celebration_rounded,
              onSelected: () => _applyDesktopMode('party'),
            ),
            DesktopMenuEntry(
              label: _t('Default layout'),
              icon: Icons.restart_alt_rounded,
              onSelected: () => _applyDesktopMode('custom'),
            ),
            const DesktopMenuEntry.separator(),
            DesktopMenuEntry(
              label: _t('Library'),
              icon: Icons.library_music_rounded,
              onSelected: () => setState(() => _tab = 0),
            ),
            DesktopMenuEntry(
              label: _t('Playing'),
              icon: Icons.album_rounded,
              onSelected: () => setState(() => _tab = 1),
            ),
            DesktopMenuEntry(
              label: _t('Sound'),
              icon: Icons.graphic_eq_rounded,
              onSelected: () => setState(() => _tab = 2),
            ),
            DesktopMenuEntry(
              label: _t('Settings'),
              icon: Icons.tune_rounded,
              onSelected: () => setState(() => _tab = 3),
            ),
          ],
        ),
        DesktopMenu(
          label: _t('Help'),
          entries: [
            DesktopMenuEntry(
              label: _t('Updates'),
              icon: Icons.notifications_none_rounded,
              onSelected: _openUpdateInbox,
            ),
            DesktopMenuEntry(
              label: _t('Check for updates'),
              icon: Icons.system_update_alt_rounded,
              onSelected: _showUpdateCheck,
            ),
            DesktopMenuEntry(
              label: _t('Crash log'),
              icon: Icons.bug_report_outlined,
              onSelected: _showCrashLog,
            ),
          ],
        ),
      ],
    );
  }

  Widget _desktopToolbar() {
    final playing = PlaybackPresentation.fromState(_state).showPause;
    final duration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    final position =
        (_seekDrag ?? (_state['positionMs'] as num?)?.toInt() ?? 0)
            .clamp(0, duration > 0 ? duration : 0)
            .toDouble();
    final repeat = (_state['repeatMode'] as num?)?.toInt() ?? 0;
    final volume =
        ((_volumeDrag ?? (_state['volume'] as num?)?.toDouble() ?? 100)
                .clamp(0, 100))
            .toDouble();
    return Container(
      height: 44,
      color: const Color(0xFF0D0D0D),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          _desktopToolButton(
            Icons.skip_previous_rounded,
            _t('Previous'),
            () => _control('previous'),
          ),
          _desktopToolButton(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            playing ? _t('Pause') : _t('Play'),
            () => _control('togglePlay'),
            accent: true,
          ),
          _desktopToolButton(
            Icons.skip_next_rounded,
            _t('Next'),
            () => _control('next'),
          ),
          _desktopToolButton(
            Icons.stop_rounded,
            _t('Stop'),
            () => _control('stop'),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 52,
            child: Text(
              _time(position.round()),
              textAlign: TextAlign.end,
              style: _desktopTimeStyle,
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: SliderComponentShape.noOverlay,
              ),
              child: Slider(
                value: position,
                max: duration > 0 ? duration.toDouble() : 1,
                onChanged: duration > 0
                    ? (value) => setState(() => _seekDrag = value)
                    : null,
                onChangeEnd: duration > 0
                    ? (value) {
                        _control('seekTo', value.round());
                        setState(() => _seekDrag = null);
                      }
                    : null,
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(_time(duration), style: _desktopTimeStyle),
          ),
          _desktopToolButton(
            Icons.shuffle_rounded,
            _t('Shuffle'),
            () => _control('toggleShuffle'),
            active: _state['shuffleEnabled'] == true,
          ),
          _desktopToolButton(
            repeat == 2 ? Icons.repeat_one_rounded : Icons.repeat_rounded,
            _t('Repeat'),
            () => _control('cycleRepeat'),
            active: repeat != 0,
          ),
          _desktopToolButton(
            volume <= 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            _t('Volume'),
            () => _control('setVolume', volume > 0 ? 0 : 100),
          ),
          SizedBox(
            width: 84,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                overlayShape: SliderComponentShape.noOverlay,
              ),
              child: Slider(
                value: volume,
                max: 100,
                onChanged: (value) => setState(() => _volumeDrag = value),
                onChangeEnd: (value) {
                  _control('setVolume', value);
                  setState(() => _volumeDrag = null);
                },
              ),
            ),
          ),
          Container(
            width: 1,
            height: 18,
            color: Colors.white12,
            margin: const EdgeInsets.symmetric(horizontal: 5),
          ),
          _desktopToolButton(
            Icons.bolt_rounded,
            _t('Command palette'),
            _openCommandPalette,
          ),
          _desktopToolButton(
            Icons.view_sidebar_rounded,
            _desktopRightOpen
                ? _t('Hide side panel')
                : _t('Show side panel'),
            () => setState(() => _desktopRightOpen = !_desktopRightOpen),
            active: _desktopRightOpen,
          ),
          PopupMenuButton<String>(
            tooltip: _t('Layout modes'),
            color: _panelHigh,
            onSelected: _applyDesktopMode,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'listener',
                child: Text(_t('Listener mode')),
              ),
              PopupMenuItem(
                value: 'studio',
                child: Text(_t('Studio mode')),
              ),
              PopupMenuItem(
                value: 'party',
                child: Text(_t('Party mode')),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'custom',
                child: Text(_t('Default layout')),
              ),
            ],
            child: SizedBox(
              width: 30,
              height: 30,
              child: Icon(
                _desktopMode == 'listener'
                    ? Icons.headphones_rounded
                    : _desktopMode == 'studio'
                    ? Icons.equalizer_rounded
                    : _desktopMode == 'party'
                    ? Icons.celebration_rounded
                    : Icons.dashboard_customize_rounded,
                size: 17,
                color: _desktopMode == 'custom'
                    ? Colors.white70
                    : _settings.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _desktopTimeStyle = TextStyle(
    fontSize: 11,
    color: Colors.white54,
  );

  Widget _desktopToolButton(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    bool active = false,
    bool accent = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 16,
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(
            icon,
            size: accent ? 22 : 17,
            color: active || accent ? _settings.accent : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _desktopSourcesPanel() {
    final accent = _settings.accent;
    final playlists = _playlistList();
    return Container(
      color: const Color(0xFF0B0B0B),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 4),
        children: [
          _desktopSectionLabel(_t('Library')),
          _desktopSource(
            Icons.library_music_rounded,
            _t('All music'),
            '${_tracks.length}',
            active: _tab == 0 && _desktopPlaylist.isEmpty && _filter == 0,
            onTap: () => setState(() {
              _tab = 0;
              _desktopPlaylist = '';
              _filter = 0;
            }),
          ),
          _desktopSource(
            Icons.favorite_rounded,
            _t('Favorites'),
            '${_favorites.length}',
            active: _tab == 0 && _desktopPlaylist.isEmpty && _filter == 1,
            onTap: () => setState(() {
              _tab = 0;
              _desktopPlaylist = '';
              _filter = 1;
            }),
          ),
          _desktopSource(
            Icons.history_rounded,
            _t('Recent'),
            '${_recent.length}',
            active: _tab == 0 && _desktopPlaylist.isEmpty && _filter == 2,
            onTap: () => setState(() {
              _tab = 0;
              _desktopPlaylist = '';
              _filter = 2;
            }),
          ),
          _desktopSource(
            Icons.local_fire_department_rounded,
            _t('Top played'),
            '',
            active: _tab == 0 && _desktopPlaylist.isEmpty && _filter == 3,
            onTap: () => setState(() {
              _tab = 0;
              _desktopPlaylist = '';
              _filter = 3;
            }),
          ),
          _desktopSource(
            Icons.queue_music_rounded,
            _t('Queue'),
            '',
            onTap: _openQueue,
          ),
          _desktopSectionLabel(
            _t('Playlists'),
            trailing: IconButton(
              tooltip: _t('Playlists'),
              visualDensity: VisualDensity.compact,
              constraints:
                  const BoxConstraints.tightFor(width: 28, height: 24),
              onPressed: _openPlaylists,
              icon: Icon(Icons.add_rounded, size: 15, color: accent),
            ),
          ),
          for (final playlist in playlists)
            _desktopSource(
              Icons.playlist_play_rounded,
              '${playlist['name']}',
              '${(playlist['ids'] as List).length}',
              active:
                  _tab == 0 && _desktopPlaylist == '${playlist['name']}',
              onTap: () => _openDesktopPlaylist('${playlist['name']}'),
            ),
          _desktopSectionLabel(_t('Views')),
          _desktopSource(
            Icons.graphic_eq_rounded,
            _t('Sound'),
            '',
            active: _tab == 2,
            onTap: () => setState(() => _tab = 2),
          ),
          _desktopSource(
            Icons.tune_rounded,
            _t('Settings'),
            '',
            active: _tab == 3,
            onTap: () => setState(() => _tab = 3),
          ),
        ],
      ),
    );
  }

  void _openDesktopPlaylist(String name) {
    setState(() {
      _tab = 0;
      _filter = 0;
      _desktopPlaylist = name;
      _desktopClosedTabs = {..._desktopClosedTabs}..remove(name);
      _desktopSortId = '';
      _desktopSelection = const [];
    });
    _saveDesktopLayout();
  }

  /// Shell layout persisted in the desktop settings file.
  Future<void> _restoreDesktopLayout() async {
    try {
      final raw = await _settingsChannel
          .invokeMethod<String>('getDesktopValue', 'shellLayout');
      if (raw == null || !mounted) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      setState(() {
        _desktopLeftOpen = decoded['left'] != false;
        _desktopRightOpen = decoded['right'] != false;
        _desktopPanel = '${decoded['panel'] ?? 'properties'}';
        _desktopSortId = '${decoded['sortId'] ?? 'title'}';
        _desktopSortAsc = decoded['sortAsc'] != false;
        _desktopMode = '${decoded['mode'] ?? 'custom'}';
        _desktopPlaylist = '${decoded['playlist'] ?? ''}';
        final hidden = decoded['hidden'];
        if (hidden is List) {
          _desktopHiddenColumns = {for (final id in hidden) '$id'};
        }
        final closedTabs = decoded['closedTabs'];
        if (closedTabs is List) {
          _desktopClosedTabs = {for (final id in closedTabs) '$id'};
        }
        final widths = decoded['widths'];
        if (widths is Map) {
          _desktopColumnWidths = {
            for (final entry in widths.entries)
              if (entry.value is num)
                '${entry.key}': (entry.value as num).toDouble(),
          };
        }
      });
    } catch (_) {}
  }

  /// Saves after a short pause: column resizes fire on every drag update.
  void _scheduleDesktopSave() {
    _desktopSaveTimer?.cancel();
    _desktopSaveTimer =
        Timer(const Duration(milliseconds: 600), _saveDesktopLayout);
  }

  void _saveDesktopLayout() {
    if (!_isDesktop) return;
    final raw = jsonEncode({
      'left': _desktopLeftOpen,
      'right': _desktopRightOpen,
      'panel': _desktopPanel,
      'sortId': _desktopSortId,
      'sortAsc': _desktopSortAsc,
      'mode': _desktopMode,
      'playlist': _desktopPlaylist,
      'widths': _desktopColumnWidths,
      'hidden': _desktopHiddenColumns.toList(),
      'closedTabs': _desktopClosedTabs.toList(),
    });
    _settingsChannel
        .invokeMethod('setDesktopValue', {'key': 'shellLayout', 'value': raw})
        .catchError((_) => null);
  }

  /// Listener / Studio / Party arrange the shell in one click.
  void _applyDesktopMode(String mode) {
    setState(() {
      _desktopMode = mode;
      switch (mode) {
        case 'listener':
          _desktopLeftOpen = false;
          _desktopRightOpen = false;
          _tab = 0;
        case 'studio':
          _desktopLeftOpen = true;
          _desktopRightOpen = true;
          _desktopPanel = 'spectrum';
          _tab = 2;
        case 'party':
          _desktopLeftOpen = false;
          _desktopRightOpen = true;
          _desktopPanel = 'cover';
          _tab = 1;
        default:
          _desktopLeftOpen = true;
          _desktopRightOpen = true;
          _desktopPanel = 'properties';
      }
    });
    _saveDesktopLayout();
  }

  Widget _desktopSectionLabel(String label, {Widget? trailing}) => Padding(
        padding: EdgeInsets.fromLTRB(12, 10, trailing == null ? 12 : 4, 3),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label.toUpperCase(),
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: Colors.white.withValues(alpha: .38),
                ),
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      );

  Widget _desktopSource(
    IconData icon,
    String label,
    String count, {
    bool active = false,
    VoidCallback? onTap,
  }) {
    final accent = _settings.accent;
    return Material(
      color: active ? accent.withValues(alpha: .10) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 28,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                Icon(icon,
                    size: 14,
                    color: active ? accent : Colors.white54),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: active ? Colors.white : Colors.white70,
                      fontWeight:
                          active ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (count.isNotEmpty)
                  Text(
                    count,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: .35),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<DesktopColumn> get _desktopColumns => _desktopAllColumns
      .where((column) => !_desktopHiddenColumns.contains(column.id))
      .toList();

  List<DesktopColumn> get _desktopAllColumns => [
        DesktopColumn(id: 'index', label: '#', width: 40, numeric: true),
        DesktopColumn(
          id: 'title',
          label: _t('Title'),
          width: 240,
          minWidth: 120,
          flex: true,
        ),
        DesktopColumn(id: 'artist', label: _t('Artist'), width: 168),
        DesktopColumn(id: 'album', label: _t('Album'), width: 156),
        DesktopColumn(
          id: 'duration',
          label: _t('Time'),
          width: 58,
          numeric: true,
        ),
        DesktopColumn(id: 'format', label: _t('Format'), width: 76),
        DesktopColumn(
          id: 'bitrate',
          label: 'kbps',
          width: 52,
          numeric: true,
        ),
        DesktopColumn(
          id: 'year',
          label: _t('Year'),
          width: 48,
          numeric: true,
        ),
        DesktopColumn(id: 'rating', label: '★', width: 38, numeric: true),
        DesktopColumn(
          id: 'plays',
          label: _t('Plays'),
          width: 46,
          numeric: true,
        ),
      ];

  /// Tracks shown by the desktop table: the filtered library or one playlist,
  /// then the table's own column sort on top.
  List<Track> get _desktopList {
    List<Track> list;
    if (_desktopPlaylist.isEmpty) {
      list = List.of(_visible);
    } else {
      Map<String, dynamic>? playlist;
      for (final candidate in _playlistList()) {
        if ('${candidate['name']}' == _desktopPlaylist) playlist = candidate;
      }
      final byId = {for (final track in _tracks) track.id: track};
      list = playlist == null
          ? <Track>[]
          : [
              for (final id in (playlist['ids'] as List))
                if (byId['$id'] != null) byId['$id']!,
            ];
      final query = _search.text.trim().toLowerCase();
      if (query.isNotEmpty) {
        list = list
            .where((t) =>
                t.title.toLowerCase().contains(query) ||
                t.artist.toLowerCase().contains(query) ||
                t.album.toLowerCase().contains(query))
            .toList();
      }
    }
    if (_desktopSortId.isNotEmpty) {
      final ratings = _ratingMap();
      list.sort((a, b) {
        final result = _desktopCompare(a, b, ratings);
        return _desktopSortAsc ? result : -result;
      });
    }
    return list;
  }

  int _desktopCompare(Track a, Track b, Map<String, int> ratings) {
    switch (_desktopSortId) {
      case 'artist':
        return a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
      case 'album':
        return a.album.toLowerCase().compareTo(b.album.toLowerCase());
      case 'duration':
        return a.durationMs.compareTo(b.durationMs);
      case 'format':
        return _formatLabel(a.mimeType).compareTo(_formatLabel(b.mimeType));
      case 'bitrate':
        return a.kbps.compareTo(b.kbps);
      case 'year':
        return a.year.compareTo(b.year);
      case 'rating':
        return (ratings[a.id] ?? 0).compareTo(ratings[b.id] ?? 0);
      case 'plays':
        return (_playCounts[a.id] ?? 0).compareTo(_playCounts[b.id] ?? 0);
      default:
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
  }

  Future<void> _openColumnPicker() async {
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setDialog) => AlertDialog(
          backgroundColor: _panel,
          title: Text(_t('Columns'), style: const TextStyle(fontSize: 15)),
          contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
          content: SizedBox(
            width: 280,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final column in _desktopAllColumns)
                  CheckboxListTile(
                    dense: true,
                    value: !_desktopHiddenColumns.contains(column.id),
                    title: Text(column.label,
                        style: const TextStyle(fontSize: 13)),
                    onChanged: (value) {
                      setDialog(() {
                        setState(() {
                          final hidden = {..._desktopHiddenColumns};
                          if (value == true) {
                            hidden.remove(column.id);
                          } else {
                            hidden.add(column.id);
                          }
                          _desktopHiddenColumns = hidden;
                        });
                      });
                    },
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: Text(_t('Done')),
            ),
          ],
        ),
      ),
    );
  }

  void _desktopSort(String id) {
    setState(() {
      if (id == 'index') {
        _desktopSortId = '';
        return;
      }
      if (_desktopSortId == id) {
        _desktopSortAsc = !_desktopSortAsc;
      } else {
        _desktopSortId = id;
        _desktopSortAsc = true;
      }
    });
    _saveDesktopLayout();
  }

  Widget _desktopLibraryView() {
    final accent = _settings.accent;
    final list = _desktopList;
    final ratings = _ratingMap();
    final rows = [
      for (final track in list)
        DesktopTrackRow(
          id: track.id,
          cells: {
            'title': track.title,
            'artist': track.artist,
            'album': track.album,
            'duration': _time(track.durationMs),
            'format': _formatLabel(track.mimeType),
            'bitrate': track.kbps > 0 ? '${track.kbps}' : '',
            'year': track.year > 0 ? '${track.year}' : '',
            'rating': (ratings[track.id] ?? 0) > 0
                ? '★ ${ratings[track.id]}'
                : '',
            'plays': '${_playCounts[track.id] ?? 0}',
          },
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  focusNode: _desktopSearchFocus,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 17),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 14),
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                    hintText: _t('Search tracks, artists, albums'),
                    filled: true,
                    fillColor: _panel,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: _t('Advanced search'),
                visualDensity: VisualDensity.compact,
                onPressed: _openAdvancedSearch,
                icon: Icon(
                  Icons.tune_rounded,
                  size: 17,
                  color: _advActive > 0 ? accent : Colors.white54,
                ),
              ),
              Text(
                '${list.length}',
                style: TextStyle(
                  fontSize: 10.5,
                  color: Colors.white.withValues(alpha: .45),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: _desktopTabs(),
        ),
        const SizedBox(height: 2),
        Expanded(
          child: DesktopTrackTable(
            rows: rows,
            columns: _desktopColumns,
            accent: accent,
            sortId: _desktopSortId,
            sortAscending: _desktopSortAsc,
            onSort: _desktopSort,
            onPlay: (row) {
              final index = list.indexWhere((t) => t.id == row.id);
              if (index >= 0) _playTracks(list, index);
            },
            onContext: (row, position) {
              Track? track;
              for (final candidate in list) {
                if (candidate.id == row.id) track = candidate;
              }
              if (track != null) _showDesktopTrackMenu(track, position);
            },
            onSelectionChanged: (selected) {
              final ids = {for (final row in selected) row.id};
              setState(() => _desktopSelection = [
                    for (final track in list)
                      if (ids.contains(track.id)) track,
                  ]);
            },
            onTogglePlay: () => _control('togglePlay'),
            widths: _desktopColumnWidths,
            onWidthsChanged: (widths) {
              _desktopColumnWidths = widths;
              _scheduleDesktopSave();
            },
            currentId: '${_state['trackId'] ?? ''}',
            playing: _state['isPlaying'] == true,
            emptyMessage: _tracks.isEmpty
                ? _t('No music found on this device. Add audio files and refresh.')
                : _t('No matching tracks.'),
          ),
        ),
      ],
    );
  }

  Widget _desktopTabs() {
    final playlists = _playlistList();
    return DesktopPlaylistTabs(
      accent: _settings.accent,
      activeId: _desktopPlaylist.isEmpty ? '__library' : _desktopPlaylist,
      tabs: [
        DesktopPlaylistTab(
          id: '__library',
          label: _t('Library'),
          icon: Icons.library_music_rounded,
          count: _tracks.length,
        ),
        for (final playlist in playlists)
          if (!_desktopClosedTabs.contains('${playlist['name']}'))
            DesktopPlaylistTab(
              id: '${playlist['name']}',
              label: '${playlist['name']}',
              icon: Icons.playlist_play_rounded,
              count: (playlist['ids'] as List).length,
            ),
      ],
      onMenu: _showDesktopTabMenu,
      onSelect: (id) {
        if (id == '__library') {
          setState(() {
            _desktopPlaylist = '';
            _desktopSortId = 'title';
          });
          _saveDesktopLayout();
        } else {
          _openDesktopPlaylist(id);
        }
      },
      onAdd: _openPlaylists,
      addTooltip: _t('Playlists'),
    );
  }

  Future<void> _showDesktopTabMenu(String id, Offset position) async {
    if (id == '__library') return;
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final playlists = _playlistList();
    final index = playlists.indexWhere((p) => '${p['name']}' == id);
    if (index < 0) return;
    final action = await showMenu<String>(
      context: context,
      color: _panelHigh,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        overlay.size.width - position.dx,
        overlay.size.height - position.dy,
      ),
      items: [
        PopupMenuItem(
          value: 'play',
          height: 34,
          child: _desktopMenuRow(Icons.play_arrow_rounded, _t('Play'), ''),
        ),
        PopupMenuItem(
          value: 'rename',
          height: 34,
          child: _desktopMenuRow(
              Icons.edit_rounded, _t('Rename playlist'), ''),
        ),
        PopupMenuItem(
          value: 'left',
          height: 34,
          enabled: index > 0,
          child: _desktopMenuRow(Icons.chevron_left_rounded, _t('Move left'), ''),
        ),
        PopupMenuItem(
          value: 'right',
          height: 34,
          enabled: index < playlists.length - 1,
          child: _desktopMenuRow(Icons.chevron_right_rounded, _t('Move right'), ''),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'close',
          height: 34,
          child: _desktopMenuRow(Icons.close_rounded, _t('Close tab'), ''),
        ),
        PopupMenuItem(
          value: 'delete',
          height: 34,
          child: _desktopMenuRow(
            Icons.delete_outline_rounded,
            _t('Delete playlist'),
            '',
            color: Colors.redAccent,
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'play':
        final tracks = _playlistTracks(playlists[index]);
        if (tracks.isNotEmpty) _playTracks(tracks, 0);
      case 'rename':
        final name = await _askName(_t('Rename playlist'), initial: id);
        if (name == null || name.trim().isEmpty || !mounted) return;
        final list = _playlistList();
        final at = list.indexWhere((p) => '${p['name']}' == id);
        if (at < 0) return;
        list[at] = {'name': name.trim(), 'ids': list[at]['ids']};
        _savePlaylists(list);
        setState(() {
          if (_desktopPlaylist == id) _desktopPlaylist = name.trim();
          _desktopClosedTabs = {..._desktopClosedTabs}..remove(id);
        });
        _saveDesktopLayout();
      case 'left':
      case 'right':
        final list = _playlistList();
        final at = list.indexWhere((p) => '${p['name']}' == id);
        final to = action == 'left' ? at - 1 : at + 1;
        if (at < 0 || to < 0 || to >= list.length) return;
        final moved = list.removeAt(at);
        list.insert(to, moved);
        _savePlaylists(list);
      case 'close':
        setState(() {
          _desktopClosedTabs = {..._desktopClosedTabs, id};
          if (_desktopPlaylist == id) {
            _desktopPlaylist = '';
            _desktopSortId = 'title';
          }
        });
        _saveDesktopLayout();
      case 'delete':
        final confirmed =
            await _confirm('${_t('Delete playlist')} "$id"?');
        if (!confirmed || !mounted) return;
        final list = _playlistList()..removeWhere((p) => '${p['name']}' == id);
        _savePlaylists(list);
        setState(() {
          if (_desktopPlaylist == id) _desktopPlaylist = '';
          _desktopClosedTabs = {..._desktopClosedTabs}..remove(id);
        });
        _saveDesktopLayout();
    }
  }

  Widget _desktopSidePanel() {
    final accent = _settings.accent;
    final track =
        _desktopSelection.isNotEmpty ? _desktopSelection.first : _current;
    final tabs = <(String, IconData, String)>[
      ('properties', Icons.info_outline_rounded, _t('Properties')),
      ('cover', Icons.album_rounded, _t('Cover')),
      ('spectrum', Icons.graphic_eq_rounded, _t('Spectrum')),
      ('lyrics', Icons.lyrics_rounded, _t('Lyrics')),
    ];
    return Container(
      color: const Color(0xFF0B0B0B),
      child: Column(
        children: [
          Container(
            height: 30,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white12)),
            ),
            child: Row(
              children: [
                for (final (id, icon, label) in tabs)
                  Expanded(
                    child: Tooltip(
                      message: label,
                      child: InkWell(
                        onTap: () {
                          setState(() => _desktopPanel = id);
                          _saveDesktopLayout();
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                width: 2,
                                color: _desktopPanel == id
                                    ? accent
                                    : Colors.transparent,
                              ),
                            ),
                          ),
                          child: Icon(
                            icon,
                            size: 15,
                            color: _desktopPanel == id
                                ? accent
                                : Colors.white38,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: switch (_desktopPanel) {
              'cover' => _desktopCoverPanel(track),
              'spectrum' => Padding(
                  padding: const EdgeInsets.all(12),
                  child: _SpectrumBars(
                    accent: accent,
                    profile: _effectiveProfile,
                    style: _settings.vizStyle.clamp(0, 2).toInt(),
                  ),
                ),
              'lyrics' => _desktopLyricsPanel(track),
              _ => _desktopPropertiesPanel(track),
            },
          ),
        ],
      ),
    );
  }

  Widget _desktopCoverPanel(Track? track) {
    if (track == null) {
      return Center(
        child: Text(
          _t('Nothing playing'),
          style: const TextStyle(fontSize: 11, color: Colors.white38),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final size =
            (constraints.maxWidth < constraints.maxHeight
                    ? constraints.maxWidth
                    : constraints.maxHeight) -
                32;
        return Center(
          child: _Artwork(
            albumId: track.albumId,
            size: size.clamp(60, 400).toDouble(),
            art: _albumArt,
            active: track.id == '${_state['trackId'] ?? ''}',
          ),
        );
      },
    );
  }

  Widget _desktopPropertiesPanel(Track? track) {
    if (track == null) {
      return Center(
        child: Text(
          _t('Nothing playing'),
          style: const TextStyle(fontSize: 11, color: Colors.white38),
        ),
      );
    }
    final added = track.dateAdded > 0
        ? DateTime.fromMillisecondsSinceEpoch(track.dateAdded)
            .toString()
            .split(' ')
            .first
        : '';
    final rows = <(String, String)>[
      (_t('Title'), track.title),
      (_t('Artist'), track.artist),
      (_t('Album'), track.album),
      if (track.year > 0) (_t('Year'), '${track.year}'),
      (_t('Time'), _time(track.durationMs)),
      (_t('Format'), track.qualityLabel),
      (_t('File'), track.fileName),
      (_t('Folder'), track.folder),
      (_t('Added'), added),
      (_t('Path'), track.uri),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      children: [
        for (final (label, value) in rows)
          if (value.isNotEmpty) _detailRow(label, value),
      ],
    );
  }

  Widget _desktopLyricsPanel(Track? track) {
    if (track == null) {
      return Center(
        child: Text(
          _t('Nothing playing'),
          style: const TextStyle(fontSize: 11, color: Colors.white38),
        ),
      );
    }
    return _DesktopLyrics(
      track: track,
      accent: _settings.accent,
      positionMs: (_state['positionMs'] as num?)?.toInt() ?? 0,
      onOpenFull: () => _openLyrics(track),
      tr: _t,
    );
  }

  Widget _desktopStatusBar() {
    final current = _current;
    final playing = PlaybackPresentation.fromState(_state).showPause;
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final duration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    final selectedMs =
        _desktopSelection.fold<int>(0, (sum, t) => sum + t.durationMs);
    final sampleRate = (_state['sampleRate'] as num?)?.toInt() ?? 0;
    final channelCount = (_state['channelCount'] as num?)?.toInt() ?? 0;
    final channels = '${_state['audioChannels'] ?? ''}';
    return DesktopStatusBar(
      accent: _settings.accent,
      playing: playing,
      left: [
        current == null
            ? _t('Nothing playing')
            : '${current.title} — ${current.artist}',
      ],
      center: [
        if (current != null && current.qualityLabel.isNotEmpty)
          current.qualityLabel,
        if (sampleRate > 0)
          '${(sampleRate / 1000).toStringAsFixed(1)} kHz',
        if (channels.isNotEmpty) channels,
        if (channelCount > 0) '$channelCount ch',
        if (duration > 0) '${_time(position)} / ${_time(duration)}',
      ],
      right: [
        if (_desktopSelection.length > 1)
          '${_desktopSelection.length} ${_t('selected')} · ${_time(selectedMs)}',
        '${_tracks.length} ${_t('tracks')}',
        '${_output['name'] ?? 'Default output'}',
      ],
    );
  }

  Future<void> _openCommandPalette() async {
    await showDesktopCommandPalette(
      context,
      accent: _settings.accent,
      commands: [
        DesktopCommand(
          id: 'play-pause',
          label: _t('Play / Pause'),
          hint: _t('Playback'),
          icon: Icons.play_arrow_rounded,
          run: () => _control('togglePlay'),
        ),
        DesktopCommand(
          id: 'next',
          label: _t('Next'),
          hint: _t('Playback'),
          icon: Icons.skip_next_rounded,
          run: () => _control('next'),
        ),
        DesktopCommand(
          id: 'previous',
          label: _t('Previous'),
          hint: _t('Playback'),
          icon: Icons.skip_previous_rounded,
          run: () => _control('previous'),
        ),
        DesktopCommand(
          id: 'shuffle',
          label: _t('Shuffle'),
          hint: _t('Playback'),
          icon: Icons.shuffle_rounded,
          run: () => _control('toggleShuffle'),
        ),
        DesktopCommand(
          id: 'repeat',
          label: _t('Repeat'),
          hint: _t('Playback'),
          icon: Icons.repeat_rounded,
          run: () => _control('cycleRepeat'),
        ),
        DesktopCommand(
          id: 'equalizer',
          label: _t('Equalizer'),
          hint: _t('Sound'),
          icon: Icons.equalizer_rounded,
          run: _openParametricEq,
        ),
        DesktopCommand(
          id: 'rescan',
          label: _t('Rescan library'),
          hint: _t('Library'),
          icon: Icons.refresh_rounded,
          run: () => _loadLibrary(force: true),
        ),
        DesktopCommand(
          id: 'browse',
          label: _t('Browse'),
          hint: _t('Library'),
          icon: Icons.folder_open_rounded,
          run: _openBrowse,
        ),
        DesktopCommand(
          id: 'playlists',
          label: _t('Playlists'),
          hint: _t('Library'),
          icon: Icons.queue_music_rounded,
          run: _openPlaylists,
        ),
        DesktopCommand(
          id: 'settings',
          label: _t('Settings'),
          hint: _t('View'),
          icon: Icons.tune_rounded,
          run: () => setState(() => _tab = 3),
        ),
        DesktopCommand(
          id: 'sound',
          label: _t('Sound'),
          hint: _t('View'),
          icon: Icons.graphic_eq_rounded,
          run: () => setState(() => _tab = 2),
        ),
        DesktopCommand(
          id: 'now-playing',
          label: _t('Playing'),
          hint: _t('View'),
          icon: Icons.album_rounded,
          run: () => setState(() => _tab = 1),
        ),
        DesktopCommand(
          id: 'focus-mode',
          label: _t('Focus mode'),
          hint: _t('View'),
          icon: Icons.visibility_off_outlined,
          run: () => setState(() => _focusMode = !_focusMode),
        ),
        DesktopCommand(
          id: 'side-panel',
          label: _desktopRightOpen
              ? _t('Hide side panel')
              : _t('Show side panel'),
          hint: _t('View'),
          icon: Icons.view_sidebar_rounded,
          run: () => setState(() => _desktopRightOpen = !_desktopRightOpen),
        ),
        DesktopCommand(
          id: 'mode-listener',
          label: _t('Listener mode'),
          hint: _t('View'),
          icon: Icons.headphones_rounded,
          run: () => _applyDesktopMode('listener'),
        ),
        DesktopCommand(
          id: 'mode-studio',
          label: _t('Studio mode'),
          hint: _t('View'),
          icon: Icons.equalizer_rounded,
          run: () => _applyDesktopMode('studio'),
        ),
        DesktopCommand(
          id: 'mode-party',
          label: _t('Party mode'),
          hint: _t('View'),
          icon: Icons.celebration_rounded,
          run: () => _applyDesktopMode('party'),
        ),
        DesktopCommand(
          id: 'filter-all',
          label: '${_t('All music')} · ${_t('Library')}',
          hint: _t('Filter'),
          icon: Icons.library_music_rounded,
          run: () => setState(() {
            _tab = 0;
            _desktopPlaylist = '';
            _filter = 0;
          }),
        ),
        DesktopCommand(
          id: 'filter-favorites',
          label: _t('Favorites'),
          hint: _t('Filter'),
          icon: Icons.favorite_rounded,
          run: () => setState(() {
            _tab = 0;
            _desktopPlaylist = '';
            _filter = 1;
          }),
        ),
        DesktopCommand(
          id: 'search',
          label: _t('Search tracks, artists, albums'),
          hint: _t('Focus the search box'),
          icon: Icons.search_rounded,
          run: () {
            setState(() => _tab = 0);
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _desktopSearchFocus.requestFocus(),
            );
          },
        ),
      ],
    );
  }

  void _openSleepTimerSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (_) => SafeArea(child: _sleepTimerPanel()),
    );
  }

  Future<void> _showDesktopTrackMenu(Track track, Offset position) async {
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox) return;
    final rect = RelativeRect.fromLTRB(
      position.dx,
      position.dy,
      overlay.size.width - position.dx,
      overlay.size.height - position.dy,
    );
    if (_desktopSelection.length > 1) {
      await _showDesktopMultiMenu(_desktopSelection, rect);
      return;
    }
    final favorite = _favorites.contains(track.id);
    final action = await showMenu<String>(
      context: context,
      color: _panelHigh,
      position: rect,
      items: [
        PopupMenuItem(
          value: 'play',
          height: 34,
          child: _desktopMenuRow(Icons.play_arrow_rounded, _t('Play'), 'Enter'),
        ),
        PopupMenuItem(
          value: 'play-next',
          height: 34,
          child: _desktopMenuRow(
              Icons.playlist_play_rounded, _t('Play next'), ''),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'favorite',
          height: 34,
          child: _desktopMenuRow(
            favorite ? Icons.favorite : Icons.favorite_border,
            favorite ? _t('Remove favorite') : _t('Add to favorites'),
            '',
          ),
        ),
        PopupMenuItem(
          value: 'rating',
          height: 34,
          child: _desktopMenuRow(
            Icons.star_outline_rounded,
            _t('Rating'),
            (_ratingMap()[track.id] ?? 0) > 0
                ? '${_ratingMap()[track.id]} ★'
                : '',
          ),
        ),
        PopupMenuItem(
          value: 'playlist',
          height: 34,
          child: _desktopMenuRow(
              Icons.queue_music_rounded, _t('Add to playlist'), ''),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'tags',
          height: 34,
          child: _desktopMenuRow(Icons.edit_note_rounded, _t('Edit tags'), ''),
        ),
        PopupMenuItem(
          value: 'cover',
          height: 34,
          child: _desktopMenuRow(Icons.image_outlined, _t('Change cover'), ''),
        ),
        PopupMenuItem(
          value: 'lyrics',
          height: 34,
          child: _desktopMenuRow(Icons.lyrics_rounded, _t('Lyrics'), ''),
        ),
        PopupMenuItem(
          value: 'trim',
          height: 34,
          child: _desktopMenuRow(
              Icons.content_cut_rounded, _t('Trim and export'), ''),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'delete',
          height: 34,
          child: _desktopMenuRow(
            Icons.delete_outline_rounded,
            _t('Delete song'),
            '',
            color: Colors.redAccent,
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'play':
        _play(track);
      case 'play-next':
        try {
          await _playerChannel
              .invokeMethod('playNext', {'track': track.toMap()});
        } catch (_) {}
      case 'favorite':
        _toggleFavorite(track);
      case 'rating':
        _showRatingDialog(track);
      case 'playlist':
        _addToPlaylist(track);
      case 'tags':
        _editTags(track);
      case 'cover':
        _changeCover(track);
      case 'lyrics':
        _openLyrics(track);
      case 'trim':
        _trimExport(track);
      case 'delete':
        _deleteTrack(track);
    }
  }

  Future<void> _showDesktopMultiMenu(
    List<Track> tracks,
    RelativeRect rect,
  ) async {
    final allFavorite = tracks.every((t) => _favorites.contains(t.id));
    final action = await showMenu<String>(
      context: context,
      color: _panelHigh,
      position: rect,
      items: [
        PopupMenuItem(
          value: 'play',
          height: 34,
          child: _desktopMenuRow(
            Icons.play_arrow_rounded,
            '${_t('Play')} (${tracks.length})',
            '',
          ),
        ),
        PopupMenuItem(
          value: 'queue',
          height: 34,
          child: _desktopMenuRow(
              Icons.playlist_play_rounded, _t('Add to queue'), ''),
        ),
        PopupMenuItem(
          value: 'favorite',
          height: 34,
          child: _desktopMenuRow(
            allFavorite ? Icons.favorite_border : Icons.favorite,
            allFavorite
                ? _t('Remove selected from favorites')
                : _t('Add selected to favorites'),
            '',
          ),
        ),
        PopupMenuItem(
          value: 'copy',
          height: 34,
          child: _desktopMenuRow(Icons.copy_rounded, _t('Copy titles'), ''),
        ),
        if (_desktopPlaylist.isNotEmpty)
          PopupMenuItem(
            value: 'remove',
            height: 34,
            child: _desktopMenuRow(
              Icons.remove_circle_outline_rounded,
              '${_t('Remove from playlist')} (${tracks.length})',
              '',
            ),
          ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'play':
        _playTracks(tracks, 0);
      case 'queue':
        // playNext inserts after the current track; reversed keeps the order.
        for (final track in tracks.reversed) {
          try {
            await _playerChannel
                .invokeMethod('playNext', {'track': track.toMap()});
          } catch (_) {}
        }
      case 'favorite':
        final ids = {for (final track in tracks) track.id};
        final next = Set<String>.from(_favorites);
        if (allFavorite) {
          next.removeAll(ids);
        } else {
          next.addAll(ids);
        }
        _updateSettings(_settings.copyWith(favorites: next));
      case 'copy':
        await Clipboard.setData(
          ClipboardData(
            text: tracks
                .map((t) => '${t.title} - ${t.artist}')
                .join('\n'),
          ),
        );
      case 'remove':
        final list = _playlistList();
        for (final playlist in list) {
          if ('${playlist['name']}' != _desktopPlaylist) continue;
          final ids = {for (final id in (playlist['ids'] as List)) '$id'};
          for (final track in tracks) {
            ids.remove(track.id);
          }
          playlist['ids'] = ids.toList();
        }
        _savePlaylists(list);
        setState(() => _desktopSelection = const []);
    }
  }

  Widget _desktopMenuRow(
    IconData icon,
    String label,
    String shortcut, {
    Color? color,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color ?? Colors.white70),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 12.5, color: color ?? Colors.white),
          ),
        ),
        if (shortcut.isNotEmpty)
          Text(
            shortcut,
            style: const TextStyle(fontSize: 10, color: Colors.white38),
          ),
      ],
    );
  }

  // -- library -------------------------------------------------------------

  Widget _libraryView() {
    final accent = _settings.accent;
    final list = _visible;
    final wide = _wideLayout;
    final smartLists = _smartPlaylists();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 2),
          child: Row(
            children: [
              Text(
                _t('YOUR MUSIC'),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: _focusMode ? _t('Show controls') : _t('Focus mode'),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _focusMode = !_focusMode),
                icon: Icon(
                  _focusMode ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 19,
                  color: _focusMode ? accent : Colors.white,
                ),
              ),
              if (!_focusMode) ...[
                IconButton(
                  tooltip: _t('Assistant'),
                  visualDensity: VisualDensity.compact,
                  onPressed: _openAssistant,
                  icon: Icon(Icons.auto_awesome_rounded, size: 19, color: accent),
                ),
                IconButton(
                  tooltip: _t('Shuffle all'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _playAll(shuffle: true),
                  icon: Icon(Icons.shuffle_rounded, size: 19, color: accent),
                ),
                IconButton(
                  tooltip: _t('Play all'),
                  visualDensity: VisualDensity.compact,
                  onPressed: _playAll,
                  icon: Icon(Icons.play_circle_outline_rounded, size: 21, color: accent),
                ),
                PopupMenuButton<int>(
                  tooltip: _t('Sort'),
                  icon: const Icon(Icons.sort_rounded, size: 19, color: Colors.white),
                  color: _panelHigh,
                  onSelected: (v) => _updateSettings(_settings.copyWith(sortMode: v)),
                  itemBuilder: (_) => [
                    for (var i = 0; i < _sortNames.length; i++)
                      PopupMenuItem(
                        value: i,
                        child: Row(
                          children: [
                            if (_settings.sortMode == i)
                              Icon(Icons.check, size: 16, color: accent)
                            else
                              const SizedBox(width: 16),
                            const SizedBox(width: 8),
                            Text(_t(_sortNames[i])),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              IconButton(
                tooltip: _t('Updates'),
                visualDensity: VisualDensity.compact,
                onPressed: _openUpdateInbox,
                icon: Badge(
                  isLabelVisible: _unreadUpdates > 0,
                  label: Text('$_unreadUpdates'),
                  backgroundColor: accent,
                  textColor: Colors.black,
                  child: const Icon(Icons.notifications_none_rounded, size: 20),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, color: Colors.white),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() {});
                            },
                          ),
                    hintText: _t('Search tracks, artists, albums'),
                    filled: true,
                    fillColor: _panel,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: _t('Advanced search'),
                onPressed: _openAdvancedSearch,
                icon: Badge(
                  isLabelVisible: _advActive > 0,
                  label: Text('$_advActive'),
                  backgroundColor: accent,
                  textColor: Colors.black,
                  child: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: _advActive > 0 ? accent : Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!_focusMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: _dashboard(compact: !wide),
          ),
        if (!_focusMode && _settings.libraryTools && _search.text.trim().isEmpty && _filter == 0)
          _continueShelf(),
        if (!_focusMode)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text('${_tracks.length} · ${_t('All')}'),
                        selected: _filter == 0,
                        selectedColor: accent.withValues(alpha: .2),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = 0),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        avatar: Icon(
                          _filter == 1 ? Icons.favorite : Icons.favorite_border,
                          size: 15,
                          color: _filter == 1 ? accent : Colors.white,
                        ),
                        label: Text('${_favorites.length}'),
                        selected: _filter == 1,
                        selectedColor: accent.withValues(alpha: .2),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = 1),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        avatar: Icon(
                          Icons.history_rounded,
                          size: 15,
                          color: _filter == 2 ? accent : Colors.white,
                        ),
                        label: Text('${_t('Recent')} · ${_recent.length}'),
                        selected: _filter == 2,
                        selectedColor: accent.withValues(alpha: .2),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = 2),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        avatar: Icon(
                          Icons.local_fire_department_rounded,
                          size: 15,
                          color: _filter == 3 ? accent : Colors.white,
                        ),
                        label: Text(_t('Top')),
                        selected: _filter == 3,
                        selectedColor: accent.withValues(alpha: .2),
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = 3),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      if (_settings.libraryTools) ...[
                        ActionChip(
                          avatar: Icon(Icons.queue_music_rounded, size: 15, color: accent),
                          label: Text(_t('Playlists')),
                          onPressed: _openPlaylists,
                          visualDensity: VisualDensity.compact,
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: Icon(Icons.folder_open_rounded, size: 15, color: accent),
                          label: Text(_t('Browse')),
                          onPressed: _openBrowse,
                          visualDensity: VisualDensity.compact,
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: Icon(Icons.insights_rounded, size: 15, color: accent),
                          label: Text(_t('Recap')),
                          onPressed: _openRecap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!wide)
                PopupMenuButton<int>(
                  tooltip: _t('Smart lists'),
                  icon: Icon(Icons.auto_awesome_motion_rounded, size: 18, color: accent),
                  color: _panelHigh,
                  onSelected: (i) => _openSmartList(smartLists[i].key, smartLists[i].value),
                  itemBuilder: (_) => [
                    for (var i = 0; i < smartLists.length; i++)
                      PopupMenuItem(
                        value: i,
                        child: Text('${smartLists[i].key} · ${smartLists[i].value.length}'),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        if (wide && !_focusMode) _smartRow(),
        Expanded(
          child: _loading
              ? _librarySkeleton()
              : _error != null
              ? _empty(
                  _error!,
                  Icons.error_outline,
                  action: TextButton.icon(
                    onPressed: () => _loadLibrary(force: true),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(_t('Retry')),
                  ),
                )
              : list.isEmpty
              ? _empty(
                  _tracks.isEmpty
                      ? _t('No music found on this device. Add audio files and refresh.')
                      : _filter == 1
                      ? _t('No favorites yet. Tap the heart on a track.')
                      : _filter == 2
                      ? _t('Nothing played yet.')
                      : _filter == 3
                      ? _t('No play counts yet.')
                      : _t('No matching tracks.'),
                  _tracks.isEmpty ? Icons.library_music_outlined : Icons.music_off_outlined,
                  action: _tracks.isEmpty
                      ? FilledButton.icon(
                          onPressed: () => _loadLibrary(force: true),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(_t('Rescan library')),
                        )
                      : (_search.text.isNotEmpty || _filter != 0 || _advActive > 0)
                      ? TextButton.icon(
                          onPressed: () {
                            _search.clear();
                            setState(() {
                              _filter = 0;
                              _advDuration = 0;
                              _advFormat = '';
                              _advBitrate = 0;
                              _advYear = 0;
                            });
                            _saveAdvFilters();
                          },
                          icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                          label: Text(_t('Clear filters')),
                        )
                      : null,
                )
              : RefreshIndicator(
                  color: accent,
                  backgroundColor: _panel,
                  onRefresh: () => _loadLibrary(force: true),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 4),
                    itemBuilder: (_, i) {
                      final t = list[i];
                      final active = t.id == '${_state['trackId'] ?? ''}';
                      final fav = _favorites.contains(t.id);
                      final rating = _ratingMap()[t.id] ?? 0;
                      final artist = t.artist.trim().isEmpty ? _t('Unknown artist') : t.artist.trim();
                      final album = t.album.trim();
                      final subtitle = album.isEmpty || album.toLowerCase() == artist.toLowerCase()
                          ? artist
                          : '$artist • $album';
                      return _PressScale(
                        child: GestureDetector(
                        onSecondaryTap: () => _showTrackActions(t),
                        child: ListTile(
                          onTap: () => _play(t),
                          onLongPress: () => _showTrackActions(t),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: active ? BorderSide(color: accent.withValues(alpha: .22)) : BorderSide.none,
                          ),
                          tileColor: active ? accent.withValues(alpha: .10) : Colors.white.withValues(alpha: .02),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 46,
                              height: 46,
                              child: _Artwork(
                                albumId: t.albumId,
                                size: 46,
                                active: active,
                                art: _albumArt,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                    color: active ? accent : Colors.white,
                                  ),
                                ),
                              ),
                              if (active) ...[
                                const SizedBox(width: 6),
                                _MiniBars(
                                  playing: _state['isPlaying'] == true,
                                  color: accent,
                                ),
                              ],
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                              if (t.qualityLabel.isNotEmpty)
                                Text(
                                  t.qualityLabel,
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: t.isHighQuality ? accent.withValues(alpha: .8) : Colors.white54,
                                    fontSize: 11,
                                    fontWeight: t.isHighQuality ? FontWeight.w700 : null,
                                  ),
                                ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _time(t.durationMs),
                                style: const TextStyle(color: Colors.white, fontSize: 11),
                              ),
                              if (rating > 0) ...[
                                Icon(Icons.star_rounded, size: 13, color: accent),
                                Text('$rating', style: TextStyle(fontSize: 10, color: accent)),
                                const SizedBox(width: 2),
                              ],
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: fav ? _t('Remove from favorites') : _t('Add to favorites'),
                                onPressed: () => _toggleFavorite(t),
                                icon: Icon(
                                  fav ? Icons.favorite : Icons.favorite_border,
                                  size: 17,
                                  color: fav ? accent : Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  // -- smart library widgets ----------------------------------------------

  Widget _librarySkeleton() => const _SkeletonList(rows: 9);

  Widget _dashboard({bool compact = false}) {
    final plays = _playCounts.values.fold<int>(0, (sum, v) => sum + v);
    final artists = _tracks.map((t) => t.artist).where((a) => a.trim().isNotEmpty).toSet().length;
    final albums = _tracks.map((t) => t.albumId).where((id) => id > 0).toSet().length;
    final topId = _playCounts.isEmpty
        ? null
        : _playCounts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final topMatches = _tracks.where((t) => t.id == topId).toList();
    final topTitle = topMatches.isEmpty ? null : topMatches.first.title;
    Widget stat(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.white)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              stat(_t('Tracks'), '${_tracks.length}'),
              stat(_t('Artists'), '$artists'),
              stat(_t('Albums'), '$albums'),
              stat(_t('Plays'), '$plays'),
            ],
          ),
          if (!compact && topTitle != null) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: () {
                final lists = _smartPlaylists();
                final most = lists.firstWhere(
                  (e) => e.key == 'Most played',
                  orElse: () => MapEntry('Most played', <Track>[]),
                );
                _openSmartList(most.key, most.value);
              },
              child: Row(
                children: [
                  Icon(Icons.local_fire_department_rounded, size: 13, color: _settings.accent),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${_t('Most played')}: $topTitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Track> get _continueTracks {
    final byId = {for (final t in _tracks) t.id: t};
    final seen = <String>{};
    final list = <Track>[];
    for (final row in _recent) {
      final id = '${row['id'] ?? ''}';
      if (id.isEmpty || !seen.add(id)) continue;
      final track = byId[id];
      if (track == null) continue;
      list.add(track);
      if (list.length >= 10) break;
    }
    return list;
  }

  Future<void> _resumeFrom(List<Track> shelf, int index) async {
    if (index < 0 || index >= shelf.length) return;
    final track = shelf[index];
    await _playTracks(shelf, index);
    final saved = _bookMap()[track.id] ?? 0;
    if (saved > 5000) {
      try {
        await _playerChannel.invokeMethod('seekTo', saved);
        await _refreshState();
      } catch (_) {}
    }
  }

  Widget _continueShelf() {
    final shelf = _continueTracks;
    if (shelf.isEmpty) return const SizedBox.shrink();
    final positions = _bookMap();
    final currentId = '${_state['trackId'] ?? ''}';
    final accent = _settings.accent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
          child: Text(
            _t('CONTINUE LISTENING'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
        ),
        SizedBox(
          height: 84,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: shelf.length,
            itemBuilder: (_, i) {
              final track = shelf[i];
              final saved = positions[track.id] ?? 0;
              final progress = track.durationMs > 0 ? (saved / track.durationMs).clamp(0.0, 1.0) : 0.0;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _resumeFrom(shelf, i),
                  child: Container(
                    width: 210,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _panel,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: track.id == currentId
                            ? accent.withValues(alpha: .6)
                            : Colors.white10,
                      ),
                    ),
                    child: Row(
                      children: [
                        _Artwork(
                          albumId: track.albumId,
                          size: 56,
                          art: _albumArt,
                          active: track.id == currentId,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 10, color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              if (progress > 0) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 3,
                                    backgroundColor: Colors.white12,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_time(saved)} / ${_time(track.durationMs)}',
                                  style: const TextStyle(fontSize: 9, color: Colors.white),
                                ),
                              ] else
                                Text(
                                  _t('Tap to continue'),
                                  style: const TextStyle(fontSize: 9, color: Colors.white),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _smartRow() {
    final lists = _smartPlaylists();
    final accent = _settings.accent;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final entry in lists)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                avatar: Icon(
                  _smartIcon(entry.key),
                  size: 14,
                  color: entry.value.isEmpty ? Colors.white : accent,
                ),
                label: Text(
                  '${entry.key} · ${entry.value.length}',
                  style: const TextStyle(fontSize: 11),
                ),
                onPressed: () => _openSmartList(entry.key, entry.value),
              ),
            ),
        ],
      ),
    );
  }

  IconData _smartIcon(String name) => switch (name) {
    'Most played' => Icons.local_fire_department_rounded,
    'Forgotten' => Icons.history_toggle_off_rounded,
    'Long tracks' => Icons.timer_outlined,
    'Books' => Icons.menu_book_rounded,
    'Duplicates' => Icons.content_copy_rounded,
    'Missing album' => Icons.album_outlined,
    'Rated' => Icons.star_rounded,
    _ => Icons.favorite_rounded,
  };

  // -- now playing ---------------------------------------------------------

  Widget _nowPlayingView(Track? current, bool playing) {
    final accent = _settings.accent;
    if (current == null) {
      return _empty(
        _t('Choose a track from your library to start listening.'),
        Icons.headphones_rounded,
      );
    }
    final duration = resolveNowPlayingDuration(
      (_state['durationMs'] as num?)?.toInt(),
      current.durationMs,
    );
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final shuffleEnabled = _state['shuffleEnabled'] == true;
    final repeatMode = (_state['repeatMode'] as num?)?.toInt() ?? 0;
    final shown = clampNowPlayingPosition((_seekDrag ?? position.toDouble()), duration);
    final favorite = _favorites.contains(current.id);
    final mood = _settings.moodTheme ? _moodColor : null;
    final bass = ((_state['bassEnergy'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final animOff = _settings.animationMode == 2;
    final animReduced = _settings.animationMode == 1;
    final scaleDur = animOff ? Duration.zero : Duration(milliseconds: animReduced ? 180 : 350);
    final artDur = animOff ? Duration.zero : Duration(milliseconds: animReduced ? 260 : 650);
    final iosStyle = _settings.lockScreenStyle == 1;
    void haptic() {
      if (_settings.touchHaptics) HapticFeedback.selectionClick();
    }

    return Container(
      decoration: mood == null
          ? null
          : BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.1,
                colors: [mood.withValues(alpha: .22), Colors.transparent],
              ),
            ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final artSize = ((iosStyle ? constraints.maxWidth * 0.82 : constraints.maxWidth * 0.72)).clamp(180.0, iosStyle ? 360.0 : 320.0);
          final artwork = _Artwork(
            albumId: current.albumId,
            size: artSize,
            active: true,
            art: _albumArt,
            fallback: Center(child: _Logo(size: (artSize * 0.42).clamp(72.0, 120.0))),
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Text(
                          _t('NOW PLAYING'),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: _t('Lyrics'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _openLyrics(current),
                          icon: Icon(Icons.lyrics_outlined, size: 20, color: accent),
                        ),
                        IconButton(
                          tooltip: _t('Queue'),
                          visualDensity: VisualDensity.compact,
                          onPressed: _openQueue,
                          icon: Icon(Icons.queue_music_rounded, size: 20, color: Colors.white),
                        ),
                        PopupMenuButton<String>(
                          tooltip: _t('More'),
                          icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
                          color: _panelHigh,
                          onSelected: (v) {
                            switch (v) {
                              case 'lyricsCover':
                                setState(() => _lyricsOnArt = !_lyricsOnArt);
                                break;
                              case 'fullLyrics':
                                _openFullLyrics(current);
                                break;
                              case 'vinyl':
                                setState(() => _vinyl = !_vinyl);
                                break;
                              case 'random':
                                _playAll(shuffle: true);
                                break;
                              case 'car':
                                _openCarMode(current);
                                break;
                              case 'island':
                                _openIslandStudio();
                                break;
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'lyricsCover', child: Text(_lyricsOnArt ? _t('Hide lyrics on cover') : _t('Show lyrics on cover'))),
                            PopupMenuItem(value: 'fullLyrics', child: Text(_t('Full-screen lyrics'))),
                            PopupMenuItem(value: 'vinyl', child: Text(_t('Vinyl mode'))),
                            PopupMenuItem(value: 'random', child: Text(_t('Random'))),
                            PopupMenuItem(value: 'car', child: Text(_t('Car mode'))),
                            PopupMenuItem(value: 'island', child: Text(_t('Island'))),
                          ],
                        ),
                      ],
                    ),
                    if (_islandSettings.enabled && _islandSettings.visibility != 3) ...[
                      const SizedBox(height: 12),
                      MusicIsland(
                        title: current.title.isNotEmpty ? current.title : _t('Unknown track'),
                        artist: current.artist.isNotEmpty ? current.artist : _t('Unknown artist'),
                        artwork: _Artwork(
                          albumId: current.albumId,
                          size: 44,
                          active: false,
                          art: _albumArt,
                          fallback: Center(child: _Logo(size: 20)),
                        ),
                        playing: playing,
                        positionMs: position,
                        durationMs: duration,
                        expanded: _islandExpanded,
                        onPlayPause: () { haptic(); _control('togglePlay'); },
                        onNext: () { haptic(); _control('next'); },
                        onPrevious: () { haptic(); _control('previous'); },
                        onOpenNowPlaying: () {},
                        onToggleExpanded: () => setState(() => _islandExpanded = !_islandExpanded),
                        accent: accent,
                        reducedMotion: animOff || animReduced,
                        semanticsLabel: _t('Music Island'),
                        playLabel: _t('Play'),
                        pauseLabel: _t('Pause'),
                        nextLabel: _t('Next'),
                        previousLabel: _t('Previous'),
                        expandLabel: _t('Expand'),
                        collapseLabel: _t('Collapse'),
                      ),
                    ],
                    const SizedBox(height: 18),
                    GestureDetector(
                      onHorizontalDragEnd: (details) {
                        final velocity = details.primaryVelocity ?? 0;
                        if (velocity < -250) {
                          _control('next');
                        } else if (velocity > 250) {
                          _control('previous');
                        }
                      },
                      child: AnimatedScale(
                        scale: playing ? 1 : .96,
                        duration: scaleDur,
                        curve: Curves.easeOutBack,
                        child: AnimatedContainer(
                          duration: artDur,
                          curve: Curves.easeOut,
                          height: artSize,
                          width: artSize,
                          decoration: BoxDecoration(
                            color: _panel,
                            borderRadius: BorderRadius.circular(_vinyl ? artSize / 2 : (iosStyle ? 34 : 28)),
                            border: Border.all(color: Colors.white10),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: .12 + .24 * bass),
                                blurRadius: 28 + 38 * bass,
                                spreadRadius: 1 + 6 * bass,
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _lyricsOnArt
                              ? _ArtLyrics(
                                  track: current,
                                  accent: accent,
                                  style: _lyricsArtStyleMap(),
                                  tr: _t,
                                  onCustomize: _openLyricsArtStyle,
                                  offsetMs: _settings.lyricsOffsetMs,
                                )
                              : _vinyl
                                  ? ClipOval(child: _SpinningArt(spinning: playing, child: artwork))
                                  : artwork,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: iosStyle ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                            children: [
                              Text(
                                current.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: iosStyle ? TextAlign.center : TextAlign.start,
                                style: TextStyle(fontSize: iosStyle ? 26 : 24, fontWeight: FontWeight.w800, height: 1.15),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                current.artist.isNotEmpty ? current.artist : _t('Unknown artist'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: iosStyle ? TextAlign.center : TextAlign.start,
                                style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
                              ),
                              if (current.album.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  current.album,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: iosStyle ? TextAlign.center : TextAlign.start,
                                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: favorite ? _t('Remove favorite') : _t('Favorite'),
                          onPressed: () { haptic(); _toggleFavorite(current); },
                          icon: Icon(
                            favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                            color: favorite ? accent : Colors.white,
                            size: 28,
                          ),
                        ),
                      ],
                    ),
                    if (current.qualityLabel.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: _panelHigh,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Text(
                                current.qualityLabel,
                                style: TextStyle(
                                  color: current.isHighQuality ? accent : Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (current.isHighQuality)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: .16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'HQ',
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (_seekDrag != null)
                      Text(
                        _time(_seekDrag!.toInt()),
                        style: TextStyle(color: accent, fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                      ),
                      child: Slider(
                        value: shown.toDouble(),
                        min: 0,
                        max: nowPlayingSliderMax(duration),
                        onChanged: duration > 0 ? (v) => setState(() => _seekDrag = v) : null,
                        onChangeEnd: (v) {
                          setState(() => _seekDrag = null);
                          _control('seekTo', v.toInt());
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          Text(_time(shown.toInt()), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          const Spacer(),
                          Text(_time(duration), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    _nextUpLine(),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          tooltip: shuffleEnabled ? _t('Shuffle on') : _t('Shuffle off'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () { haptic(); _control('toggleShuffle'); },
                          icon: Icon(Icons.shuffle_rounded, color: shuffleEnabled ? accent : Colors.white70),
                        ),
                        IconButton(
                          tooltip: _t('Previous'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () { haptic(); _control('previous'); },
                          icon: const Icon(Icons.skip_previous_rounded),
                          iconSize: 34,
                        ),
                        IconButton(
                          tooltip: _t('Back 10 seconds'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _seekBy(-10000),
                          icon: const Icon(Icons.replay_10_rounded),
                          iconSize: 28,
                        ),
                        _GlowPlayButton(
                          accent: accent,
                          playing: playing,
                          onPressed: () { haptic(); _control('togglePlay'); },
                          tr: _t,
                        ),
                        IconButton(
                          tooltip: _t('Forward 10 seconds'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _seekBy(10000),
                          icon: const Icon(Icons.forward_10_rounded),
                          iconSize: 28,
                        ),
                        IconButton(
                          tooltip: _t('Next'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () { haptic(); _control('next'); },
                          icon: const Icon(Icons.skip_next_rounded),
                          iconSize: 34,
                        ),
                        IconButton(
                          tooltip: repeatMode == 1
                              ? _t('Repeat one')
                              : repeatMode == 2
                                  ? _t('Repeat all')
                                  : _t('Repeat off'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () { haptic(); _control('cycleRepeat'); },
                          icon: Icon(
                            repeatMode == 1 ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                            color: repeatMode == 0 ? Colors.white70 : accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                      decoration: BoxDecoration(
                        color: _panel.withValues(alpha: .72),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white10),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _t('Quick actions'),
                            style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _quickAction(Icons.auto_awesome_rounded, 'Assistant', _openAssistant),
                              _quickAction(Icons.cast_rounded, 'Cast', () => _playerChannel.invokeMethod('showCastDialog')),
                              _quickAction(Icons.auto_awesome_motion_rounded, 'Smart queue', _smartQueue),
                              _quickAction(Icons.picture_in_picture_alt_rounded, 'Island', _openIslandStudio),
                              _quickAction(Icons.bedtime_outlined, 'Sleep 15', () => _setSleepTimer(15)),
                              _quickAction(
                                Icons.equalizer_rounded,
                                'EQ',
                                () => _setDsp({
                                  'eqEnabled': _dsp['eqEnabled'] != true,
                                  'processed': true,
                                }),
                              ),
                              _quickAction(favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, 'Favorite', () => _toggleFavorite(current)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 84,
                      child: _SpectrumBars(
                        accent: accent,
                        profile: _effectiveProfile,
                        style: _settings.vizStyle,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _mixPanel(),
                    const SizedBox(height: 10),
                    _sleepTimerPanel(),
                    const SizedBox(height: 10),
                    _abPanel(position),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _quickAction(IconData icon, String label, VoidCallback? onTap) => ActionChip(
    avatar: Icon(icon, size: 14),
    label: Text(_t(label), style: const TextStyle(fontSize: 11)),
    visualDensity: VisualDensity.compact,
    onPressed: onTap,
  );

  Widget _abPanel(int position) {
    final accent = _settings.accent;
    final a = (_state['abA'] as num?)?.toInt() ?? -1;
    final b = (_state['abB'] as num?)?.toInt() ?? -1;
    final active = a >= 0 && b > a;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.repeat_rounded, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              Text(
                _t('A-B LOOP'),
                style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                active ? '${_time(a)} → ${_time(b)}' : _t('Off'),
                style: TextStyle(color: active ? accent : Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                label: Text('${_t('Set A')} · ${_time(position)}'),
                selected: a >= 0,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setAb(position, b),
              ),
              ChoiceChip(
                label: Text('${_t('Set B')} · ${_time(position)}'),
                selected: active,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setAb(a, position),
              ),
              ChoiceChip(
                label: Text(_t('Clear')),
                selected: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setAb(-1, -1),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showTrackActions(Track track) async {
    final favorite = _favorites.contains(track.id);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
            ListTile(
              leading: _Artwork(albumId: track.albumId, size: 42, art: _albumArt),
              title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(track.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const Divider(height: 1, color: Colors.white12),
            ListTile(
              leading: const Icon(Icons.playlist_play_rounded),
              title: Text(_t('Play next')),
              onTap: () async {
                Navigator.of(sheet).pop();
                try {
                  await _playerChannel.invokeMethod('playNext', {'track': track.toMap()});
                } catch (_) {}
              },
            ),
            ListTile(
              leading: Icon(favorite ? Icons.favorite : Icons.favorite_border),
              title: Text(favorite ? _t('Remove favorite') : _t('Add to favorites')),
              onTap: () {
                Navigator.of(sheet).pop();
                _toggleFavorite(track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.star_outline_rounded),
              title: Text(_t('Rating')),
              trailing: Text(
                (_ratingMap()[track.id] ?? 0) > 0 ? '${_ratingMap()[track.id]} ★' : _t('Not rated'),
                style: const TextStyle(fontSize: 12),
              ),
              onTap: () {
                Navigator.of(sheet).pop();
                _showRatingDialog(track);
              },
            ),
            if (_settings.libraryTools)
              ListTile(
                leading: const Icon(Icons.queue_music_rounded),
                title: Text(_t('Add to playlist')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _addToPlaylist(track);
                },
              ),
            if (_settings.libraryTools)
              ListTile(
                leading: const Icon(Icons.edit_note_rounded),
                title: Text(_t('Edit tags')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _editTags(track);
                },
              ),
            if (_settings.libraryTools)
              ListTile(
                leading: const Icon(Icons.image_outlined),
                title: Text(_t('Change cover')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _changeCover(track);
                },
              ),
            if (_settings.libraryTools && _coverOverrideMap().containsKey('${track.albumId}'))
              ListTile(
                leading: const Icon(Icons.hide_image_outlined),
                title: Text(_t('Reset cover')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _removeCover(track);
                },
              ),
            if (_settings.libraryTools)
              ListTile(
                leading: const Icon(Icons.content_cut_rounded),
                title: Text(_t('Trim and export')),
                onTap: () {
                  Navigator.of(sheet).pop();
                  _trimExport(track);
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
              title: Text(
                _t('Delete song'),
                style: const TextStyle(color: Colors.redAccent),
              ),
              onTap: () {
                Navigator.of(sheet).pop();
                _deleteTrack(track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_rounded),
              title: Text(_t('Share track')),
              onTap: () {
                Navigator.of(sheet).pop();
                _shareTrack(track);
              },
            ),
            ListTile(
              leading: const Icon(Icons.smart_display_outlined),
              title: Text(_t('Open on YouTube')),
              onTap: () async {
                Navigator.of(sheet).pop();
                try {
                  await _settingsChannel.invokeMethod(
                    'openUrl',
                    'https://www.youtube.com/results?search_query=${Uri.encodeComponent('${track.title} ${track.artist}')}',
                  );
                } catch (_) {}
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(_t('Track details')),
              onTap: () {
                Navigator.of(sheet).pop();
                showDialog<void>(
                  context: context,
                  builder: (dialog) => AlertDialog(
                    backgroundColor: _panel,
                    title: Text(_t('Track details')),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _detailRow(_t('Title'), track.title),
                        _detailRow(_t('Artist'), track.artist),
                        _detailRow(_t('Album'), track.album),
                        _detailRow(_t('Format'), track.qualityLabel),
                        _detailRow(_t('Duration'), _time(track.durationMs)),
                        _detailRow('URI', track.uri),
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialog).pop(),
                        child: Text(_t('Close')),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 74,
          child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ),
        Expanded(
          child: Text(value.isEmpty ? '—' : value, style: const TextStyle(fontSize: 12)),
        ),
      ],
    ),
  );

  List<Map<String, String>> get _streams {
    try {
      final list = jsonDecode(_settings.streams) as List<dynamic>;
      return [
        for (final entry in list.whereType<Map>())
          {'name': '${entry['name'] ?? ''}', 'url': '${entry['url'] ?? ''}'},
      ];
    } catch (_) {
      return [];
    }
  }

  void _saveStreams(List<Map<String, String>> list) =>
      _updateSettings(_settings.copyWith(streams: jsonEncode(list)));

  Future<void> _playStream(Map<String, String> station) async {
    try {
      await _playerChannel.invokeMethod('playStream', {
        'url': station['url'],
        'title': station['name'],
      });
      await _refreshState();
    } catch (_) {}
  }

  Future<void> _addStreamDialog() async {
    final name = TextEditingController();
    final url = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: _panel,
        title: Text(_t('Add station')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: InputDecoration(labelText: _t('Station name')),
            ),
            TextField(
              controller: url,
              decoration: const InputDecoration(labelText: 'URL', hintText: 'https://...'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: Text(_t('Cancel')),
          ),
          TextButton(
            onPressed: () {
              final link = url.text.trim();
              if (link.isNotEmpty) {
                final label = name.text.trim();
                _saveStreams([
                  ..._streams,
                  {'name': label.isEmpty ? link : label, 'url': link},
                ]);
              }
              Navigator.of(dialog).pop();
            },
            child: Text(_t('Save')),
          ),
        ],
      ),
    );
    name.dispose();
    url.dispose();
  }

  Future<void> _exportBackup() async {
    try {
      await _settingsChannel.invokeMethod('exportSettings', jsonEncode(_settings.toMap()));
    } catch (_) {}
  }

  Future<void> _importBackup() async {
    try {
      final text = await _settingsChannel.invokeMethod<String>('importSettings');
      if (text == null || text.isEmpty || !mounted) return;
      final decoded = jsonDecode(text);
      if (decoded is! Map) return;
      _updateSettings(AppSettings.fromMap(decoded));
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(_t('Settings restored.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (mounted) await _loadLibrary(force: true);
    } catch (_) {}
  }

  String _m3uText(List<Track> tracks) {
    final buffer = StringBuffer('#EXTM3U\n');
    for (final t in tracks) {
      final seconds = (t.durationMs / 1000).round();
      buffer.writeln('#EXTINF:$seconds,${t.artist} - ${t.title}');
      buffer.writeln(t.uri);
    }
    return buffer.toString();
  }

  Future<void> _exportM3u() async {
    final tracks = _visible;
    if (tracks.isEmpty) return;
    try {
      await _settingsChannel.invokeMethod('shareText', _m3uText(tracks));
    } catch (_) {}
  }

  /// Imports an M3U/M3U8 file as a playlist: entries are matched by MediaStore
  /// URI first, then by the EXTINF artist/title, then by file name.
  Future<void> _importM3u() async {
    String? text;
    try {
      text = await _settingsChannel.invokeMethod<String>('importPlaylistFile');
    } catch (_) {}
    if (text == null || text.trim().isEmpty || !mounted) return;
    final source = text.replaceFirst('\uFEFF', '');
    final byUri = {for (final t in _tracks) t.uri: t};
    final byId = {for (final t in _tracks) t.id: t};
    final byTitleArtist = <String, Track>{
      for (final t in _tracks) '${t.title}|${t.artist}'.toLowerCase(): t,
    };
    final byTitle = <String, Track>{};
    for (final t in _tracks) {
      byTitle.putIfAbsent(t.title.toLowerCase(), () => t);
    }
    final ids = <String>[];
    String? lastInfo;
    for (final raw in source.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#EXTINF')) {
        final comma = line.indexOf(',');
        lastInfo = comma >= 0 ? line.substring(comma + 1).trim() : null;
        continue;
      }
      if (line.startsWith('#')) continue;
      Track? match = byUri[line] ?? byId[line];
      if (match == null) {
        try {
          final decoded = Uri.decodeFull(line);
          match = byUri[decoded] ?? byId[decoded];
        } catch (_) {}
      }
      if (match == null && lastInfo != null) {
        final dash = lastInfo.indexOf(' - ');
        if (dash > 0) {
          final artist = lastInfo.substring(0, dash).trim().toLowerCase();
          final title = lastInfo.substring(dash + 3).trim().toLowerCase();
          match = byTitleArtist['$title|$artist'];
        }
      }
      if (match == null) {
        final name = line.split(RegExp(r'[\\/]')).last;
        final base = name.contains('.') ? name.substring(0, name.lastIndexOf('.')) : name;
        match = byTitle[base.toLowerCase()];
      }
      if (match != null && !ids.contains(match.id)) ids.add(match.id);
      lastInfo = null;
    }
    if (ids.isEmpty) {
      _reportError(_t('No tracks from this file were found in your library.'));
      return;
    }
    final name = await _askName(_t('Import playlist'), initial: _t('Imported playlist'));
    if (name == null || !mounted) return;
    final list = _playlistList()..removeWhere((p) => p['name'] == name);
    list.insert(0, {'name': name, 'ids': ids});
    _savePlaylists(list);
    _reportError('${_t('Imported')} ${ids.length} ${_t('tracks')} → $name');
  }

  Future<void> _openLyrics(Track track) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _panel,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .92,
        child: _LyricsSheet(
          track: track,
          accent: _settings.accent,
          tr: _t,
          offsetMs: _settings.lyricsOffsetMs,
          onOffsetChanged: (v) =>
              _updateSettings(_settings.copyWith(lyricsOffsetMs: v)),
        ),
      ),
    );
  }

  Future<void> _openQueue() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _panel,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .85,
        child: _QueueSheet(accent: _settings.accent, tr: _t),
      ),
    );
    await _refreshState();
  }

  Widget _nextUpLine() {
    final title = '${_state['nextTitle'] ?? ''}';
    final artist = '${_state['nextArtist'] ?? ''}';
    if (title.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        const Icon(Icons.skip_next_rounded, size: 14, color: Colors.white),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            '${_t('Next')}: $title${artist.isEmpty ? '' : ' · $artist'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11),
          ),
        ),
      ],
    );
  }

  Widget _mixPanel() {
    final accent = _settings.accent;
    final bass = ((_dsp['bass'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final spatial = _dsp['spatial'] == true;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _t('LOW END · 8D'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _tab = 2),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
                child: Text(_t('Open controls'), style: TextStyle(color: accent, fontSize: 11)),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (var i = 0; i < 5; i++)
                ChoiceChip(
                  label: Text([_t('Off'), _t('Soft'), _t('Punch'), _t('Heavy'), _t('Club')][i]),
                  selected: (bass * 4).round() == i,
                  selectedColor: accent.withValues(alpha: .22),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _setDsp({'bass': i / 4, 'processed': i > 0 || _dsp['processed'] == true}),
                ),
              ChoiceChip(
                avatar: Icon(
                  Icons.threed_rotation,
                  size: 15,
                  color: spatial ? accent : Colors.white,
                ),
                label: Text('8D'),
                selected: spatial,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (v) => _setDsp({'spatial': v, 'processed': v || _dsp['processed'] == true}),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _t('Bass and 8D run together; each keeps its own level.'),
            style: TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _sleepTimerPanel() {
    final active = _state['sleepActive'] == true;
    final endOfTrack = _state['sleepEndsAtTrackEnd'] == true;
    final minutes = (_state['sleepMinutes'] as num?)?.toInt() ?? 0;
    final afterTracks = (_state['sleepAfterTracks'] as num?)?.toInt() ?? 0;
    final endOfAlbum = _state['sleepEndsAtAlbum'] == true;
    final remaining = (_state['sleepRemainingMs'] as num?)?.toInt() ?? -1;
    final accent = _settings.accent;
    final String status;
    if (!active) {
      status = _t('Off');
    } else if (endOfTrack) {
      status = remaining >= 0
          ? '${_t('Ends with track')} · ${_time(remaining)} ${_t('left')}'
          : _t('Ends with track');
    } else if (afterTracks > 0) {
      status = remaining >= 0
          ? '${_t('After')} $afterTracks ${_t('tracks')} · ${_time(remaining)} ${_t('left')}'
          : '${_t('After')} $afterTracks ${_t('tracks')}';
    } else if (endOfAlbum) {
      status = remaining >= 0
          ? '${_t('End of album')} · ${_time(remaining)} ${_t('left')}'
          : _t('End of album');
    } else {
      status = remaining >= 0
          ? '${_time(remaining)} ${_t('left')}'
          : _t('On');
    }
    const options = [5, 10, 15, 30, 60];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bedtime_outlined, size: 16, color: Colors.white),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'SLEEP TIMER',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  color: active ? accent : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: Text(_t('Off')),
                selected: !active,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setSleepTimer(0),
              ),
              for (final m in options)
                ChoiceChip(
                  label: Text('$m ${_t('min')}'),
                  selected: active && !endOfTrack && minutes == m,
                  selectedColor: accent.withValues(alpha: .22),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _setSleepTimer(m),
                ),
              ChoiceChip(
                label: Text(_t('End of track')),
                selected: active && endOfTrack,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setSleepTimer(0, endOfTrack: true),
              ),
              for (final n in const [3, 5])
                ChoiceChip(
                  label: Text('${_t('After')} $n ${_t('tracks')}'),
                  selected: active && afterTracks == n,
                  selectedColor: accent.withValues(alpha: .22),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _setSleepTimer(0, afterTracks: n),
                ),
              ChoiceChip(
                label: Text(_t('End of album')),
                selected: active && endOfAlbum,
                selectedColor: accent.withValues(alpha: .22),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setSleepTimer(0, endOfAlbum: true),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _t('Fades out over the last 10 seconds, then pauses.'),
            style: TextStyle(color: Colors.white, fontSize: 11),
          ),
        ],
      ),
    );
  }

  // -- sound ---------------------------------------------------------------

  Widget _soundView() {
    final accent = _settings.accent;
    final processed = _dsp['processed'] == true;
    final mode = '${_dsp['mode'] ?? 'airpods'}';
    final bass = ((_dsp['bass'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final clarity = ((_dsp['clarity'] as num?)?.toDouble() ?? 0.35).clamp(0.0, 1.0);
    final spatial = _dsp['spatial'] == true;
    final orbitSpeed = ((_dsp['orbitSpeed'] as num?)?.toDouble() ?? 1).clamp(0.25, 3.0);
    final orbitDepth = ((_dsp['orbitDepth'] as num?)?.toDouble() ?? 0.6).clamp(0.0, 1.0);
    final orbitDirection = (_dsp['orbitDirection'] as num?)?.toInt() ?? 1;
    final speed = ((_dsp['speed'] as num?)?.toDouble() ?? 1).clamp(0.5, 3.0);
    final lockPitch = _dsp['lockPitch'] != false;
    final eqEnabled = _dsp['eqEnabled'] == true;
    final eqRaw = ((_dsp['eqGains'] as List?) ?? const [])
        .map((e) => (e as num).toDouble())
        .toList();
    final eqGains = List<double>.generate(10, (i) => i < eqRaw.length ? eqRaw[i] : 0);
    final eqPreamp = ((_dsp['eqPreamp'] as num?)?.toDouble() ?? 0).clamp(-12.0, 12.0);
    final resample96k = _dsp['resample96k'] == true;
    final upmix71 = _dsp['upmix71'] == true;
    final bassMono = _dsp['bassMono'] == true;
    final stereoWidth = ((_dsp['stereoWidth'] as num?)?.toDouble() ?? 1).clamp(0.0, 2.0);
    final karaoke = _dsp['karaoke'] == true;
    final karaokeAmount = ((_dsp['karaokeAmount'] as num?)?.toDouble() ?? 0.8).clamp(-1.0, 1.0);
    final subBass = ((_dsp['subBass'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final noiseGate = ((_dsp['noiseGate'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final denoise = ((_dsp['denoise'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final crossfeed = ((_dsp['crossfeed'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final bassFrequency = ((_dsp['bassFrequency'] as num?)?.toDouble() ?? 105).clamp(60.0, 180.0);
    final bassHarmonics = ((_dsp['bassHarmonics'] as num?)?.toDouble() ?? 0).clamp(0.0, 1.0);
    final balance = ((_dsp['balance'] as num?)?.toDouble() ?? 0).clamp(-1.0, 1.0);
    final outputRate = ((_dsp['outputRate'] as num?)?.toInt() ??
            (resample96k ? 2 : 0))
        .clamp(0, 2);
    final masterGainDb =
        ((_dsp['masterGainDb'] as num?)?.toDouble() ?? 0).clamp(-12.0, 6.0);
    final lookaheadLimiter = _dsp['lookaheadLimiter'] == true;
    final engineQuality =
        ((_dsp['engineQuality'] as num?)?.toInt() ?? 1).clamp(0, 2);
    final engineInputRate = (_dsp['engineInputRate'] as num?)?.toInt() ?? 0;
    final engineOutputRate = (_dsp['engineOutputRate'] as num?)?.toInt() ?? 0;
    final engineChannels = (_dsp['engineChannels'] as num?)?.toInt() ?? 0;
    final engineEncoding = '${_dsp['engineEncoding'] ?? ''}';
    final engineTaps = (_dsp['engineTaps'] as num?)?.toInt() ?? 0;
    final nightMode = _dsp['nightMode'] == true;
    final skipSilence = _dsp['skipSilence'] == true;
    final crossfadeMs = ((_dsp['crossfadeMs'] as num?)?.toInt() ?? 0).clamp(0, 12000);
    final gapless = _dsp['gapless'] != false;
    final replayGain = _dsp['replayGain'] == true;
    final replayGainAlbum = _dsp['replayGainAlbum'] == true;
    final savedProfiles = _soundProfileMap();
    final bassNames = [_t('Off'), _t('Soft'), _t('Punch'), _t('Heavy'), _t('Club')];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Row(
          children: [
            Text(
              _t('SOUND STUDIO'),
              style: TextStyle(
                fontSize: 11,
                color: Colors.white,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
              ),
            ),
            const Spacer(),
            Text(
              'BASS ${(bass * 100).round()}% · ${spatial ? '8D ON' : '8D OFF'}',
              style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final name in _soundPresets.keys)
              ActionChip(
                label: Text(_t(name)),
                avatar: const Icon(Icons.bolt_rounded, size: 15),
                onPressed: () => _applyPreset(name),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final name in savedProfiles.keys)
              InputChip(
                label: Text(name, style: const TextStyle(fontSize: 11)),
                avatar: Icon(Icons.graphic_eq_rounded, size: 14, color: accent),
                onPressed: () => _applySoundProfile(name),
                onDeleted: () => _deleteSoundProfile(name),
                deleteIcon: const Icon(Icons.close_rounded, size: 13),
              ),
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 15),
              label: Text(_t('Save current sound'), style: const TextStyle(fontSize: 11)),
              onPressed: _saveSoundProfile,
            ),
          ],
        ),
        const SizedBox(height: 10),
        _card(
          children: [
            Row(
              children: [
                Icon(Icons.graphic_eq_rounded, color: accent, size: 25),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    _t('Live DSP · A/B'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  processed ? 'B · ON' : 'A · RAW',
                  style: TextStyle(
                    color: processed ? accent : Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Switch(
                  value: processed,
                  onChanged: (v) => _setDsp({'processed': v}),
                ),
              ],
            ),
            Text(
              'A bypasses effects; B crossfades to native PCM processing.',
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.surround_sound_outlined,
              _t('BASS'),
              '${(bass * 100).round()}%',
              switchValue: bass > 0,
              onSwitch: (v) => _setDsp({'bass': v ? .5 : 0, 'processed': v || processed}),
            ),
            Text(
              _t('Adds a low band (frequency below) with mud compensation and a matching presence lift, so the low end grows without swallowing vocals.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Slider(
              value: bass,
              onChanged: (v) => _setDsp({'bass': v, 'processed': v > 0 || processed}),
            ),
            Wrap(
              spacing: 7,
              children: [
                for (var i = 0; i < 5; i++)
                  ChoiceChip(
                    label: Text(bassNames[i]),
                    selected: (bass * 4).round() == i,
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) => _setDsp({'bass': i / 4, 'processed': i > 0 || processed}),
                  ),
              ],
            ),
            _labeledSlider(
              _t('BASS FREQUENCY'),
              '${bassFrequency.round()} Hz',
              bassFrequency,
              60,
              180,
              (v) => _setDsp({'bassFrequency': v, 'processed': true}),
            ),
            _labeledSlider(
              _t('BASS HARMONICS'),
              '${(bassHarmonics * 100).round()}%',
              bassHarmonics,
              0,
              1,
              (v) => _setDsp({'bassHarmonics': v, 'processed': v > 0 || processed}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Mono bass')),
              subtitle: Text(
                _t('Center the low end for tighter, cleaner bass'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: bassMono,
              onChanged: (v) => _setDsp({'bassMono': v, 'processed': true}),
            ),
            _labeledSlider(
              _t('SUB-BASS'),
              '${(subBass * 100).round()}%',
              subBass,
              0,
              1,
              (v) => _setDsp({'subBass': v, 'processed': v > 0 || processed}),
            ),
            _labeledSlider(
              _t('NOISE GATE'),
              '${(noiseGate * 100).round()}%',
              noiseGate,
              0,
              1,
              (v) => _setDsp({'noiseGate': v, 'processed': v > 0 || processed}),
            ),
            _labeledSlider(
              _t('SMART DENOISE'),
              '${(denoise * 100).round()}%',
              denoise,
              0,
              1,
              (v) => _setDsp({'denoise': v, 'processed': v > 0 || processed}),
            ),
            Text(
              _t('Sub-bass adds a layer an octave under the bass band; the gate and smart denoise fade hiss between phrases. None change the file.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            _labeledSlider(
              _t('CROSSFEED'),
              '${(crossfeed * 100).round()}%',
              crossfeed,
              0,
              1,
              (v) => _setDsp({'crossfeed': v, 'processed': v > 0 || processed}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Night mode')),
              subtitle: Text(
                _t('Evens out loud and quiet parts'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: nightMode,
              onChanged: (v) => _setDsp({'nightMode': v, 'processed': v || processed}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Skip silence')),
              subtitle: Text(
                _t('Skips silent parts (audiobooks, concerts)'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: skipSilence,
              onChanged: _setSkipSilence,
            ),
            _labeledSlider(
              _t('CROSSFADE'),
              crossfadeMs == 0 ? _t('Off') : '${(crossfadeMs / 1000).toStringAsFixed(1)} s',
              crossfadeMs.toDouble(),
              0,
              12000,
              (v) => _setPlayback({'crossfadeMs': v.round()}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Gapless playback')),
              subtitle: Text(
                _t('Smooth transition between tracks'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: gapless,
              onChanged: (v) => _setPlayback({'gapless': v}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('ReplayGain')),
              subtitle: Text(
                _t('Matches the level of every track from its tags'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: replayGain,
              onChanged: (v) => _setPlayback({'replayGain': v}),
            ),
            if (replayGain)
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(
                    label: Text(_t('Track gain')),
                    selected: !replayGainAlbum,
                    selectedColor: accent.withValues(alpha: .22),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _setPlayback({'replayGainAlbum': false}),
                  ),
                  ChoiceChip(
                    label: Text(_t('Album gain')),
                    selected: replayGainAlbum,
                    selectedColor: accent.withValues(alpha: .22),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _setPlayback({'replayGainAlbum': true}),
                  ),
                ],
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Audiobook mode')),
              subtitle: Text(
                _t('Keeps skip silence on and resumes every book where you left it'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.audiobookMode,
              onChanged: (v) {
                _updateSettings(_settings.copyWith(audiobookMode: v));
                if (v) {
                  final id = '${_state['trackId'] ?? ''}';
                  final pos = (_state['positionMs'] as num?)?.toInt() ?? 0;
                  if (id.isNotEmpty && pos > 0) _bookPositionsLive[id] = pos;
                  if (!skipSilence) _setSkipSilence(true);
                }
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Karaoke · reduce vocals')),
              subtitle: Text(
                _t('Cancels the centered voice while keeping the bass'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: karaoke,
              onChanged: (v) => _setDsp({'karaoke': v, 'processed': v || processed}),
            ),
            if (karaoke)
              _labeledSlider(
                karaokeAmount < 0 ? 'VOCAL ISOLATE' : 'VOICE REMOVAL',
                '${(karaokeAmount.abs() * 100).round()}%',
                karaokeAmount,
                -1,
                1,
                (v) => _setDsp({'karaokeAmount': v}),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.science_outlined, _t('BASS LAB'), _t('One tap')),
            Text(
              _t('Character presets that combine the bass level, frequency, harmonics and sub-bass.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                for (final preset in _bassLabPresets.entries)
                  ChoiceChip(
                    label: Text(_t(preset.key)),
                    selected: _bassLabMatches(preset.value),
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) => _setDsp({...preset.value, 'processed': true}),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.threed_rotation,
              _t('8D ORBIT'),
              spatial ? 'ON' : 'OFF',
              switchValue: spatial,
              onSwitch: (v) => _setDsp({'spatial': v, 'processed': v || processed}),
            ),
            Text(
              _t('Rotates the stereo image around the head with micro-delay, level panning and a short room reflection. Works together with bass.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 10),
            _labeledSlider(_t('SPEED'), '${orbitSpeed.toStringAsFixed(2)}×', orbitSpeed, 0.25, 3, (v) => _setDsp({'orbitSpeed': v}), enabled: spatial),
            _labeledSlider(_t('DEPTH · WIDTH'), '${(orbitDepth * 100).round()}%', orbitDepth, 0, 1, (v) => _setDsp({'orbitDepth': v}), enabled: spatial),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(_t('DIRECTION'), style: TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                const Spacer(),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 1, icon: const Icon(Icons.rotate_right, size: 16), label: Text(_t('Right'))),
                    ButtonSegment(value: 0, icon: const Icon(Icons.swap_horiz_rounded, size: 16), label: Text(_t('Both'))),
                    ButtonSegment(value: -1, icon: const Icon(Icons.rotate_left, size: 16), label: Text(_t('Left'))),
                  ],
                  selected: {orbitDirection},
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    selectedBackgroundColor: accent.withValues(alpha: .22),
                  ),
                  onSelectionChanged: (v) => _setDsp({'orbitDirection': v.first}),
                ),
              ],
            ),
            _labeledSlider(
              'STEREO WIDTH',
              '${(stereoWidth * 100).round()}%',
              stereoWidth,
              0,
              2,
              (v) => _setDsp({'stereoWidth': v, 'processed': true}),
            ),
            _labeledSlider(
              _t('BALANCE'),
              balance == 0
                  ? _t('Center')
                  : '${(balance.abs() * 100).round()}% ${balance < 0 ? _t('Left') : _t('Right')}',
              balance,
              -1,
              1,
              (v) => _setDsp({'balance': v, 'processed': true}),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.auto_awesome_outlined, _t('CLARITY'), '${(clarity * 100).round()}%'),
            Text(
              _t('Vocal presence around 3.2 kHz plus a gentle mud cut under 260 Hz.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            Slider(
              value: clarity,
              onChanged: (v) => _setDsp({'clarity': v}),
            ),
            const SizedBox(height: 4),
            Text(_t('OUTPUT PROFILE'), style: TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(_t('AirPods · 8D')),
                  selected: mode == 'airpods',
                  selectedColor: accent.withValues(alpha: .22),
                  onSelected: (_) => _setDsp({'mode': 'airpods'}),
                ),
                ChoiceChip(
                  label: Text(_t('Speakers · Tight')),
                  selected: mode == 'speaker',
                  selectedColor: accent.withValues(alpha: .22),
                  onSelected: (_) => _setDsp({'mode': 'speaker'}),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _t('The profile changes tone and room depth only; Android still picks the real output device.'),
              style: TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.headphones_rounded,
              _t('DEVICES'),
              _t('${_output['type'] ?? 'unknown'}'),
            ),
            Text(
              _t('The sound profile follows the connected output; pick a model or keep Automatic.'),
              style: const TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            if ('${_output['name'] ?? ''}'.isNotEmpty)
              Text(
                '${_t('Connected')}: ${_output['name']}',
                style: TextStyle(color: accent, fontSize: 11),
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final name in ['Automatic', ..._deviceProfiles.keys])
                  ChoiceChip(
                    label: Text(_t(name), style: const TextStyle(fontSize: 11)),
                    selected: _settings.deviceProfile == name,
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) {
                      _updateSettings(_settings.copyWith(deviceProfile: name));
                      if (name == 'Automatic') {
                        _lastAutoOutput = null;
                        _maybeAutoProfile();
                      } else {
                        _applyDeviceProfile(name);
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.bar_chart_rounded,
              _t('VISUALIZER'),
              _t(_vizStyleNames[_settings.vizStyle.clamp(0, _vizStyleNames.length - 1)]),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < _vizStyleNames.length; i++)
                  ChoiceChip(
                    label: Text(_t(_vizStyleNames[i]), style: const TextStyle(fontSize: 11)),
                    selected: _settings.vizStyle == i,
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) => _updateSettings(_settings.copyWith(vizStyle: i)),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _eqCard(eqEnabled, eqGains, eqPreamp, processed, accent),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.multitrack_audio_rounded,
              _t('AUDIO ENGINE'),
              engineInputRate > 0
                  ? '${(engineInputRate / 1000).toStringAsFixed(engineInputRate % 1000 == 0 ? 0 : 1)} kHz → ${(engineOutputRate / 1000).toStringAsFixed(engineOutputRate % 1000 == 0 ? 0 : 1)} kHz'
                  : 'Native · 7.1',
            ),
            if (engineInputRate > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '$engineChannels ch · $engineEncoding'
                  '${engineTaps > 0 ? ' · $engineTaps-tap resampler' : ''}'
                  '${upmix71 ? ' · 7.1 upmix' : ''}',
                  style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            Text(
              _t('OUTPUT RATE'),
              style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(_t('Native'))),
                const ButtonSegment(value: 1, label: Text('48 kHz')),
                const ButtonSegment(value: 2, label: Text('96 kHz')),
              ],
              selected: {outputRate},
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                selectedBackgroundColor: accent.withValues(alpha: .22),
              ),
              onSelectionChanged: (v) => _setDsp({
                'outputRate': v.first,
                'resample96k': v.first == 2,
              }),
            ),
            const SizedBox(height: 4),
            Text(
              _t('SoX-style polyphase resampling for high-rate output'),
              style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
            ),
            _labeledSlider(
              _t('Engine quality'),
              [_t('Eco'), _t('Balanced'), _t('Studio')][engineQuality],
              engineQuality.toDouble(),
              0,
              2,
              (v) => _setDsp({'engineQuality': v.round()}),
            ),
            Text(
              _t('Engine quality sets the resampler length: Eco is lightest on battery, Studio is the cleanest conversion.'),
              style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Lookahead limiter')),
              subtitle: Text(
                _t('Lookahead sample-peak limiting catches peaks before they clip'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: lookaheadLimiter,
              onChanged: (v) => _setDsp({'lookaheadLimiter': v}),
            ),
            _labeledSlider(
              _t('MASTER GAIN'),
              '${masterGainDb >= 0 ? '+' : ''}${masterGainDb.toStringAsFixed(1)} dB',
              masterGainDb,
              -12,
              6,
              (v) => _setDsp({'masterGainDb': v, 'processed': true}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Upmix to 7.1')),
              subtitle: Text(
                _t('Matrix upmix: center, LFE, rear and side channels'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: upmix71,
              onChanged: (v) => _setDsp({'upmix71': v}),
            ),
            Text(
              _t('Format options apply when the next track starts.'),
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _t('PLAYBACK SPEED'),
                    style: TextStyle(fontSize: 11, color: Colors.white, letterSpacing: 1.4, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  '${speed.toStringAsFixed(2)}×',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            Slider(
              value: speed,
              min: 0.5,
              max: 3,
              onChanged: (v) => _setPlayback({'speed': v}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Lock pitch'), style: TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Preserve pitch while changing speed'),
                style: TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: lockPitch,
              onChanged: (v) => _setPlayback({'lockPitch': v}),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _setDsp({
            'bass': 0.0,
            'clarity': 0.35,
            'spatial': false,
            'orbitSpeed': 1.0,
            'orbitDepth': 0.6,
            'orbitDirection': 1,
            'mode': 'airpods',
            'outputRate': 0,
            'resample96k': false,
            'masterGainDb': 0.0,
            'lookaheadLimiter': false,
            'engineQuality': 1,
          }),
          icon: const Icon(Icons.restart_alt_rounded, size: 18),
          label: Text(_t('Reset sound settings')),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white24),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ],
    );
  }

  static const _eqFrequencies = [
    '31', '62', '125', '250', '500', '1k', '2k', '4k', '8k', '16k',
  ];
  static const _eqPresets = <String, List<double>>{
    'Flat': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'Rock': [4, 3, 1, -2, -1, 1, 3, 4, 4, 4],
    'Pop': [-1, 1, 3, 4, 3, 1, -1, -1, 0, 1],
    'Jazz': [3, 2, 1, 2, -1, -1, 0, 1, 2, 3],
    'Classical': [4, 3, 2, 1, 0, 0, 0, 1, 2, 3],
    'Bass': [6, 5, 4, 2, 0, 0, 0, 0, 0, 0],
    'Vocal': [-2, -1, 0, 1, 3, 4, 4, 2, 0, -1],
    'Electronic': [4, 3, 0, -2, -1, 1, 2, 3, 4, 5],
  };

  /// Bass characters: each one sets the whole low end in a single tap.
  static const _bassLabPresets = <String, Map<String, dynamic>>{
    'Deep': {
      'bass': 0.5,
      'bassFrequency': 70.0,
      'bassHarmonics': 0.15,
      'subBass': 0.35,
      'bassMono': true,
    },
    'Punch': {
      'bass': 0.6,
      'bassFrequency': 110.0,
      'bassHarmonics': 0.35,
      'subBass': 0.1,
      'bassMono': true,
    },
    'Warm': {
      'bass': 0.4,
      'bassFrequency': 90.0,
      'bassHarmonics': 0.25,
      'subBass': 0.2,
      'bassMono': false,
    },
    'Club': {
      'bass': 0.85,
      'bassFrequency': 125.0,
      'bassHarmonics': 0.3,
      'subBass': 0.4,
      'bassMono': true,
    },
    'Headphones': {
      'bass': 0.45,
      'bassFrequency': 80.0,
      'bassHarmonics': 0.2,
      'subBass': 0.15,
      'bassMono': false,
    },
    'Clean': {
      'bass': 0.0,
      'bassFrequency': 105.0,
      'bassHarmonics': 0.0,
      'subBass': 0.0,
      'bassMono': false,
    },
  };

  bool _bassLabMatches(Map<String, dynamic> preset) {
    double value(String key, double fallback) => (_dsp[key] as num?)?.toDouble() ?? fallback;
    bool near(String key, double tolerance) =>
        (value(key, preset[key] as double) - (preset[key] as num).toDouble()).abs() <= tolerance;
    return near('bass', 0.03) &&
        near('bassFrequency', 3) &&
        near('bassHarmonics', 0.03) &&
        near('subBass', 0.03) &&
        (_dsp['bassMono'] == true) == (preset['bassMono'] == true);
  }

  Widget _eqCard(bool enabled, List<double> gains, double preamp, bool processed, Color accent) => _card(
    children: [
      _cardHeader(
        Icons.equalizer_rounded,
        _t('EQUALIZER'),
        enabled ? _t('ON') : _t('OFF'),
        switchValue: enabled,
        onSwitch: (v) => _setDsp({'eqEnabled': v, 'processed': v || processed}),
      ),
      Text(
        _t('10-band graphic EQ with preamp, applied before the limiter.'),
        style: const TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final entry in _eqPresets.entries)
            ChoiceChip(
              label: Text(_t(entry.key)),
              selected: _eqMatches(gains, entry.value),
              selectedColor: accent.withValues(alpha: .22),
              visualDensity: VisualDensity.compact,
              onSelected: (_) => _setDsp({
                'eqGains': entry.value,
                'eqEnabled': true,
                'processed': true,
              }),
            ),
        ],
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        children: [
          TextButton.icon(
            onPressed: _importAutoEq,
            icon: const Icon(Icons.upload_file_rounded, size: 16),
            label: Text(_t('Import AutoEQ'), style: const TextStyle(fontSize: 12)),
          ),
          TextButton.icon(
            onPressed: _openParametricEq,
            icon: const Icon(Icons.tune_rounded, size: 16),
            label: Text(
              '${_t('Parametric EQ')} · ${_parametricBands().length}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
      Row(
        children: [
          Text(_t('PREAMP'), style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text('${preamp.toStringAsFixed(1)} dB', style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
      Slider(
        value: preamp,
        min: -12,
        max: 12,
        onChanged: (v) => _setDsp({'eqPreamp': v, 'processed': true}),
      ),
      SizedBox(
        height: 168,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < 10; i++)
                SizedBox(
                  width: 42,
                  child: Column(
                    children: [
                      Text(
                        gains[i].round() > 0
                            ? '+${gains[i].round()}'
                            : '${gains[i].round()}',
                        style: TextStyle(
                          color: gains[i] == 0 ? Colors.white : accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      RotatedBox(
                        quarterTurns: 3,
                        child: SizedBox(
                          width: 96,
                          child: Slider(
                            value: gains[i],
                            min: -12,
                            max: 12,
                            onChanged: (v) {
                              final next = List<double>.from(gains)..[i] = v;
                              _setDsp({
                                'eqGains': next,
                                'eqEnabled': true,
                                'processed': true,
                              });
                            },
                          ),
                        ),
                      ),
                      Text(_eqFrequencies[i], style: const TextStyle(color: Colors.white, fontSize: 9)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  bool _eqMatches(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 0.5) return false;
    }
    return true;
  }

  static const _soundPresets = <String, Map<String, dynamic>>{
    'Original': {
      'processed': false,
      'bass': 0.0,
      'clarity': 0.0,
      'spatial': false,
      'eqEnabled': false,
      'subBass': 0.0,
      'crossfeed': 0.0,
      'nightMode': false,
      'denoise': 0.0,
      'noiseGate': 0.0,
      'karaoke': false,
      'masterGainDb': 0.0,
      'lookaheadLimiter': false,
    },
    'Vocal': {'bass': .15, 'clarity': .85, 'spatial': false, 'orbitDepth': .4},
    'Bass + 8D': {
      'bass': .8,
      'clarity': .45,
      'spatial': true,
      'orbitSpeed': 1.0,
      'orbitDepth': .8,
      'orbitDirection': 1,
    },
    'Live room': {
      'bass': .35,
      'clarity': .5,
      'spatial': true,
      'orbitSpeed': .5,
      'orbitDepth': 1.0,
    },
    'Podcast': {'bass': .1, 'clarity': .9, 'spatial': false},
  };

  void _applyPreset(String name) {
    final preset = _soundPresets[name];
    if (preset == null) return;
    _setDsp({...preset, 'processed': preset['processed'] == true});
  }

  Widget _cardHeader(
    IconData icon,
    String title,
    String value, {
    bool? switchValue,
    ValueChanged<bool>? onSwitch,
  }) {
    final accent = _settings.accent;
    return Row(
      children: [
        Icon(icon, size: 19, color: accent),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, letterSpacing: .5)),
        const Spacer(),
        Text(value, style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700)),
        if (switchValue != null && onSwitch != null)
          Switch(value: switchValue, onChanged: onSwitch),
      ],
    );
  }

  Widget _labeledSlider(
    String label,
    String value,
    double current,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    bool enabled = true,
  }) => Column(
    children: [
      Row(
        children: [
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
      Slider(
        value: current,
        min: min,
        max: max,
        onChanged: enabled ? onChanged : null,
      ),
    ],
  );

  Widget _card({required List<Widget> children}) => Material(
    color: _panel,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Colors.white10),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    ),
  );

  // -- settings ------------------------------------------------------------

  Widget _settingsView() {
    final accent = _settings.accent;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Text(
          _t('SETTINGS'),
          style: TextStyle(
            fontSize: 11,
            color: Colors.white,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 14),
        _card(
          children: [
            _cardHeader(Icons.palette_outlined, _t('THEME'), AppSettings.accentNames[_settings.accentIndex.clamp(0, AppSettings.accentNames.length - 1)]),
            Text(
              _t('Black base with an accent blend. Pick a color and how strongly it tints the background.'),
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < AppSettings.accents.length; i++)
                  GestureDetector(
                    onTap: () => _updateSettings(_settings.copyWith(accentIndex: i)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppSettings.accents[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _settings.accentIndex == i ? Colors.white : Colors.white24,
                          width: _settings.accentIndex == i ? 2.5 : 1,
                        ),
                      ),
                      child: _settings.accentIndex == i
                          ? const Icon(Icons.check, size: 18, color: Colors.white)
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _labeledSlider(
              _t('BACKGROUND BLEND'),
              '${(_settings.blend * 100).round()}%',
              _settings.blend,
              0,
              1,
              (v) => _updateSettings(_settings.copyWith(blend: v)),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final preset in _themePresets.entries)
                  ActionChip(
                    label: Text(_t(preset.key)),
                    onPressed: () => _updateSettings(
                      _settings.copyWith(
                        accentIndex: preset.value[0].toInt(),
                        blend: preset.value[1],
                        pureBlack: preset.value[2] == 1,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(_t('TEXT SIZE'), style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final v in const [0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4])
                  ChoiceChip(
                    label: Text('${(v * 100).round()}%', style: const TextStyle(fontSize: 11)),
                    selected: (_settings.fontScale - v).abs() < 0.01,
                    selectedColor: accent.withValues(alpha: .22),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => _updateSettings(_settings.copyWith(fontScale: v)),
                  ),
                ActionChip(
                  label: Text(
                    '${_t('Custom')} ${( _settings.fontScale * 100).round()}%',
                    style: const TextStyle(fontSize: 11),
                  ),
                  avatar: const Icon(Icons.tune_rounded, size: 14),
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    var value = _settings.fontScale.clamp(0.8, 1.4);
                    final picked = await showDialog<double>(
                      context: context,
                      builder: (ctx) => StatefulBuilder(
                        builder: (ctx, setD) => AlertDialog(
                          backgroundColor: _panel,
                          title: Text(_t('Custom text size')),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${(value * 100).round()}%', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                              Slider(
                                value: value,
                                min: 0.8,
                                max: 1.4,
                                divisions: 12,
                                label: '${(value * 100).round()}%',
                                onChanged: (v) => setD(() => value = (v * 20).roundToDouble() / 20),
                              ),
                              Text('80% - 140%', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => setD(() => value = 1.0),
                                child: Text(_t('Reset to Default')),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
                            FilledButton(onPressed: () => Navigator.pop(ctx, value), child: Text(_t('Apply'))),
                          ],
                        ),
                      ),
                    );
                    if (picked != null) {
                      _updateSettings(_settings.copyWith(fontScale: picked.clamp(0.8, 1.4)));
                    }
                  },
                ),
              ],
            ),
            Text(_t('Layout'), style: const TextStyle(fontSize: 12)),
            Wrap(
              spacing: 6,
              children: [
                for (final entry in const {0: 'Auto', 1: 'Phone', 2: 'Tablet'}.entries)
                  ChoiceChip(
                    label: Text(_t(entry.value), style: const TextStyle(fontSize: 11)),
                    selected: _settings.deviceLayout == entry.key,
                    selectedColor: accent.withValues(alpha: .22),
                    onSelected: (_) =>
                        _updateSettings(_settings.copyWith(deviceLayout: entry.key)),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('TV layout'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Big buttons and remote-friendly navigation'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _tvOverride ?? _isTv,
              onChanged: (v) => setState(() => _tvOverride = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Pure OLED black'), style: TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('No gradient tint; saves power on OLED screens'),
                style: TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.pureBlack,
              onChanged: (v) => _updateSettings(_settings.copyWith(pureBlack: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Mood theme'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Colors the playing screen from the album art'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.moodTheme,
              onChanged: (v) => _updateSettings(_settings.copyWith(moodTheme: v)),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final name in _themePresetMap().keys)
                  InputChip(
                    label: Text(name, style: const TextStyle(fontSize: 11)),
                    avatar: Icon(Icons.palette_rounded, size: 14, color: accent),
                    onPressed: () => _applyThemePreset(name),
                    onDeleted: () => _deleteThemePreset(name),
                    deleteIcon: const Icon(Icons.close_rounded, size: 13),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 15),
                  label: Text(_t('Save theme'), style: const TextStyle(fontSize: 11)),
                  onPressed: _saveThemePreset,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.translate_rounded,
              'LANGUAGE',
              _settings.language == 'ar' ? 'العربية' : 'English',
            ),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'ar', label: Text('العربية')),
              ],
              selected: {_settings.language},
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                selectedBackgroundColor: accent.withValues(alpha: .22),
              ),
              onSelectionChanged: (v) =>
                  _updateSettings(_settings.copyWith(language: v.first)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.library_music_outlined, _t('LIBRARY'), '${_tracks.length} tracks'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Library tools'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Playlists, browsing, tag editor and recap. Turn off for the classic library.'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.libraryTools,
              onChanged: (v) => _updateSettings(_settings.copyWith(libraryTools: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Include videos (audio only)'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Lists video files and plays only their audio'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.includeVideos,
              onChanged: (v) {
                _updateSettings(_settings.copyWith(includeVideos: v));
                _loadLibrary(force: true);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Default sort'), style: TextStyle(fontSize: 13)),
              subtitle: Text(_sortNames[_settings.sortMode], style: const TextStyle(fontSize: 11, color: Colors.white)),
              trailing: const Icon(Icons.sort_rounded, size: 18, color: Colors.white),
              onTap: () => _updateSettings(
                _settings.copyWith(sortMode: (_settings.sortMode + 1) % _sortNames.length),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Favorites'), style: TextStyle(fontSize: 13)),
              subtitle: Text('${_favorites.length} ${_t('saved')}', style: const TextStyle(fontSize: 11, color: Colors.white)),
              trailing: const Icon(Icons.favorite_border, size: 18, color: Colors.white),
              onTap: () => setState(() {
                _filter = 1;
                _tab = 0;
              }),
            ),
            if (_settings.libraryTools)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(_t('Playlists'), style: TextStyle(fontSize: 13)),
                subtitle: Text('${_playlistList().length}', style: const TextStyle(fontSize: 11, color: Colors.white)),
                trailing: const Icon(Icons.queue_music_rounded, size: 18, color: Colors.white),
                onTap: _openPlaylists,
              ),
            if (_settings.libraryTools)
              ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Listening recap'), style: TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Plays, top artists and the last 14 days'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.insights_rounded, size: 18, color: Colors.white),
              onTap: _openRecap,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Storage & cache'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Manage cached lyrics and library data'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.cleaning_services_outlined, size: 18, color: Colors.white),
              onTap: _manageCaches,
            ),
            if (!Platform.isAndroid)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(_t('Music folders'), style: const TextStyle(fontSize: 13)),
                subtitle: Text(
                  _t('Folders scanned for local music'),
                  style: const TextStyle(fontSize: 11, color: Colors.white),
                ),
                trailing: const Icon(Icons.folder_open_rounded, size: 18, color: Colors.white),
                onTap: _manageLibraryFolders,
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _loadLibrary(force: true),
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(_t('Rescan')),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                ),
                OutlinedButton.icon(
                  onPressed: () => _exportM3u(),
                  icon: const Icon(Icons.playlist_add_check_rounded, size: 17),
                  label: Text(_t('Export M3U')),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                ),
                if (_settings.libraryTools)
                  OutlinedButton.icon(
                    onPressed: _importM3u,
                    icon: const Icon(Icons.playlist_add_rounded, size: 17),
                    label: Text(_t('Import M3U')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                OutlinedButton.icon(
                  onPressed: _favorites.isEmpty
                      ? null
                      : () => _updateSettings(_settings.copyWith(favorites: <String>{})),
                  icon: const Icon(Icons.favorite_border, size: 17),
                  label: Text(_t('Clear favorites')),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.radio_rounded, _t('INTERNET RADIO'), '${_streams.length}'),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final preset in _radioPresets.entries)
                  ActionChip(
                    avatar: const Icon(Icons.play_arrow_rounded, size: 15),
                    label: Text(preset.key),
                    onPressed: () => _playStream({'name': preset.key, 'url': preset.value}),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (_streams.isEmpty)
              Text(
                _t('Add a stream URL to play online radio.'),
                style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
              ),
            for (var i = 0; i < _streams.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(Icons.radio, size: 18, color: accent),
                title: Text(_streams[i]['name']!, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(_streams[i]['url']!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                onTap: () => _playStream(_streams[i]),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded, size: 16),
                  onPressed: () => _saveStreams([..._streams]..removeAt(i)),
                ),
              ),
            TextButton.icon(
              onPressed: _addStreamDialog,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(_t('Add station')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.picture_in_picture_alt_rounded,
              _t('MUSIC ISLAND'),
              _islandSettings.enabled ? _t('On') : _t('Off'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Floating music island'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Floating player over other apps while music plays'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _islandSettings.enabled,
              onChanged: _setIslandEnabled,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.tune_rounded, size: 18, color: Colors.white),
              title: Text(_t('Customize island'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _islandSettings.activeTheme.isEmpty
                    ? _t('Colors, size, position and animations')
                    : _islandSettings.activeTheme,
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, size: 18, color: Colors.white),
              onTap: _openIslandStudio,
            ),
            Text(
              _t('The island is a view layer over the same playback session; it never creates a second player.'),
              style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(
              Icons.speed_rounded,
              _t('PERFORMANCE'),
              _t(const ['Battery saver', 'Balanced', 'Visual'][_settings.performanceProfile]),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var i = 0; i < 3; i++)
                  ChoiceChip(
                    label: Text(
                      _t(const ['Battery saver', 'Balanced', 'Visual'][i]),
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: _settings.performanceProfile == i,
                    onSelected: (_) =>
                        _updateSettings(_settings.copyWith(performanceProfile: i)),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Adaptive performance'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Falls back to battery saver on system power save or low battery'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.adaptivePerformance,
              onChanged: (v) => _updateSettings(_settings.copyWith(adaptivePerformance: v)),
            ),
            Text(
              _t('Battery saver slows UI polling and stops spectrum analysis; audio quality is unchanged.'),
              style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.play_circle_outline, _t('PLAYBACK'), 'MEDIA3'),
            _SettingRow(
              icon: Icons.notifications_active_outlined,
              title: _t('Background playback'),
              subtitle: _t('Media3 session keeps playing when the app is in the background; the queue is restored after a restart.'),
            ),
            _SettingRow(
              icon: Icons.open_in_new_rounded,
              title: _t('Fast open'),
              subtitle: _t('Library is cached for instant startup. Tap an audio file anywhere to open it here.'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Auto play on headset connect'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Starts music when Bluetooth or wired headphones connect'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.headsetAutoPlay,
              onChanged: (v) => _updateSettings(_settings.copyWith(headsetAutoPlay: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Start on boot'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Resume the last queue when the device boots'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.startOnBoot,
              onChanged: (v) => _updateSettings(_settings.copyWith(startOnBoot: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Haptic bass'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Vibration follows the bass line'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.hapticBass,
              onChanged: (v) => _updateSettings(_settings.copyWith(hapticBass: v)),
            ),
            Text(_t('LOCK SCREEN APPEARANCE'), style: const TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(_t('A Music Original')),
                  selected: _settings.lockScreenStyle == 0,
                  selectedColor: accent.withValues(alpha: .22),
                  onSelected: (_) => _updateSettings(_settings.copyWith(lockScreenStyle: 0)),
                ),
                ChoiceChip(
                  label: Text(_t('iOS Inspired')),
                  selected: _settings.lockScreenStyle == 1,
                  selectedColor: accent.withValues(alpha: .22),
                  onSelected: (_) => _updateSettings(_settings.copyWith(lockScreenStyle: 1)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _t('Appearance applies inside A Music. Android lock-screen controls depend on system MediaSession support.'),
              style: const TextStyle(fontSize: 11, color: Colors.white54),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Lock screen controls'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Show supported playback controls through Android media notification and lock screen'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.lockScreenControls,
              onChanged: (v) => _updateSettings(_settings.copyWith(lockScreenControls: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Touch haptics'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(_t('Subtle feedback for player controls'), style: const TextStyle(fontSize: 11, color: Colors.white)),
              value: _settings.touchHaptics,
              onChanged: (v) => _updateSettings(_settings.copyWith(touchHaptics: v)),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_t('Animations'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Reduce motion for a lighter feel'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: DropdownButton<int>(
                value: _settings.animationMode.clamp(0, 2),
                dropdownColor: _panelHigh,
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(value: 0, child: Text(_t('Full'), style: const TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 1, child: Text(_t('Reduced'), style: const TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 2, child: Text(_t('Off'), style: const TextStyle(fontSize: 12))),
                ],
                onChanged: (v) {
                  if (v != null) _updateSettings(_settings.copyWith(animationMode: v));
                },
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.wifi_tethering_rounded, size: 18, color: Colors.white),
              title: Text(_t('Wi-Fi remote'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                '${_state['remoteUrl'] ?? _t('Starts with the app on the same Wi-Fi')}',
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: _state['remoteUrl'] == null
                  ? null
                  : IconButton(
                      tooltip: _t('Copy'),
                      onPressed: () => Clipboard.setData(
                        ClipboardData(text: '${_state['remoteUrl']}'),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white),
                    ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.battery_saver_outlined, size: 18, color: Colors.white),
              title: Text(_t('Battery optimization'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _settings.ignoringBatteryOptimizations
                    ? _t('Exempt: Android is not restricting background playback')
                    : _t('Optimized: Android may pause playback in the background'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: TextButton(
                onPressed: () async {
                  try {
                    await _settingsChannel.invokeMethod('requestBatteryExemption');
                  } catch (_) {}
                },
                child: Text(_t('Exempt')),
              ),
            ),
            _SettingRow(
              icon: Icons.bedtime_outlined,
              title: _t('Sleep timer'),
              subtitle: _t('Set it from the Playing tab: 5-60 min or end of track, with a 10 s fade.'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.battery_charging_full_rounded, _t('BATTERY & BACKGROUND'), ''),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.notifications_active_outlined, size: 18, color: Colors.white),
              title: Text(_t('Playback notifications'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _settings.notificationsEnabled
                    ? _t('Allowed: lock-screen and notification controls are visible')
                    : _t('Blocked: allow notifications to control playback from the shade'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: TextButton(
                onPressed: () async {
                  try {
                    await _settingsChannel.invokeMethod('openNotificationSettings');
                  } catch (_) {}
                },
                child: Text(_t('Open')),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.picture_in_picture_alt_outlined, size: 18, color: Colors.white),
              title: Text(_t('Floating controls (overlay)'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _settings.overlayPermission
                    ? _t('Allowed: the floating music island can be shown')
                    : _t('Not allowed: enable it only if you want floating controls'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: TextButton(
                onPressed: () async {
                  try {
                    await _settingsChannel.invokeMethod('openOverlaySettings');
                  } catch (_) {}
                },
                child: Text(_t('Open')),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.graphic_eq_rounded, size: 18, color: Colors.white),
              title: Text(_t('Media service'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _state['isReady'] == true || _state['hasQueue'] == true
                    ? _t('Active: playback can continue in the background')
                    : _t('Idle: start a song to keep the session in the background'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _t('On Xiaomi/Redmi (MIUI/HyperOS): enable Autostart and set Battery saver to "No restrictions" for A.'),
              style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
            ),
            TextButton.icon(
              onPressed: () async {
                try {
                  await _settingsChannel.invokeMethod('openBatterySettings');
                } catch (_) {}
              },
              icon: const Icon(Icons.settings_rounded, size: 16),
              label: Text(_t('Open battery settings')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.lyrics_outlined, _t('LYRICS'), '${_tracks.length}'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Auto-download lyrics'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('For newly added tracks only, in the background'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.autoLyrics,
              onChanged: (v) => _updateSettings(_settings.copyWith(autoLyrics: v)),
            ),
            if (_downloadingAllLyrics) ...[
              LinearProgressIndicator(
                value: _lyricsTotal > 0 ? _lyricsDone / _lyricsTotal : null,
                minHeight: 4,
                color: accent,
                backgroundColor: Colors.white10,
              ),
              Row(
                children: [
                  Text('$_lyricsDone / $_lyricsTotal', style: const TextStyle(fontSize: 11)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => setState(() => _lyricsCancel = true),
                    child: Text(_t('Cancel')),
                  ),
                ],
              ),
            ] else
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: () => _downloadAllLyrics(),
                  icon: const Icon(Icons.cloud_download_outlined, size: 16),
                  label: Text(_t('Download all lyrics')),
                ),
              ),
            Text(
              _t('Lyrics are fetched from the internet, saved on the device and work offline afterwards.'),
              style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.system_update_alt_rounded, _t('UPDATES'), 'v$_appVersion'),
            Text(
              '${_t('Current version')}: v$_appVersion',
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
            if (_availableUpdate != null)
              Text(
                '${_t('Latest version')}: v${_availableUpdate!['latest']}',
                style: TextStyle(fontSize: 12, color: accent),
              ),
            if ('${_updateState['status'] ?? ''}' == 'downloading')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(
                  value: ((_updateState['progress'] as num?)?.toInt() ?? 0) > 0
                      ? ((_updateState['progress'] as num).toInt() / 100)
                      : null,
                  minHeight: 4,
                  color: accent,
                  backgroundColor: Colors.white10,
                ),
              ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: _showUpdateCheck,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(_t('Check for updates')),
                ),
                if (_availableUpdate != null)
                  if ('${_updateState['status'] ?? ''}' == 'ready')
                    FilledButton.icon(
                      onPressed: _installUpdate,
                      icon: const Icon(Icons.install_mobile_rounded, size: 16),
                      label: Text(_t('Install')),
                    )
                  else
                    FilledButton.icon(
                      onPressed: '${_updateState['status'] ?? ''}' == 'downloading'
                          ? null
                          : _downloadUpdate,
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: Text(_t('Download')),
                    ),
              ],
            ),
            Text(
              _t('Updates download inside the app and open the system installer; Android asks for your confirmation.'),
              style: const TextStyle(fontSize: 11, color: Colors.white, height: 1.4),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.download_for_offline_outlined, _t('UPDATES · AUTOMATION'), ''),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Auto-download updates'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Downloads a new version as soon as it is found'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.autoDownloadUpdates,
              onChanged: (v) => _updateSettings(_settings.copyWith(autoDownloadUpdates: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_t('Auto-install updates'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Restarts the app to apply a downloaded update'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              value: _settings.autoInstallUpdates,
              onChanged: (v) => _updateSettings(_settings.copyWith(autoInstallUpdates: v)),
            ),
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 15, color: _settings.accent),
                const SizedBox(width: 6),
                Text(
                  '${_t('Last check')}: ${_lastCheckLabel()}',
                  style: const TextStyle(fontSize: 11, color: Colors.white),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _silentUpdateCheck,
                  child: Text(_t('Check now')),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _card(
          children: [
            _cardHeader(Icons.info_outline, _t('ABOUT'), 'v$_appVersion'),
            Text(
              'A · offline music player with native Media3 playback and real-time DSP.',
              style: TextStyle(height: 1.4, color: Colors.white, fontSize: 12),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.system_update_alt_rounded, size: 18, color: Colors.white),
              title: Text(_t('Check updates'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                'v$_appVersion · ${_t('Latest release on GitHub')}',
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.open_in_new_rounded, size: 15, color: Colors.white),
              onTap: _showUpdateCheck,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.bug_report_outlined, size: 18, color: Colors.white),
              title: Text(_t('Crash log'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Read or clear the last recorded crash'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, size: 15, color: Colors.white),
              onTap: _showCrashLog,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.insights_outlined, size: 18, color: Colors.white),
              title: Text(_t('Diagnostics'), style: const TextStyle(fontSize: 13)),
              subtitle: Text(
                _t('Playback and app events for debugging'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, size: 15, color: Colors.white),
              onTap: _showDiagnostics,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await _settingsChannel.invokeMethod('openUrl', _repoUrl);
                      } catch (_) {}
                    },
                    icon: const Icon(Icons.code_rounded, size: 17),
                    label: Text(_t('GitHub')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        await _settingsChannel.invokeMethod(
                          'shareText',
                          jsonEncode(_settings.toMap()),
                        );
                      } catch (_) {}
                    },
                    icon: const Icon(Icons.share_rounded, size: 17),
                    label: Text(_t('Share')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _exportBackup,
                    icon: const Icon(Icons.backup_outlined, size: 17),
                    label: Text(_t('Backup')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _importBackup,
                    icon: const Icon(Icons.restore_rounded, size: 17),
                    label: Text(_t('Restore')),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: const Color(0xFF2A0B0A),
                  child: ClipOval(
                     child: Image.asset(
                       'assets/brand/a_launcher.png',
                       width: 28,
                       height: 28,
                       fit: BoxFit.cover,
                     ),
                   ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_t('Developer'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                      const Text('AhmedFathy', style: TextStyle(fontSize: 11, color: Colors.white)),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await _settingsChannel.invokeMethod('openUrl', _instagramUrl);
                    } catch (_) {}
                  },
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: const Text('Instagram'),
                  style: TextButton.styleFrom(foregroundColor: accent),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Package com.a.musicplayer · signed with the same release key across updates.',
              style: TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
            ),
          ],
        ),
      ],
    );
  }

  // -- mini player & helpers ----------------------------------------------

  Widget _island(Track t, bool playing) {
    final accent = _settings.accent;
    final animOff = _settings.animationMode == 2;
    final animReduced = _settings.animationMode == 1;
    final dur = animOff ? Duration.zero : Duration(milliseconds: animReduced ? 180 : 320);
    final rawDuration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    final duration = rawDuration > 0 ? rawDuration : t.durationMs;
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final progress = duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;
    final title = t.title.trim().isEmpty ? _t('Unknown track') : t.title;
    final artist = t.artist.trim().isEmpty ? _t('Unknown artist') : t.artist;
    final favorite = _favorites.contains(t.id);
    void haptic() {
      if (_settings.touchHaptics) HapticFeedback.selectionClick();
    }

    Widget compact() {
      return Row(
        key: const ValueKey('island_compact'),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 42,
              height: 42,
              child: _Artwork(albumId: t.albumId, size: 42, active: true, art: _albumArt),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _MiniBars(playing: playing, color: accent),
          const SizedBox(width: 4),
          IconButton(
            tooltip: playing ? _t('Pause') : _t('Play'),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
            visualDensity: VisualDensity.compact,
            onPressed: () { haptic(); _control('togglePlay'); },
            icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 24, color: accent),
          ),
        ],
      );
    }

    Widget expanded() {
      return Column(
        key: const ValueKey('island_expanded'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(_t('MUSIC ISLAND'), style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.6)),
              const Spacer(),
              IconButton(
                tooltip: _t('Queue'),
                onPressed: () { haptic(); _openQueue(); },
                icon: const Icon(Icons.queue_music_rounded, size: 20),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
              IconButton(
                tooltip: _t('Collapse'),
                onPressed: () { haptic(); setState(() => _islandExpanded = false); },
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () { haptic(); setState(() { _islandExpanded = false; _tab = 1; }); },
            borderRadius: BorderRadius.circular(16),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 72,
                    height: 72,
                    child: _Artwork(albumId: t.albumId, size: 72, active: true, art: _albumArt),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.2)),
                      const SizedBox(height: 4),
                      Text(artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                      if (t.album.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(t.album, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Colors.white54)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: duration > 0 ? progress : null,
              minHeight: 4,
              color: accent,
              backgroundColor: Colors.white.withValues(alpha: .10),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(_time(position), style: const TextStyle(fontSize: 11, color: Colors.white70)),
              const Spacer(),
              Text(_time(duration), style: const TextStyle(fontSize: 11, color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: favorite ? _t('Remove favorite') : _t('Favorite'),
                onPressed: () { haptic(); _toggleFavorite(t); },
                icon: Icon(favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: favorite ? accent : Colors.white70),
              ),
              IconButton(
                tooltip: _t('Previous'),
                onPressed: () { haptic(); _control('previous'); },
                icon: const Icon(Icons.skip_previous_rounded, size: 30),
              ),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .18),
                  shape: BoxShape.circle,
                  border: Border.all(color: accent.withValues(alpha: .28)),
                ),
                child: IconButton(
                  tooltip: playing ? _t('Pause') : _t('Play'),
                  onPressed: () { haptic(); _control('togglePlay'); },
                  icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: accent),
                  iconSize: 28,
                ),
              ),
              IconButton(
                tooltip: _t('Next'),
                onPressed: () { haptic(); _control('next'); },
                icon: const Icon(Icons.skip_next_rounded, size: 30),
              ),
              IconButton(
                tooltip: _t('Now playing'),
                onPressed: () { haptic(); setState(() { _islandExpanded = false; _tab = 1; }); },
                icon: const Icon(Icons.open_in_full_rounded, size: 20),
              ),
            ],
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Semantics(
        container: true,
        label: _t('Music Island'),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _islandPressed = true),
          onTapCancel: () => setState(() => _islandPressed = false),
          onTap: () {
            setState(() {
              _islandPressed = false;
              if (_islandExpanded) {
                _islandExpanded = false;
              } else {
                _islandExpanded = true;
              }
            });
            haptic();
          },
          onVerticalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -250 && !_islandExpanded) {
              haptic();
              setState(() => _islandExpanded = true);
            } else if (v > 250 && _islandExpanded) {
              haptic();
              setState(() => _islandExpanded = false);
            }
          },
          child: AnimatedScale(
            scale: _islandPressed ? 0.985 : 1,
            duration: animOff ? Duration.zero : const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            child: AnimatedContainer(
              duration: dur,
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.fromLTRB(12, _islandExpanded ? 10 : 8, 12, _islandExpanded ? 12 : 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .92),
                borderRadius: BorderRadius.circular(_islandExpanded ? 28 : 24),
                border: Border.all(color: accent.withValues(alpha: .45), width: 1.1),
                boxShadow: [
                  BoxShadow(color: accent.withValues(alpha: .16), blurRadius: 18, spreadRadius: 1),
                  BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: 16, offset: const Offset(0, 8)),
                ],
              ),
              child: AnimatedSwitcher(
                duration: dur,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: _islandExpanded ? expanded() : compact(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniPlayer(Track t, bool playing) {
    final accent = _settings.accent;
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final rawDuration = (_state['durationMs'] as num?)?.toInt() ?? 0;
    final duration = rawDuration > 0 ? rawDuration : t.durationMs;
    final progress = duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;
    final animOff = _settings.animationMode == 2;
    final animReduced = _settings.animationMode == 1;
    final dur = animOff ? Duration.zero : Duration(milliseconds: animReduced ? 140 : 220);
    final title = t.title.trim().isEmpty ? _t('Unknown track') : t.title;
    final artist = t.artist.trim().isEmpty ? _t('Unknown artist') : t.artist;
    void haptic() {
      if (_settings.touchHaptics) HapticFeedback.selectionClick();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Material(
        color: _panelHigh.withValues(alpha: .96),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: .08)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .22),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: _t('Open Now Playing'),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            haptic();
                            setState(() => _tab = 1);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: _Artwork(albumId: t.albumId, size: 48, active: true, art: _albumArt),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedSwitcher(
                                        duration: dur,
                                        child: Text(
                                          title,
                                          key: ValueKey('mt_${t.id}_$title'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.2),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        artist,
                                        key: ValueKey('ma_${t.id}_$artist'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12, color: Colors.white70, height: 1.2),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    IconButton(
                      tooltip: _t('Previous'),
                      onPressed: () { haptic(); _control('previous'); },
                      icon: const Icon(Icons.skip_previous_rounded),
                      iconSize: 24,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    ),
                    const SizedBox(width: 2),
                    Semantics(
                      button: true,
                      label: playing ? _t('Pause') : _t('Play'),
                      child: AnimatedContainer(
                        duration: dur,
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: .18),
                          shape: BoxShape.circle,
                          border: Border.all(color: accent.withValues(alpha: .28)),
                        ),
                        child: IconButton(
                          tooltip: playing ? _t('Pause') : _t('Play'),
                          onPressed: () { haptic(); _control('togglePlay'); },
                          icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                          iconSize: 24,
                          color: accent,
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    IconButton(
                      tooltip: _t('Next'),
                      onPressed: () { haptic(); _control('next'); },
                      icon: const Icon(Icons.skip_next_rounded),
                      iconSize: 24,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: Semantics(
                  label: _t('Playback progress'),
                  value: duration > 0 ? '${(progress * 100).round()}%' : _t('Unknown duration'),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: duration > 0 ? progress : (playing ? null : 0.0),
                      minHeight: 3,
                      color: accent,
                      backgroundColor: Colors.white.withValues(alpha: .10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _empty(String message, IconData icon, {Widget? action}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .06),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .08)),
            ),
            child: Icon(icon, size: 34, color: Colors.white70),
          ),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.5, fontSize: 14),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action,
          ],
        ],
      ),
    ),
  );
}
