@TestOn('vm')
library;

import 'dart:convert';

import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

import '../support/vectors.dart';

/// The implementation must keep producing the shared vectors byte for byte:
/// the TypeScript server and any future client are checked against the same
/// files.
void main() {
  test('signing.json', () async {
    final v = vector('signing.json');
    final keys = await IdentityKeys.fromSeeds(
      signSeed: unb64(v['signSeed'] as String),
      encSeed: List<int>.generate(32, (i) => 33 + i),
    );
    expect(b64(keys.signPublic), v['signPub']);
    expect(b64(keys.encPublic), v['encPub']);
    final register = v['register'] as Map<String, dynamic>;
    final auth = v['auth'] as Map<String, dynamic>;
    final registerInput = registerSigningInput(
      nonce: v['nonce'] as String,
      signPub: v['signPub'] as String,
      encPub: v['encPub'] as String,
    );
    final authInput = authSigningInput(
      nonce: v['nonce'] as String,
      userId: v['userId'] as String,
    );
    expect(utf8.decode(registerInput), register['signedText']);
    expect(utf8.decode(authInput), auth['signedText']);
    expect(b64(await keys.sign(registerInput)), register['sig']);
    expect(b64(await keys.sign(authInput)), auth['sig']);
  });

  test('hpke.json', () async {
    final v = vector('hpke.json');
    final sender = await IdentityKeys.fromSeeds(
      signSeed: unb64(v['senderSignSeed'] as String),
      encSeed: List<int>.generate(32, (i) => 33 + i),
    );
    final recipient = await IdentityKeys.fromSeeds(
      signSeed: unb64(v['recipientSignSeed'] as String),
      encSeed: unb64(v['recipientEncSeed'] as String),
    );
    final sealed = await sealSessionKey(
      sender: sender,
      senderId: v['senderId'] as String,
      recipientId: v['recipientId'] as String,
      recipientEncPublic: unb64(v['recipientEncPub'] as String),
      sid: v['sid'] as String,
      sessionKey: unb64(v['sessionKey'] as String),
      random: (_) => unb64(v['ephemeralSeed'] as String),
    );
    expect(sealed.key, v['key']);
    expect(sealed.sig, v['sig']);
    final opened = await openSessionKey(
      recipient: recipient,
      recipientId: v['recipientId'] as String,
      senderId: v['senderId'] as String,
      senderSignPublic: unb64(v['senderSignPub'] as String),
      sid: v['sid'] as String,
      sealed: SealedSessionKey(
        key: v['key'] as String,
        sig: v['sig'] as String,
      ),
    );
    expect(b64(opened!), v['sessionKey']);
  });

  test('location.json', () async {
    final v = vector('location.json');
    final key = unb64(v['sessionKey'] as String);
    for (final c in (v['cases'] as List).cast<Map<String, dynamic>>()) {
      final seq = c['seq'] as int;
      expect(b64(locationNonce(seq)), c['nonce'], reason: 'nonce of $seq');
      final opened = await openLocation(
        sessionKey: key,
        senderId: v['senderId'] as String,
        sid: v['sid'] as String,
        seq: seq,
        box: c['box'] as String,
      );
      expect(opened, isNotNull, reason: 'seq $seq');
      expect(utf8.decode(opened!.encode()), v['plaintext']);
      expect(
        await sealLocation(
          sessionKey: key,
          senderId: v['senderId'] as String,
          sid: v['sid'] as String,
          seq: seq,
          payload: opened,
        ),
        c['box'],
      );
    }
  });

  test('safety_code.json', () async {
    final v = vector('safety_code.json');
    final a = v['a'] as Map<String, dynamic>;
    final b = v['b'] as Map<String, dynamic>;
    expect(
      await safetyCode(
        userIdA: a['userId'] as String,
        signPubA: a['signPub'] as String,
        encPubA: a['encPub'] as String,
        userIdB: b['userId'] as String,
        signPubB: b['signPub'] as String,
        encPubB: b['encPub'] as String,
      ),
      v['code'],
    );
  });
}
