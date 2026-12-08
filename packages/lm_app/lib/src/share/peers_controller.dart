import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/identity/identity_controller.dart';
import 'package:lm_app/src/people/people_controller.dart';
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_app/src/util/serial_queue.dart';
import 'package:lm_core/lm_core.dart';

/// The receiving side of live sharing: what is known about each match and
/// what the screens may show for it. The only writer of [views].
///
/// The rules it keeps:
/// - a position is accepted only from a current match, only with a session
///   key that match signed, and only with a sequence number above the last;
/// - a match that switches sharing off, or stops being a match, loses its
///   marker in the same instant;
/// - when this device loses the relay, every match is shown as last seen,
///   never as live.
class PeersController {
  PeersController({
    required RelayClient relay,
    required PeopleController people,
    required this._identity,
    required this._clock,
  }) : _relay = relay,
       _people = people {
    _messages = relay.messages.listen(_onMessage);
    _changes = people.changes.listen(_onPeopleChange);
    relay.status.addListener(_onRelayStatus);
  }

  /// How often the ages on screen are refreshed while a marker shows.
  static const Duration tick = Duration(seconds: 5);

  /// Least time between two "send me the key" requests to one match.
  static const Duration keyRequestGap = Duration(seconds: 10);

  final RelayClient _relay;
  final PeopleController _people;
  final IdentityController _identity;
  final Clock _clock;
  late final StreamSubscription<ServerMessage> _messages;
  late final StreamSubscription<PeopleChange> _changes;

  final Map<String, PeerState> _states = {};
  final Map<String, _SessionKey> _keys = {};
  final Map<String, int> _keyRequestedAt = {};
  final SerialQueue _queue = SerialQueue();
  final ValueNotifier<Map<String, PeerView>> _views = ValueNotifier(const {});
  Timer? _ticker;

  /// What to show for each match, by user id. Refreshed on every change
  /// and, while a marker shows, every [tick].
  ValueListenable<Map<String, PeerView>> get views => _views;

  bool isOnline(String userId) => _states[userId]?.online ?? false;

  Future<void> dispose() async {
    _ticker?.cancel();
    _relay.status.removeListener(_onRelayStatus);
    unawaited(_messages.cancel());
    unawaited(_changes.cancel());
    _views.dispose();
  }

  // --- inputs ---------------------------------------------------------------

  void _onRelayStatus() {
    if (_relay.isOnline) return;
    // Nothing is known about anyone while this device is cut off.
    for (final id in _states.keys.toList()) {
      _states[id] = _states[id]!.onPresence(online: false, sharing: false);
    }
    _keys.clear();
    _publish();
  }

  void _onPeopleChange(PeopleChange change) {
    switch (change) {
      case MatchAdded(:final userId):
        _states.putIfAbsent(userId, () => const PeerState());
      case MatchRemoved(:final userId):
        _forget(userId);
    }
    _publish();
  }

  void _onMessage(ServerMessage message) {
    switch (message) {
      case StateMessage(:final matches):
        final ids = {for (final m in matches) m.userId};
        for (final id in _states.keys.toList()) {
          if (!ids.contains(id)) _forget(id);
        }
        for (final match in matches) {
          _setPresence(match.userId, match.online, match.sharing);
        }
        _publish();
      case MatchedMessage(:final user):
        _setPresence(user.userId, user.online, user.sharing);
        _publish();
      case PresenceMessage(:final userId, :final online, :final sharing):
        if (!_people.state.value.isMatch(userId)) return;
        _setPresence(userId, online, sharing);
        _publish();
      case ShareKeyMessage():
        unawaited(_queue.add(() => _onKey(message)));
      case LocMessage():
        unawaited(_queue.add(() => _onLoc(message)));
      default:
        break;
    }
  }

  void _setPresence(String userId, bool online, bool sharing) {
    final before = _states[userId] ?? const PeerState();
    _states[userId] = before.onPresence(online: online, sharing: sharing);
    // A new sharing session comes with a new key.
    if (!sharing) _keys.remove(userId);
  }

  void _forget(String userId) {
    _states.remove(userId);
    _keys.remove(userId);
    _keyRequestedAt.remove(userId);
  }

  Future<void> _onKey(ShareKeyMessage message) async {
    final sender = _people.state.value.matchOf(message.from);
    final me = _identity.state.value;
    final myId = me?.userId;
    if (sender == null || me == null || myId == null) return;
    final Uint8List senderSignPub;
    try {
      senderSignPub = unb64(sender.signPub);
    } on FormatException {
      return;
    }
    final key = await openSessionKey(
      recipient: me.keys,
      recipientId: myId,
      senderId: sender.userId,
      senderSignPublic: senderSignPub,
      sid: message.sid,
      sealed: SealedSessionKey(key: message.key, sig: message.sig),
    );
    if (key == null) return;
    // The match may have gone while the key was being opened.
    if (!_people.state.value.isMatch(sender.userId)) return;
    final known = _keys[sender.userId];
    if (known != null && known.sid == message.sid) return;
    _keys[sender.userId] = _SessionKey(message.sid, key);
  }

  Future<void> _onLoc(LocMessage message) async {
    final from = message.from;
    if (!_people.state.value.isMatch(from)) return;
    final entry = _keys[from];
    if (entry == null || entry.sid != message.sid) {
      _requestKey(from);
      return;
    }
    if (message.seq <= entry.lastSeq) return;
    final payload = await openLocation(
      sessionKey: entry.key,
      senderId: from,
      sid: message.sid,
      seq: message.seq,
      box: message.box,
    );
    if (payload == null) return;
    // Things may have changed while the box was being opened: the match
    // removed, sharing switched off, a newer position accepted.
    if (!identical(_keys[from], entry) || message.seq <= entry.lastSeq) return;
    final state = _states[from];
    if (state == null) return;
    entry.lastSeq = message.seq;
    _states[from] = state.onFix(
      PeerFix(
        point: GeoPoint(payload.lat, payload.lon),
        accuracyMeters: payload.accuracyMeters,
        speedMps: payload.speedMps,
        headingDegrees: payload.headingDegrees,
        serverAtMs: message.at,
        nextSeconds: payload.nextSeconds,
      ),
    );
    _publish();
  }

  void _requestKey(String from) {
    final now = _clock.monotonicMs();
    final last = _keyRequestedAt[from];
    if (last != null && now - last < keyRequestGap.inMilliseconds) return;
    _keyRequestedAt[from] = now;
    unawaited(
      _relay
          .request((id) => ClientFrames.keyRequest(id: id, from: from))
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  // --- output ---------------------------------------------------------------

  void _publish() {
    final now = _relay.serverNowMs();
    final views = {
      for (final entry in _states.entries) entry.key: viewOf(entry.value, now),
    };
    _views.value = views;
    final anyMarker = views.values.any((v) => v.hasMarker);
    if (anyMarker && _ticker == null) {
      _ticker = Timer.periodic(tick, (_) => _publish());
    } else if (!anyMarker) {
      _ticker?.cancel();
      _ticker = null;
    }
  }
}

class _SessionKey {
  _SessionKey(this.sid, this.key);

  final String sid;
  final Uint8List key;
  int lastSeq = 0;
}
