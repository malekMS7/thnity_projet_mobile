import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message; final int status; final String? code;
  ApiException(this.message, this.status, [this.code]);
  @override String toString() => message;
}

/// Client HTTP : ajoute le JWT à chaque requête et notifie l'app si le jeton expire (401) ou si le compte est bloqué.
class Api {
  static const baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: kReleaseMode ? 'https://api.thniyti.tn/api' : 'http://10.0.2.2:3000/api',
  );
  // Jeton chiffré par le Keystore Android (AES-GCM Tink v11) / Keychain iOS (accessible après 1er déverrouillage)
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const _timeout = Duration(seconds: 15);
  static void Function()? onUnauthorized; // renvoie vers Connexion

  /// En version release, toute communication en clair (HTTP) est refusée : HTTPS obligatoire.
  static void _ensureSecureTransport(Uri uri) {
    if (kReleaseMode && uri.scheme != 'https') {
      throw ApiException('Connexion non sécurisée refusée (HTTPS requis)', 0);
    }
  }

  static Future<String?> get token => _storage.read(key: 'jwt');
  static Future<void> saveToken(String t) => _storage.write(key: 'jwt', value: t);
  static Future<void> logout() => _storage.deleteAll();

  static Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body, Map<String, String>? query]) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    _ensureSecureTransport(uri);
    final t = await token;
    final headers = {'Content-Type': 'application/json', 'Accept': 'application/json', if (t != null) 'Authorization': 'Bearer $t'};
    final enc = body == null ? null : jsonEncode(body);
    http.Response res;
    try {
      res = await switch (method) {
        'GET' => http.get(uri, headers: headers),
        'POST' => http.post(uri, headers: headers, body: enc),
        'PUT' => http.put(uri, headers: headers, body: enc),
        'DELETE' => http.delete(uri, headers: headers, body: enc),
        _ => http.patch(uri, headers: headers, body: enc),
      }.timeout(_timeout);
    } on TimeoutException {
      throw ApiException('Le serveur ne répond pas, réessaie', 0);
    } on SocketException {
      throw ApiException('Pas de connexion Internet', 0);
    } on HandshakeException {
      throw ApiException('Certificat du serveur invalide', 0);
    }
    dynamic data;
    try { data = res.body.isEmpty ? null : jsonDecode(res.body); } catch (_) { data = null; }
    final code = data is Map ? data['code'] as String? : null;
    if (t != null && (res.statusCode == 401 || code == 'BLOCKED')) { await logout(); onUnauthorized?.call(); }
    if (res.statusCode >= 400) throw ApiException((data is Map ? data['error'] : null) ?? 'Erreur ${res.statusCode}', res.statusCode, code);
    return data;
  }

  static Future<dynamic> get(String p, {Map<String, String>? query}) => _send('GET', p, null, query);
  static Future<dynamic> post(String p, [Map<String, dynamic>? b]) => _send('POST', p, b ?? {});
  static Future<dynamic> put(String p, Map<String, dynamic> b) => _send('PUT', p, b);
  static Future<dynamic> patch(String p, [Map<String, dynamic>? b]) => _send('PATCH', p, b ?? {});
  static Future<dynamic> delete(String p, [Map<String, dynamic>? b]) => _send('DELETE', p, b);

  // --- Authentification ---
  static Future<Map> login(String email, String password) async {
    final r = await post('/auth/login', {'email': email, 'password': password});
    await saveToken(r['token']);
    return r['user'];
  }
  static Future<Map> register(Map<String, dynamic> data) async {
    final r = await post('/auth/register', data);
    await saveToken(r['token']);
    return r['user'];
  }
}
