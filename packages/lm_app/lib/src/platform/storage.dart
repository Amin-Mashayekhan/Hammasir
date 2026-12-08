/// Holds the device's private keys. Backed by the system's key store where
/// there is one.
abstract interface class KeyVault {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Small named JSON documents on the device (settings, nicknames ...).
///
/// The app's data is a handful of kilobytes, and the web has no files, so a
/// document per concern is enough; there is no database. Each document has
/// exactly one writer in the code.
abstract interface class JsonStore {
  /// The stored value, or null when there is none or it cannot be read. A
  /// damaged document is set aside by the implementation, never deleted.
  Future<Object?> read(String name);

  /// Replaces the document. The old content stays intact if writing fails
  /// half way.
  Future<void> write(String name, Object? value);

  Future<void> delete(String name);
}
