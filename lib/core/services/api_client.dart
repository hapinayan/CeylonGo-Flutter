import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/constants/api_constants.dart';
import '../../features/auth/models/api_error.dart';
import 'secure_storage_service.dart';

/// Shared HTTP client helper for authenticated and public JSON API calls.
class ApiClient {
  static Map<String, dynamic> requireObject(Object? data) {
    if (data is Map<String, dynamic>) return data;
    throw ApiError.generic(500, 'Expected an API response object.');
  }

  static Object? decodeResponse(
    http.Response response, {
    ApiError Function()? invalidResponse,
  }) {
    try {
      final body = utf8.decode(response.bodyBytes);
      return body.trim().isEmpty ? null : jsonDecode(body);
    } on FormatException {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        throw invalidResponse?.call() ??
            ApiError.generic(502, 'The server returned an invalid response.');
      }
      return null;
    }
  }

  static Future<T> guardRequest<T>(
    Future<T> Function() request, Duration timeout,
  ) async {
    try {
      return await request().timeout(timeout);
    } on TimeoutException {
      throw ApiError.timeout();
    } on SocketException {
      throw ApiError.network();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException {
      throw ApiError.generic(502, 'The server returned an invalid response.');
    }
  }

  final http.Client _client;
  final SecureStorageService _storage;
  final Duration timeoutDuration;

  ApiClient({
    http.Client? client,
    SecureStorageService? storageService,
    this.timeoutDuration = const Duration(seconds: 20),
  })  : _client = client ?? http.Client(),
        _storage = storageService ?? SecureStorageService();

  Future<Map<String, String>> headers({bool auth = true}) async {
    if (!auth) return ApiConstants.defaultHeaders;
    final token = await _storage.getToken();
    if (token != null && token.trim().isNotEmpty) {
      return ApiConstants.authHeaders(token);
    }
    return ApiConstants.defaultHeaders;
  }

  Future<String?> getToken() => _storage.getToken();

  Future<dynamic> get(
    String url, {
    Map<String, String>? queryParameters,
    bool auth = true,
  }) async {
    final uri = Uri.parse(url).replace(
      queryParameters: (queryParameters != null && queryParameters.isNotEmpty)
          ? queryParameters
          : null,
    );
    return _send(auth, (h) {
      return _client.get(uri, headers: h).timeout(timeoutDuration);
    });
  }

  Future<dynamic> post(
    String url, {
    Object? body,
    bool auth = true,
  }) async {
    final uri = Uri.parse(url);
    return _send(auth, (h) {
      return _client
          .post(uri, headers: h, body: body != null ? jsonEncode(body) : null)
          .timeout(timeoutDuration);
    });
  }

  Future<dynamic> put(
    String url, {
    Object? body,
    bool auth = true,
  }) async {
    final uri = Uri.parse(url);
    return _send(auth, (h) {
      return _client
          .put(uri, headers: h, body: body != null ? jsonEncode(body) : null)
          .timeout(timeoutDuration);
    });
  }

  Future<dynamic> patch(
    String url, {
    Object? body,
    bool auth = true,
  }) async {
    final uri = Uri.parse(url);
    return _send(auth, (h) {
      return _client
          .patch(uri, headers: h, body: body != null ? jsonEncode(body) : null)
          .timeout(timeoutDuration);
    });
  }

  Future<dynamic> delete(
    String url, {
    bool auth = true,
  }) async {
    final uri = Uri.parse(url);
    return _send(auth, (h) {
      return _client.delete(uri, headers: h).timeout(timeoutDuration);
    });
  }

  Future<dynamic> _send(
    bool auth,
    Future<http.Response> Function(Map<String, String>) execute,
  ) async {
    try {
      final token = auth ? await _storage.getToken() : null;
      final hasToken = token != null && token.trim().isNotEmpty;
      final response = await execute(
        hasToken ? ApiConstants.authHeaders(token) : ApiConstants.defaultHeaders,
      );
      if (response.statusCode == 401 && hasToken) {
        try {
          await _storage.clearIfTokenMatches(token);
        } catch (_) {
          // Preserve the server's authorization error if storage is unavailable.
        }
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = utf8.decode(response.bodyBytes);
        return body.trim().isEmpty ? null : jsonDecode(body);
      }

      Map<String, dynamic> data = {};
      if (response.bodyBytes.isNotEmpty) {
        try {
          final decoded = jsonDecode(utf8.decode(response.bodyBytes));
          if (decoded is Map<String, dynamic>) {
            data = decoded;
          }
        } catch (_) {}
      }
      throw ApiError.fromJson(response.statusCode, data);
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    } on FormatException catch (e) {
      throw ApiError.generic(500, e.message);
    }
  }
}
