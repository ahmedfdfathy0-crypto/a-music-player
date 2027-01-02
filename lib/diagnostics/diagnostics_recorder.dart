import 'diagnostics_event.dart';

enum DiagnosticsDrainStatus {
  notAttempted,
  success,
  empty,
  failed,
  timeout,
  bridgeUnavailable,
}

class DiagnosticsCollectionMeta {
  DiagnosticsCollectionMeta({DateTime? sessionStartedAt})
      : sessionStartedAt = sessionStartedAt ?? DateTime.now(),
        collectionSessionId =
            'sess_${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}';

  static const String pipelineVersion = 'sentinel-diagnostics-v2';

  final String collectionSessionId;
  final DateTime sessionStartedAt;

  int drainAttempts = 0;
  int drainSuccesses = 0;
  int drainFailures = 0;
  int nativeEventsDrained = 0;
  int eventsMapped = 0;
  int eventsIgnored = 0;
  int exportCount = 0;

  bool finalDrainAttempted = false;
  bool finalDrainCompleted = false;
  DiagnosticsDrainStatus finalDrainStatus = DiagnosticsDrainStatus.notAttempted;
  String finalDrainError = '';

  DiagnosticsDrainStatus lastDrainStatus = DiagnosticsDrainStatus.notAttempted;
  String lastDrainError = '';
  DateTime? lastDrainAt;
  DateTime? lastSuccessfulDrainAt;
  bool? nativeDiagnosticsAvailable;

  /// Unknown unless a future native bridge exposes queue overflow counters.
  String queueOverflowStatus = 'unknown';

  void noteDrainAttempt() {
    drainAttempts++;
  }

  void noteDrainResult({
    required DiagnosticsDrainStatus status,
    required int nativeEventsDrainedDelta,
    required int mappedDelta,
    required int ignoredDelta,
    String error = '',
    bool forFinalExport = false,
  }) {
    lastDrainAt = DateTime.now();
    lastDrainStatus = status;
    lastDrainError = DiagnosticsRecorder.sanitize(error);
    if (status == DiagnosticsDrainStatus.success || status == DiagnosticsDrainStatus.empty) {
      drainSuccesses++;
      nativeEventsDrained += nativeEventsDrainedDelta;
      eventsMapped += mappedDelta;
      eventsIgnored += ignoredDelta;
      lastSuccessfulDrainAt = lastDrainAt;
      nativeDiagnosticsAvailable = true;
    } else {
      drainFailures++;
      if (status == DiagnosticsDrainStatus.bridgeUnavailable) {
        nativeDiagnosticsAvailable = false;
      }
    }
    if (forFinalExport) {
      finalDrainAttempted = true;
      finalDrainCompleted = status == DiagnosticsDrainStatus.success || status == DiagnosticsDrainStatus.empty;
      finalDrainStatus = status;
      finalDrainError = DiagnosticsRecorder.sanitize(error);
    }
  }

  String get completenessStatus {
    if (!finalDrainAttempted) return 'UNKNOWN';
    if (finalDrainStatus == DiagnosticsDrainStatus.failed ||
        finalDrainStatus == DiagnosticsDrainStatus.timeout ||
        finalDrainStatus == DiagnosticsDrainStatus.bridgeUnavailable) {
      return 'FINAL_DRAIN_FAILED';
    }
    if (finalDrainCompleted) return 'COMPLETE_WITHIN_OBSERVABLE_LIMITS';
    return 'PARTIAL';
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'pipelineVersion': pipelineVersion,
        'collectionSessionId': collectionSessionId,
        'sessionStartedAt': sessionStartedAt.toIso8601String(),
        'drainAttempts': drainAttempts,
        'drainSuccesses': drainSuccesses,
        'drainFailures': drainFailures,
        'nativeEventsDrained': nativeEventsDrained,
        'eventsMapped': eventsMapped,
        'eventsIgnored': eventsIgnored,
        'exportCount': exportCount,
        'finalDrainAttempted': finalDrainAttempted,
        'finalDrainCompleted': finalDrainCompleted,
        'finalDrainStatus': finalDrainStatus.name,
        'finalDrainError': finalDrainError,
        'lastDrainStatus': lastDrainStatus.name,
        'lastDrainError': lastDrainError,
        'lastDrainAt': lastDrainAt?.toIso8601String() ?? '',
        'lastSuccessfulDrainAt': lastSuccessfulDrainAt?.toIso8601String() ?? '',
        'nativeDiagnosticsAvailable': nativeDiagnosticsAvailable?.toString() ?? 'unknown',
        'queueOverflowStatus': queueOverflowStatus,
        'completenessStatus': completenessStatus,
      };
}

