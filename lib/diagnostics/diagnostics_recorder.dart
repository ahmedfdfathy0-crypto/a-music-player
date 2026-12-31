import 'diagnostics_event.dart';

/// Bounded in-memory diagnostics recorder (session history).
/// No PII, no file paths, no network upload, no continuous position logging.
class DiagnosticsRecorder {
  DiagnosticsRecorder({this.maxEvents = 300});

  final int maxEvents;
  final List<DiagnosticsEvent> _events = <DiagnosticsEvent>[];
  int _seq = 0;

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
    final buf = StringBuffer();
    buf.writeln('A MUSIC — SENTINEL DIAGNOSTIC REPORT');
    buf.writeln('Generated At: ${DateTime.now().toIso8601String()}');
    buf.writeln('Events: ${_events.length}');
    buf.writeln('Errors: $errorCount');
    buf.writeln('Warnings: $warningCount');
    if (snapshot != null && snapshot.isNotEmpty) {
      buf.writeln('');
      buf.writeln('PLAYBACK SNAPSHOT');
      for (final entry in snapshot.entries) {
        buf.writeln('${entry.key}: ${entry.value}');
      }
    }
    buf.writeln('');
    buf.writeln('EVENT TIMELINE');
    for (final e in _events.reversed.take(100)) {
      buf.writeln('[${e.timestamp.toIso8601String()}] [${e.severity.name}] [${e.category.name}]');
      buf.writeln('Title: ${e.title}');
      if (e.message.isNotEmpty) buf.writeln('Message: ${e.message}');
      if (e.subsystem.isNotEmpty) buf.writeln('Subsystem: ${e.subsystem}');
      if (e.operation.isNotEmpty) buf.writeln('Operation: ${e.operation}');
      if (e.errorType.isNotEmpty) buf.writeln('ErrorType: ${e.errorType}');
      if (e.safeContext.isNotEmpty) buf.writeln('Context: ${sanitizeContext(e.safeContext)}');
      buf.writeln('Recoverable: ${e.recoverable}');
      if (e.recoveryStatus.isNotEmpty) buf.writeln('Recovery: ${e.recoveryStatus}');
      buf.writeln('');
    }
    buf.writeln('LIMITATIONS');
    buf.writeln('Physical audible output: Unknown (not measurable by app).');
    buf.writeln('This report is local-only and sanitized; no upload performed.');
    return buf.toString();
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
      } else {
        out[key] = sanitize('$value');
      }
    }
    return out;
  }
}
