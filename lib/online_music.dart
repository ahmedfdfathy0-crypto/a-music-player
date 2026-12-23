import 'dart:async';

// Flutter 3.50 deprecates the bundled Material library in favor of the external
// material_ui package; this project deliberately stays on Flutter's bundled API.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

/// Full online music page: the iTunes catalogue (previews), complete Quran
/// recitations from mp3quran.net and free full-length audio from the
/// Internet Archive. Downloads are merged into every result row.
class OnlineMusicScreen extends StatefulWidget {
  const OnlineMusicScreen({
    super.key,
    required this.tr,
    required this.accent,
    this.initialQuery = '',
    required this.onDownloaded,
    required this.onPlayed,
  });

  final String Function(String) tr;
  final Color accent;
  final String initialQuery;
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

  int _source = 0; // 0 iTunes, 1 Quran, 2 Internet Archive
  String _entity = 'song';
  bool _artistOnly = false;
  bool _loading = false;
  bool _more = false;
  int _offset = 0;
  int _archivePage = 1;
  String? _archiveItem;
  Map<String, dynamic>? _reciter;

  bool _downloading = false;
  bool _cancelDownload = false;
  int _downloadDone = 0;
  int _downloadTotal = 0;
  int _downloadProgress = 0;
  String _downloadTitle = '';

  String _t(String text) => widget.tr(text);

