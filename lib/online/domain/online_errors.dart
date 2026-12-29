enum OnlineErrorKind {
  offline,
  timeout,
  rateLimited,
  unauthorized,
  notFound,
  invalidResponse,
  unsupportedOperation,
  cancelled,
  missingConfiguration,
  providerUnavailable,
}

class OnlineException implements Exception {
  const OnlineException(this.kind, this.message, {this.cause});

  final OnlineErrorKind kind;
  final String message;
  final Object? cause;

  @override
  String toString() => 'OnlineException($kind, $message)';
}
