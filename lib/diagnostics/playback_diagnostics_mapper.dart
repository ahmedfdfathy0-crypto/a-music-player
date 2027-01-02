import 'diagnostics_event.dart';
import 'diagnostics_recorder.dart';

class DiagnosticsMapResult {
  const DiagnosticsMapResult({
    required this.received,
    required this.mapped,
    required this.ignored,
  });

  final int received;
  final int mapped;
  final int ignored;
}

/// Maps native playback diagnostic payloads (from PlaybackService) into
/// bounded DiagnosticsRecorder events. Pure/sanitized; no PII/paths/URIs.
class PlaybackDiagnosticsMapper {
  static int recordNativeRows(
    DiagnosticsRecorder recorder,
    List<dynamic> rows,
  ) {
    return recordNativeRowsDetailed(recorder, rows).mapped;
  }

  static int _asInt(Object? value, int fallback) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  static double _asDouble(Object? value, double fallback) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  static bool _asBool(Object? value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final v = value.trim().toLowerCase();
      if (v == 'true' || v == '1') return true;
      if (v == 'false' || v == '0') return false;
    }
    return fallback;
  }

  static DiagnosticsMapResult recordNativeRowsDetailed(
    DiagnosticsRecorder recorder,
    List<dynamic> rows,
  ) {
    var mapped = 0;
    var ignored = 0;
    for (final row in rows) {
      if (row is! Map) {
        ignored++;
        continue;
      }
      final event = '${row['event'] ?? ''}';
      if (event.isEmpty) {
        ignored++;
        continue;
      }
      try {
        final reason = '${row['reason'] ?? ''}';
        final severity = event == 'player_error'
            ? DiagnosticSeverity.error
            : (event == 'playback_suppression_changed'
                ? DiagnosticSeverity.warning
                : DiagnosticSeverity.info);
        final category = (event == 'media_item_transition' || event == 'position_discontinuity')
            ? DiagnosticCategory.mediaTransition
            : ((event.contains('audio_focus') || event.contains('becoming_noisy'))
                ? DiagnosticCategory.audioFocus
                : DiagnosticCategory.playback);
        final context = <String, Object?>{
          'playbackState': _asInt(row['playbackState'], -1),
          'playWhenReady': _asBool(row['playWhenReady']),
          'isPlaying': _asBool(row['isPlaying']),
          'suppressionReason': _asInt(row['suppressionReason'], -1),
          'positionMs': _asInt(row['positionMs'], 0),
          'durationMs': _asInt(row['durationMs'], 0),
          'queueIndex': _asInt(row['queueIndex'], -1),
          'queueLength': _asInt(row['queueLength'], 0),
          'hasMedia': _asBool(row['hasMedia']),
          'volume': _asDouble(row['volume'], -1),
          'transitionGain': _asDouble(row['transitionGain'], -1),
          if (('${row['error'] ?? ''}').isNotEmpty) 'error': '${row['error'] ?? ''}',
          if (row.containsKey('discontinuityReason')) 'discontinuityReason': '${row['discontinuityReason'] ?? ''}',
          if (row.containsKey('oldPositionMs')) 'oldPositionMs': _asInt(row['oldPositionMs'], -1),
          if (row.containsKey('newPositionMs')) 'newPositionMs': _asInt(row['newPositionMs'], -1),
          if (row.containsKey('oldMediaItemIndex')) 'oldMediaItemIndex': _asInt(row['oldMediaItemIndex'], -1),
          if (row.containsKey('newMediaItemIndex')) 'newMediaItemIndex': _asInt(row['newMediaItemIndex'], -1),
          if (row.containsKey('audioSessionId')) 'audioSessionId': _asInt(row['audioSessionId'], -1),
          if (row.containsKey('routeTypes')) 'routeTypes': '${row['routeTypes'] ?? ''}',
        };
        recorder.recordSimple(
          severity: severity,
          category: category,
          title: event,
          message: reason,
          subsystem: 'native',
          operation: event,
          safeContext: context,
          errorType: event == 'player_error' ? 'PlaybackException' : '',
          recoverable: event == 'player_error',
        );
        mapped++;
      } catch (_) {
        // Malformed row must not corrupt the rest of the drain/report.
        ignored++;
      }
    }
    return DiagnosticsMapResult(received: rows.length, mapped: mapped, ignored: ignored);
  }
}
