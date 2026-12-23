import 'package:a_music_player/cue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses tracks and sets each end to the next start', () {
    const cue = '''
PERFORMER "Ahmed"
TITLE "Album"
FILE "album.flac" WAVE
  TRACK 01 AUDIO
    TITLE "First"
    INDEX 01 00:00:00
  TRACK 02 AUDIO
    TITLE "Second"
    PERFORMER "Other"
    INDEX 01 03:45:12
  TRACK 03 AUDIO
    TITLE "Third"
    INDEX 01 05:00:00
''';
    final sheets = parseCue(cue);
    expect(sheets, hasLength(1));
    final sheet = sheets.single;
    expect(sheet.fileName, 'album.flac');
    expect(sheet.album, 'Album');
    expect(sheet.performer, 'Ahmed');
    expect(sheet.tracks, hasLength(3));
    expect(sheet.tracks[0].startMs, 0);
    expect(sheet.tracks[0].endMs, 225160);
    expect(sheet.tracks[1].performer, 'Other');
    expect(sheet.tracks[1].durationMs, 74840);
    expect(sheet.tracks[2].endMs, -1);
    expect(sheet.tracks[2].durationMs, -1);
  });

  test('multiple FILE entries produce multiple sheets', () {
    const cue = '''
FILE "a.mp3" MP3
  TRACK 01 AUDIO
    TITLE "A1"
    INDEX 01 00:00:00
FILE "b.mp3" MP3
  TRACK 01 AUDIO
    TITLE "B1"
    INDEX 01 00:00:00
''';
    final sheets = parseCue(cue);
    expect(sheets.map((s) => s.fileName), ['a.mp3', 'b.mp3']);
    expect(sheets.map((s) => s.tracks.single.title), ['A1', 'B1']);
  });

  test('ignores tracks without INDEX 01 and malformed lines', () {
    const cue = '''
FILE "x.wav" WAVE
  TRACK 01 AUDIO
    TITLE "No index"
  TRACK 02 AUDIO
    TITLE "Ok"
    INDEX 00 00:30:00
    INDEX 01 00:31:00
''';
    final sheets = parseCue(cue);
    expect(sheets.single.tracks, hasLength(1));
    expect(sheets.single.tracks.single.startMs, 31000);
  });

  test('returns nothing for text without FILE or tracks', () {
    expect(parseCue('REM nothing here'), isEmpty);
    expect(parseCue('FILE "x.mp3" MP3'), isEmpty);
  });
}
