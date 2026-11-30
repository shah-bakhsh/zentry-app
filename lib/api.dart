import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'vault.dart';

class ApiError implements Exception {
  final int status;
  final String message;
  ApiError(this.status, this.message);
}

class Api {
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  final _cookies = <String, Cookie>{};
  String? csrf;
  Future<Json> call(String path, {String method = 'GET', Json? body}) async {
    final uri = Uri.https(
        'zentry-api-dev-fge7a0ewfahhbea2.malaysiawest-01.azurewebsites.net',
        path.split('?').first,
        path.contains('?') ? Uri.splitQueryString(path.split('?').last) : null);
    final request = await _client.openUrl(method, uri);
    request.followRedirects = false;
    request.cookies.addAll(_cookies.values);
    request.headers.set('Origin', 'https://zentry-peach-three.vercel.app');
    if (method != 'GET' && csrf != null)
      request.headers.set('X-Zentry-CSRF', csrf!);
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(const Duration(seconds: 45));
    final text = await utf8.decoder
        .bind(response)
        .join()
        .timeout(const Duration(seconds: 45));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiError(
          response.statusCode,
          switch (response.statusCode) {
            401 => 'Sign-in or session expired.',
            409 => 'Record changed. Refresh before retrying.',
            429 => 'Too many attempts. Please wait.',
            _ => 'Request failed (HTTP ${response.statusCode}).'
          });
    }
    for (final cookie in response.cookies) {
      _cookies[cookie.name] = cookie;
    }
    final data = text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Json;
    if (data['csrf_token'] is String) csrf = data['csrf_token'];
    return data;
  }

  void close() {
    _cookies.clear();
    csrf = null;
    _client.close(force: true);
  }
}
