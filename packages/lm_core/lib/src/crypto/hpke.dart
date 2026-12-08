import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// HPKE (RFC 9180), base mode, single-shot, for one fixed suite:
/// DHKEM(X25519, HKDF-SHA256) / HKDF-SHA256 / ChaCha20Poly1305.
///
/// Only what the app needs is here: seal one message to a public key and
/// open it. The implementation is checked against the test vector of RFC
/// 9180 appendix A.2.1 (`test/crypto/hpke_test.dart`).
abstract final class Hpke {
  static const int _kemId = 0x0020;
  static const int _kdfId = 0x0001;
  static const int _aeadId = 0x0003;

  /// Length of an X25519 public key and of the encapsulated key.
  static const int encLength = 32;

  /// Length of the authentication tag appended to every ciphertext.
  static const int tagLength = 16;

  static const int _hashLength = 32;
  static const int _keyLength = 32;
  static const int _nonceLength = 12;

  static final List<int> _version = ascii.encode('HPKE-v1');
  static final List<int> _kemSuite = [...ascii.encode('KEM'), 0x00, _kemId];
  static final List<int> _hpkeSuite = [
    ...ascii.encode('HPKE'),
    0x00, _kemId, //
    0x00, _kdfId, //
    0x00, _aeadId, //
  ];

  static final X25519 _x25519 = X25519();
  static final Hmac _hmac = Hmac.sha256();
  static final Chacha20 _aead = Chacha20.poly1305Aead();

  /// Seals [plaintext] to [recipientPublicKey].
  ///
  /// [ephemeralSeed] is the 32-byte private key of the one-time key pair and
  /// **must** be fresh random bytes for every call; it is a parameter so that
  /// tests can reproduce the RFC vector and so that this package reads no
  /// random source of its own.
  ///
  /// Returns `enc ‖ ciphertext ‖ tag`.
  static Future<Uint8List> seal({
    required List<int> recipientPublicKey,
    required List<int> ephemeralSeed,
    required List<int> info,
    required List<int> aad,
    required List<int> plaintext,
  }) async {
    _checkLength(recipientPublicKey, encLength, 'recipientPublicKey');
    _checkLength(ephemeralSeed, 32, 'ephemeralSeed');
    final ephemeral = await _x25519.newKeyPairFromSeed(ephemeralSeed);
    final enc = (await ephemeral.extractPublicKey()).bytes;
    final dh = await _dh(ephemeral, recipientPublicKey);
    final shared = await _extractAndExpand(dh, [...enc, ...recipientPublicKey]);
    final schedule = await _keySchedule(shared, info);
    final box = await _aead.encrypt(
      plaintext,
      secretKey: SecretKey(schedule.key),
      nonce: schedule.baseNonce,
      aad: aad,
    );
    return Uint8List.fromList([...enc, ...box.cipherText, ...box.mac.bytes]);
  }

  /// Opens what [seal] made. Throws [HpkeOpenError] when the message was not
  /// sealed to this key with this [info] and [aad], or was changed.
  static Future<Uint8List> open({
    required List<int> recipientSeed,
    required List<int> info,
    required List<int> aad,
    required List<int> sealed,
  }) async {
    _checkLength(recipientSeed, 32, 'recipientSeed');
    if (sealed.length < encLength + tagLength) {
      throw const HpkeOpenError('sealed message is too short');
    }
    final enc = sealed.sublist(0, encLength);
    final cipherText = sealed.sublist(encLength, sealed.length - tagLength);
    final tag = sealed.sublist(sealed.length - tagLength);
    final recipient = await _x25519.newKeyPairFromSeed(recipientSeed);
    final recipientPublic = (await recipient.extractPublicKey()).bytes;
    final dh = await _dh(recipient, enc);
    final shared = await _extractAndExpand(dh, [...enc, ...recipientPublic]);
    final schedule = await _keySchedule(shared, info);
    try {
      final clear = await _aead.decrypt(
        SecretBox(cipherText, nonce: schedule.baseNonce, mac: Mac(tag)),
        secretKey: SecretKey(schedule.key),
        aad: aad,
      );
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const HpkeOpenError('authentication failed');
    }
  }

