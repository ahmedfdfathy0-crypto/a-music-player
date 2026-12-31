enum DiagnosticSeverity { info, warning, error, critical }

enum DiagnosticCategory {
  playback,
  mediaTransition,
  queue,
  audioFocus,
  crossfade,
  sleepTimer,
  library,
  mediaStore,
  settings,
  persistence,
  platformChannel,
  lifecycle,
  notification,
  nowPlaying,
  dynamicIsland,
  companion,
  application,
}

class DiagnosticsEvent {
  const DiagnosticsEvent({
    required this.id,
    required this.timestamp,
    required this.severity,
    required this.category,
    required this.title,
    required this.message,
    this.subsystem = '',
    this.operation = '',
    this.safeContext = const <String, Object?>{},
    this.errorType = '',
    this.recoverable = false,
    this.recoveryStatus = '',
  });

  final String id;
  final DateTime timestamp;
  final DiagnosticSeverity severity;
  final DiagnosticCategory category;
  final String title;
  final String message;
  final String subsystem;
  final String operation;
  final Map<String, Object?> safeContext;
  final String errorType;
  final bool recoverable;
  final String recoveryStatus;

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'severity': severity.name,
        'category': category.name,
        'title': title,
        'message': message,
        'subsystem': subsystem,
        'operation': operation,
        'safeContext': safeContext,
        'errorType': errorType,
        'recoverable': recoverable,
        'recoveryStatus': recoveryStatus,
      };

  static DiagnosticsEvent fromMap(Map<dynamic, dynamic> map) {
    DiagnosticSeverity severity = DiagnosticSeverity.info;
    for (final s in DiagnosticSeverity.values) {
      if (s.name == '${map['severity']}') {
        severity = s;
        break;
      }
    }
    DiagnosticCategory category = DiagnosticCategory.application;
    for (final c in DiagnosticCategory.values) {
      if (c.name == '${map['category']}') {
        category = c;
        break;
      }
    }
    final ts = DateTime.tryParse('${map['timestamp'] ?? ''}') ?? DateTime.now();
    final rawContext = map['safeContext'];
    final context = <String, Object?>{};
    if (rawContext is Map) {
      for (final entry in rawContext.entries) {
        context['${entry.key}'] = entry.value;
      }
    }
    return DiagnosticsEvent(
      id: '${map['id'] ?? ''}',
      timestamp: ts,
      severity: severity,
      category: category,
      title: '${map['title'] ?? ''}',
      message: '${map['message'] ?? ''}',
      subsystem: '${map['subsystem'] ?? ''}',
      operation: '${map['operation'] ?? ''}',
      safeContext: context,
      errorType: '${map['errorType'] ?? ''}',
      recoverable: map['recoverable'] == true,
      recoveryStatus: '${map['recoveryStatus'] ?? ''}',
    );
  }
}
