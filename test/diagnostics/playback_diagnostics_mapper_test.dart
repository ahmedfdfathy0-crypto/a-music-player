import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/diagnostics/diagnostics_event.dart';
import 'package:a_music_player/diagnostics/diagnostics_recorder.dart';
import 'package:a_music_player/diagnostics/playback_diagnostics_mapper.dart';

void main() {
  group('PlaybackDiagnosticsMapper', () {
    test('maps native transition/state events into recorder', () {
      final recorder = DiagnosticsRecorder(maxEvents: 50);
      final count = PlaybackDiagnosticsMapper.recordNativeRows(recorder, [
        {
          'event': 'media_item_transition',
          'reason': 'auto',
          'playbackState': 2,
          'playWhenReady': true,
          'isPlaying': false,
          'suppressionReason': 0,
          'positionMs': 1234,
          'durationMs': 100000,
          'queueIndex': 2,
          'queueLength': 10,
          'hasMedia': true,
          'volume': 1.0,
          'transitionGain': 1.0,
          'error': '',
        },
        {
          'event': 'playback_state_changed',
          'reason': 'ready',
          'playbackState': 3,
          'playWhenReady': true,
          'isPlaying': true,
          'suppressionReason': 0,
          'positionMs': 1300,
          'durationMs': 100000,
          'queueIndex': 2,
          'queueLength': 10,
          'hasMedia': true,
          'volume': 1.0,
          'transitionGain': 1.0,
          'error': '',
        },
      ]);

      expect(count, 2);
      expect(recorder.events.length, 2);
      expect(recorder.events[0].category, DiagnosticCategory.mediaTransition);
      expect(recorder.events[0].title, 'media_item_transition');
      expect(recorder.events[0].message, 'auto');
      expect(recorder.events[0].safeContext['queueIndex'], 2);
      expect(recorder.events[0].safeContext['transitionGain'], 1.0);
      expect(recorder.events[1].category, DiagnosticCategory.playback);
      expect(recorder.events[1].title, 'playback_state_changed');
    });

    test('maps player_error as recoverable error with sanitized message', () {
      final recorder = DiagnosticsRecorder();
      PlaybackDiagnosticsMapper.recordNativeRows(recorder, [
        {
          'event': 'player_error',
          'reason': 'code_1001',
          'error': 'ERROR_CODE_IO_BAD_HTTP_STATUS file:///storage/emulated/0/Music/a.mp3',
          'playbackState': 1,
          'playWhenReady': false,
          'isPlaying': false,
          'suppressionReason': 0,
          'queueIndex': 0,
          'queueLength': 1,
          'hasMedia': true,
          'volume': 1.0,
          'transitionGain': 1.0,
        },
      ]);

      final e = recorder.events.single;
      expect(e.severity, DiagnosticSeverity.error);
      expect(e.errorType, 'PlaybackException');
      expect(e.recoverable, isTrue);
      // export sanitizes path
      final report = recorder.exportText();
      expect(report.contains('/storage/emulated/0'), isFalse);
      expect(report.contains('<redacted-path>'), isTrue);
    });

    test('ignores empty/unknown rows safely', () {
      final recorder = DiagnosticsRecorder();
      final count = PlaybackDiagnosticsMapper.recordNativeRows(recorder, [
        null,
        123,
        <String, Object?>{'event': ''},
        <String, Object?>{'noevent': true},
      ]);
      expect(count, 0);
      expect(recorder.events, isEmpty);
    });
  });
}
