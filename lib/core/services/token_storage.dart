import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the login token encrypted with a key held by the phone.
class TokenStorage {
  static const _key = 'x-auth-token';
  final _storage = const FlutterSecureStorage();

  Future<String?> read() => _storage.read(key: _key);
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  Future<void> clear() => _storage.delete(key: _key);
}
