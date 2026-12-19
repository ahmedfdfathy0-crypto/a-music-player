import 'dart:async';

// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _accent = Color(0xFFE10600);
const _panel = Color(0xFF111111);
const _channel = MethodChannel('com.a.musicplayer/player');
const _dspChannel = MethodChannel('com.a.musicplayer/dsp');

void main() => runApp(const AMusicApp());

class AMusicApp extends StatelessWidget {
  const AMusicApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'A',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.black,
      colorScheme: const ColorScheme.dark(primary: _accent, surface: _panel),
      fontFamily: 'sans-serif',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.black,
        elevation: 0,
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: _accent,
        thumbColor: _accent,
      ),
    ),
    home: const PlayerHome(),
  );
}

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.uri,
    required this.durationMs,
    this.album = '',
    this.mimeType = '',
    this.bitrateBps = 0,
  });
  final String id, title, artist, uri, album;
  final int durationMs, bitrateBps;
  final String mimeType;
  factory Track.fromMap(Map<dynamic, dynamic> m) => Track(
    id: '${m['id'] ?? m['uri']}',
    title: '${m['title'] ?? 'Unknown track'}',
    artist: '${m['artist'] ?? 'Unknown artist'}',
    uri: '${m['uri'] ?? ''}',
    durationMs: (m['durationMs'] as num?)?.toInt() ?? 0,
    album: '${m['album'] ?? ''}',
    mimeType: '${m['mimeType'] ?? ''}',
    bitrateBps: (m['bitrateBps'] as num?)?.toInt() ?? 0,
  );

  String get qualityLabel {
    final mime = mimeType.toLowerCase();
    final path = uri.toLowerCase().split('?').first;
    final format = mime.contains('mpeg') || path.endsWith('.mp3')
        ? 'MP3'
        : mime.contains('/')
        ? mime.split('/').last.toUpperCase()
        : '';
    if (format.isEmpty) return '';
    if (bitrateBps <= 0) return format;
    final kbps = bitrateBps >= 10000 ? (bitrateBps / 1000).round() : bitrateBps;
    return '$format · $kbps kbps';
  }
}

class PlayerHome extends StatefulWidget {
  const PlayerHome({super.key});
  @override
  State<PlayerHome> createState() => _PlayerHomeState();
}

class _PlayerHomeState extends State<PlayerHome> {
  final _search = TextEditingController();
  List<Track> _tracks = [];
  Map<dynamic, dynamic> _state = {};
  int _tab = 0;
  bool _loading = true;
  String? _error;
  Timer? _ticker;
  Map<String, dynamic> _dsp = {
    'processed': false,
    'mode': 'airpods',
    'bassTier': 0,
    'clarity': 0.35,
    'spatial': false,
    'speed': 1.0,
    'lockPitch': true,
  };

