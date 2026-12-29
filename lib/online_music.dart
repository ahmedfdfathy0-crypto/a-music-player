import 'dart:async';

// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'online/presentation/jamendo_search_screen.dart';

const _player = MethodChannel('com.a.musicplayer/player');
const _panel = Color(0xFF111111);
const _panelHigh = Color(0xFF181818);

/// One complete recitation file.
class QuranTrack {
  const QuranTrack(this.title, this.url);

  final String title;
  final String url;
}

/// Every recitation of Abdulrahman Mossad published on way2quran.com
/// (full surahs and "ma tayassara" selections), hosted on their media CDN.
const List<QuranTrack> abdulrahmanMossadTracks = [
  QuranTrack('ما تيسر من سورة البقرة (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/002-001.mp3'),
  QuranTrack('ما تيسر من سورة البقرة (2)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/002-002.mp3'),
  QuranTrack('ما تيسر من سورة البقرة (3)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/002-003.mp3'),
  QuranTrack('ما تيسر من سورة آل عمران (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/003-001.mp3'),
  QuranTrack('ما تيسر من سورة آل عمران (2)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/003-002.mp3'),
  QuranTrack('ما تيسر من سورة آل عمران (3)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/003-003.mp3'),
  QuranTrack('ما تيسر من سورة المائدة (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/005-001.mp3'),
  QuranTrack('ما تيسر من سورة الأعراف (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/007-001.mp3'),
  QuranTrack('ما تيسر من سورة يونس (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/010-001.mp3'),
  QuranTrack('سورة هود', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/011.mp3'),
  QuranTrack('ما تيسر من سورة الرعد (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/013-001.mp3'),
  QuranTrack('ما تيسر من سورة الرعد (2)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/013-002.mp3'),
  QuranTrack('ما تيسر من سورة الرعد (3)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/013-003.mp3'),
  QuranTrack('ما تيسر من سورة إبراهيم (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/014-001.mp3'),
  QuranTrack('سورة الحجر', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/015.mp3'),
  QuranTrack('ما تيسر من سورة النحل (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/016-001.mp3'),
  QuranTrack('ما تيسر من سورة النحل (2)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/016-002.mp3'),
  QuranTrack('سورة الإسراء', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/017.mp3'),
  QuranTrack('ما تيسر من سورة مريم (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/019-001.mp3'),
  QuranTrack('ما تيسر من سورة مريم (2)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/019-002.mp3'),
  QuranTrack('ما تيسر من سورة مريم (3)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/019-003.mp3'),
  QuranTrack('ما تيسر من سورة الأنبياء (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/021-001.mp3'),
  QuranTrack('ما تيسر من سورة المؤمنون (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/023-001.mp3'),
  QuranTrack('ما تيسر من سورة النور (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/024-001.mp3'),
  QuranTrack('سورة الفرقان', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/025.mp3'),
  QuranTrack('ما تيسر من سورة الفرقان (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/025-001.mp3'),
  QuranTrack('ما تيسر من سورة الفرقان (2)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/025-002.mp3'),
  QuranTrack('ما تيسر من سورة النمل (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/027-001.mp3'),
  QuranTrack('ما تيسر من سورة العنكبوت (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/029-001.mp3'),
  QuranTrack('ما تيسر من سورة العنكبوت (2)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/029-002.mp3'),
  QuranTrack('ما تيسر من سورة الروم (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/030-001.mp3'),
  QuranTrack('سورة السجدة', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/032.mp3'),
  QuranTrack('ما تيسر من سورة الزمر (1)', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/039-001.mp3'),
  QuranTrack('سورة الحجرات', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/049.mp3'),
  QuranTrack('سورة الملك', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/067.mp3'),
  QuranTrack('سورة المزمل', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/073.mp3'),
  QuranTrack('سورة النبأ', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/078.mp3'),
  QuranTrack('سورة الأعلى', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/087.mp3'),
  QuranTrack('سورة الغاشية', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/088.mp3'),
  QuranTrack('سورة الضحى', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/093.mp3'),
  QuranTrack('سورة الشرح', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/094.mp3'),
  QuranTrack('سورة التين', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/095.mp3'),
  QuranTrack('سورة العاديات', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/100.mp3'),
  QuranTrack('سورة القارعة', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/101.mp3'),
  QuranTrack('سورة الماعون', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/107.mp3'),
  QuranTrack('سورة الإخلاص', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/112.mp3'),
  QuranTrack('سورة الفلق', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/113.mp3'),
  QuranTrack('سورة الناس', 'https://media.way2quran.com/abdul-rahman-musaad/hafs-an-asim/114.mp3'),
];

/// A shortcut shown on the browser card.
class BrowserSite {
  const BrowserSite(this.name, this.url, this.icon);

  final String name;
  final String url;
  final IconData icon;
}

/// Free music platforms offered as one-tap shortcuts. The native browser has
/// the same list (plus a few more) in its own quick-sites row.
const List<BrowserSite> browserSites = [
  BrowserSite('Anghami', 'https://play.anghami.com', Icons.graphic_eq_rounded),
  BrowserSite('SoundCloud', 'https://soundcloud.com', Icons.cloud_rounded),
  BrowserSite('Bandcamp', 'https://bandcamp.com', Icons.album_rounded),
  BrowserSite('Jamendo', 'https://www.jamendo.com', Icons.library_music_rounded),
];

/// Online Quran page: complete surahs from the open mp3quran.net library,
/// every Abdulrahman Mossad recitation from way2quran.com, and an in-app
/// browser for free music platforms. Downloads merge into the device library.
class OnlineMusicScreen extends StatefulWidget {
  const OnlineMusicScreen({
    super.key,
    required this.tr,
    required this.accent,
    this.initialQuery = '',
    this.language = 'en',
    required this.onDownloaded,
    required this.onPlayed,
  });

  final String Function(String) tr;
  final Color accent;
  final String initialQuery;
  final String language;
  final VoidCallback onDownloaded;
  final VoidCallback onPlayed;

  @override
  State<OnlineMusicScreen> createState() => _OnlineMusicScreenState();
}

class _OnlineMusicScreenState extends State<OnlineMusicScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final List<Map<String, dynamic>> _results = [];
  final List<Map<String, dynamic>> _reciters = [];

  bool _loading = false;
  Map<String, dynamic>? _reciter;

  bool _downloading = false;
  bool _cancelDownload = false;
  int _downloadDone = 0;
  int _downloadTotal = 0;
  int _downloadProgress = 0;
  String _downloadTitle = '';
  bool _watchingBrowserDownload = false;
  static const String _browserHome = 'https://play.anghami.com';

  String _t(String text) => widget.tr(text);

  @override
  void initState() {
    super.initState();
    _search.text = widget.initialQuery;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchQuran();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _query(Map<String, dynamic> args) async {
    try {
      final rows = await _player.invokeListMethod<dynamic>('searchOnline', args);
      return (rows ?? [])
          .whereType<Map>()
          .map((row) => row.map((key, value) => MapEntry('$key', value)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _searchQuran() async {
    setState(() {
      _loading = true;
      _results.clear();
      _reciter = null;
    });
    final rows = await _query({
      'source': 'quran_reciters',
      'query': _search.text.trim(),
    });
    if (!mounted) return;
    setState(() {
      _reciters
        ..clear()
        ..addAll(rows);
      _results.addAll(rows);
      _results.insert(0, {
        'kind': 'mossad',
        'id': 'abdulrahman-mossad',
        'title': 'عبدالرحمن مسعد',
        'artist': 'way2quran.com',
        'album': '',
        'durationMs': 0,
        'url': '',
        'art': '',
        'surahTotal': abdulrahmanMossadTracks.length,
      });
      _loading = false;
    });
  }

  /// Shows every available recitation of Abdulrahman Mossad.
  void _openMossad() {
    setState(() {
      _reciter = {
        'title': 'عبدالرحمن مسعد',
        'artist': 'way2quran.com',
        'surahTotal': abdulrahmanMossadTracks.length,
      };
      _results
        ..clear()
        ..addAll([
          for (final track in abdulrahmanMossadTracks)
            {
              'kind': 'quranSurah',
              'id': track.url,
              'title': track.title,
              'artist': 'عبدالرحمن مسعد',
              'album': 'way2quran.com',
              'durationMs': 0,
              'url': track.url,
              'art': '',
            },
        ]);
    });
  }

  Future<void> _openReciter(Map<String, dynamic> reciter) async {
    setState(() {
      _loading = true;
      _reciter = reciter;
      _results.clear();
    });
    final rows = await _query({
      'source': 'quran_surahs',
      'server': '${reciter['server'] ?? ''}',
      'surahList': '${reciter['surahList'] ?? ''}',
    });
    if (!mounted) return;
    setState(() {
      for (final row in rows) {
        row['artist'] = '${reciter['title'] ?? ''}';
        row['album'] = '${reciter['artist'] ?? ''}';
      }
      _results.addAll(rows);
      _loading = false;
    });
  }

  /// The "complete Quran" button: picks a full 114-surah recitation and
  /// lists every surah as a full-length track.
  Future<void> _fullQuran() async {
    var full = _reciters
        .where((row) => ((row['surahTotal'] as num?)?.toInt() ?? 0) >= 114)
        .toList();
    if (full.isEmpty) {
      // The current list may be filtered by an earlier reciter search.
      _search.clear();
      await _searchQuran();
      if (!mounted) return;
      full = _reciters
          .where((row) => ((row['surahTotal'] as num?)?.toInt() ?? 0) >= 114)
          .toList();
    }
    final pick = full.isNotEmpty
        ? full.first
        : (_reciters.isNotEmpty ? _reciters.first : null);
    if (pick != null) await _openReciter(pick);
  }

  /// Opens the in-app WebView browser at [url]. On Android the native call
  /// returns when the browser closes, with the download job started there
  /// (WebBrowserActivity saves direct audio links to Music/A), so the library
  /// is refreshed once the file lands in it.
  Future<void> _openBrowser([String url = _browserHome]) async {
    int? downloadJob;
    try {
      downloadJob = await _player.invokeMethod<int>('openWebBrowser', {
        'url': url,
        'accent': widget.accent.toARGB32(),
        'lang': widget.language,
      });
    } on PlatformException {
      _showMessage(_t('Could not open the browser.'));
      return;
    } on MissingPluginException {
      _showMessage(_t('Could not open the browser.'));
      return;
    }
    if (!mounted || downloadJob == null) return;
    // The file may still be downloading in the background.
    widget.onDownloaded();
    _showMessage(_t('Waiting for the download to finish…'));
    await _watchBrowserDownload(downloadJob);
  }

  /// Follows one download started in the browser and rescans the library when
  /// it finishes, so the new song appears without leaving the screen. The job
  /// id keeps it from tracking another download that starts meanwhile.
  Future<void> _watchBrowserDownload(int downloadJob) async {
    if (_watchingBrowserDownload) return;
    _watchingBrowserDownload = true;
    try {
      for (var attempt = 0; attempt < 600; attempt++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!mounted) return;
        Map<String, dynamic>? state;
        try {
          state = await _player.invokeMapMethod<String, dynamic>('getDownloadState');
        } catch (_) {
          return;
        }
        final status = '${state?['status'] ?? ''}';
        final job = (state?['job'] as num?)?.toInt();
        if (job != null && job != downloadJob) {
          // The shared downloader moved on to another file; ours ended earlier.
          widget.onDownloaded();
          return;
        }
        if (status == 'downloading') continue;
        if (status == 'done') {
          widget.onDownloaded();
          _showMessage(_t('Downloaded to your library.'));
        } else if (status == 'error') {
          _showMessage(_t('The download failed.'));
        } else {
          widget.onDownloaded();
        }
        return;
      }
      // Gave up following it: refresh once so whatever landed shows up.
      widget.onDownloaded();
      _showMessage(_t('The download is taking longer than expected; check the library later.'));
    } finally {
      _watchingBrowserDownload = false;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _openResult(Map<String, dynamic> row) async {
    switch ('${row['kind']}') {
      case 'mossad':
        _openMossad();
      case 'quranReciter':
        await _openReciter(row);
      default:
        await _play(row);
    }
  }

  Future<void> _play(Map<String, dynamic> row) async {
    final url = '${row['url'] ?? ''}';
    if (url.isEmpty) return _openResult(row);
    final artist = '${row['artist'] ?? ''}';
    final title = artist.isEmpty ? '${row['title']}' : '${row['title']} — $artist';
    try {
      await _player.invokeMethod('playStream', {'url': url, 'title': title});
      widget.onPlayed();
    } catch (_) {}
  }

  Future<void> _playAll() async {
    final rows = _results.where((row) => '${row['url'] ?? ''}'.isNotEmpty).toList();
    if (rows.isEmpty) return;
    final tracks = [
      for (final row in rows)
        {
          'id': '${row['url']}',
          'uri': '${row['url']}',
          'title': '${row['title']}',
          'artist': '${row['artist'] ?? ''}',
          'album': '${row['album'] ?? ''}',
          'albumId': -1,
        },
    ];
    try {
      await _player.invokeMethod('playQueue', {'tracks': tracks, 'index': 0});
      widget.onPlayed();
    } catch (_) {}
  }

  Future<bool> _downloadOne(Map<String, dynamic> row) async {
    final url = '${row['url'] ?? ''}';
    if (url.isEmpty) return false;
    setState(() {
      _downloadTitle = '${row['title']}';
      _downloadProgress = 0;
    });
    try {
      await _player.invokeMapMethod<String, dynamic>('downloadAudio', {
        'url': url,
        'title': '${row['title']} — ${row['artist']}',
      });
    } catch (_) {
      return false;
    }
    while (mounted && _downloading && !_cancelDownload) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      Map<String, dynamic>? state;
      try {
        state = await _player.invokeMapMethod<String, dynamic>('getDownloadState');
      } catch (_) {}
      if (!mounted) return false;
      setState(() => _downloadProgress = (state?['progress'] as num?)?.toInt() ?? 0);
      final status = '${state?['status'] ?? ''}';
      if (status == 'done') return true;
      if (status == 'error' || status == 'idle') return false;
    }
    return false;
  }

  Future<void> _downloadSingle(Map<String, dynamic> row) async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _cancelDownload = false;
      _downloadDone = 0;
      _downloadTotal = 1;
    });
    final ok = await _downloadOne(row);
    if (!mounted) return;
    setState(() {
      _downloading = false;
      if (ok) _downloadDone = 1;
    });
    if (ok) widget.onDownloaded();
  }

  Future<void> _downloadAll() async {
    if (_downloading) {
      _cancelDownload = true;
      try {
        await _player.invokeMethod('cancelAudioDownload');
      } catch (_) {}
      if (mounted) setState(() => _downloading = false);
      return;
    }
    final rows = _results.where((row) => '${row['url'] ?? ''}'.isNotEmpty).toList();
    if (rows.isEmpty) return;
    if (rows.length > 20) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: _panel,
          title: Text(_t('Download all'), style: const TextStyle(fontSize: 16)),
          content: Text(
            '${_t('Download')} ${rows.length} ${_t('files?')}\n'
            '${_t('This can take a while and use a lot of storage.')}',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('Cancel'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_t('Download'))),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    setState(() {
      _downloading = true;
      _cancelDownload = false;
      _downloadDone = 0;
      _downloadTotal = rows.length;
    });
    for (final row in rows) {
      if (!_downloading || _cancelDownload) break;
      final ok = await _downloadOne(row);
      if (!mounted) return;
      if (ok) setState(() => _downloadDone++);
    }
    if (!mounted) return;
    setState(() => _downloading = false);
    widget.onDownloaded();
    if (_downloadDone > 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('${_t('Downloaded')}: $_downloadDone / $_downloadTotal'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  IconData _kindIcon(String kind) => switch (kind) {
    'quranReciter' => Icons.record_voice_over_rounded,
    'mossad' => Icons.menu_book_rounded,
    'quranSurah' => Icons.menu_book_rounded,
    _ => Icons.music_note_rounded,
  };

  String _subtitle(Map<String, dynamic> row) {
    final kind = '${row['kind']}';
    final artist = '${row['artist'] ?? ''}';
    switch (kind) {
      case 'quranReciter':
        final total = (row['surahTotal'] as num?)?.toInt() ?? 0;
        return '${artist.isEmpty ? _t('Reciter') : artist} · $total ${_t('suras')}';
      case 'mossad':
        final total = (row['surahTotal'] as num?)?.toInt() ?? 0;
        return '$total ${_t('recitations')} · way2quran.com';
      default:
        return artist;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final downloadable = _results.where((row) => '${row['url'] ?? ''}'.isNotEmpty).length;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        titleSpacing: 16,
        title: Text(
          _t('Quran'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: _t('Online Music (Jamendo)'),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => JamendoSearchScreen(tr: _t, accent: accent),
                ),
              );
            },
            icon: Icon(Icons.library_music_outlined, color: accent),
          ),
          IconButton(
            tooltip: _t('Free music browser'),
            onPressed: () => _openBrowser(),
            icon: Icon(Icons.travel_explore_rounded, color: accent),
          ),
          IconButton(
            tooltip: _t('Complete Quran'),
            onPressed: _fullQuran,
            icon: Icon(Icons.menu_book_rounded, color: accent),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchQuran(),
              decoration: InputDecoration(
                hintText: _t('Search a reciter name, or tap Complete Quran'),
                prefixIcon: const Icon(Icons.search, color: Colors.white),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_search.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                      ),
                    IconButton(
                      icon: Icon(Icons.arrow_forward_rounded, color: accent),
                      onPressed: _searchQuran,
                    ),
                  ],
                ),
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
          _browserCard(accent),
          if (_reciter != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _searchQuran,
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  ),
                  Expanded(
                    child: Text(
                      '${_reciter!['title']} · ${_reciter!['artist']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: _fullQuran,
                    child: Text(_t('Complete Quran')),
                  ),
                ],
              ),
            ),
          if (_downloading)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_t('Downloading')}: $_downloadTitle',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                        const SizedBox(height: 4),
                        LinearProgressIndicator(
                          value: _downloadProgress > 0 ? _downloadProgress / 100 : null,
                          minHeight: 3,
                          color: accent,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('$_downloadDone / $_downloadTotal', style: const TextStyle(fontSize: 11)),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _downloadAll,
                    icon: Icon(Icons.stop_circle_outlined, color: accent),
                  ),
                ],
              ),
            ),
          const Divider(height: 1, color: Colors.white12),
          Expanded(
            child: _loading && _results.isEmpty
                ? Center(child: CircularProgressIndicator(color: accent))
                : _results.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        _t('No reciters found.'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: _results.length,
                    itemBuilder: (_, index) => _resultTile(_results[index]),
                  ),
          ),
          if (downloadable > 0)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _playAll,
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: Text(_t('Play all')),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: accent.withValues(alpha: .6)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _downloadAll,
                        icon: Icon(
                          _downloading ? Icons.stop_rounded : Icons.download_rounded,
                          size: 17,
                        ),
                        label: Text(
                          _downloading
                              ? _t('Cancel')
                              : '${_t('Download all')} ($downloadable)',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: accent.withValues(alpha: .6)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The browser entry that used to live in the library tools: a card with
  /// one-tap site shortcuts and a note about where downloads go.
  Widget _browserCard(Color accent) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      decoration: BoxDecoration(
        color: _panelHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            onTap: () => _openBrowser(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.travel_explore_rounded, color: accent, size: 23),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _t('Free music browser'),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _t('Anghami, SoundCloud, Bandcamp, Jamendo and more in a built-in browser'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white70,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.open_in_new_rounded, color: accent, size: 18),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final site in browserSites)
                  ActionChip(
                    avatar: Icon(site.icon, size: 15, color: accent),
                    label: Text(site.name),
                    labelStyle: const TextStyle(fontSize: 11, color: Colors.white),
                    backgroundColor: _panel,
                    side: BorderSide(color: accent.withValues(alpha: .3)),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onPressed: () => _openBrowser(site.url),
                  ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 7, 14, 8),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: Row(
              children: [
                Icon(Icons.download_done_rounded, size: 14, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _t('Songs you download there land in your library'),
                    style: const TextStyle(fontSize: 10.5, color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultTile(Map<String, dynamic> row) {
    final accent = widget.accent;
    final kind = '${row['kind']}';
    final url = '${row['url'] ?? ''}';
    final placeholder = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: _panelHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(_kindIcon(kind), color: accent, size: 21),
    );
    return ListTile(
      dense: true,
      leading: placeholder,
      title: Text(
        '${row['title'] ?? ''}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        _subtitle(row),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (url.isNotEmpty)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => _play(row),
              icon: Icon(Icons.play_circle_outline_rounded, color: accent, size: 21),
            ),
          if (url.isNotEmpty)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: _downloading ? null : () => _downloadSingle(row),
              icon: const Icon(Icons.download_rounded, size: 19),
            ),
        ],
      ),
      onTap: () => _openResult(row),
    );
  }
}
