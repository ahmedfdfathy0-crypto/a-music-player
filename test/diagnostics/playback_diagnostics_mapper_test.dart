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
      // export must not leak sensitive path; error detail is redacted by privacy policy.
      final report = recorder.exportText();
      expect(report.contains('/storage/emulated/0'), isFalse);
      expect(report.contains('a.mp3'), isFalse);
      expect(report.contains('<redacted-error>'), isTrue);
      // useful diagnostic info remains
      expect(report.contains('player_error'), isTrue);
      expect(report.contains('code_1001'), isTrue);
      expect(report.contains('PlaybackException'), isTrue);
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

    test('detailed mapping reports received/mapped/ignored counts', () {
      final recorder = DiagnosticsRecorder();
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(recorder, [
        null,
        {'event': ''},
        {'event': 'is_playing_changed', 'reason': 'playing', 'playbackState': 3, 'playWhenReady': true, 'isPlaying': true},
      ]);
      expect(result.received, 3);
      expect(result.mapped, 1);
      expect(result.ignored, 2);
      expect(recorder.events.length, 1);
    });

    test('malformed row does not block later valid rows', () {
      final recorder = DiagnosticsRecorder();
      // A row with a bad value type that would throw on unexpected cast is handled;
      // also include normal valid row after an ignored row.
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(recorder, [
        {'event': 'playback_state_changed', 'reason': 'ready', 'playbackState': 'not-a-num', 'queueIndex': 'x'},
        {'event': 'media_item_transition', 'reason': 'auto', 'queueIndex': 2, 'queueLength': 5},
      ]);
      // First row is still mappable (casts are defensive); second must also be mapped.
      expect(result.received, 2);
      expect(result.mapped, 2);
      expect(result.ignored, 0);
      expect(recorder.events.last.title, 'media_item_transition');
    });

    test('valid row followed by malformed row keeps valid row', () {
      final recorder = DiagnosticsRecorder();
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(recorder, [
        {'event': 'media_item_transition', 'reason': 'auto', 'queueIndex': 1, 'queueLength': 2},
        'not-a-map',
      ]);
      expect(result.received, 2);
      expect(result.mapped, 1);
      expect(result.ignored, 1);
      expect(recorder.events.single.title, 'media_item_transition');
    });

    test('multiple malformed rows do not prevent valid row mapping', () {
      final recorder = DiagnosticsRecorder();
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(recorder, [
        null,
        {'noevent': true},
        {'event': ''},
        {'event': 'playback_state_changed', 'reason': 'buffering', 'playbackState': 2},
      ]);
      expect(result.received, 4);
      expect(result.mapped, 1);
      expect(result.ignored, 3);
      expect(recorder.events.single.title, 'playback_state_changed');
    });

    test('invalid optional numeric fields fall back safely', () {
      final recorder = DiagnosticsRecorder();
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(recorder, [
        {
          'event': 'position_discontinuity',
          'reason': 'seek',
          'playbackState': 'bad',
          'playWhenReady': 'yes',
          'isPlaying': 'nope',
          'suppressionReason': {},
          'positionMs': 'oops',
          'durationMs': [],
          'queueIndex': 'x',
          'queueLength': {},
          'hasMedia': 'nope',
          'volume': 'loud',
          'transitionGain': 'NaNish',
          'oldPositionMs': 'bad',
          'newPositionMs': 'bad',
          'oldMediaItemIndex': 'bad',
          'newMediaItemIndex': 'bad',
        },
      ]);
      expect(result.mapped, 1);
      expect(result.ignored, 0);
      final ctx = recorder.events.single.safeContext;
      expect(ctx['playbackState'], -1);
      expect(ctx['playWhenReady'], false);
      expect(ctx['isPlaying'], false);
      expect(ctx['suppressionReason'], -1);
      expect(ctx['positionMs'], 0);
      expect(ctx['durationMs'], 0);
      expect(ctx['queueIndex'], -1);
      expect(ctx['queueLength'], 0);
      expect(ctx['hasMedia'], false);
      expect(ctx['volume'], -1.0);
      expect(ctx['transitionGain'], -1.0);
      expect(ctx['oldPositionMs'], -1);
      expect(ctx['newPositionMs'], -1);
      expect(ctx['oldMediaItemIndex'], -1);
      expect(ctx['newMediaItemIndex'], -1);
    });

    test('missing optional numeric fields use safe defaults', () {
      final recorder = DiagnosticsRecorder();
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(recorder, [
        {'event': 'is_playing_changed', 'reason': 'playing'},
      ]);
      expect(result.mapped, 1);
      final ctx = recorder.events.single.safeContext;
      expect(ctx['playbackState'], -1);
      expect(ctx['positionMs'], 0);
      expect(ctx['queueIndex'], -1);
      expect(ctx['volume'], -1.0);
    });

    test('unknown event type is mapped safely (no crash)', () {
      final recorder = DiagnosticsRecorder();
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(recorder, [
        {'event': 'some_future_event', 'reason': 'x', 'playbackState': 3, 'playWhenReady': true, 'isPlaying': true},
      ]);
      expect(result.mapped, 1);
      expect(recorder.events.single.title, 'some_future_event');
      expect(recorder.events.single.category, DiagnosticCategory.playback);
    });

    test('empty drain result is safe', () {
      final recorder = DiagnosticsRecorder();
      final result = PlaybackDiagnosticsMapper.recordNativeRowsDetailed(recorder, []);
      expect(result.received, 0);
      expect(result.mapped, 0);
      expect(result.ignored, 0);
      expect(recorder.events, isEmpty);
    });
  });
}
