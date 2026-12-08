import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:lm_core/src/crypto/hpke.dart';
import 'package:lm_core/src/protocol/wire.dart';
import 'package:meta/meta.dart';

/// Gives [length] unpredictable bytes. The core never reads a random source
/// itself; the app hands in the system's secure generator and tests hand in
/// fixed bytes.
typedef RandomBytes = Uint8List Function(int length);

final Ed25519 _ed25519 = Ed25519();
final X25519 _x25519 = X25519();
final Chacha20 _aead = Chacha20.poly1305Aead();

/// Length of a session key and of each private-key seed.
const int secretLength = 32;

/// Length of a session id (`sid`).
const int sessionIdLength = 16;

/// The two key pairs of one device (`protocol/PROTOCOL.md` §2).
///
/// The seeds are the private keys. They are created on the device, kept in
/// the platform's secure storage, and never sent anywhere.
@immutable
class IdentityKeys {
  const IdentityKeys._({
    required this.signSeed,
    required this.encSeed,
    required this.signPublic,
    required this.encPublic,
  });

  /// Rebuilds the key pairs from the two stored 32-byte seeds.
  static Future<IdentityKeys> fromSeeds({
    required List<int> signSeed,
    required List<int> encSeed,
  }) async {
    if (signSeed.length != secretLength || encSeed.length != secretLength) {
      throw ArgumentError('both seeds must be $secretLength bytes');
    }
    final sign = await _ed25519.newKeyPairFromSeed(signSeed);
    final enc = await _x25519.newKeyPairFromSeed(encSeed);
    return IdentityKeys._(
      signSeed: Uint8List.fromList(signSeed),
      encSeed: Uint8List.fromList(encSeed),
      signPublic: Uint8List.fromList((await sign.extractPublicKey()).bytes),
      encPublic: Uint8List.fromList((await enc.extractPublicKey()).bytes),
    );
  }

  /// Makes a new identity from [random].
  static Future<IdentityKeys> generate(RandomBytes random) =>
      fromSeeds(signSeed: random(secretLength), encSeed: random(secretLength));

  final Uint8List signSeed;
  final Uint8List encSeed;
  final Uint8List signPublic;
  final Uint8List encPublic;

  /// Ed25519 signature of [message].
  Future<Uint8List> sign(List<int> message) async {
    final pair = await _ed25519.newKeyPairFromSeed(signSeed);
    final signature = await _ed25519.sign(message, keyPair: pair);
    return Uint8List.fromList(signature.bytes);
  }
}

/// Whether [signature] is a valid Ed25519 signature of [message] by the
/// holder of [signPublic]. Malformed input is simply "not valid".
Future<bool> verifySignature({
  required List<int> signPublic,
  required List<int> message,
  required List<int> signature,
}) async {
  if (signPublic.length != 32 || signature.length != 64) return false;
  try {
    return await _ed25519.verify(
      message,
      signature: Signature(
        signature,
        publicKey: SimplePublicKey(signPublic, type: KeyPairType.ed25519),
      ),
    );
  } on Object {
    // The library throws on points that are not on the curve.
    return false;
  }
}

/// A session key sealed for one match, as it travels in `share_start`/`key`.
@immutable
class SealedSessionKey {
  const SealedSessionKey({required this.key, required this.sig});

  /// base64url of `enc ‖ ciphertext ‖ tag`.
  final String key;

  /// base64url of the sender's signature over [keySigningInput].
  final String sig;
}

/// Seals [sessionKey] for one match and signs the result.
Future<SealedSessionKey> sealSessionKey({
  required IdentityKeys sender,
  required String senderId,
  required String recipientId,
  required List<int> recipientEncPublic,
  required String sid,
  required List<int> sessionKey,
  required RandomBytes random,
}) async {
  if (sessionKey.length != secretLength) {
    throw ArgumentError('session key must be $secretLength bytes');
  }
  final sealed = await Hpke.seal(
    recipientPublicKey: recipientEncPublic,
    ephemeralSeed: random(secretLength),
    info: sessionKeyInfo,
    aad: sessionKeyAad(senderId: senderId, recipientId: recipientId, sid: sid),
    plaintext: sessionKey,
  );
  final key = b64(sealed);
  final sig = await sender.sign(
    keySigningInput(
      senderId: senderId,
      recipientId: recipientId,
      sid: sid,
      key: key,
    ),
  );
  return SealedSessionKey(key: key, sig: b64(sig));
}

/// Checks the sender's signature and opens a sealed session key.
///
/// Returns null when anything is wrong (bad encoding, bad signature, sealed
/// for someone else, changed on the way). The caller drops the key and asks
/// for it again; nothing is shown to the user.
Future<Uint8List?> openSessionKey({
  required IdentityKeys recipient,
  required String recipientId,
  required String senderId,
  required List<int> senderSignPublic,
  required String sid,
  required SealedSessionKey sealed,
}) async {
  try {
    final ok = await verifySignature(
      signPublic: senderSignPublic,
      message: keySigningInput(
        senderId: senderId,
        recipientId: recipientId,
        sid: sid,
        key: sealed.key,
      ),
      signature: unb64(sealed.sig),
    );
    if (!ok) return null;
    final key = await Hpke.open(
      recipientSeed: recipient.encSeed,
      info: sessionKeyInfo,
      aad: sessionKeyAad(
        senderId: senderId,
        recipientId: recipientId,
        sid: sid,
      ),
      sealed: unb64(sealed.key),
    );
    return key.length == secretLength ? key : null;
  } on FormatException {
    return null;
  } on HpkeOpenError {
    return null;
  }
}