/// Bounded in-memory diagnostics recorder (session history).
/// No PII, no file paths, no network upload, no continuous position logging.
class DiagnosticsRecorder {
  DiagnosticsRecorder({this.maxEvents = 300});

  final int maxEvents;
  final List<DiagnosticsEvent> _events = <DiagnosticsEvent>[];
  int _seq = 0;
  final DiagnosticsCollectionMeta collection = DiagnosticsCollectionMeta();

  List<DiagnosticsEvent> get events => List<DiagnosticsEvent>.unmodifiable(_events);

  int get errorCount =>
      _events.where((e) => e.severity == DiagnosticSeverity.error || e.severity == DiagnosticSeverity.critical).length;
  int get warningCount =>
      _events.where((e) => e.severity == DiagnosticSeverity.warning).length;

  void record(DiagnosticsEvent event) {
    _events.add(event);
    if (_events.length > maxEvents) {
      _events.removeRange(0, _events.length - maxEvents);
    }
  }

  DiagnosticsEvent recordSimple({
    required DiagnosticSeverity severity,
    required DiagnosticCategory category,
    required String title,
    String message = '',
    String subsystem = '',
    String operation = '',
    Map<String, Object?> safeContext = const <String, Object?>{},
    String errorType = '',
    bool recoverable = false,
    String recoveryStatus = '',
    DateTime? timestamp,
  }) {
    final event = DiagnosticsEvent(
      id: 'ev_${++_seq}',
      timestamp: timestamp ?? DateTime.now(),
      severity: severity,
      category: category,
      title: title,
      message: sanitize(message),
      subsystem: subsystem,
      operation: operation,
      safeContext: sanitizeContext(safeContext),
      errorType: errorType,
      recoverable: recoverable,
      recoveryStatus: recoveryStatus,
    );
    record(event);
    return event;
  }

  void clear() => _events.clear();

