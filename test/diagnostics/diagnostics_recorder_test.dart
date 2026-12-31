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
  });
}
