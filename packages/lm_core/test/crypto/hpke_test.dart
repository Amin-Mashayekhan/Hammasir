import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

import '../support/hex.dart';

/// RFC 9180, appendix A.2.1: DHKEM(X25519, HKDF-SHA256), HKDF-SHA256,
/// ChaCha20Poly1305, base mode. Copied from the RFC text; never edit these
/// values to make a test pass.
void main() {
  final info = hex('4f6465206f6e2061204772656369616e2055726e');
  final skE = hex(
    'f4ec9b33b792c372c1d2c2063507b684ef925b8c75a42dbcbf57d63ccd381600',
  );
  final pkE = hex(
    '1afa08d3dec047a643885163f1180476fa7ddb54c6a8029ea33f95796bf2ac4a',
  );
  final pkR = hex(
    '4310ee97d88cc1f088a5576c77ab0cf5c3ac797f3d95139c6c84b5429c59662a',
  );
  final skR = hex(
    '8057991eef8f1f1af18f4a9491d16a1ce333f695d4db8e38da75975c4478e0fb',
  );
  final pt = hex('4265617574792069732074727574682c20747275746820626561757479');
  final aad = hex('436f756e742d30');
  final ct = hex(
    '1c5250d8034ec2b784ba2cfd69dbdb8af406cfe3ff938e131f0def8c8b60b4db'
    '21993c62ce81883d2dd1b51a28',
  );

  test('seal reproduces the RFC 9180 A.2.1 ciphertext (sequence 0)', () async {
    final sealed = await Hpke.seal(
      recipientPublicKey: pkR,
      ephemeralSeed: skE,
      info: info,
      aad: aad,
      plaintext: pt,
    );
    expect(toHex(sealed.sublist(0, 32)), toHex(pkE), reason: 'enc');
    expect(toHex(sealed.sublist(32)), toHex(ct), reason: 'ciphertext and tag');
  });

  test('open recovers the RFC 9180 A.2.1 plaintext', () async {
    final clear = await Hpke.open(
      recipientSeed: skR,
      info: info,
      aad: aad,
      sealed: [...pkE, ...ct],
    );
    expect(toHex(clear), toHex(pt));
  });

  test('open refuses a changed ciphertext, aad, info or key', () async {
    final sealed = [...pkE, ...ct];
    Future<void> refused({
      List<int>? changed,
      List<int>? otherAad,
      List<int>? otherInfo,
      List<int>? otherKey,
    }) => expectLater(
      Hpke.open(
        recipientSeed: otherKey ?? skR,
        info: otherInfo ?? info,
        aad: otherAad ?? aad,
        sealed: changed ?? sealed,
      ),
      throwsA(isA<HpkeOpenError>()),
    );

    await refused(changed: [...sealed]..[40] ^= 1);
    await refused(changed: [...sealed]..[sealed.length - 1] ^= 1);
    await refused(changed: [...sealed]..[0] ^= 1);
    await refused(otherAad: hex('436f756e742d31'));
    await refused(otherInfo: hex('00'));
    await refused(otherKey: skE);
    await refused(changed: sealed.sublist(0, 40));
  });

  test('an all-zero public key is refused', () async {
    await expectLater(
      Hpke.seal(
        recipientPublicKey: List<int>.filled(32, 0),
        ephemeralSeed: skE,
        info: info,
        aad: aad,
        plaintext: pt,
      ),
      throwsA(isA<HpkeOpenError>()),
    );
  });
}