  List<DiagnosticsEvent> filtered({DiagnosticSeverity? severity, DiagnosticCategory? category, String? query}) {
    final q = (query ?? '').trim().toLowerCase();
    return _events.where((e) {
      if (severity != null && e.severity != severity) return false;
      if (category != null && e.category != category) return false;
      if (q.isNotEmpty) {
        final hay = '${e.title} ${e.message} ${e.subsystem} ${e.operation} ${e.category.name} ${e.severity.name}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList(growable: false);
  }

  String exportText({Map<String, Object?>? snapshot}) {
    collection.exportCount++;
    final buf = StringBuffer();
    buf.writeln('A MUSIC — SENTINEL DIAGNOSTIC REPORT');
    buf.writeln('Generated At: ${DateTime.now().toIso8601String()}');
    buf.writeln('Events: ${_events.length}');
    buf.writeln('Errors: $errorCount');
    buf.writeln('Warnings: $warningCount');
    buf.writeln('');
    buf.writeln('DIAGNOSTIC COLLECTION');
    final meta = collection.toMap();
    for (final entry in meta.entries) {
      buf.writeln('${entry.key}: ${sanitizeExportValue(entry.key, entry.value)}');
    }
    buf.writeln('');
    buf.writeln('COLLECTION NOTES');
    buf.writeln('Completeness describes only diagnostic collection observability, not physical audio output.');
    if (collection.completenessStatus != 'COMPLETE_WITHIN_OBSERVABLE_LIMITS') {
      buf.writeln('Report may be incomplete; do not treat missing events as proof they never occurred.');
    }
    if (collection.finalDrainCompleted && collection.nativeEventsDrained == 0) {
      buf.writeln('Final drain completed; no native playback diagnostic rows were received during this collection session.');
    }
    if (collection.nativeDiagnosticsAvailable == false) {
      buf.writeln('Native diagnostics bridge unavailable; report may not include native playback events.');
    }
    if (collection.lastSuccessfulDrainAt == null) {
      buf.writeln('No successful native drain recorded during this collection session.');
    }
    if (collection.queueOverflowStatus == 'unknown') {
      buf.writeln('Native queue overflow is unknown (no native overflow counter exposed by bridge).');
    }
    if (snapshot != null && snapshot.isNotEmpty) {
      buf.writeln('');
      buf.writeln('PLAYBACK SNAPSHOT');
      final safeSnapshot = sanitizeSnapshot(snapshot);
      for (final entry in safeSnapshot.entries) {
        buf.writeln('${entry.key}: ${entry.value}');
      }
    }
    buf.writeln('');
    buf.writeln('EVENT TIMELINE');
    for (final e in _events.reversed.take(100)) {
      buf.writeln('[${e.timestamp.toIso8601String()}] [${e.severity.name}] [${e.category.name}]');
      buf.writeln('Title: ${sanitize(e.title)}');
      if (e.message.isNotEmpty) buf.writeln('Message: ${sanitize(e.message)}');
      if (e.subsystem.isNotEmpty) buf.writeln('Subsystem: ${sanitize(e.subsystem)}');
      if (e.operation.isNotEmpty) buf.writeln('Operation: ${sanitize(e.operation)}');
      if (e.errorType.isNotEmpty) buf.writeln('ErrorType: ${sanitize(e.errorType)}');
      if (e.safeContext.isNotEmpty) buf.writeln('Context: ${sanitizeContext(e.safeContext)}');
      buf.writeln('Recoverable: ${e.recoverable}');
      if (e.recoveryStatus.isNotEmpty) buf.writeln('Recovery: ${sanitize(e.recoveryStatus)}');
      buf.writeln('');
    }
    buf.writeln('LIMITATIONS');
    buf.writeln('Physical audible output: Unknown (not measurable by app).');
    buf.writeln('This report is local-only and sanitized; no upload performed.');
    return buf.toString();
  }

  static const Set<String> _safeSnapshotKeys = <String>{
    'isplaying',
    'playwhenready',
    'playbackstate',
    'playbacksuppressionreason',
    'isready',
    'hasqueue',
    'positionms',
    'durationms',
    'repeatmode',
    'shuffleenabled',
    'sleepactive',
    'crossfadms',
    'crossfadems',
    'gapless',
    'skipsilence',
    'audibleoutput',
    'volume',
    'transitiongain',
    'buffersize',
    'dspenabled',
  };

  static const Set<String> _safeOperationalStringKeys = <String>{
    'audibleoutput',
    'pipelineversion',
    'collectionsessionid',
    'completenessstatus',
    'finaldrainstatus',
    'lastdrainstatus',
    'queueoverflowstatus',
    'sessionstartedat',
    'lastdrainat',
    'lastsuccessfuldrainat',
    'nativediagnosticsavailable',
  };

  static const Set<String> _sensitiveSnapshotKeys = <String>{
    'title',
    'trackid',
    'track_id',
    'mediaid',
    'media_id',
    'artist',
    'album',
    'albumid',
    'album_id',
    'name',
    'displayname',
    'display_name',
    'uri',
    'url',
    'path',
    'filepath',
    'file_path',
    'source',
    'mediasource',
    'media_source',
    'queuetitle',
    'queue_title',
  };

  static const Set<String> _pathLikeKeys = <String>{
    'uri',
    'url',
    'path',
    'filepath',
    'file_path',
    'source',
    'mediasource',
    'media_source',
  };

  static const Set<String> _errorLikeKeys = <String>{
    'lasterror',
    'error',
    'message',
    'finaldrainerror',
    'lastdrainerror',
    'errortype',
    'exception',
    'stacktrace',
    'stack_trace',
  };

  static Map<String, Object?> sanitizeSnapshot(Map<String, Object?> snapshot) {
    final out = <String, Object?>{};
    for (final entry in snapshot.entries) {
      out[entry.key] = sanitizeExportValue(entry.key, entry.value);
    }
    return out;
  }

  static Object? sanitizeExportValue(String key, Object? value) {
    if (value == null) return null;
    final normalizedKey = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (value is bool || value is num) {
      // Numeric/bool values are safe operational data even for unknown keys.
      return value;
    }
    if (value is Map) {
      final mapped = <String, Object?>{};
      for (final e in value.entries) {
        mapped['${e.key}'] = sanitizeExportValue('${e.key}', e.value);
      }
      return mapped;
    }
    if (value is Iterable) {
      return value.map((e) => sanitizeExportValue(key, e)).toList();
    }

    final raw = '$value';
    if (_sensitiveSnapshotKeys.contains(normalizedKey)) {
      if (_pathLikeKeys.contains(normalizedKey)) {
        return sanitize(raw);
      }
      return '<redacted>';
    }
    if (_errorLikeKeys.contains(normalizedKey)) {
      // Error messages may embed media metadata/titles/paths; redact the raw value
      // but keep a stable marker so presence of an error remains visible.
      final sanitized = sanitize(raw);
      if (sanitized.isEmpty) return '';
      // If sanitization already fully redacted path/uri/token content only, the
      // remaining text may still contain sensitive media metadata. Redact fully.
      return '<redacted-error>';
    }
    if (_safeOperationalStringKeys.contains(normalizedKey)) {
      return sanitize(raw);
    }
    if (_safeSnapshotKeys.contains(normalizedKey)) {
      // Known-safe operational field; still sanitize strings defensively.
      return sanitize(raw);
    }
    // Unknown string value: redact to avoid leaking media metadata/identifiers.
    return raw.isEmpty ? '' : '<redacted>';
  }

  static String sanitize(String input) {
    var s = input;
    // Redact absolute paths / URIs.
    s = s.replaceAll(RegExp(r'file:\/\/\/[^\s,}]+'), '<redacted-path>');
    s = s.replaceAll(RegExp(r'content:\/\/[^\s,}]+'), '<redacted-uri>');
    s = s.replaceAll(RegExp(r'\/storage\/[^\s,}]+'), '<redacted-path>');
    s = s.replaceAll(RegExp(r'\/data\/[^\s,}]+'), '<redacted-path>');
    // Redact token/key-like values.
    s = s.replaceAll(RegExp(r'(token|key|secret|password)=([^\s&]+)', caseSensitive: false), r'$1=<redacted>');
    return s;
  }

  static Map<String, Object?> sanitizeContext(Map<String, Object?> context) {
    final out = <String, Object?>{};
    for (final entry in context.entries) {
      final key = entry.key;
      final value = entry.value;
      if (value == null) {
        out[key] = null;
      } else if (value is num || value is bool) {
        out[key] = value;
      } else if (value is Map) {
        final mapped = <String, Object?>{};
        for (final e in value.entries) {
          mapped['${e.key}'] = sanitizeExportValue('${e.key}', e.value);
        }
        out[key] = mapped;
      } else if (value is Iterable && value is! String) {
        out[key] = value.map((e) => sanitizeExportValue(key, e)).toList();
      } else {
        final raw = '$value';
        final normalizedKey = key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        if (_sensitiveSnapshotKeys.contains(normalizedKey)) {
          if (_pathLikeKeys.contains(normalizedKey)) {
            out[key] = sanitize(raw);
          } else {
            out[key] = '<redacted>';
          }
        } else if (_errorLikeKeys.contains(normalizedKey)) {
          out[key] = '<redacted-error>';
        } else {
          out[key] = sanitize(raw);
        }
      }
    }
    return out;
  }
}
