import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/platform/storage.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_core/lm_core.dart';

/// This device's account: its two key pairs and, once the relay has given
/// one, its user id.
@immutable
class Identity {
  const Identity({required this.keys, this.userId});

  final IdentityKeys keys;

  /// Null until the first successful registration.
  final String? userId;

  String get signPub => b64(keys.signPublic);
  String get encPub => b64(keys.encPublic);
}

/// Owns the identity: makes the keys on first use, keeps them in the vault
/// and answers the relay's handshake. The only writer of [state].
class IdentityController implements RelayAuthenticator {
  IdentityController({required this._vault, required this._random});

  static const String vaultKey = 'hammasir.identity.v1';

  final KeyVault _vault;
  final RandomBytes _random;
  final ValueNotifier<Identity?> _state = ValueNotifier(null);
  Future<Identity>? _making;

  ValueListenable<Identity?> get state => _state;

  String? get userId => _state.value?.userId;

  /// Reads the stored identity, if there is one. Creates nothing.
  Future<void> load() async {
    final raw = await _vault.read(vaultKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return;
      final sign = json['sign'];
      final enc = json['enc'];
      final userId = json['userId'];
      if (sign is! String || enc is! String) return;
      final signSeed = unb64(sign);
      final encSeed = unb64(enc);
      if (signSeed.length != secretLength || encSeed.length != secretLength) {
        return;
      }
      final keys = await IdentityKeys.fromSeeds(
        signSeed: signSeed,
        encSeed: encSeed,
      );
      _state.value = Identity(
        keys: keys,
        userId: userId is String && UserId.tryParse(userId) != null
            ? userId
            : null,
      );
    } on FormatException {
      // Unreadable keys cannot be repaired; a new identity is made when
      // the user next connects.
    }
  }

  /// The identity, made and stored first if this device has none.
  Future<Identity> ensure() {
    final existing = _state.value;
    if (existing != null) return Future.value(existing);
    return _making ??= _make().whenComplete(() => _making = null);
  }

  Future<Identity> _make() async {
    final identity = Identity(keys: await IdentityKeys.generate(_random));
    // Stored before first use: a key the relay knows but the device lost
    // would be an account nobody can open.
    await _persist(identity);
    _state.value = identity;
    return identity;
  }

  @override
  Future<String> handshakeFrame({
    required int id,
    required String nonce,
  }) async {
    final identity = await ensure();
    final userId = identity.userId;
    if (userId == null) {
      final signature = await identity.keys.sign(
        registerSigningInput(
          nonce: nonce,
          signPub: identity.signPub,
          encPub: identity.encPub,
        ),
      );
      return ClientFrames.register(
        id: id,
        signPub: identity.signPub,
        encPub: identity.encPub,
        sig: b64(signature),
      );
    }
    final signature = await identity.keys.sign(
      authSigningInput(nonce: nonce, userId: userId),
    );
    return ClientFrames.auth(id: id, userId: userId, sig: b64(signature));
  }

  @override
  void onAuthenticated(String userId) {
    final identity = _state.value;
    if (identity == null || identity.userId == userId) return;
    final updated = Identity(keys: identity.keys, userId: userId);
    _state.value = updated;
    unawaited(_persist(updated));
  }

  /// Forgets the keys and the id for good. The account on the relay is not
  /// touched; delete it there first.
  Future<void> forget() async {
    await _vault.delete(vaultKey);
    _state.value = null;
  }

  Future<void> _persist(Identity identity) => _vault.write(
    vaultKey,
    jsonEncode({
      'v': 1,
      'sign': b64(identity.keys.signSeed),
      'enc': b64(identity.keys.encSeed),
      'userId': identity.userId,
    }),
  );

  void dispose() => _state.dispose();
}
