import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/online_errors.dart';
import 'jamendo_config.dart';

class JamendoApiClient {
  JamendoApiClient({required this.config, http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final JamendoConfig config;
  final http.Client _http;

  Future<Map<String, dynamic>> getJson(
    String path,
    Map<String, String> query,
  ) async {
    if (!config.isConfigured) {
      throw const OnlineException(
        OnlineErrorKind.missingConfiguration,
        'Jamendo client ID is not configured.',
      );
    }
    final uri = Uri.parse('${config.baseUrl}$path').replace(
      queryParameters: <String, String>{
        'client_id': config.clientId.trim(),
        'format': 'json',
        ...query,
      },
    );
    if (uri.scheme != 'https') {
      throw const OnlineException(
        OnlineErrorKind.invalidResponse,
        'Only HTTPS Jamendo endpoints are allowed.',
      );
    }

    http.Response response;
    try {
      response = await _http.get(uri).timeout(config.receiveTimeout);
    } on TimeoutException catch (e) {
      throw OnlineException(
        OnlineErrorKind.timeout,
        'Request timed out.',
        cause: e,
      );
    } on SocketException catch (e) {
      throw OnlineException(
        OnlineErrorKind.offline,
        'Network unavailable.',
        cause: e,
      );
    } on http.ClientException catch (e) {
      throw OnlineException(
        OnlineErrorKind.providerUnavailable,
        'Request failed.',
        cause: e,
      );
    }

    if (response.statusCode == 429) {
      throw const OnlineException(
        OnlineErrorKind.rateLimited,
        'Rate limited by provider.',
      );
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const OnlineException(
        OnlineErrorKind.unauthorized,
        'Provider rejected the request.',
      );
    }
    if (response.statusCode == 404) {
      throw const OnlineException(
        OnlineErrorKind.notFound,
        'Resource not found.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw OnlineException(
        OnlineErrorKind.providerUnavailable,
        'Provider returned HTTP ${response.statusCode}.',
      );
    }

    final decoded = _decodeJson(response.body);
    final headers = decoded['headers'];
    if (headers is Map) {
      final status = '${headers['status'] ?? ''}'.toLowerCase();
      final code = headers['code'];
      if (status == 'failed' || (code is num && code != 0)) {
        final msg = '${headers['error_message'] ?? 'Provider request failed.'}';
        throw OnlineException(OnlineErrorKind.providerUnavailable, msg);
      }
    }
    return decoded;
  }

  Map<String, dynamic> _decodeJson(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) {
        return decoded.map((key, value) => MapEntry('$key', value));
      }
      throw const FormatException('Expected JSON object.');
    } on FormatException catch (e) {
      throw OnlineException(
        OnlineErrorKind.invalidResponse,
        'Invalid provider response.',
        cause: e,
      );
    }
  }

  void close() => _http.close();
}
