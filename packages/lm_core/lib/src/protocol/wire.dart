import 'dart:convert';
import 'dart:typed_data';

/// The protocol version this client speaks (`protocol/PROTOCOL.md`).
const int protocolVersion = 1;

/// Frames longer than this (UTF-8 bytes) are dropped by the relay. Sized for
/// a `share_start` with sealed keys for 20 matches (about 5 kB).
const int maxFrameBytes = 8192;

/// The relay refuses more matches than this per account.
const int maxMatches = 20;

/// Base64url without padding, the only binary encoding on the wire.
String b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// Decodes [b64] output. Throws [FormatException] on anything else.
Uint8List unb64(String text) {
  if (text.contains('=') || text.contains('+') || text.contains('/')) {
    throw FormatException('not unpadded base64url', text);
  }
  final padded = text.padRight((text.length + 3) ~/ 4 * 4, '=');
  return base64Url.decode(padded);
}

/// UTF-8 bytes of [parts] joined with a line feed: the form every signed
/// string of the protocol has.
Uint8List signedLines(List<String> parts) =>
    Uint8List.fromList(utf8.encode(parts.join('\n')));

/// Signed by a new device when it registers.
Uint8List registerSigningInput({
  required String nonce,
  required String signPub,
  required String encPub,
}) => signedLines(['hammasir-v1-register', nonce, signPub, encPub]);

/// Signed at every connection of an existing account.
Uint8List authSigningInput({required String nonce, required String userId}) =>
    signedLines(['hammasir-v1-auth', nonce, userId]);

/// Signed by the sharer over each sealed session key, so that the relay
/// cannot hand a receiver a key of its own.
Uint8List keySigningInput({
  required String senderId,
  required String recipientId,
  required String sid,
  required String key,
}) => signedLines(['hammasir-v1-key', senderId, recipientId, sid, key]);

/// HPKE `info` of a sealed session key.
final Uint8List sessionKeyInfo = Uint8List.fromList(
  utf8.encode('hammasir-v1-session-key'),
);

/// HPKE `aad` of a sealed session key.
Uint8List sessionKeyAad({
  required String senderId,
  required String recipientId,
  required String sid,
}) => Uint8List.fromList(utf8.encode('$senderId|$recipientId|$sid'));

/// AEAD `aad` of one position.
Uint8List locationAad({
  required String senderId,
  required String sid,
  required int seq,
}) => Uint8List.fromList(utf8.encode('$senderId|$sid|$seq'));
