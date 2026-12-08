// Writes the shared protocol vectors to `protocol/vectors/`.
//
// Run from `packages/lm_core`:  dart run tool/gen_vectors.dart
//
// The files are reference data for the Dart client AND the TypeScript
// server. Run this only when the protocol itself changes (a new version),
// never to make a failing test pass.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:lm_core/lm_core.dart';

/// Fixed bytes: byte i of a block that starts at [start] is (start + i) % 256.
Uint8List fixed(int start, int length) =>
    Uint8List.fromList([for (var i = 0; i < length; i++) (start + i) % 256]);

Future<void> main() async {
  final out = Directory('../../protocol/vectors')..createSync(recursive: true);
  void write(String name, Object json) {
    File('${out.path}/$name').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(json)}\n',
    );
    stdout.writeln('wrote ${out.path}/$name');
  }

  // ---- ids -------------------------------------------------------------
  const bodies = [
    '22222222',
    'ZZZZZZZZ',
    'ABCDEFGH',
    'K7P29QX4',
    '23456789',
    'HAMMAS2R',
    'Z2Z2Z2Z2',
    '9X8W7V6U',
  ];
  write('ids.json', {
    'alphabet': userIdAlphabet,
    'valid': [
      for (final body in bodies)
        {'body': body, 'check': UserId.checkCharacter(body)},
    ],
    'invalid': [
      {'input': '', 'problem': 'empty'},
      {'input': 'ABCDEFGH', 'problem': 'wrongLength'},
      {'input': 'ABCDEFGHJK', 'problem': 'wrongLength'},
      {'input': 'ABCDEFG0X', 'problem': 'badCharacter'},
      {'input': 'ABCDEFGIX', 'problem': 'badCharacter'},
      {'input': 'ABCDEFGH${_wrongCheck('ABCDEFGH')}', 'problem': 'badCheck'},
      // Two neighbours swapped: the check character must catch it.
      {
        'input': 'BACDEFGH${UserId.checkCharacter('ABCDEFGH')}',
        'problem': 'badCheck',
      },
    ],
  });

  // ---- signing ---------------------------------------------------------
  final alice = await IdentityKeys.fromSeeds(
    signSeed: fixed(1, 32),
    encSeed: fixed(33, 32),
  );
  final bob = await IdentityKeys.fromSeeds(
    signSeed: fixed(65, 32),
    encSeed: fixed(97, 32),
  );
  final aliceId = 'ABCDEFGH${UserId.checkCharacter('ABCDEFGH')}';
  final bobId = 'K7P29QX4${UserId.checkCharacter('K7P29QX4')}';
  final nonce = b64(fixed(200, 32));
  final registerInput = registerSigningInput(
    nonce: nonce,
    signPub: b64(alice.signPublic),
    encPub: b64(alice.encPublic),
  );
  final authInput = authSigningInput(nonce: nonce, userId: aliceId);
  write('signing.json', {
    'note':
        'Ed25519 is deterministic: the same seed and message always give '
        'the same signature.',
    'signSeed': b64(alice.signSeed),
    'signPub': b64(alice.signPublic),
    'encPub': b64(alice.encPublic),
    'userId': aliceId,
    'nonce': nonce,
    'register': {
      'signedText': utf8.decode(registerInput),
      'sig': b64(await alice.sign(registerInput)),
    },
    'auth': {
      'signedText': utf8.decode(authInput),
      'sig': b64(await alice.sign(authInput)),
    },
  });

  // ---- session key (HPKE) ------------------------------------------------
  final sid = b64(fixed(150, sessionIdLength));
  final sessionKey = fixed(10, secretLength);
  final sealed = await sealSessionKey(
    sender: alice,
    senderId: aliceId,
    recipientId: bobId,
    recipientEncPublic: bob.encPublic,
    sid: sid,
    sessionKey: sessionKey,
    random: (n) => fixed(180, n),
  );
  write('hpke.json', {
    'suite': 'DHKEM(X25519, HKDF-SHA256), HKDF-SHA256, ChaCha20Poly1305, base',
    'info': utf8.decode(sessionKeyInfo),
    'senderId': aliceId,
    'senderSignSeed': b64(alice.signSeed),
    'senderSignPub': b64(alice.signPublic),
    'recipientId': bobId,
    'recipientEncSeed': b64(bob.encSeed),
    'recipientEncPub': b64(bob.encPublic),
    'recipientSignSeed': b64(bob.signSeed),
    'sid': sid,
    'ephemeralSeed': b64(fixed(180, 32)),
    'sessionKey': b64(sessionKey),
    'key': sealed.key,
    'sig': sealed.sig,
  });

  // ---- location ----------------------------------------------------------
  const payload = LocationPayload(
    lat: 35.6892,
    lon: 51.389,
    accuracyMeters: 12,
    speedMps: 3.4,
    headingDegrees: 120,
    fixTimeMs: 1796700000000,
    nextSeconds: 10,
  );
  const seqs = [1, 2, 4294967296, 9007199254740991];
  write('location.json', {
    'senderId': aliceId,
    'sid': sid,
    'sessionKey': b64(sessionKey),
    'plaintext': utf8.decode(payload.encode()),
    'cases': [
      for (final seq in seqs)
        {
          'seq': seq,
          'nonce': b64(locationNonce(seq)),
          'box': await sealLocation(
            sessionKey: sessionKey,
            senderId: aliceId,
            sid: sid,
            seq: seq,
            payload: payload,
          ),
        },
    ],
  });

  // ---- safety code -------------------------------------------------------
  write('safety_code.json', {
    'a': {
      'userId': aliceId,
      'signPub': b64(alice.signPublic),
      'encPub': b64(alice.encPublic),
    },
    'b': {
      'userId': bobId,
      'signPub': b64(bob.signPublic),
      'encPub': b64(bob.encPublic),
    },
    'code': await safetyCode(
      userIdA: aliceId,
      signPubA: b64(alice.signPublic),
      encPubA: b64(alice.encPublic),
      userIdB: bobId,
      signPubB: b64(bob.signPublic),
      encPubB: b64(bob.encPublic),
    ),
  });
}

String _wrongCheck(String body) {
  final right = UserId.checkCharacter(body);
  return userIdAlphabet[(userIdAlphabet.indexOf(right) + 1) % 31];
}
