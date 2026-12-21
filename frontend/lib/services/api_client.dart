import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String code;
  final String message;

  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  bool get isForbidden => statusCode == 403;
  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'HTTP $statusCode ($code): $message';
}

class ApiClient {
  String baseUrl;
  final http.Client _httpClient;

  ApiClient({
    required this.baseUrl,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  Uri _uri(String path, [Map<String, String>? queryParams]) {
    final normalizedBase =
        baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final uri = Uri.parse('$normalizedBase$path');
    if (queryParams != null && queryParams.isNotEmpty) {
      return uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  Map<String, String> _headers(String? token) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<dynamic> get(
    String path, {
    String? token,
    Map<String, String>? queryParams,
  }) async {
    final response = await _httpClient.get(
      _uri(path, queryParams),
      headers: _headers(token),
    );
    return _decodeResponse(response);
  }

  Future<dynamic> post(
    String path, {
    String? token,
    Object? body,
  }) async {
    final response = await _httpClient.post(
      _uri(path),
      headers: _headers(token),
      body: body != null ? jsonEncode(body) : null,
    );
    return _decodeResponse(response);
  }

  Future<dynamic> patch(
    String path, {
    String? token,
    Object? body,
  }) async {
    final response = await _httpClient.patch(
      _uri(path),
      headers: _headers(token),
      body: body != null ? jsonEncode(body) : null,
    );
    return _decodeResponse(response);
  }

  dynamic _decodeResponse(http.Response response) {
    final bodyStr = response.body;
    dynamic decoded;
    if (bodyStr.isNotEmpty) {
      try {
        decoded = jsonDecode(bodyStr);
      } catch (_) {
        decoded = bodyStr;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    String code = 'HTTP_ERROR';
    String message = 'Request failed with status ${response.statusCode}';
    if (decoded is Map<String, dynamic>) {
      final errObj = decoded['error'];
      if (errObj is Map<String, dynamic>) {
        code = errObj['code'] as String? ?? code;
        message = errObj['message'] as String? ?? message;
      } else if (decoded['message'] is String) {
        message = decoded['message'] as String;
      }
    } else if (decoded is String && decoded.isNotEmpty) {
      message = decoded;
    }

    throw ApiException(
      statusCode: response.statusCode,
      code: code,
      message: message,
    );
  }
}
