import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:lm_app/lm_app.dart';

/// The account keys in the place each system offers for secrets: Android
/// Keystore, Apple Keychain, the Linux secret service, and on Windows a
/// file in the user's application data protected by Windows for that user
/// (DPAPI; `flutter_secure_storage_windows` 4.2.2). In a browser there is
/// no such place; see `docs/capabilities.md`, which also says what the
/// Windows plugin does with a file it cannot read.
class SecureKeyVault implements KeyVault {
  const SecureKeyVault();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
