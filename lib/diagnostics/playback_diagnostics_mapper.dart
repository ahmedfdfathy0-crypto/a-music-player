import 'diagnostics_event.dart';
import 'diagnostics_recorder.dart';

/// Maps native playback diagnostic payloads (from PlaybackService) into
/// bounded DiagnosticsRecorder events. Pure/sanitized; no PII/paths/URIs.
class PlaybackDiagnosticsMapper {
  static int recordNativeRows(
    DiagnosticsRecorder recorder,
    List<dynamic> rows,
  ) {
    var count = 0;
    for (final row in rows) {
      if (row is! Map) continue;
      final event = '${row['event'] ?? ''}';
      if (event.isEmpty) continue;
      final reason = '${row['reason'] ?? ''}';
      final severity = event == 'player_error'
          ? DiagnosticSeverity.error
          : (event == 'playback_suppression_changed'
              ? DiagnosticSeverity.warning
              : DiagnosticSeverity.info);
      final category = (event == 'media_item_transition')
          ? DiagnosticCategory.mediaTransition
          : (event.contains('audio_focus')
              ? DiagnosticCategory.audioFocus
              : DiagnosticCategory.playback);
      recorder.recordSimple(
        severity: severity,
        category: category,
        title: event,
        message: reason,
        subsystem: 'native',
        operation: event,
        safeContext: <String, Object?>{
          'playbackState': (row['playbackState'] as num?)?.toInt() ?? -1,
          'playWhenReady': row['playWhenReady'] == true,
          'isPlaying': row['isPlaying'] == true,
          'suppressionReason': (row['suppressionReason'] as num?)?.toInt() ?? -1,
          'positionMs': (row['positionMs'] as num?)?.toInt() ?? 0,
          'durationMs': (row['durationMs'] as num?)?.toInt() ?? 0,
          'queueIndex': (row['queueIndex'] as num?)?.toInt() ?? -1,
          'queueLength': (row['queueLength'] as num?)?.toInt() ?? 0,
          'hasMedia': row['hasMedia'] == true,
          'volume': (row['volume'] as num?)?.toDouble() ?? -1,
          'transitionGain': (row['transitionGain'] as num?)?.toDouble() ?? -1,
          if (('${row['error'] ?? ''}').isNotEmpty) 'error': '${row['error'] ?? ''}',
        },
        errorType: event == 'player_error' ? 'PlaybackException' : '',
        recoverable: event == 'player_error',
      );
      count++;
    }
    return count;
  }
}
