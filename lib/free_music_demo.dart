// Free-music aggregation demo for the A Music Player project.
//
// Sources only: Jamendo (Creative Commons), Audius (artist uploads, full
// streams), Internet Archive (public domain / free collections) and
// Freesound (CC sound effects), plus a self-hosted JSON catalogue for Arabic
// and independent content. No scraping, no YouTube/Spotify/Deezer extraction,
// no 30-second previews.
//
// The native Media3 PlaybackService is the default playback path so there is
// only one media notification. MusicHandler (just_audio + audio_service) is
// kept as an optional fallback for other Flutter hosts.

import 'dart:convert';

import 'package:audio_service/audio_service.dart';
// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

const _panel = Color(0xFF111111);
const _panelHigh = Color(0xFF181818);

// ---------------------------------------------------------------------------
// Configuration
// ---------------------------------------------------------------------------
class Config {
  // developer.jamendo.com (free/non-commercial terms apply).
  static const jamendoClientId = 'PUT_JAMENDO_CLIENT_ID';
  // freesound.org/apiv2/apply
  static const freesoundToken = 'PUT_FREESOUND_TOKEN';
  static const appName = 'AMusicPlayer';

  // Arabic / independent catalogue (GitHub Pages or Cloudflare R2).
  static const customJsonUrl = 'https://USER.github.io/free-music/catalog.json';
}

// ---------------------------------------------------------------------------
// Unified model
// ---------------------------------------------------------------------------
enum LicenseKind {
  creativeCommons,
  publicDomain,
  directPermission,
  artistUpload,
  unknown,
}

class UnifiedTrack {
  const UnifiedTrack({
    required this.id,
    required this.source,
    required this.sourcePriority,
    required this.title,
    required this.artist,
    required this.album,
    required this.streamUrl,
    required this.licenseKind,
    required this.licenseName,
    this.artworkUrl,
    this.duration = Duration.zero,
    this.licenseUrl,
    this.attribution,
    this.sourcePageUrl,
  });

  final String id;
  final String source;
  final int sourcePriority;
  final String title;
  final String artist;
  final String album;
  final String streamUrl;
  final String? artworkUrl;
  final Duration duration;
  final LicenseKind licenseKind;
  final String licenseName;
  final String? licenseUrl;
  final String? attribution;
  final String? sourcePageUrl;

  String get licenseLabel => switch (licenseKind) {
    LicenseKind.creativeCommons => 'Creative Commons',
    LicenseKind.publicDomain => 'Public Domain',
    LicenseKind.directPermission => 'إذن مباشر من الفنان',
    LicenseKind.artistUpload => 'رفع الفنان على المنصة',
    LicenseKind.unknown => 'ترخيص غير واضح',
  };
}

LicenseKind _kindFromUrl(String? url) {
  final value = (url ?? '').toLowerCase();
  if (value.contains('publicdomain') || value.contains('cc0')) {
    return LicenseKind.publicDomain;
  }
  if (value.contains('creativecommons')) return LicenseKind.creativeCommons;
  return LicenseKind.unknown;
}

// ---------------------------------------------------------------------------
// Source contract
// ---------------------------------------------------------------------------
abstract class FreeMusicSource {
  String get name;
  int get priority;
  Future<List<UnifiedTrack>> search(String query, {int limit = 20});
}

Future<String> _getText(String url, {Duration timeout = const Duration(seconds: 15)}) async {
  final response = await http.get(Uri.parse(url)).timeout(timeout);
  if (response.statusCode != 200) throw StateError('HTTP ${response.statusCode}');
  return utf8.decode(response.bodyBytes);
}

// ---------------------------------------------------------------------------
// Jamendo
// ---------------------------------------------------------------------------
class JamendoSource implements FreeMusicSource {
  @override
  String get name => 'Jamendo';

  @override
  int get priority => 20;

