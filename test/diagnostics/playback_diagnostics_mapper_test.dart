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

    test('maps position_discontinuity with optional fields', () {
      final recorder = DiagnosticsRecorder();
      final count = PlaybackDiagnosticsMapper.recordNativeRows(recorder, [
        {
          'event': 'position_discontinuity',
          'reason': 'auto_transition',
          'playbackState': 3,
          'playWhenReady': true,
          'isPlaying': true,
          'suppressionReason': 0,
          'positionMs': 0,
          'durationMs': 180000,
          'queueIndex': 4,
          'queueLength': 10,
          'hasMedia': true,
          'volume': 1.0,
          'transitionGain': 1.0,
          'discontinuityReason': 'auto_transition',
          'oldPositionMs': 179500,
          'newPositionMs': 0,
          'oldMediaItemIndex': 3,
          'newMediaItemIndex': 4,
          'routeTypes': 'speaker',
        },
      ]);

      expect(count, 1);
      final e = recorder.events.single;
      expect(e.title, 'position_discontinuity');
      expect(e.message, 'auto_transition');
      expect(e.safeContext['discontinuityReason'], 'auto_transition');
      expect(e.safeContext['oldPositionMs'], 179500);
      expect(e.safeContext['newPositionMs'], 0);
      expect(e.safeContext['oldMediaItemIndex'], 3);
      expect(e.safeContext['newMediaItemIndex'], 4);
      expect(e.safeContext['routeTypes'], 'speaker');
    });

    test('maps audio_session_changed with session and route', () {
      final recorder = DiagnosticsRecorder();
      PlaybackDiagnosticsMapper.recordNativeRows(recorder, [
        {
          'event': 'audio_session_changed',
          'reason': 'session_42',
          'playbackState': 3,
          'playWhenReady': true,
          'isPlaying': false,
          'suppressionReason': 0,
          'queueIndex': 0,
          'queueLength': 1,
          'hasMedia': true,
          'volume': 1.0,
          'transitionGain': 1.0,
          'audioSessionId': 42,
          'routeTypes': 'speaker,bt_a2dp',
        },
      ]);

      final e = recorder.events.single;
      expect(e.title, 'audio_session_changed');
      expect(e.safeContext['audioSessionId'], 42);
      expect(e.safeContext['routeTypes'], 'speaker,bt_a2dp');
      // no sensitive data in export
      final report = recorder.exportText();
      expect(report.contains('audio_session_changed'), isTrue);
      expect(report.contains('session_42'), isTrue);
    });

    test('maps position_discontinuity with missing optional fields safely', () {
      final recorder = DiagnosticsRecorder();
      final count = PlaybackDiagnosticsMapper.recordNativeRows(recorder, [
        {
          'event': 'position_discontinuity',
          'reason': 'seek',
          'playbackState': 3,
          'playWhenReady': true,
          'isPlaying': true,
          'suppressionReason': 0,
          'queueIndex': 1,
          'queueLength': 2,
          'hasMedia': true,
          'volume': 1.0,
          'transitionGain': 1.0,
          // no discontinuityReason/oldPositionMs/newPositionMs/indexes/routeTypes
        },
      ]);

      expect(count, 1);
      final e = recorder.events.single;
      expect(e.category, DiagnosticCategory.mediaTransition);
      expect(e.safeContext.containsKey('discontinuityReason'), isFalse);
      expect(e.safeContext.containsKey('oldPositionMs'), isFalse);
      expect(e.safeContext.containsKey('newPositionMs'), isFalse);
      expect(e.safeContext.containsKey('routeTypes'), isFalse);
      expect(e.safeContext['queueIndex'], 1);
    });

    test('sanitizes adversarial routeTypes and preserves existing event compatibility', () {
      final recorder = DiagnosticsRecorder();
      final count = PlaybackDiagnosticsMapper.recordNativeRows(recorder, [
        {
          'event': 'audio_session_changed',
          'reason': 'session_7',
          'playbackState': 3,
          'playWhenReady': true,
          'isPlaying': true,
          'suppressionReason': 0,
          'queueIndex': 0,
          'queueLength': 1,
          'hasMedia': true,
          'volume': 1.0,
          'transitionGain': 1.0,
          'audioSessionId': 7,
          'routeTypes': 'speaker,file:///storage/emulated/0/Music/x.mp3',
        },
        {
          'event': 'media_item_transition',
          'reason': 'auto',
          'playbackState': 2,
          'playWhenReady': true,
          'isPlaying': false,
          'suppressionReason': 0,
          'positionMs': 0,
          'durationMs': 1000,
          'queueIndex': 1,
          'queueLength': 2,
          'hasMedia': true,
          'volume': 1.0,
          'transitionGain': 1.0,
        },
      ]);

      expect(count, 2);
      final sessionEvent = recorder.events[0];
      final transitionEvent = recorder.events[1];
      expect(sessionEvent.safeContext['routeTypes'], 'speaker,<redacted-path>');
      // existing event compatibility
      expect(transitionEvent.title, 'media_item_transition');
      expect(transitionEvent.category, DiagnosticCategory.mediaTransition);
      expect(transitionEvent.safeContext['queueIndex'], 1);
      expect(transitionEvent.safeContext.containsKey('routeTypes'), isFalse);
    });
  });
}