  @override
  void initState() {
    super.initState();
    _refreshLibrary();
    _refreshState();
    _refreshDsp();
    _ticker = Timer.periodic(
      const Duration(milliseconds: 700),
      (_) => _refreshState(),
    );
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refreshLibrary() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows =
          await _channel.invokeMethod<List<dynamic>>('getTracks') ?? [];
      if (!mounted) return;
      setState(() {
        _tracks = rows.map((e) => Track.fromMap(e as Map)).toList();
        _loading = false;
      });
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message ?? 'Could not scan audio files.';
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Native audio module is not ready.';
        });
      }
    }
  }

  Future<void> _refreshState() async {
    try {
      final s = await _channel.invokeMapMethod<dynamic, dynamic>('getState');
      if (mounted && s != null) setState(() => _state = s);
    } catch (_) {}
  }

  Future<void> _refreshDsp() async {
    try {
      final values = await _dspChannel.invokeMapMethod<String, dynamic>(
        'getDspState',
      );
      if (mounted && values != null) setState(() => _dsp = values);
    } catch (_) {}
  }

  Future<void> _setDsp(Map<String, dynamic> changes) async {
    final next = Map<String, dynamic>.from(_dsp)..addAll(changes);
    setState(() => _dsp = next);
    try {
      final values = await _dspChannel.invokeMapMethod<String, dynamic>(
        'setDsp',
        next,
      );
      if (mounted && values != null) setState(() => _dsp = values);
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

  Future<void> _play(Track track) async {
    final i = _tracks.indexOf(track);
    await _channel.invokeMethod('playQueue', {
      'tracks': _tracks
          .map(
            (t) => {
              'id': t.id,
              'title': t.title,
              'artist': t.artist,
              'uri': t.uri,
              'durationMs': t.durationMs,
              'album': t.album,
            },
          )
          .toList(),
      'index': i < 0 ? 0 : i,
    });
    await _refreshState();
  }

  Future<void> _control(String method, [dynamic args]) async {
    try {
      await _channel.invokeMethod(method, args);
      await _refreshState();
    } catch (_) {}
  }

  Future<void> _setSleepTimer(int minutes, {bool endOfTrack = false}) async {
    try {
      await _channel.invokeMethod('setSleepTimer', {
        'minutes': minutes,
        'endOfTrack': endOfTrack,
      });
      await _refreshState();
    } catch (_) {}
  }

  String _time(int milliseconds) {
    final d = Duration(milliseconds: milliseconds.clamp(0, 1 << 31).toInt());
    return '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  }

  Track? get _current {
    final id = '${_state['trackId'] ?? ''}';
    for (final t in _tracks) {
      if (t.id == id) return t;
    }
    return null;
  }

  List<Track> get _filtered {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _tracks;
    return _tracks
        .where(
          (t) =>
              t.title.toLowerCase().contains(q) ||
              t.artist.toLowerCase().contains(q) ||
              t.album.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final playing = _state['isPlaying'] == true;
    final current = _current;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            const _Logo(size: 34),
            const SizedBox(width: 11),
            const Text(
              'A',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
                fontSize: 20,
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: _refreshLibrary,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Rescan library',
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  _libraryView(),
                  _nowPlayingView(current, playing),
                  _soundView(),
                ],
              ),
            ),
            if (current != null) _miniPlayer(current, playing),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        height: 66,
        backgroundColor: Colors.black,
        indicatorColor: _accent.withValues(alpha: .16),
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 2) _refreshDsp();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            selectedIcon: Icon(Icons.library_music),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.album_outlined),
            selectedIcon: Icon(Icons.album),
            label: 'Playing',
          ),
          NavigationDestination(
            icon: Icon(Icons.graphic_eq_outlined),
            selectedIcon: Icon(Icons.graphic_eq),
            label: 'Sound',
          ),
        ],
      ),
    );
  }

  Widget _libraryView() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 2),
        child: Text(
          'YOUR MUSIC',
          style: TextStyle(
            color: Colors.white54,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search, color: Colors.white54),
            hintText: 'Search tracks, artists, albums',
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
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: Row(
          children: [
            Text(
              '${_tracks.length} tracks',
              style: const TextStyle(color: Colors.white60, fontSize: 13),
            ),
            const Spacer(),
            const Icon(
              Icons.folder_open_outlined,
              size: 15,
              color: Colors.white38,
            ),
            const SizedBox(width: 6),
            const Text(
              'On this device',
              style: TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _accent))
            : _error != null
            ? _empty(_error!, Icons.error_outline)
            : _filtered.isEmpty
            ? _empty(
                _tracks.isEmpty
                    ? 'No music found on this device. Add audio files and refresh.'
                    : 'No matching tracks.',
                Icons.music_off_outlined,
              )
            : RefreshIndicator(
                color: _accent,
                backgroundColor: _panel,
                onRefresh: _refreshLibrary,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                  itemCount: _filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 4),
                  itemBuilder: (_, i) {
                    final t = _filtered[i];
                    final active = t.id == '${_state['trackId'] ?? ''}';
                    return ListTile(
                      onTap: () => _play(t),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      tileColor: active
                          ? const Color(0xFF1A0B0A)
                          : Colors.transparent,
                      leading: _Art(active: active),
                      title: Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: active ? _accent : Colors.white,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                          if (t.qualityLabel.isNotEmpty)
                            Text(
                              t.qualityLabel,
                              maxLines: 1,
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 10,
                              ),
                            ),
                        ],
                      ),
                      trailing: Text(
                        _time(t.durationMs),
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                    );
                  },
                ),
              ),
      ),
    ],
  );

  Widget _nowPlayingView(Track? current, bool playing) {
    if (current == null) {
      return _empty(
        'Choose a track from your library to start listening.',
        Icons.headphones_rounded,
      );
    }
    final duration =
        (_state['durationMs'] as num?)?.toInt() ?? current.durationMs;
    final position = (_state['positionMs'] as num?)?.toInt() ?? 0;
    final shuffleEnabled = _state['shuffleEnabled'] == true;
    final repeatMode = (_state['repeatMode'] as num?)?.toInt() ?? 0;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'NOW PLAYING',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            height: 270,
            width: 270,
            decoration: BoxDecoration(
              color: _panel,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white10),
            ),
            child: const Center(child: _Logo(size: 116)),
          ),
          const SizedBox(height: 30),
          Text(
            current.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            current.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white60, fontSize: 15),
          ),
          if (current.qualityLabel.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              current.qualityLabel,
              style: const TextStyle(color: Colors.white38, fontSize: 12),
            ),
          ],
          const SizedBox(height: 18),
          Slider(
            value: duration > 0 ? position.clamp(0, duration).toDouble() : 0,
            min: 0,
            max: duration > 0 ? duration.toDouble() : 1,
            onChanged: (v) => _control('seekTo', v.toInt()),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Text(
                  _time(position),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const Spacer(),
                Text(
                  _time(duration),
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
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
                    const Expanded(
                      child: Text(
                        'QUICK BASS',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 10,
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      const [
                        'Off',
                        'Soft',
                        'Punch',
                        'Heavy',
                        'Club',
                      ][(_dsp['bassTier'] as num?)?.toInt().clamp(0, 4) ?? 0],
                      style: const TextStyle(
                        color: _accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 0,
                  children: List.generate(
                    5,
                    (i) => ChoiceChip(
                      label: Text(
                        const ['Off', 'Soft', 'Punch', 'Heavy', 'Club'][i],
                      ),
                      selected: ((_dsp['bassTier'] as num?)?.toInt() ?? 0) == i,
                      selectedColor: const Color(0xFF35100E),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => _setDsp({'bassTier': i}),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _sleepTimerPanel(),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: shuffleEnabled ? 'Shuffle on' : 'Shuffle off',
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('toggleShuffle'),
                icon: Icon(
                  Icons.shuffle_rounded,
                  color: shuffleEnabled ? _accent : Colors.white60,
                ),
              ),
              IconButton(
                tooltip: 'Previous',
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('previous'),
                icon: const Icon(Icons.skip_previous_rounded),
                iconSize: 34,
              ),
              Container(
                decoration: const BoxDecoration(
                  color: _accent,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  tooltip: playing ? 'Pause' : 'Play',
                  onPressed: () => _control('togglePlay'),
                  icon: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  iconSize: 34,
                  color: Colors.white,
                ),
              ),
              IconButton(
                tooltip: 'Next',
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('next'),
                icon: const Icon(Icons.skip_next_rounded),
                iconSize: 34,
              ),
              IconButton(
                tooltip: repeatMode == 1
                    ? 'Repeat one'
                    : repeatMode == 2
                    ? 'Repeat all'
                    : 'Repeat off',
                visualDensity: VisualDensity.compact,
                onPressed: () => _control('cycleRepeat'),
                icon: Icon(
                  repeatMode == 1
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  color: repeatMode == 0 ? Colors.white60 : _accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sleepTimerPanel() {
    final active = _state['sleepActive'] == true;
    final endOfTrack = _state['sleepEndsAtTrackEnd'] == true;
    final minutes = (_state['sleepMinutes'] as num?)?.toInt() ?? 0;
    final remaining = (_state['sleepRemainingMs'] as num?)?.toInt() ?? -1;
    final String status;
    if (!active) {
      status = 'Off';
    } else if (endOfTrack) {
      status = remaining >= 0
          ? 'Ends with track · ${_time(remaining)} left'
          : 'Ends with track';
    } else {
      status = remaining >= 0 ? '${_time(remaining)} left' : 'On';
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
              const Icon(
                Icons.bedtime_outlined,
                size: 16,
                color: Colors.white54,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'SLEEP TIMER',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  color: active ? _accent : Colors.white54,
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
                label: const Text('Off'),
                selected: !active,
                selectedColor: const Color(0xFF35100E),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setSleepTimer(0),
              ),
              for (final m in options)
                ChoiceChip(
                  label: Text('$m min'),
                  selected: active && !endOfTrack && minutes == m,
                  selectedColor: const Color(0xFF35100E),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _setSleepTimer(m),
                ),
              ChoiceChip(
                label: const Text('End of track'),
                selected: active && endOfTrack,
                selectedColor: const Color(0xFF35100E),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => _setSleepTimer(0, endOfTrack: true),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Fades out over the last 10 seconds, then pauses.',
            style: TextStyle(color: Colors.white38, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _miniPlayer(Track t, bool playing) => InkWell(
    onTap: () => setState(() => _tab = 1),
    child: Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 7),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          _Art(active: true, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  t.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.white54),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _control('togglePlay'),
            icon: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
            ),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    ),
  );

  Widget _soundView() {
    final processed = _dsp['processed'] == true;
    final mode = '${_dsp['mode'] ?? 'airpods'}';
    final bassTier = (_dsp['bassTier'] as num?)?.toInt().clamp(0, 4) ?? 0;
    final clarity = ((_dsp['clarity'] as num?)?.toDouble() ?? 0.35)
        .clamp(0.0, 1.0)
        .toDouble();
    final spatial = _dsp['spatial'] == true;
    final speed = (_dsp['speed'] as num?)?.toDouble().clamp(0.75, 1.25) ?? 1.0;
    final lockPitch = _dsp['lockPitch'] != false;
    const bassNames = ['Off', 'Soft', 'Punch', 'Heavy', 'Club'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const Text(
          'SOUND STUDIO',
          style: TextStyle(
            fontSize: 11,
            color: Colors.white54,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 14),
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.graphic_eq_rounded,
                    color: _accent,
                    size: 25,
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Text(
                      'Live DSP · A/B',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    processed ? 'B · ON' : 'A · RAW',
                    style: TextStyle(
                      color: processed ? _accent : Colors.white54,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Switch(
                    value: processed,
                    activeThumbColor: _accent,
                    onChanged: (v) => _setDsp({'processed': v}),
                  ),
                ],
              ),
              Text(
                'A bypasses effects; B crossfades to native PCM processing.',
                style: TextStyle(
                  height: 1.4,
                  color: Colors.white60,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'OUTPUT PROFILE',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('AirPods · 8D'),
                    selected: mode == 'airpods',
                    selectedColor: const Color(0xFF35100E),
                    onSelected: (_) => _setDsp({'mode': 'airpods'}),
                  ),
                  ChoiceChip(
                    label: const Text('Speakers · Sub'),
                    selected: mode == 'speaker',
                    selectedColor: const Color(0xFF35100E),
                    onSelected: (_) =>
                        _setDsp({'mode': 'speaker', 'spatial': false}),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Spatial orbit',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: const Text(
                  'Slow stereo pan + micro-delay + room reflections',
                  style: TextStyle(fontSize: 11, color: Colors.white54),
                ),
                value: spatial && mode != 'speaker',
                activeThumbColor: _accent,
                onChanged: mode == 'speaker'
                    ? null
                    : (v) => _setDsp({'spatial': v}),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'BASS ENGINE',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 10,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    bassNames[bassTier],
                    style: const TextStyle(
                      color: _accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 7,
                runSpacing: 0,
                children: List.generate(
                  5,
                  (i) => ChoiceChip(
                    label: Text(bassNames[i]),
                    selected: bassTier == i,
                    selectedColor: const Color(0xFF35100E),
                    onSelected: (_) => _setDsp({'bassTier': i}),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Clarity · vocal presence / mud reduction',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  Text(
                    '${(clarity * 100).round()}%',
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                ],
              ),
              Slider(
                value: clarity,
                min: 0,
                max: 1,
                onChanged: (v) => _setDsp({'clarity': v}),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'PLAYBACK SPEED',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white54,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${speed.toStringAsFixed(2)}×',
                    style: const TextStyle(
                      color: _accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Slider(
                value: speed,
                min: 0.75,
                max: 1.25,
                onChanged: (v) => _setPlayback({'speed': v}),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lock pitch', style: TextStyle(fontSize: 13)),
                subtitle: const Text(
                  'Preserve pitch while changing speed',
                  style: TextStyle(fontSize: 11, color: Colors.white54),
                ),
                value: lockPitch,
                activeThumbColor: _accent,
                onChanged: (v) => _setPlayback({'lockPitch': v}),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _featureRow(
          Icons.bluetooth_audio_rounded,
          'Device routing',
          'Android controls connected devices; this profile changes DSP only.',
        ),
        _featureRow(
          Icons.notifications_active_outlined,
          'Background controls',
          'Media3 session and Android media notification.',
        ),
        _featureRow(
          Icons.bedtime_outlined,
          'Sleep timer',
          _state['sleepActive'] == true
              ? (_state['sleepEndsAtTrackEnd'] == true
                    ? 'On · ends with the current track (set it from Playing).'
                    : 'On · set it from the Playing tab.')
              : 'Off · set it from the Playing tab.',
        ),
        _featureRow(
          Icons.cut_rounded,
          'Editing and export',
          'Not implemented in this build.',
        ),
      ],
    );
  }

  Widget _featureRow(IconData icon, String title, String sub) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Icon(icon, size: 20, color: Colors.white70),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                sub,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _empty(String message, IconData icon) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 46, color: Colors.white24),
          const SizedBox(height: 15),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, height: 1.45),
          ),
        ],
      ),
    ),
  );
}

class _Art extends StatelessWidget {
  const _Art({this.active = false, this.size = 42});
  final bool active;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: active ? const Color(0xFF27110F) : const Color(0xFF191919),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Icon(
      Icons.music_note_rounded,
      color: active ? _accent : Colors.white38,
      size: size * .55,
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo({this.size = 48});
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * .12
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;
    final path = Path()
      ..moveTo(size.width * .16, size.height * .82)
      ..lineTo(size.width * .50, size.height * .15)
      ..lineTo(size.width * .84, size.height * .82)
      ..moveTo(size.width * .32, size.height * .58)
      ..lineTo(size.width * .68, size.height * .58);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
