import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.errors = const {}});

  final String message;
  final int? statusCode;
  final Map<String, dynamic> errors;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required this.baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 12),
  }) : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  final Duration timeout;

  String? bearerToken;

  void setBearerToken(String? token) {
    bearerToken = token;
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    final base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final uri = Uri.parse('$base$normalized');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(
      queryParameters: query.map((key, value) => MapEntry(key, '$value')),
    );
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    return _send(() => _client.get(_uri(path, query), headers: _headers()));
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
  }) async {
    return _send(
      () => _client.post(
        _uri(path),
        headers: {..._headers(), ...?extraHeaders},
        body: jsonEncode(body ?? const {}),
      ),
    );
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
  }) async {
    return _send(
      () => _client.patch(
        _uri(path),
        headers: {..._headers(), ...?extraHeaders},
        body: jsonEncode(body ?? const {}),
      ),
    );
  }

  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _send(
      () => _client.delete(
        _uri(path),
        headers: _headers(),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Map<String, String> _headers() => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (bearerToken != null) 'Authorization': 'Bearer $bearerToken',
  };

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request,
  ) async {
    try {
      final response = await request().timeout(timeout);
      final dynamic decoded = response.body.isEmpty
          ? {}
          : jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errors = decoded is Map && decoded['errors'] is Map
            ? Map<String, dynamic>.from(decoded['errors'] as Map)
            : const <String, dynamic>{};
        final message = decoded is Map
            ? (decoded['message']?.toString() ?? 'The API request failed.')
            : 'The API request failed.';
        throw ApiException(
          message,
          statusCode: response.statusCode,
          errors: errors,
        );
      }
      if (decoded is! Map) {
        throw const ApiException('The API returned an invalid JSON response.');
      }
      return Map<String, dynamic>.from(decoded);
    } on ApiException {
      rethrow;
    } on http.ClientException catch (_) {
      throw const ApiException('Unable to reach the local GoZaMo API.');
    } on FormatException catch (_) {
      throw const ApiException('The API returned invalid JSON.');
    } on Exception catch (_) {
      throw const ApiException(
        'The API request timed out or could not be completed.',
      );
    }
  }
}
