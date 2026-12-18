import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the 30-day Sanctum token lives: the Keychain (iOS) / Keystore-backed storage (Android), never preferences.
abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  /// The key is `<keyPrefix>.api_token`.
  SecureTokenStore({FlutterSecureStorage? storage, String keyPrefix = 'dentlegal'})
    : _storage = storage ?? const FlutterSecureStorage(iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)),
      _key = '$keyPrefix.api_token';

  final String _key;
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// For tests and fake mode.
class MemoryTokenStore implements TokenStore {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}