/// One position as it is encrypted (`protocol/PROTOCOL.md` §5).
@immutable
class LocationPayload {
  const LocationPayload({
    required this.lat,
    required this.lon,
    required this.accuracyMeters,
    required this.fixTimeMs,
    required this.nextSeconds,
    this.speedMps,
    this.headingDegrees,
  });

  final double lat;
  final double lon;
  final double accuracyMeters;
  final double? speedMps;
  final double? headingDegrees;

  /// Time of the fix on the sender's clock. Carried for diagnosis only; the
  /// age shown to people comes from the relay's arrival time.
  final int fixTimeMs;

  /// Seconds until the sender expects to send the next position.
  final int nextSeconds;

  Uint8List encode() => Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'la': _round(lat, 6),
        'lo': _round(lon, 6),
        'ac': _round(accuracyMeters, 1),
        'sp': speedMps == null ? null : _round(speedMps!, 1),
        'hd': headingDegrees == null ? null : _round(headingDegrees!, 1),
        't': fixTimeMs,
        'nx': nextSeconds,
      }),
    ),
  );

  /// Parses decrypted bytes; null when they are not a valid position.
  static LocationPayload? tryDecode(List<int> bytes) {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is! Map<String, dynamic>) return null;
      final lat = json['la'];
      final lon = json['lo'];
      final ac = json['ac'];
      final t = json['t'];
      final nx = json['nx'];
      final sp = json['sp'];
      final hd = json['hd'];
      if (lat is! num || lon is! num || ac is! num) return null;
      if (t is! num || nx is! num) return null;
      if (sp != null && sp is! num) return null;
      if (hd != null && hd is! num) return null;
      if (!lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
        return null;
      }
      if (!ac.isFinite || ac < 0 || !nx.isFinite || nx < 0) return null;
      return LocationPayload(
        lat: lat.toDouble(),
        lon: lon.toDouble(),
        accuracyMeters: ac.toDouble(),
        speedMps: (sp as num?)?.toDouble(),
        headingDegrees: (hd as num?)?.toDouble(),
        fixTimeMs: t.toInt(),
        nextSeconds: nx.toInt(),
      );
    } on FormatException {
      return null;
    }
  }

  static double _round(double value, int digits) =>
      double.parse(value.toStringAsFixed(digits));
}

/// Largest sequence number: the largest integer that is exact both in the
/// Dart VM and in JavaScript.
const int maxSeq = 9007199254740991;

/// The 12-byte nonce of position [seq]: 4 zero bytes, then [seq] big-endian.
Uint8List locationNonce(int seq) {
  if (seq < 1 || seq > maxSeq) throw RangeError.range(seq, 1, maxSeq, 'seq');
  final nonce = Uint8List(12);
  // Split by division: 64-bit shifts and ByteData.setUint64 do not exist
  // when compiled to JavaScript.
  final high = seq ~/ 0x100000000;
  final low = seq % 0x100000000;
  ByteData.sublistView(nonce)
    ..setUint32(4, high)
    ..setUint32(8, low);
  return nonce;
}

/// Encrypts one position with the session key. Returns base64url of
/// `ciphertext ‖ tag`.
///
/// A (key, seq) pair must never be used twice: the caller starts at 1 for a
/// new [sid] and key and adds one each time.
Future<String> sealLocation({
  required List<int> sessionKey,
  required String senderId,
  required String sid,
  required int seq,
  required LocationPayload payload,
}) async {
  final box = await _aead.encrypt(
    payload.encode(),
    secretKey: SecretKey(sessionKey),
    nonce: locationNonce(seq),
    aad: locationAad(senderId: senderId, sid: sid, seq: seq),
  );
  return b64([...box.cipherText, ...box.mac.bytes]);
}

/// Decrypts one position; null when it is not authentic or not well formed.
Future<LocationPayload?> openLocation({
  required List<int> sessionKey,
  required String senderId,
  required String sid,
  required int seq,
  required String box,
}) async {
  try {
    if (seq < 1 || seq > maxSeq) return null;
    final bytes = unb64(box);
    if (bytes.length < Hpke.tagLength) return null;
    final split = bytes.length - Hpke.tagLength;
    final clear = await _aead.decrypt(
      SecretBox(
        bytes.sublist(0, split),
        nonce: locationNonce(seq),
        mac: Mac(bytes.sublist(split)),
      ),
      secretKey: SecretKey(sessionKey),
      aad: locationAad(senderId: senderId, sid: sid, seq: seq),
    );
    return LocationPayload.tryDecode(clear);
  } on FormatException {
    return null;
  } on SecretBoxAuthenticationError {
    return null;
  }
}

/// The code two matched people can compare to detect a relay that swapped
/// public keys (`protocol/PROTOCOL.md` §7): 12 digits in groups of four.
Future<String> safetyCode({
  required String userIdA,
  required String signPubA,
  required String encPubA,
  required String userIdB,
  required String signPubB,
  required String encPubB,
}) async {
  final a = '$userIdA\n$signPubA\n$encPubA';
  final b = '$userIdB\n$signPubB\n$encPubB';
  final ordered = userIdA.compareTo(userIdB) <= 0 ? '$a\n$b' : '$b\n$a';
  final hash = await Sha256().hash(utf8.encode(ordered));
  // 5 bytes as an integer: at most 2^40, exact in JavaScript too.
  var value = 0;
  for (final byte in hash.bytes.take(5)) {
    value = value * 256 + byte;
  }
  final digits = (value % 1000000000000).toString().padLeft(12, '0');
  return '${digits.substring(0, 4)} ${digits.substring(4, 8)} '
      '${digits.substring(8)}';
}