  @override
  void initState() {
    super.initState();
    _search.text = widget.initialQuery;
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 500 && _more && !_loading) _loadMore();
    });
    if (widget.initialQuery.trim().isNotEmpty) _searchItunes();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _isQuran => _source == 1;
  bool get _isArchive => _source == 2;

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

  Future<void> _searchItunes({bool append = false}) async {
    final query = _search.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _loading = true;
      if (!append) {
        _results.clear();
        _offset = 0;
        _more = false;
        _reciter = null;
        _archiveItem = null;
      }
    });
    // The catalogue caps a page at 200; ask for the whole artist page at once.
    final limit = _artistOnly ? 200 : 100;
    final rows = await _query({
      'source': 'itunes',
      'query': query,
      'entity': _entity,
      'limit': limit,
      'offset': _offset,
      'artistOnly': _artistOnly,
    });
    if (!mounted) return;
    final before = _results.length;
    final seen = {for (final row in _results) '${row['kind']}:${row['id']}'};
    setState(() {
      for (final row in rows) {
        if (seen.add('${row['kind']}:${row['id']}')) _results.add(row);
      }
      _offset += rows.length;
      // Stop paging when the catalogue repeats itself.
      _more = rows.length >= limit && _results.length > before;
      _loading = false;
    });
  }

  Future<void> _searchQuran() async {
    setState(() {
      _loading = true;
      _results.clear();
      _reciter = null;
      _archiveItem = null;
      _more = false;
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
      _more = false;
    });
  }

  Future<void> _openReciter(Map<String, dynamic> reciter) async {
    setState(() {
      _loading = true;
      _reciter = reciter;
      _results.clear();
      _more = false;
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
    setState(() => _source = 1);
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

  Future<void> _searchArchive() async {
    final query = _search.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _loading = true;
      _results.clear();
      _archivePage = 1;
      _archiveItem = null;
      _more = false;
    });
    final rows = await _query({'source': 'archive', 'query': query, 'page': 1});
    if (!mounted) return;
    setState(() {
      _results.addAll(rows);
      _more = rows.length >= 30;
      _loading = false;
    });
  }

  Future<void> _openArchiveItem(Map<String, dynamic> item) async {
    setState(() {
      _loading = true;
      _archiveItem = '${item['id'] ?? ''}';
      _results.clear();
      _more = false;
    });
    final rows = await _query({
      'source': 'archive_files',
      'identifier': '${item['id'] ?? ''}',
    });
    if (!mounted) return;
    setState(() {
      _results.addAll(rows);
      _loading = false;
    });
  }

  Future<void> _loadMore() async {
    if (_isQuran) return;
    if (_isArchive) {
      if (_archiveItem != null) return;
      setState(() => _loading = true);
      final rows = await _query({
        'source': 'archive',
        'query': _search.text.trim(),
        'page': ++_archivePage,
      });
      if (!mounted) return;
      setState(() {
        _results.addAll(rows);
        _more = rows.length >= 30;
        _loading = false;
      });
      return;
    }
    await _searchItunes(append: true);
  }

  Future<void> _searchNow() async {
    if (_isQuran) return _searchQuran();
    if (_isArchive) return _searchArchive();
    return _searchItunes();
  }

  void _setSource(int source) {
    if (_source == source) return;
    setState(() {
      _source = source;
      _results.clear();
      _reciter = null;
      _archiveItem = null;
      _more = false;
    });
    if (source == 1) {
      _searchQuran();
    } else if (_search.text.trim().isNotEmpty) {
      _searchNow();
    }
  }

  void _setEntity(String entity) {
    if (_entity == entity) return;
    setState(() {
      _entity = entity;
      _artistOnly = false;
    });
    if (_search.text.trim().isNotEmpty) _searchItunes();
  }

  Future<void> _openResult(Map<String, dynamic> row) async {
    switch ('${row['kind']}') {
      case 'mossad':
        _openMossad();
      case 'quranReciter':
        await _openReciter(row);
      case 'archiveItem':
        await _openArchiveItem(row);
      case 'album':
        _search.text = '${row['artist']} ${row['title']}'.trim();
        setState(() => _entity = 'song');
        await _searchItunes();
      case 'artist':
        _search.text = '${row['artist'] ?? row['title']}';
        setState(() {
          _entity = 'song';
          _artistOnly = true;
        });
        await _searchItunes();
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

  String _duration(int milliseconds) {
    if (milliseconds <= 0) return '';
    final total = milliseconds ~/ 1000;
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  IconData _kindIcon(String kind) => switch (kind) {
    'album' => Icons.album_rounded,
    'artist' => Icons.person_rounded,
    'musicVideo' => Icons.videocam_rounded,
    'quranReciter' => Icons.record_voice_over_rounded,
    'mossad' => Icons.menu_book_rounded,
    'quranSurah' => Icons.menu_book_rounded,
    'archiveItem' => Icons.inventory_2_rounded,
    'archiveFile' => Icons.audiotrack_rounded,
    _ => Icons.music_note_rounded,
  };

  String _subtitle(Map<String, dynamic> row) {
    final kind = '${row['kind']}';
    final artist = '${row['artist'] ?? ''}';
    final album = '${row['album'] ?? ''}';
    final genre = '${row['genre'] ?? ''}';
    final year = '${row['year'] ?? ''}';
    switch (kind) {
      case 'album':
        final count = (row['trackCount'] as num?)?.toInt() ?? 0;
        return [
          artist,
          if (count > 0) '$count ${_t('tracks')}',
          if (year.isNotEmpty) year,
        ].where((part) => part.isNotEmpty).join(' · ');
      case 'artist':
        return genre.isEmpty ? _t('Artist') : genre;
      case 'quranReciter':
        final total = (row['surahTotal'] as num?)?.toInt() ?? 0;
        return '${artist.isEmpty ? _t('Reciter') : artist} · $total ${_t('suras')}';
      case 'mossad':
        final total = (row['surahTotal'] as num?)?.toInt() ?? 0;
        return '$total ${_t('recitations')} · way2quran.com';
      case 'archiveItem':
        return [artist, if (year.isNotEmpty) year, _t('Free full albums')]
            .where((part) => part.isNotEmpty)
            .join(' · ');
      case 'archiveFile':
        return album.isEmpty ? _t('Audio file') : album;
      default:
        return [artist, album].where((part) => part.isNotEmpty).join(' · ');
    }
  }

  String _hint() => switch (_source) {
    1 => _t('Search a reciter name, or tap Complete Quran'),
    2 => _t('Search free music on the Internet Archive'),
    _ => _t('Search a song, an artist or an album'),
  };

  String _emptyHint() => switch (_source) {
    1 => _t('No reciters found.'),
    2 => _t('No free music found.'),
    _ => _t('No results. Try another search.'),
  };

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
          _t('Music from the internet'),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        actions: [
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
              onSubmitted: (_) => _searchNow(),
              decoration: InputDecoration(
                hintText: _hint(),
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
                      onPressed: _searchNow,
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
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        switch (i) {
                          1 => _t('Quran'),
                          2 => _t('Free music'),
                          _ => 'iTunes',
                        },
                      ),
                      selected: _source == i,
                      selectedColor: accent.withValues(alpha: .24),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => _setSource(i),
                    ),
                  ),
              ],
            ),
          ),
          if (_source == 0)
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final entity in const ['song', 'album', 'artist', 'musicVideo'])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(_t(switch (entity) {
                          'album' => 'Albums',
                          'artist' => 'Artists',
                          'musicVideo' => 'Videos',
                          _ => 'Songs',
                        })),
                        selected: _entity == entity,
                        selectedColor: accent.withValues(alpha: .24),
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => _setEntity(entity),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      avatar: Icon(
                        Icons.person_search_rounded,
                        size: 15,
                        color: _artistOnly ? accent : Colors.white,
                      ),
                      label: Text(_t('Artist only')),
                      selected: _artistOnly,
                      selectedColor: accent.withValues(alpha: .24),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onSelected: (value) {
                        setState(() => _artistOnly = value);
                        if (_search.text.trim().isNotEmpty) _searchItunes();
                      },
                    ),
                  ),
                ],
              ),
            ),
          if (_source == 1 && _reciter != null)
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
          if (_source == 2 && _archiveItem != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 2),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _searchArchive,
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  ),
                  Expanded(
                    child: Text(
                      _archiveItem!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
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
                        _emptyHint(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: _results.length + (_more ? 1 : 0),
                    itemBuilder: (_, index) {
                      if (index >= _results.length) {
                        return Padding(
                          padding: const EdgeInsets.all(12),
                          child: Center(
                            child: _loading
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                                  )
                                : TextButton(
                                    onPressed: _loadMore,
                                    child: Text(_t('Load more')),
                                  ),
                          ),
                        );
                      }
                      return _resultTile(_results[index]);
                    },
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

  Widget _resultTile(Map<String, dynamic> row) {
    final accent = widget.accent;
    final kind = '${row['kind']}';
    final art = '${row['art'] ?? ''}';
    final url = '${row['url'] ?? ''}';
    final duration = (row['durationMs'] as num?)?.toInt() ?? 0;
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
      leading: art.isEmpty
          ? placeholder
          : ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                art,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
              ),
            ),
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
          if (duration > 0)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Text(
                _duration(duration),
                style: const TextStyle(fontSize: 10),
              ),
            ),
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
