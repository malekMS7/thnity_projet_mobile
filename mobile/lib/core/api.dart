import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message; final int status;
  ApiException(this.message, this.status);
  @override String toString() => message;
}

/// Client HTTP : ajoute le JWT à chaque requête et notifie l'app si le jeton expire (401).
class Api {
  static const baseUrl = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:3000/api'); // émulateur Android
  static const _storage = FlutterSecureStorage();
  static void Function()? onUnauthorized; // renvoie vers Connexion

  static Future<String?> get token => _storage.read(key: 'jwt');
  static Future<void> saveToken(String t) => _storage.write(key: 'jwt', value: t);
  static Future<void> logout() => _storage.delete(key: 'jwt');

  static Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body, Map<String, String>? query]) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final t = await token;
    final headers = {'Content-Type': 'application/json', if (t != null) 'Authorization': 'Bearer $t'};
    final enc = body == null ? null : jsonEncode(body);
    final res = switch (method) {
      'GET' => await http.get(uri, headers: headers),
      'POST' => await http.post(uri, headers: headers, body: enc),
      _ => await http.patch(uri, headers: headers, body: enc),
    };
    if (res.statusCode == 401 && t != null) { await logout(); onUnauthorized?.call(); }
    final data = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 400) throw ApiException((data is Map ? data['error'] : null) ?? 'Erreur ${res.statusCode}', res.statusCode);
    return data;
  }

  static Future<dynamic> get(String p, {Map<String, String>? query}) => _send('GET', p, null, query);
  static Future<dynamic> post(String p, Map<String, dynamic> b) => _send('POST', p, b);
  static Future<dynamic> patch(String p, [Map<String, dynamic>? b]) => _send('PATCH', p, b ?? {});

  // --- Authentification ---
  static Future<void> login(String email, String password) async {
    final r = await post('/auth/login', {'email': email, 'password': password});
    await saveToken(r['token']);
  }
  static Future<void> register(Map<String, dynamic> data) async {
    final r = await post('/auth/register', data);
    await saveToken(r['token']);
  }
}
