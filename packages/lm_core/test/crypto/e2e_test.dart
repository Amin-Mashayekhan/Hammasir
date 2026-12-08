import 'dart:convert';
import 'dart:typed_data';

import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

Uint8List fixed(int start, int length) =>
    Uint8List.fromList([for (var i = 0; i < length; i++) (start + i) % 256]);

void main() {
  late IdentityKeys alice;
  late IdentityKeys bob;
  late IdentityKeys mallory;
  const aliceId = 'ABCDEFGHB';
  const bobId = 'K7P29QX47';
  final sid = b64(fixed(150, sessionIdLength));
  final sessionKey = fixed(10, secretLength);

  setUp(() async {
    alice = await IdentityKeys.fromSeeds(
      signSeed: fixed(1, 32),
      encSeed: fixed(33, 32),
    );
    bob = await IdentityKeys.fromSeeds(
      signSeed: fixed(65, 32),
      encSeed: fixed(97, 32),
    );
    mallory = await IdentityKeys.fromSeeds(
      signSeed: fixed(129, 32),
      encSeed: fixed(161, 32),
    );
  });

  Future<SealedSessionKey> seal({IdentityKeys? signer}) => sealSessionKey(
    sender: signer ?? alice,
    senderId: aliceId,
    recipientId: bobId,
    recipientEncPublic: bob.encPublic,
    sid: sid,
    sessionKey: sessionKey,
    random: (n) => fixed(180, n),
  );

  Future<Uint8List?> open(
    SealedSessionKey sealed, {
    IdentityKeys? recipient,
    String recipientId = bobId,
    String senderId = aliceId,
    String? otherSid,
  }) => openSessionKey(
    recipient: recipient ?? bob,
    recipientId: recipientId,
    senderId: senderId,
    senderSignPublic: alice.signPublic,
    sid: otherSid ?? sid,
    sealed: sealed,
  );

  group('signatures', () {
    test('a signature verifies only for its message and key', () async {
      final message = utf8.encode('hammasir');
      final sig = await alice.sign(message);
      Future<bool> check({List<int>? pub, List<int>? msg, List<int>? s}) =>
          verifySignature(
            signPublic: pub ?? alice.signPublic,
            message: msg ?? message,
            signature: s ?? sig,
          );
      expect(await check(), isTrue);
      expect(await check(msg: utf8.encode('hammasis')), isFalse);
      expect(await check(pub: bob.signPublic), isFalse);
      expect(await check(s: [...sig]..[5] ^= 1), isFalse);
      expect(await check(s: sig.sublist(1)), isFalse);
      expect(await check(pub: Uint8List(31)), isFalse);
    });
  });

  group('session key', () {
    test('the match it was sealed for opens it', () async {
      expect(await open(await seal()), sessionKey);
    });

    test('is 80 bytes on the wire: enc, key, tag', () async {
      expect(unb64((await seal()).key).length, 32 + 32 + 16);
    });

    test('nobody else opens it', () async {
      expect(await open(await seal(), recipient: mallory), isNull);
    });

    test('a key signed by someone else is refused', () async {
      // The relay (or anyone) seals a key of its own to Bob and claims it
      // comes from Alice.
      expect(await open(await seal(signer: mallory)), isNull);
    });

    test('is bound to sender, recipient and session', () async {
      final sealed = await seal();
      expect(await open(sealed, senderId: 'ZZZZZZZZ7'), isNull);
      expect(await open(sealed, recipientId: 'ZZZZZZZZ7'), isNull);
      expect(await open(sealed, otherSid: b64(fixed(1, 16))), isNull);
    });

    test('garbage is refused without throwing', () async {
      final sealed = await seal();
      expect(
        await open(SealedSessionKey(key: 'not base64!', sig: sealed.sig)),
        isNull,
      );
      expect(
        await open(SealedSessionKey(key: sealed.key, sig: 'AAAA')),
        isNull,
      );
      expect(await open(const SealedSessionKey(key: '', sig: '')), isNull);
    });
  });

  group('location', () {
    const payload = LocationPayload(
      lat: 35.6892,
      lon: 51.389,
      accuracyMeters: 12,
      speedMps: 3.4,
      headingDegrees: 120,
      fixTimeMs: 1796700000000,
      nextSeconds: 10,
    );

    Future<String> sealAt(int seq) => sealLocation(
      sessionKey: sessionKey,
      senderId: aliceId,
      sid: sid,
      seq: seq,
      payload: payload,
    );

    Future<LocationPayload?> openAt(
      String box, {
      int seq = 1,
      String senderId = aliceId,
      String? otherSid,
      List<int>? key,
    }) => openLocation(
      sessionKey: key ?? sessionKey,
      senderId: senderId,
      sid: otherSid ?? sid,
      seq: seq,
      box: box,
    );

    test('round trip keeps every field', () async {
      final opened = await openAt(await sealAt(1));
      expect(opened, isNotNull);
      expect(opened!.lat, 35.6892);
      expect(opened.lon, 51.389);
      expect(opened.accuracyMeters, 12);
      expect(opened.speedMps, 3.4);
      expect(opened.headingDegrees, 120);
      expect(opened.fixTimeMs, 1796700000000);
      expect(opened.nextSeconds, 10);
    });

    test('unknown speed and heading stay unknown', () async {
      const still = LocationPayload(
        lat: 1,
        lon: 2,
        accuracyMeters: 3,
        fixTimeMs: 4,
        nextSeconds: 60,
      );
      final box = await sealLocation(
        sessionKey: sessionKey,
        senderId: aliceId,
        sid: sid,
        seq: 7,
        payload: still,
      );
      final opened = await openAt(box, seq: 7);
      expect(opened!.speedMps, isNull);
      expect(opened.headingDegrees, isNull);
    });

    test('is bound to sender, session, sequence number and key', () async {
      final box = await sealAt(1);
      expect(await openAt(box, seq: 2), isNull, reason: 'replayed as seq 2');
      expect(await openAt(box, senderId: bobId), isNull);
      expect(await openAt(box, otherSid: b64(fixed(1, 16))), isNull);
      expect(await openAt(box, key: fixed(11, 32)), isNull);
    });

    test('a changed box is refused without throwing', () async {
      final box = await sealAt(1);
      final bytes = unb64(box);
      bytes[3] ^= 1;
      expect(await openAt(b64(bytes)), isNull);
      expect(await openAt('***'), isNull);
      expect(await openAt(''), isNull);
      expect(await openAt(box, seq: 0), isNull);
    });

    test('nonces differ for every sequence number, also beyond 32 bits', () {
      final seen = <String>{};
      for (final seq in [1, 2, 255, 256, 4294967295, 4294967296, maxSeq]) {
        expect(seen.add(b64(locationNonce(seq))), isTrue, reason: '$seq');
      }
      expect(locationNonce(4294967296).sublist(4), [0, 0, 0, 1, 0, 0, 0, 0]);
      expect(() => locationNonce(0), throwsRangeError);
    });

    test('a decrypted payload that is not a position is refused', () {
      LocationPayload? decode(String json) =>
          LocationPayload.tryDecode(utf8.encode(json));
      expect(decode('[]'), isNull);
      expect(decode('{'), isNull);
      expect(decode('{"la":95,"lo":0,"ac":1,"t":1,"nx":1}'), isNull);
      expect(decode('{"la":1,"lo":181,"ac":1,"t":1,"nx":1}'), isNull);
      expect(decode('{"la":"1","lo":1,"ac":1,"t":1,"nx":1}'), isNull);
      expect(decode('{"la":1,"lo":1,"ac":-1,"t":1,"nx":1}'), isNull);
      expect(decode('{"la":1,"lo":1,"ac":1,"t":1,"nx":1}'), isNotNull);
    });
  });

  test('the safety code is the same from both sides', () async {
    Future<String> code(
      String idA,
      IdentityKeys a,
      String idB,
      IdentityKeys b,
    ) => safetyCode(
      userIdA: idA,
      signPubA: b64(a.signPublic),
      encPubA: b64(a.encPublic),
      userIdB: idB,
      signPubB: b64(b.signPublic),
      encPubB: b64(b.encPublic),
    );
    final fromAlice = await code(aliceId, alice, bobId, bob);
    final fromBob = await code(bobId, bob, aliceId, alice);
    expect(fromAlice, fromBob);
    expect(fromAlice, matches(RegExp(r'^\d{4} \d{4} \d{4}$')));
    // A relay that swaps Bob's key for its own changes the code.
    expect(await code(aliceId, alice, bobId, mallory), isNot(fromAlice));
  });
}
