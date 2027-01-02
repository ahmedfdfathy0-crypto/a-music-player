import 'package:flutter_test/flutter_test.dart';
import 'package:a_music_player/diagnostics/diagnostics_event.dart';
import 'package:a_music_player/diagnostics/diagnostics_recorder.dart';

void main() {
  group('DiagnosticsRecorder', () {
    test('records events and keeps bounded history', () {
      final recorder = DiagnosticsRecorder(maxEvents: 2);
      recorder.recordSimple(
        severity: DiagnosticSeverity.info,
        category: DiagnosticCategory.playback,
        title: 'a',
      );
      recorder.recordSimple(
        severity: DiagnosticSeverity.warning,
        category: DiagnosticCategory.playback,
        title: 'b',
      );
      recorder.recordSimple(
        severity: DiagnosticSeverity.error,
        category: DiagnosticCategory.application,
        title: 'c',
      );

      expect(recorder.events.length, 2);
      expect(recorder.events.first.title, 'b');
      expect(recorder.events.last.title, 'c');
      expect(recorder.errorCount, 1);
      expect(recorder.warningCount, 1);
    });

    test('filters by severity and category', () {
      final recorder = DiagnosticsRecorder();
      recorder.recordSimple(
        severity: DiagnosticSeverity.error,
        category: DiagnosticCategory.playback,
        title: 'playback error',
      );
      recorder.recordSimple(
        severity: DiagnosticSeverity.warning,
        category: DiagnosticCategory.settings,
        title: 'settings warning',
      );

      expect(recorder.filtered(severity: DiagnosticSeverity.error).single.title, 'playback error');
      expect(recorder.filtered(category: DiagnosticCategory.settings).single.title, 'settings warning');
    });

    test('sanitizes paths/uris/tokens in export', () {
      final recorder = DiagnosticsRecorder();
      recorder.recordSimple(
        severity: DiagnosticSeverity.error,
        category: DiagnosticCategory.platformChannel,
        title: 'channel',
        message: 'failed file:///storage/emulated/0/Music/song.mp3 token=abc123',
        safeContext: <String, Object?>{'uri': 'content://media/external/audio/1', 'ok': true},
      );

      final text = recorder.exportText(snapshot: <String, Object?>{'isPlaying': false});
      expect(text.contains('/storage/emulated/0'), isFalse);
      expect(text.contains('content://media/external'), isFalse);
      expect(text.contains('token=abc123'), isFalse);
      expect(text.contains('<redacted-path>'), isTrue);
      expect(text.contains('<redacted-uri>'), isTrue);
      expect(text.contains('Physical audible output: Unknown'), isTrue);
    });

    test('event map round trip preserves fields', () {
      final event = DiagnosticsEvent(
        id: 'e1',
        timestamp: DateTime.utc(2026, 1, 1),
        severity: DiagnosticSeverity.critical,
        category: DiagnosticCategory.mediaTransition,
        title: 'transition',
        message: 'msg',
        subsystem: 'playback',
        operation: 'autoNext',
        safeContext: const <String, Object?>{'a': 1},
        errorType: 'StateError',
        recoverable: true,
        recoveryStatus: 'attempted',
      );

      final restored = DiagnosticsEvent.fromMap(event.toMap());
      expect(restored.id, event.id);
      expect(restored.severity, event.severity);
      expect(restored.category, event.category);
      expect(restored.title, event.title);
      expect(restored.safeContext['a'], 1);
      expect(restored.recoverable, isTrue);
    });

    test('export includes diagnostic collection metadata and UNKNOWN completeness by default', () {
      final recorder = DiagnosticsRecorder();
      final text = recorder.exportText();
      expect(text.contains('DIAGNOSTIC COLLECTION'), isTrue);
      expect(text.contains('pipelineVersion: sentinel-diagnostics-v2'), isTrue);
      expect(text.contains('finalDrainAttempted: false'), isTrue);
      expect(text.contains('completenessStatus: UNKNOWN'), isTrue);
      expect(text.contains('queueOverflowStatus: unknown'), isTrue);
      expect(text.contains('Report may be incomplete'), isTrue);
    });

    test('final drain success marks report complete within observable limits', () {
      final recorder = DiagnosticsRecorder();
      recorder.collection.noteDrainAttempt();
      recorder.collection.noteDrainResult(
        status: DiagnosticsDrainStatus.success,
        nativeEventsDrainedDelta: 3,
        mappedDelta: 3,
        ignoredDelta: 0,
        forFinalExport: true,
      );

      final text = recorder.exportText();
      expect(text.contains('finalDrainAttempted: true'), isTrue);
      expect(text.contains('finalDrainCompleted: true'), isTrue);
      expect(text.contains('completenessStatus: COMPLETE_WITHIN_OBSERVABLE_LIMITS'), isTrue);
      expect(text.contains('nativeEventsDrained: 3'), isTrue);
      expect(text.contains('eventsMapped: 3'), isTrue);
      expect(text.contains('FINAL_DRAIN_FAILED'), isFalse);
    });

    test('final drain timeout/failure marks report incomplete visibly', () {
      final recorder = DiagnosticsRecorder();
      recorder.collection.noteDrainAttempt();
      recorder.collection.noteDrainResult(
        status: DiagnosticsDrainStatus.timeout,
        nativeEventsDrainedDelta: 0,
        mappedDelta: 0,
        ignoredDelta: 0,
        error: 'timeout',
        forFinalExport: true,
      );

      final text = recorder.exportText();
      expect(text.contains('completenessStatus: FINAL_DRAIN_FAILED'), isTrue);
      expect(text.contains('finalDrainCompleted: false'), isTrue);
      expect(text.contains('finalDrainStatus: timeout'), isTrue);
      expect(text.contains('Report may be incomplete'), isTrue);
    });

    test('collection counters accumulate and export count increments', () {
      final recorder = DiagnosticsRecorder();
      recorder.collection.noteDrainAttempt();
      recorder.collection.noteDrainResult(
        status: DiagnosticsDrainStatus.success,
        nativeEventsDrainedDelta: 2,
        mappedDelta: 2,
        ignoredDelta: 0,
      );
      recorder.collection.noteDrainAttempt();
      recorder.collection.noteDrainResult(
        status: DiagnosticsDrainStatus.failed,
        nativeEventsDrainedDelta: 0,
        mappedDelta: 0,
        ignoredDelta: 0,
        error: 'bridge',
      );

      expect(recorder.collection.drainAttempts, 2);
      expect(recorder.collection.drainSuccesses, 1);
      expect(recorder.collection.drainFailures, 1);
      expect(recorder.collection.nativeEventsDrained, 2);
      expect(recorder.collection.eventsMapped, 2);

      recorder.exportText();
      recorder.exportText();
      expect(recorder.collection.exportCount, 2);
    });

    test('export redacts sensitive snapshot fields (title/trackId/path/uri/url)', () {
      final recorder = DiagnosticsRecorder();
      const fakeTitle = 'SECRET_TRACK_TITLE_DO_NOT_LEAK_911';
      const fakeTrackId = 'TRACKID_PRIVATE_ABC123XYZ';
      const fakePath = '/storage/emulated/0/Music/PrivateArtist/SecretSong.mp3';
      const fakeContentUri = 'content://media/external/audio/media/998877';
      const fakeUrl = 'https://example.invalid/private/SECRET_TOKEN_777/song.mp3?token=TOPSECRET';

      final text = recorder.exportText(snapshot: <String, Object?>{
        'title': fakeTitle,
        'trackId': fakeTrackId,
        'sourcePath': fakePath,
        'sourceUri': fakeContentUri,
        'streamUrl': fakeUrl,
        'isPlaying': true,
        'playbackState': 3,
      });

      expect(text.contains(fakeTitle), isFalse);
      expect(text.contains(fakeTrackId), isFalse);
      expect(text.contains(fakePath), isFalse);
      expect(text.contains(fakeContentUri), isFalse);
      expect(text.contains(fakeUrl), isFalse);
      expect(text.contains('SECRET_TOKEN_777'), isFalse);
      expect(text.contains('TOPSECRET'), isFalse);
      expect(text.contains('<redacted>'), isTrue);
      // safe operational snapshot fields remain visible
      expect(text.contains('isPlaying: true'), isTrue);
      expect(text.contains('playbackState: 3'), isTrue);
    });

    test('export redacts raw lastError while preserving safe diagnostic status', () {
      final recorder = DiagnosticsRecorder();
      const fakeError = 'Playback failed for SECRET_TRACK_TITLE_DO_NOT_LEAK_911 at file:///storage/emulated/0/Music/SecretSong.mp3 token=LEAKME';

      final text = recorder.exportText(snapshot: <String, Object?>{
        'lastError': fakeError,
        'playbackState': 1,
        'isReady': false,
        'hasQueue': true,
      });

      expect(text.contains('SECRET_TRACK_TITLE_DO_NOT_LEAK_911'), isFalse);
      expect(text.contains('/storage/emulated/0/Music/SecretSong.mp3'), isFalse);
      expect(text.contains('token=LEAKME'), isFalse);
      expect(text.contains('LEAKME'), isFalse);
      expect(text.contains('lastError: <redacted-error>'), isTrue);
      // safe operational snapshot fields remain visible
      expect(text.contains('playbackState: 1'), isTrue);
      expect(text.contains('isReady: false'), isTrue);
      expect(text.contains('hasQueue: true'), isTrue);
    });

    test('event context and snapshot values follow same privacy policy', () {
      final recorder = DiagnosticsRecorder();
      recorder.recordSimple(
        severity: DiagnosticSeverity.error,
        category: DiagnosticCategory.playback,
        title: 'playback_error',
        message: 'failed file:///storage/emulated/0/Music/PRIVATE_EVENT.mp3 token=EVENTSECRET',
        safeContext: <String, Object?>{
          'uri': 'content://media/external/audio/55',
          'queueIndex': 2,
          'isPlaying': true,
        },
      );

      final text = recorder.exportText(snapshot: <String, Object?>{
        'title': 'PRIVATE_SNAPSHOT_TITLE',
        'trackId': 'PRIVATE_SNAPSHOT_ID',
        'queueIndex': 2,
        'isPlaying': true,
      });

      // event context sanitized
      expect(text.contains('/storage/emulated/0/Music/PRIVATE_EVENT.mp3'), isFalse);
      expect(text.contains('content://media/external/audio/55'), isFalse);
      expect(text.contains('token=EVENTSECRET'), isFalse);
      // snapshot sanitized
      expect(text.contains('PRIVATE_SNAPSHOT_TITLE'), isFalse);
      expect(text.contains('PRIVATE_SNAPSHOT_ID'), isFalse);
      // safe operational values remain
      expect(text.contains('queueIndex: 2'), isTrue);
      expect(text.contains('isPlaying: true'), isTrue);
    });

    test('unknown snapshot string keys are redacted by default', () {
      final recorder = DiagnosticsRecorder();
      final text = recorder.exportText(snapshot: <String, Object?>{
        'mysteryField': 'MAY_CONTAIN_MEDIA_NAME_SECRET',
        'safeNumeric': 42,
        'safeBool': false,
      });

      expect(text.contains('MAY_CONTAIN_MEDIA_NAME_SECRET'), isFalse);
      expect(text.contains('mysteryField: <redacted>'), isTrue);
      expect(text.contains('safeNumeric: 42'), isTrue);
      expect(text.contains('safeBool: false'), isTrue);
    });
  });
}
