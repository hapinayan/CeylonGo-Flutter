import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/constants/api_constants.dart';
import '../../auth/models/api_error.dart';
import '../models/wallet_commission_models.dart';

/// Read-only client for the provider wallet and its transaction history.
class RealEarningsApiService {
  final http.Client _client;
  final Duration timeoutDuration;

  RealEarningsApiService({
    http.Client? client,
    this.timeoutDuration = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  Future<ProviderWalletSummary> getWallet(String accessToken) async {
    _ensureToken(accessToken);
    final uri = Uri.parse(ApiConstants.providerWalletEndpoint);
    final data = await _getJson(uri, accessToken);
    try {
      return ProviderWalletSummary.fromJson(data);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<ProviderWalletTransactionPage> getTransactions(
    String accessToken, {
    int page = 1,
    int pageSize = 20,
  }) async {
    _ensureToken(accessToken);
    final params = <String, String>{
      'page': page.toString(),
      'page_size': pageSize.toString(),
    };
    final uri = Uri.parse(ApiConstants.providerWalletTransactionsEndpoint)
        .replace(queryParameters: params);
    final data = await _getJson(uri, accessToken);
    try {
      return ProviderWalletTransactionPage.fromJson(data);
    } on FormatException {
      throw _invalidResponseError();
    }
  }

  Future<void> simulateTopUp(
    String token,
    String amount,
    String requestKey,
  ) async {
    _ensureToken(token);
    try {
      final response = await _client
          .post(
            Uri.parse('${ApiConstants.providerWalletEndpoint}/top-up'),
            headers: ApiConstants.authHeaders(token),
            body: jsonEncode({
              'amount': amount,
              'request_key': requestKey,
              'simulate_outcome': 'success',
            }),
          )
          .timeout(timeoutDuration);
      final data = _decodeJsonMap(response.body) ?? const <String, dynamic>{};
      if (response.statusCode != 200) {
        throw _parseApiError(response.statusCode, data);
      }
      if (data['success'] != true) throw _invalidResponseError();
    } on TimeoutException {
      throw ApiError.timeout();
    } on SocketException {
      throw ApiError.network();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  Future<Map<String, dynamic>> _getJson(Uri uri, String accessToken) async {
    try {
      final response = await _client
          .get(uri, headers: ApiConstants.authHeaders(accessToken.trim()))
          .timeout(timeoutDuration);
      final decoded = _decodeJsonMap(response.body);
      if (response.statusCode == 200) {
        if (decoded == null) throw _invalidResponseError();
        return decoded;
      }
      throw _parseApiError(response.statusCode, decoded ?? const {});
    } on ApiError {
      rethrow;
    } on SocketException {
      throw ApiError.network();
    } on TimeoutException {
      throw ApiError.timeout();
    } on http.ClientException {
      throw ApiError.network();
    }
  }

  void _ensureToken(String token) {
    final trimmed = token.trim();
    if (trimmed.isEmpty || trimmed.startsWith('demo-')) {
      throw const ApiError(
        statusCode: 401,
        code: 'UNAUTHORIZED',
        message: 'Sign in with a verified Provider account to view the wallet.',
      );
    }
  }

  Map<String, dynamic>? _decodeJsonMap(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return null;
    } catch (_) {
      return null;
    }
  }

  ApiError _invalidResponseError() {
    return const ApiError(
      statusCode: 502,
      code: 'INVALID_RESPONSE',
      message: 'Received an unexpected wallet response. Please try again.',
    );
  }

  ApiError _parseApiError(int statusCode, Map<String, dynamic> json) {
    if (json['error'] is Map<String, dynamic>) {
      return ApiError.fromJson(statusCode, json);
    }
    final detail = json['detail'];
    if (detail is String && detail.trim().isNotEmpty) {
      return ApiError(
        statusCode: statusCode,
        code: _codeForStatus(statusCode),
        message: detail.trim(),
      );
    }
    return ApiError(
      statusCode: statusCode,
      code: _codeForStatus(statusCode),
      message: _defaultMessageForStatus(statusCode),
    );
  }

  String _codeForStatus(int status) {
    switch (status) {
      case 401:
        return 'UNAUTHORIZED';
      case 403:
        return 'FORBIDDEN';
      case 404:
        return 'NOT_FOUND';
      case 422:
        return 'VALIDATION_ERROR';
      case 429:
        return 'RATE_LIMITED';
      default:
        return status >= 500 ? 'INTERNAL_ERROR' : 'API_ERROR';
    }
  }

  String _defaultMessageForStatus(int status) {
    switch (status) {
      case 401:
        return 'Session expired. Please sign in again.';
      case 403:
        return 'Your provider account is not authorized to view the wallet yet.';
      case 404:
        return 'Wallet data was not found.';
      case 422:
        return 'Invalid wallet query parameters.';
      case 429:
        return 'Too many requests. Please wait before retrying.';
      default:
        return 'Unable to load the wallet right now ($status).';
    }
  }
}
