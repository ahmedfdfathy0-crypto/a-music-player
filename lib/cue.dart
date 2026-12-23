// CUE sheet parsing for album-image playback.
//
// A CUE sheet describes how one audio file is split into tracks:
//
//   PERFORMER "Artist"
//   TITLE "Album"
//   FILE "album.flac" WAVE
//     TRACK 01 AUDIO
//       TITLE "First song"
//       INDEX 01 00:00:00
//     TRACK 02 AUDIO
//       TITLE "Second song"
//       INDEX 01 03:45:12
//
// This file is pure Dart (no Flutter), so it can be unit-tested on its own.

/// One track inside a CUE sheet, with its playback range in milliseconds.
class CueTrack {
  const CueTrack({
    required this.number,
    required this.title,
    required this.performer,
    required this.startMs,
    this.endMs = -1,
  });

  final int number;
  final String title;
  final String performer;
  final int startMs;

  /// End of the track in the audio file, or -1 for the last one (unknown).
  final int endMs;

  CueTrack withEnd(int end) => CueTrack(
    number: number,
    title: title,
    performer: performer,
    startMs: startMs,
    endMs: end,
  );

  int get durationMs => endMs > startMs ? endMs - startMs : -1;
}

/// One FILE entry: an audio file and the tracks it contains.
class CueSheet {
  const CueSheet({
    required this.fileName,
    required this.album,
    required this.performer,
    required this.tracks,
  });

  /// Name of the referenced audio file as written in the sheet.
  final String fileName;
  final String album;
  final String performer;
  final List<CueTrack> tracks;
}

/// Parses a CUE sheet. Returns one [CueSheet] per FILE entry (usually one),
/// with every track's end set to the next track's start.
List<CueSheet> parseCue(String text) {
  final sheets = <CueSheet>[];
  String? fileName;
  var album = '';
  var albumPerformer = '';
  var trackNumber = 0;
  var trackTitle = '';
  var trackPerformer = '';
  var trackStart = -1;
  final tracks = <CueTrack>[];

  void closeTrack() {
    if (trackStart < 0) return;
    tracks.add(
      CueTrack(
        number: trackNumber,
        title: trackTitle,
        performer: trackPerformer.isEmpty ? albumPerformer : trackPerformer,
        startMs: trackStart,
      ),
    );
    trackNumber = 0;
    trackTitle = '';
    trackPerformer = '';
    trackStart = -1;
  }

  void closeSheet() {
    closeTrack();
    if (fileName != null && tracks.isNotEmpty) {
      final withEnds = <CueTrack>[
        for (var i = 0; i < tracks.length; i++)
          i + 1 < tracks.length ? tracks[i].withEnd(tracks[i + 1].startMs) : tracks[i],
      ];
      sheets.add(
        CueSheet(
          fileName: fileName!,
          album: album,
          performer: albumPerformer,
          tracks: List.unmodifiable(withEnds),
        ),
      );
    }
    tracks.clear();
    fileName = null;
    // TITLE/PERFORMER before FILE are global and apply to the next sheet too.
  }

  for (final rawLine in text.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final space = line.indexOf(RegExp(r'\s'));
    final command = (space < 0 ? line : line.substring(0, space)).toUpperCase();
    final rest = space < 0 ? '' : line.substring(space + 1).trim();
    switch (command) {
      case 'FILE':
        // A new FILE starts a new sheet; close whatever was open.
        closeSheet();
        fileName = _unquote(rest.split(RegExp(r'\s+')).first);
      case 'TRACK':
        closeTrack();
        trackNumber = int.tryParse(rest.split(RegExp(r'\s+')).first) ?? 0;
      case 'TITLE':
        final value = _unquote(rest);
        if (trackNumber > 0) {
          trackTitle = value;
        } else {
          album = value;
        }
      case 'PERFORMER':
        final value = _unquote(rest);
        if (trackNumber > 0) {
          trackPerformer = value;
        } else {
          albumPerformer = value;
        }
      case 'INDEX':
        final parts = rest.split(RegExp(r'\s+'));
        if (parts.length >= 2 && parts.first == '01') {
          trackStart = _cueTimeMs(parts[1]);
        }
      default:
        // REM, FLAGS, ISRC, CATALOG, SONGWRITER, ... are not needed for playback.
        break;
    }
  }
  closeSheet();
  return sheets;
}

/// mm:ss:ff (ff = frames, 75 per second) to milliseconds.
int _cueTimeMs(String value) {
  final parts = value.split(':');
  if (parts.length != 3) return -1;
  final minutes = int.tryParse(parts[0]) ?? 0;
  final seconds = int.tryParse(parts[1]) ?? 0;
  final frames = int.tryParse(parts[2]) ?? 0;
  return ((minutes * 60 + seconds) * 1000 + frames * 1000 ~/ 75).clamp(0, 1 << 31);
}

String _unquote(String value) {
  final trimmed = value.trim();
  if (trimmed.length >= 2 && trimmed.startsWith('"') && trimmed.endsWith('"')) {
    return trimmed.substring(1, trimmed.length - 1);
  }
  return trimmed;
}
