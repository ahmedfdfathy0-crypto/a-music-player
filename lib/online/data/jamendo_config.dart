class JamendoConfig {
  const JamendoConfig({
    required this.clientId,
    this.baseUrl = 'https://api.jamendo.com/v3.0',
    this.defaultLimit = 20,
    this.maxLimit = 200,
    this.connectTimeout = const Duration(seconds: 10),
    this.receiveTimeout = const Duration(seconds: 15),
  });

  /// Provide via --dart-define=JAMENDO_CLIENT_ID=... (do not hardcode secrets).
  static const String envClientId = String.fromEnvironment(
    'JAMENDO_CLIENT_ID',
    defaultValue: '',
  );

  final String clientId;
  final String baseUrl;
  final int defaultLimit;
  final int maxLimit;
  final Duration connectTimeout;
  final Duration receiveTimeout;

  bool get isConfigured => clientId.trim().isNotEmpty;

  JamendoConfig copyWith({String? clientId}) {
    return JamendoConfig(
      clientId: clientId ?? this.clientId,
      baseUrl: baseUrl,
      defaultLimit: defaultLimit,
      maxLimit: maxLimit,
      connectTimeout: connectTimeout,
      receiveTimeout: receiveTimeout,
    );
  }

  static JamendoConfig fromEnvironment() {
    return const JamendoConfig(clientId: envClientId);
  }
}