  @override
  Future<List<UnifiedTrack>> search(String query, {int limit = 20}) async {
    if (Config.jamendoClientId.startsWith('PUT_')) return [];
    final uri = Uri.https('api.jamendo.com', '/v3.0/tracks/', {
      'client_id': Config.jamendoClientId,
      'format': 'json',
      'limit': '$limit',
      'search': query,
      'include': 'musicinfo',
      'audioformat': 'mp32',
    });
    final data = jsonDecode(await _getText(uri.toString())) as Map<String, dynamic>;
    final rows = (data['results'] as List? ?? const []).cast<Map<String, dynamic>>();
    return [
      for (final row in rows)
        if ('${row['audio'] ?? ''}'.isNotEmpty &&
            '${row['license_ccurl'] ?? ''}'.isNotEmpty)
          UnifiedTrack(
            id: 'jamendo:${row['id']}',
            source: name,
            sourcePriority: priority,
            title: '${row['name'] ?? ''}',
            artist: '${row['artist_name'] ?? ''}',
            album: '${row['album_name'] ?? ''}',
            streamUrl: '${row['audio']}',
            artworkUrl: '${row['image'] ?? ''}'.isEmpty ? null : '${row['image']}',
            duration: Duration(seconds: (row['duration'] as num?)?.toInt() ?? 0),
            licenseKind: _kindFromUrl('${row['license_ccurl']}'),
            licenseName: 'Jamendo · Creative Commons',
            licenseUrl: '${row['license_ccurl']}',
            attribution: '${row['artist_name']} — ${row['name']} (Jamendo)',
            sourcePageUrl: 'https://www.jamendo.com/track/${row['id']}',
          ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Audius: always build the official stream endpoint from the track id.
// ---------------------------------------------------------------------------
class AudiusSource implements FreeMusicSource {
  @override
  String get name => 'Audius';

  @override
  int get priority => 10;

  @override
  Future<List<UnifiedTrack>> search(String query, {int limit = 20}) async {
    final uri = Uri.https('api.audius.co', '/v1/tracks/search', {
      'query': query,
      'app_name': Config.appName,
      'limit': '$limit',
    });
    final data = jsonDecode(await _getText(uri.toString())) as Map<String, dynamic>;
    final rows = (data['data'] as List? ?? const []).cast<Map<String, dynamic>>();
    final tracks = <UnifiedTrack>[];
    for (final row in rows) {
      if (row['is_streamable'] == false || row['is_stream_gated'] == true) continue;
      final id = '${row['id'] ?? ''}';
      final permalink = '${row['permalink'] ?? ''}';
      if (id.isEmpty) continue;
      final streamUrl = Uri.https(
        'api.audius.co',
        '/v1/tracks/$id/stream',
        {'app_name': Config.appName},
      ).toString();
      final user = row['user'] as Map?;
      final artwork = row['artwork'] as Map?;
      final license = '${row['license'] ?? ''}';
      tracks.add(
        UnifiedTrack(
          id: 'audius:$id',
          source: name,
          sourcePriority: priority,
          title: '${row['title'] ?? ''}',
          artist: '${user?['name'] ?? ''}',
          album: '',
          streamUrl: streamUrl,
          artworkUrl: artwork?['480x480'] as String?,
          duration: Duration(seconds: (row['duration'] as num?)?.toInt() ?? 0),
          licenseKind: license.toLowerCase().contains('cc')
              ? LicenseKind.creativeCommons
              : LicenseKind.artistUpload,
          licenseName: license.isEmpty ? 'رفع الفنان على Audius' : license,
          licenseUrl: permalink.isEmpty ? null : 'https://audius.co/$permalink',
          attribution: '${user?['name'] ?? ''} على Audius',
          sourcePageUrl: permalink.isEmpty ? null : 'https://audius.co/$permalink',
        ),
      );
    }
    return tracks;
  }
}

// ---------------------------------------------------------------------------
// Internet Archive
// ---------------------------------------------------------------------------
class ArchiveSource implements FreeMusicSource {
  @override
  String get name => 'Internet Archive';

  @override
  int get priority => 30;

  @override
  Future<List<UnifiedTrack>> search(String query, {int limit = 20}) async {
    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': 'mediatype:audio AND ($query)',
      'fl[]': ['identifier', 'title', 'creator', 'year', 'licenseurl'],
      'rows': '${limit.clamp(1, 6)}',
      'page': '1',
      'output': 'json',
    });
    final data = jsonDecode(await _getText(uri.toString())) as Map<String, dynamic>;
    final docs = ((data['response'] as Map?)?['docs'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final tracks = <UnifiedTrack>[];
    for (final doc in docs) {
      try {
        final identifier = '${doc['identifier'] ?? ''}';
        if (identifier.isEmpty) continue;
        final meta = jsonDecode(
          await _getText('https://archive.org/metadata/$identifier'),
        ) as Map<String, dynamic>;
        final files = (meta['files'] as List? ?? const []).cast<Map<String, dynamic>>();
        final licenseUrl = '${doc['licenseurl'] ?? ''}'.isNotEmpty
            ? '${doc['licenseurl']}'
            : '${meta['licenseurl'] ?? ''}';
        var added = 0;
        for (final file in files) {
          if (added >= 5) break;
          final format = '${file['format'] ?? ''}'.toLowerCase();
          final playable = format.contains('mp3') ||
              format.contains('ogg') ||
              format.contains('flac');
          if (!playable) continue;
          final path = '${file['name'] ?? ''}';
          if (path.isEmpty) continue;
          // `length` arrives as String, num or null depending on the item.
          final lengthSeconds =
              double.tryParse('${file['length'] ?? ''}') ?? 0.0;
          tracks.add(
            UnifiedTrack(
              id: 'archive:$identifier:$path',
              source: name,
              sourcePriority: priority,
              title: '${file['title'] ?? path.split('/').last}',
              artist: '${file['artist'] ?? doc['creator'] ?? 'Internet Archive'}',
              album: '${doc['title'] ?? identifier}',
              streamUrl:
                  'https://archive.org/download/$identifier/${Uri.encodeComponent(path)}',
              duration: Duration(
                milliseconds: (lengthSeconds * 1000).round(),
              ),
              licenseKind: _kindFromUrl(licenseUrl),
              licenseName: licenseUrl.isEmpty
                  ? 'راجع صفحة العنصر'
                  : 'Internet Archive',
              licenseUrl: licenseUrl.isEmpty ? null : licenseUrl,
              attribution:
                  '${doc['creator'] ?? 'Internet Archive'} — ${doc['title'] ?? identifier}',
              sourcePageUrl: 'https://archive.org/details/$identifier',
            ),
          );
          added++;
        }
      } catch (_) {
        // A broken item must not stop the rest of the search.
      }
    }
    return tracks;
  }
}

// ---------------------------------------------------------------------------
// Freesound
// ---------------------------------------------------------------------------
class FreesoundSource implements FreeMusicSource {
  @override
  String get name => 'Freesound';

  @override
  int get priority => 40;

  @override
  Future<List<UnifiedTrack>> search(String query, {int limit = 20}) async {
    if (Config.freesoundToken.startsWith('PUT_')) return [];
    final uri = Uri.https('freesound.org', '/apiv2/search/text/', {
      'query': query,
      'token': Config.freesoundToken,
      'fields': 'name,previews,license,username,duration,images',
      'page_size': '$limit',
    });
    final data = jsonDecode(await _getText(uri.toString())) as Map<String, dynamic>;
    final rows = (data['results'] as List? ?? const []).cast<Map<String, dynamic>>();
    return [
      for (final row in rows)
        if (((row['previews'] as Map?)?['preview-hq-mp3'] as String? ?? '').isNotEmpty)
          UnifiedTrack(
            id: 'freesound:${row['id']}',
            source: name,
            sourcePriority: priority,
            title: '${row['name'] ?? ''}',
            artist: '${row['username'] ?? ''}',
            album: '',
            streamUrl: (row['previews'] as Map)['preview-hq-mp3'] as String,
            artworkUrl: (row['images'] as Map?)?['waveform_m'] as String?,
            duration: Duration(
              milliseconds: ((row['duration'] as num? ?? 0) * 1000).round(),
            ),
            licenseKind: _kindFromUrl('${row['license']}'),
            licenseName: 'Freesound · Creative Commons',
            licenseUrl: '${row['license']}',
            attribution: '${row['name']} by ${row['username']} (Freesound)',
            sourcePageUrl: 'https://freesound.org/s/${row['id']}/',
          ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Self-hosted JSON catalogue (Arabic / independent / owned remixes)
// ---------------------------------------------------------------------------
typedef CatalogLoader = Future<String> Function();

class CustomJsonSource implements FreeMusicSource {
  CustomJsonSource({CatalogLoader? loader})
    : _loader = loader ?? (() => _getText(Config.customJsonUrl));

  final CatalogLoader _loader;

  @override
  String get name => 'Arabic & independent';

  @override
  int get priority => 0;

  @override
  Future<List<UnifiedTrack>> search(String query, {int limit = 20}) async {
    final data = jsonDecode(await _loader()) as Map<String, dynamic>;
    final rows = (data['tracks'] as List? ?? const []).cast<Map<String, dynamic>>();
    final term = query.trim().toLowerCase();
    final tracks = <UnifiedTrack>[];
    for (final row in rows) {
      final haystack =
          '${row['title']} ${row['artist']} ${row['album']}'.toLowerCase();
      if (term.isNotEmpty && !haystack.contains(term)) continue;
      final stream = '${row['streamUrl'] ?? ''}';
      final licenseUrl = '${row['licenseUrl'] ?? ''}';
      final kind = switch ('${row['licenseType'] ?? ''}') {
        'cc' => LicenseKind.creativeCommons,
        'pd' => LicenseKind.publicDomain,
        'permission' => LicenseKind.directPermission,
        _ => _kindFromUrl(licenseUrl),
      };
      if (stream.isEmpty || (kind == LicenseKind.unknown && licenseUrl.isEmpty)) {
        continue;
      }
      tracks.add(
        UnifiedTrack(
          id: 'custom:${row['id']}',
          source: name,
          sourcePriority: priority,
          title: '${row['title'] ?? ''}',
          artist: '${row['artist'] ?? ''}',
          album: '${row['album'] ?? ''}',
          streamUrl: stream,
          artworkUrl: row['artworkUrl'] as String?,
          duration: Duration(
            milliseconds: (row['durationMs'] as num?)?.toInt() ?? 0,
          ),
          licenseKind: kind,
          licenseName: '${row['licenseName'] ?? 'إذن مباشر'}',
          licenseUrl: licenseUrl.isEmpty ? null : licenseUrl,
          attribution: row['attribution'] as String?,
          sourcePageUrl: row['sourceUrl'] as String?,
        ),
      );
      if (tracks.length >= limit) break;
    }
    return tracks;
  }
}

// ---------------------------------------------------------------------------
// Aggregator
// ---------------------------------------------------------------------------
class FreeMusicAggregator {
  FreeMusicAggregator({List<FreeMusicSource>? sources})
    : sources = sources ?? [
        CustomJsonSource(),
        AudiusSource(),
        JamendoSource(),
        ArchiveSource(),
        FreesoundSource(),
      ];

  final List<FreeMusicSource> sources;

  Future<List<UnifiedTrack>> search(String query, {int limit = 20}) async {
    final pages = await Future.wait(
      sources.map((source) async {
        try {
          return await source.search(query, limit: limit);
        } catch (_) {
          return <UnifiedTrack>[];
        }
      }),
    );
    final unique = <String, UnifiedTrack>{};
    for (final page in pages) {
      for (final track in page) {
        final key = '${track.title.toLowerCase()}|${track.artist.toLowerCase()}';
        unique.putIfAbsent(key, () => track);
      }
    }
    final all = unique.values.toList()
      ..sort((a, b) {
        final byPriority = a.sourcePriority.compareTo(b.sourcePriority);
        return byPriority != 0 ? byPriority : a.title.compareTo(b.title);
      });
    return all;
  }
}

// ---------------------------------------------------------------------------
// Playback: native Media3 is the default path
// ---------------------------------------------------------------------------
abstract class PlaybackBackend {
  Future<void> playTrack(UnifiedTrack track);

  Future<void> playQueue(List<UnifiedTrack> tracks, {int index = 0});

  Future<void> togglePlay();
}

/// Talks to the existing Media3 [PlaybackService] through its MethodChannel.
class NativePlaybackBridge implements PlaybackBackend {
  static const _channel = MethodChannel('com.a.musicplayer/player');

  @override
  Future<void> playTrack(UnifiedTrack track) => playQueue([track]);

  @override
  Future<void> playQueue(List<UnifiedTrack> tracks, {int index = 0}) {
    if (tracks.isEmpty) return Future<void>.value();
    final start = index.clamp(0, tracks.length - 1);
    return _channel.invokeMethod<void>('playQueue', {
      'tracks': [
        for (final track in tracks)
          {
            'id': track.id,
            'uri': track.streamUrl,
            'title': track.title,
            'artist': track.artist,
            'album': track.album,
            'albumId': -1,
          },
      ],
      'index': start,
    });
  }

  @override
  Future<void> togglePlay() => _channel.invokeMethod<void>('togglePlay');
}

/// Default backend: the native Media3 service already owns the notification,
/// the lock screen and background playback.
PlaybackBackend createDefaultPlaybackBackend() => NativePlaybackBridge();

/// Optional just_audio + audio_service fallback for Flutter hosts that do not
/// have a native Media3 service.
class MusicHandler extends BaseAudioHandler implements PlaybackBackend {
  MusicHandler() {
    _player.playbackEventStream.listen((_) => _publishState());
    _player.positionStream.listen((_) => _publishState());
    _player.currentIndexStream.listen((_) {
      final tag = _player.sequenceState.currentSource?.tag;
      if (tag is MediaItem) mediaItem.add(tag);
    });
  }

  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> playTrack(UnifiedTrack track) => playQueue([track]);

  @override
  Future<void> playQueue(List<UnifiedTrack> tracks, {int index = 0}) async {
    if (tracks.isEmpty) return;
    final start = index.clamp(0, tracks.length - 1);
    await _player.setAudioSources(
      [
        for (final track in tracks)
          AudioSource.uri(
            Uri.parse(track.streamUrl),
            tag: MediaItem(
              id: track.id,
              title: track.title,
              artist: track.artist,
              album: track.album,
              duration: track.duration,
              artUri: track.artworkUrl == null
                  ? null
                  : Uri.tryParse(track.artworkUrl!),
              extras: {
                'license': track.licenseLabel,
                'licenseUrl': track.licenseUrl,
                'attribution': track.attribution,
              },
            ),
          ),
      ],
      initialIndex: start,
    );
    await _player.play();
  }

  void _publishState() {
    playbackState.add(
      PlaybackState(
        controls: [
          if (_player.playing) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1],
        processingState: switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: _player.playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
      ),
    );
  }

  @override
  Future<void> togglePlay() => _player.playing ? pause() : play();

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }
}

/// Initializes the audio_service fallback only when a host actually needs it.
/// Returns null instead of throwing when the handler has another type.
Future<MusicHandler?> initFallbackMusicHandler() async {
  try {
    final AudioHandler handler = await AudioService.init<AudioHandler>(
      builder: () => MusicHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.a.musicplayer.fallback',
        androidNotificationChannelName: 'A Music fallback playback',
        androidNotificationOngoing: true,
      ),
    );
    return handler is MusicHandler ? handler : null;
  } catch (_) {
    return null;
  }
}

// ---------------------------------------------------------------------------
// Demo UI: search, results and an always-visible license bar
// ---------------------------------------------------------------------------

/// Colored chip with the license name, reused by the list and the player bar.
class LicenseBadge extends StatelessWidget {
  const LicenseBadge({super.key, required this.track});

  final UnifiedTrack track;

  @override
  Widget build(BuildContext context) {
    final color = switch (track.licenseKind) {
      LicenseKind.creativeCommons => const Color(0xFF69F0AE),
      LicenseKind.publicDomain => const Color(0xFFB2FF59),
      LicenseKind.directPermission => const Color(0xFFFFD54F),
      LicenseKind.artistUpload => const Color(0xFFFFAB40),
      LicenseKind.unknown => const Color(0xFFB0BEC5),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .5)),
      ),
      child: Text(
        track.licenseLabel,
        style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class FreeMusicDemoPage extends StatefulWidget {
  const FreeMusicDemoPage({super.key, this.backend, this.aggregator});

  final PlaybackBackend? backend;
  final FreeMusicAggregator? aggregator;

  @override
  State<FreeMusicDemoPage> createState() => _FreeMusicDemoPageState();
}

class _FreeMusicDemoPageState extends State<FreeMusicDemoPage> {
  final _search = TextEditingController();
  late final PlaybackBackend _backend;
  late final FreeMusicAggregator _aggregator;
  List<UnifiedTrack> _results = const [];
  UnifiedTrack? _nowPlaying;
  bool _loading = false;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _backend = widget.backend ?? createDefaultPlaybackBackend();
    // The demo reads the bundled catalogue; a real deployment can keep the
    // default HTTP loader (GitHub Pages / Cloudflare R2) instead.
    _aggregator = widget.aggregator ??
        FreeMusicAggregator(
          sources: [
            CustomJsonSource(loader: () => rootBundle.loadString('docs/catalog.json')),
            AudiusSource(),
            JamendoSource(),
            ArchiveSource(),
            FreesoundSource(),
          ],
        );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final query = _search.text.trim();
    if (query.isEmpty) return;
    setState(() => _loading = true);
    final results = await _aggregator.search(query);
    if (!mounted) return;
    setState(() {
      _results = results;
      _loading = false;
    });
  }

  Future<void> _play(UnifiedTrack track) async {
    final queue = _results.isEmpty ? [track] : _results;
    var index = queue.indexWhere((row) => row.id == track.id);
    if (index < 0) index = 0;
    setState(() {
      _nowPlaying = track;
      _playing = true;
    });
    try {
      await _backend.playQueue(queue, index: index);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('تم النسخ')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playing = _nowPlaying;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text(
          'موسيقى حرة كاملة',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _runSearch(),
                decoration: InputDecoration(
                  hintText: 'ابحث عن أغنية أو فنان',
                  filled: true,
                  fillColor: _panel,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.arrow_forward_rounded),
                    onPressed: _runSearch,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: _results.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: Text(
                          'اكتب اسم أغنية أو فنان. النتائج من Jamendo وAudius وInternet Archive وFreesound والكتالوج العربي.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (_, index) => _resultTile(_results[index]),
                    ),
            ),
            if (playing != null) _licenseBar(playing),
          ],
        ),
      ),
    );
  }

  Widget _resultTile(UnifiedTrack track) {
    final art = track.artworkUrl;
    return ListTile(
      leading: art == null || art.isEmpty
          ? const CircleAvatar(
              backgroundColor: _panelHigh,
              child: Icon(Icons.music_note_rounded),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                art,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const CircleAvatar(
                  backgroundColor: _panelHigh,
                  child: Icon(Icons.music_note_rounded),
                ),
              ),
            ),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(
          children: [
            Flexible(
              child: Text(
                '${track.artist} · ${track.source}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11),
              ),
            ),
            const SizedBox(width: 6),
            LicenseBadge(track: track),
          ],
        ),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.play_circle_outline_rounded),
        onPressed: () => _play(track),
      ),
      onTap: () => _play(track),
    );
  }

  /// Persistent bar: license, source, attribution and license link are all
  /// visible without opening a dialog.
  Widget _licenseBar(UnifiedTrack track) {
    final licenseUrl = track.licenseUrl ?? '';
    final attribution = track.attribution ?? '';
    return Material(
      color: _panelHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'تشغيل/إيقاف',
                  onPressed: () async {
                    setState(() => _playing = !_playing);
                    await _backend.togglePlay();
                  },
                  icon: Icon(
                    _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                LicenseBadge(track: track),
                Text(
                  track.source,
                  style: const TextStyle(fontSize: 10, color: Colors.white60),
                ),
                if (licenseUrl.isNotEmpty)
                  InkWell(
                    onTap: () => _copy(licenseUrl),
                    child: const Text(
                      'نسخ رابط الترخيص',
                      style: TextStyle(fontSize: 10, decoration: TextDecoration.underline),
                    ),
                  ),
              ],
            ),
            if (attribution.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  attribution,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Colors.white70, height: 1.35),
                ),
              ),
            if (licenseUrl.isNotEmpty)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      licenseUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 9, color: Colors.white38),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _copy(licenseUrl),
                    icon: const Icon(Icons.copy_rounded, size: 14),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