  static Future<List<int>> _dh(SimpleKeyPair own, List<int> remote) async {
    final List<int> bytes;
    try {
      final secret = await _x25519.sharedSecretKey(
        keyPair: own,
        remotePublicKey: SimplePublicKey(remote, type: KeyPairType.x25519),
      );
      bytes = await secret.extractBytes();
    } on Object {
      // In a browser the key exchange is done by WebCrypto, which reports a
      // low-order or malformed public key by failing (seen in the Chrome run
      // of `hpke_test.dart`), where the Dart implementation returns zeros.
      // Both must end as the same refusal, never as a stray error.
      throw const HpkeOpenError('invalid public key');
    }
    // RFC 9180 §7.1.4: an all-zero result means a low-order public key.
    if (bytes.every((b) => b == 0)) {
      throw const HpkeOpenError('invalid public key');
    }
    return bytes;
  }

  static Future<List<int>> _extractAndExpand(
    List<int> dh,
    List<int> kemContext,
  ) async {
    final prk = await _labeledExtract(const [], 'eae_prk', dh, _kemSuite);
    return await _labeledExpand(
      prk,
      'shared_secret',
      kemContext,
      _hashLength,
      _kemSuite,
    );
  }

  static Future<({List<int> key, List<int> baseNonce})> _keySchedule(
    List<int> sharedSecret,
    List<int> info,
  ) async {
    const empty = <int>[];
    final pskIdHash = await _labeledExtract(
      empty,
      'psk_id_hash',
      empty,
      _hpkeSuite,
    );
    final infoHash = await _labeledExtract(
      empty,
      'info_hash',
      info,
      _hpkeSuite,
    );
    // mode_base = 0x00
    final context = [0x00, ...pskIdHash, ...infoHash];
    final secret = await _labeledExtract(
      sharedSecret,
      'secret',
      empty,
      _hpkeSuite,
    );
    final key = await _labeledExpand(
      secret,
      'key',
      context,
      _keyLength,
      _hpkeSuite,
    );
    final nonce = await _labeledExpand(
      secret,
      'base_nonce',
      context,
      _nonceLength,
      _hpkeSuite,
    );
    return (key: key, baseNonce: nonce);
  }

  static Future<List<int>> _labeledExtract(
    List<int> salt,
    String label,
    List<int> ikm,
    List<int> suite,
  ) => _hkdfExtract(salt, [
    ..._version,
    ...suite,
    ...ascii.encode(label),
    ...ikm,
  ]);

  static Future<List<int>> _labeledExpand(
    List<int> prk,
    String label,
    List<int> info,
    int length,
    List<int> suite,
  ) => _hkdfExpand(prk, [
    (length >> 8) & 0xff,
    length & 0xff,
    ..._version,
    ...suite,
    ...ascii.encode(label),
    ...info,
  ], length);

  /// HKDF-Extract (RFC 5869 §2.2). An empty salt is a string of zeros.
  static Future<List<int>> _hkdfExtract(List<int> salt, List<int> ikm) async {
    final key = salt.isEmpty ? List<int>.filled(_hashLength, 0) : salt;
    final mac = await _hmac.calculateMac(ikm, secretKey: SecretKey(key));
    return mac.bytes;
  }

  /// HKDF-Expand (RFC 5869 §2.3).
  static Future<List<int>> _hkdfExpand(
    List<int> prk,
    List<int> info,
    int length,
  ) async {
    final key = SecretKey(prk);
    final out = <int>[];
    var previous = <int>[];
    var counter = 1;
    while (out.length < length) {
      final mac = await _hmac.calculateMac([
        ...previous,
        ...info,
        counter,
      ], secretKey: key);
      previous = mac.bytes;
      out.addAll(previous);
      counter++;
    }
    return out.sublist(0, length);
  }

  static void _checkLength(List<int> value, int length, String name) {
    if (value.length != length) {
      throw ArgumentError.value(value.length, name, 'must be $length bytes');
    }
  }
}

/// A sealed message could not be opened.
class HpkeOpenError implements Exception {
  const HpkeOpenError(this.message);

  final String message;

  @override
  String toString() => 'HpkeOpenError: $message';
}
