import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:waket/core/network/api_config.dart';

class ApiLoginSession {
  const ApiLoginSession({
    required this.rawResponse,
    this.token,
    this.cookie,
    this.role,
  });

  final Map<String, dynamic> rawResponse;
  final String? token;
  final String? cookie;
  final String? role;
}

class BackendApiException implements Exception {
  const BackendApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class BackendApiRepository {
  BackendApiRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  String? _token;
  String? _cookie;

  Future<ApiLoginSession> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client
          .post(
            ApiConfig.endpoint('login/'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));
      final data = _asMap(_decode(response.body));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw BackendApiException(_message(data, response.statusCode));
      }
      _token = _find(data, const [
        'token',
        'access_token',
        'data.token',
        'data.access_token',
      ]);
      _cookie = _cookieHeader(response.headers['set-cookie']);
      return ApiLoginSession(
        rawResponse: data,
        token: _token,
        cookie: _cookie,
        role: _find(data, const [
          'role',
          'user.role',
          'data.role',
          'data.user.role',
        ]),
      );
    } on BackendApiException {
      rethrow;
    } catch (_) {
      throw const BackendApiException(
        'Cannot reach the server. Check that this emulator and 192.168.1.9 are on the same Wi-Fi network.',
      );
    }
  }

  Future<List<Map<String, dynamic>>> getLeads() async {
    try {
      final headers = <String, String>{'Accept': 'application/json'};
      if (_token?.isNotEmpty == true) {
        headers['Authorization'] = 'Bearer $_token';
      }
      if (_cookie?.isNotEmpty == true) headers['Cookie'] = _cookie!;
      final response = await _client
          .get(ApiConfig.endpoint('leads/'), headers: headers)
          .timeout(const Duration(seconds: 15));
      final decoded = _decode(response.body);
      if (response.statusCode == 401) {
        throw const BackendApiException(
          'Your login session has expired. Please log in again.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw BackendApiException(
          _message(_asMap(decoded), response.statusCode),
        );
      }
      return _list(decoded)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on BackendApiException {
      rethrow;
    } catch (_) {
      throw const BackendApiException(
        'Unable to load leads. Check your connection and try again.',
      );
    }
  }

  void clearSession() {
    _token = null;
    _cookie = null;
  }

  dynamic _decode(String body) {
    if (body.trim().isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(body);
    } catch (_) {
      return <String, dynamic>{'message': body};
    }
  }

  Map<String, dynamic> _asMap(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  List<dynamic> _list(dynamic data) {
    if (data is List) return data;
    if (data is! Map) return const [];
    for (final key in const ['data', 'leads', 'results']) {
      if (data[key] is List) return data[key] as List;
    }
    final nested = data['data'];
    if (nested is Map) {
      for (final key in const ['data', 'leads', 'results']) {
        if (nested[key] is List) return nested[key] as List;
      }
    }
    return const [];
  }

  String? _find(Map<String, dynamic> map, List<String> paths) {
    for (final path in paths) {
      dynamic value = map;
      for (final part in path.split('.')) {
        if (value is! Map) break;
        value = value[part];
      }
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }

  String? _cookieHeader(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return raw
        .split(',')
        .map((part) => part.split(';').first.trim())
        .join('; ');
  }

  String _message(Map<String, dynamic> data, int statusCode) {
    if (data['message'] is String && (data['message'] as String).isNotEmpty) {
      return data['message'] as String;
    }
    final errors = data['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
    }
    return 'Request failed ($statusCode).';
  }
}
