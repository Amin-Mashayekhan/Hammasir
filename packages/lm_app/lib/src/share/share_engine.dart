import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/identity/identity_controller.dart';
import 'package:lm_app/src/location/location_hub.dart';
import 'package:lm_app/src/people/people_controller.dart';
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/platform/device.dart';
import 'package:lm_app/src/platform/location_source.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_app/src/share/peers_controller.dart';
import 'package:lm_app/src/util/serial_queue.dart';
import 'package:lm_core/lm_core.dart';

@immutable
class ShareState {
  const ShareState({
    this.on = false,
    this.announced = false,
    this.recipients = 0,
    this.lowBattery = false,
    this.positionMissing = false,
    this.lastSentAt,
  });

  /// The user's own switch. Nothing else ever turns it on.
  final bool on;

  /// The relay has accepted the current sharing session.
  final bool announced;

  /// How many matches are connected right now. With none, nothing is sent.
  final int recipients;

  /// Positions are sent half as often because the battery is low.
  final bool lowBattery;

  /// Sharing is on but the device gives no position.
  final bool positionMissing;

  /// When the last position left this device.
  final DateTime? lastSentAt;

  @override
  bool operator ==(Object other) =>
      other is ShareState &&
      other.on == on &&
      other.announced == announced &&
      other.recipients == recipients &&
      other.lowBattery == lowBattery &&
      other.positionMissing == positionMissing &&
      other.lastSentAt == lastSentAt;

  @override
  int get hashCode => Object.hash(
    on,
    announced,
    recipients,
    lowBattery,
    positionMissing,
    lastSentAt,
  );
}

/// What came of the user switching sharing on.
enum ShareStart {
  started,
  permissionDenied,
  permissionDeniedForever,
  locationServiceOff,
  unsupported,
  noAccount,
}

/// The numbers of the sending side that are not part of the send policy.
abstract final class ShareRules {
  /// A position that has waited longer than this (nobody was connected,
  /// or the relay was out of reach) is not sent any more; the device is
  /// asked to measure again.
  static const Duration reuseFixFor = Duration(seconds: 30);

  /// With no new position from the sensor for this long (or for the
  /// sending interval, if that is longer) the device is asked to measure
  /// again, so that a sharer who stands still stays "current" for the
  /// receivers. A position is never sent twice.
  static const Duration heartbeat = Duration(seconds: 30);

  /// Wait after a position could not be had.
  static const Duration measureAgainAfter = Duration(seconds: 15);

  /// Wait after the relay did not take a request or a frame.
  static const Duration retryAfter = Duration(seconds: 5);

  static const Duration batteryCheckEvery = Duration(minutes: 1);
}

/// The sending side of live sharing. The only writer of [state].
///
/// The rules it keeps:
/// - positions leave this device only between [start] and [stop], both
///   called by the user; nothing restarts sharing on its own, not even
///   after the app was closed;
/// - after [stop] returns no position is sent, including one that was
///   being encrypted at that moment;
/// - nothing is queued: after a reconnect only the newest position goes;
/// - whenever a match is gone, a new session key is made before anything
///   else is sent, so the one who left holds a key that opens nothing new.
class ShareEngine {
  ShareEngine({
    required RelayClient relay,
    required PeopleController people,
    required this._peers,
    required this._identity,
    required this._location,
    required this._battery,
    required this._clock,
    required this._random,
    required this._isNavigating,
  }) : _relay = relay,
       _people = people {
    _messages = relay.messages.listen(_onMessage);
    _changes = people.changes.listen(_onPeopleChange);
    relay.status.addListener(_onRelayStatus);
  }

  final RelayClient _relay;
  final PeopleController _people;
  final PeersController _peers;
  final IdentityController _identity;
  final LocationHub _location;
  final BatterySource _battery;
  final Clock _clock;
  final RandomBytes _random;
  final bool Function() _isNavigating;
  late final StreamSubscription<ServerMessage> _messages;
  late final StreamSubscription<PeopleChange> _changes;

  final ValueNotifier<ShareState> _state = ValueNotifier(const ShareState());
  final SerialQueue _queue = SerialQueue();
  final StationaryTracker _tracker = StationaryTracker();

  bool _on = false;

  /// Grows on every start and stop. Work that began under an older value
  /// stops at its next step.
  int _run = 0;
  bool _announced = false;
  bool _sending = false;
  bool _stationary = false;
  bool _positionMissing = false;
  bool _lowBattery = false;
  int _recipients = 0;
  int? _batteryPercent;

  String? _sid;
  Uint8List? _key;
  int _seq = 0;

  /// Everyone who may hold the current session key.
  Set<String> _audience = {};

  /// Matches that were sent the current key on their current connection.
  final Set<String> _keyed = {};

  DeviceFix? _latest;
  int _latestAt = 0;

  /// [_latest] has not been sent yet.
  bool _unsent = false;
  int? _lastSentAt;
  int _retryAt = 0;
  DateTime? _lastSentWall;
  BackgroundNotice? _notice;
  LocationLease? _lease;
  StreamSubscription<DeviceFix>? _fixes;
  Timer? _sendTimer;
  Timer? _batteryTimer;
  Timer? _announceRetry;

  ValueListenable<ShareState> get state => _state;

  /// Switches sharing on. [notice] is what the system shows while positions
  /// are read with the screen off.
  Future<ShareStart> start({required BackgroundNotice notice}) async {
    if (_on) return ShareStart.started;
    if (_identity.userId == null) return ShareStart.noAccount;
    switch (await _location.requestAccess()) {
      case LocationAccess.granted:
        break;
      case LocationAccess.denied:
        return ShareStart.permissionDenied;
      case LocationAccess.deniedForever:
        return ShareStart.permissionDeniedForever;
      case LocationAccess.serviceOff:
        return ShareStart.locationServiceOff;
      case LocationAccess.unsupported:
        return ShareStart.unsupported;
    }
    if (_on) return ShareStart.started;
    _on = true;
    _run++;
    _notice = notice;
    _newSession();
    _tracker.reset();
    _stationary = false;
    _positionMissing = false;
    _lastSentAt = null;
    _lastSentWall = null;
    _retryAt = 0;
    _latest = null;
    _unsent = false;
    _lease = _location.acquire(_demand(_decide()));
    _fixes = _location.fixes.listen(_onFix);
    _batteryTimer = Timer.periodic(
      ShareRules.batteryCheckEvery,
      (_) => unawaited(_readBattery()),
    );
    unawaited(_readBattery());
    _publish();
    _queueAnnounce();
    return ShareStart.started;
  }

  /// Switches sharing off. When this returns, no position leaves the device
  /// any more.
  void stop() {
    if (!_on) return;
    _on = false;
    _run++;
    _sendTimer?.cancel();
    _batteryTimer?.cancel();
    _announceRetry?.cancel();
    unawaited(_fixes?.cancel());
    _fixes = null;
    _lease?.release();
    _lease = null;
    _sid = null;
    _key = null;
    _seq = 0;
    _audience = {};
    _keyed.clear();
    _announced = false;
    _latest = null;
    _publish();
    if (_relay.isOnline) unawaited(_tellRelayStopped());
  }

  /// Something the send policy depends on changed elsewhere (navigation
  /// started or ended).
  void refresh() => _pump();

  Future<void> dispose() async {
    stop();
    _relay.status.removeListener(_onRelayStatus);
    unawaited(_messages.cancel());
    unawaited(_changes.cancel());
    _state.dispose();
  }

  // --- inputs ---------------------------------------------------------------

  void _onRelayStatus() {
    if (_relay.isOnline) return;
    // A new connection knows nothing of the old one's sharing.
    _announced = false;
    _keyed.clear();
    _sendTimer?.cancel();
    _publish();
  }

  void _onPeopleChange(PeopleChange change) {
    if (!_on || change is! MatchRemoved) return;
    // Nothing more goes out under the key the one who left still holds.
    _announced = false;
    _publish();
    _queueAnnounce();
  }

  void _onMessage(ServerMessage message) {
    switch (message) {
      case StateMessage(:final recipients):
        _recipients = recipients;
        _announced = false;
        _publish();
        if (_on) _queueAnnounce();
      case RecipientsMessage(:final online):
        _recipients = online;
        _pump();
      case PresenceMessage(:final userId, :final online):
        if (!online) {
          _keyed.remove(userId);
        } else if (_on) {
          _queueKey(userId, force: false);
        }
      case MatchedMessage(:final user):
        if (_on && user.online) _queueKey(user.userId, force: false);
      case KeyRequestMessage(:final from):
        if (_on) _queueKey(from, force: true);
      case ErrMessage(:final code, re: null) when code == 'not_sharing':
        if (_on) {
          _announced = false;
          _publish();
          _queueAnnounce();
        }
      default:
        break;
    }
  }

  void _onFix(DeviceFix fix) {
    final now = _clock.monotonicMs();
    _latest = fix;
    _latestAt = now;
    _unsent = true;
    // A wait that was set because no position could be had is over.
    if (_positionMissing) _retryAt = 0;
    _positionMissing = false;
    _stationary = _tracker.add(fix.point, now);
    _pump();
  }

  Future<void> _readBattery() async {
    final run = _run;
    int? percent;
    try {
      percent = await _battery.percent();
    } on Object {
      percent = null;
    }
    if (run != _run) return;
    _batteryPercent = percent;
    _pump();
  }

  // --- session --------------------------------------------------------------

  void _newSession() {
    _sid = b64(_random(sessionIdLength));
    _key = _random(secretLength);
    _seq = 0;
    _audience = {};
    _keyed.clear();
  }

  void _queueAnnounce() {
    final run = _run;
    _announceRetry?.cancel();
    unawaited(_queue.add(() => _announce(run)));
  }

  /// Tells the relay that this connection shares, and hands the session key
  /// to every match that is connected. Makes a new key first when someone
  /// who may hold the current one is no longer a match.
  Future<void> _announce(int run) async {
    if (run != _run || !_relay.isOnline) return;
    final me = _identity.state.value;
    final myId = me?.userId;
    if (me == null || myId == null) return;
    final matches = _people.state.value.matches;
    final ids = {for (final m in matches) m.userId};
    if (_sid == null || !ids.containsAll(_audience)) _newSession();
    _audience = ids;
    final sid = _sid!;
    final key = _key!;

    final keys = <String, ({String key, String sig})>{};
    for (final match in matches) {
      if (!_peers.isOnline(match.userId)) continue;
      final sealed = await _seal(me, myId, match, sid, key);
      if (sealed != null) keys[match.userId] = sealed;
    }
    if (run != _run) return;
    try {
      await _relay.request(
        (id) => ClientFrames.shareStart(id: id, sid: sid, keys: keys),
      );
    } on RelayException {
      if (run == _run && _relay.isOnline) {
        _announceRetry = Timer(ShareRules.retryAfter, _queueAnnounce);
      }
      return;
    }
    if (run != _run || sid != _sid) return;
    // Someone left while this was under way: the announce queued for that
    // makes the new key; until then nothing is sent.
    if (!ids.every(_people.state.value.isMatch)) return;
    _announced = true;
    _keyed
      ..clear()
      ..addAll(keys.keys);
    _publish();
    _pump();
  }

  void _queueKey(String userId, {required bool force}) {
    final run = _run;
    unawaited(_queue.add(() => _sendKey(run, userId, force: force)));
  }

  /// Hands the session key to one match that connected, was matched or
  /// asked for it after the session began.
  Future<void> _sendKey(int run, String userId, {required bool force}) async {
    if (run != _run || !_announced || !_relay.isOnline) return;
    if (!force && _keyed.contains(userId)) return;
    final match = _people.state.value.matchOf(userId);
    final me = _identity.state.value;
    final myId = me?.userId;
    final sid = _sid;
    final key = _key;
    if (match == null || me == null || myId == null) return;
    if (sid == null || key == null) return;
    _audience.add(userId);
    final sealed = await _seal(me, myId, match, sid, key);
    if (sealed == null || run != _run || sid != _sid) return;
    try {
      await _relay.request(
        (id) => ClientFrames.key(
          id: id,
          to: userId,
          sid: sid,
          key: sealed.key,
          sig: sealed.sig,
        ),
      );
      if (run == _run && sid == _sid) _keyed.add(userId);
    } on RelayException {
      // The receiver asks again when a position arrives it cannot open.
    }
  }

  Future<({String key, String sig})?> _seal(
    Identity me,
    String myId,
    Person match,
    String sid,
    Uint8List key,
  ) async {
    try {
      final sealed = await sealSessionKey(
        sender: me.keys,
        senderId: myId,
        recipientId: match.userId,
        recipientEncPublic: unb64(match.encPub),
        sid: sid,
        sessionKey: key,
        random: _random,
      );
      return (key: sealed.key, sig: sealed.sig);
    } on FormatException {
      return null;
    } on HpkeOpenError {
      // A public key the relay handed out that is not a usable key.
      return null;
    }
  }

  Future<void> _tellRelayStopped() async {
    try {
      await _relay.request((id) => ClientFrames.shareStop(id: id));
    } on RelayException {
      // The relay may still hold this connection as sharing. A fresh
      // connection carries no such mark.
      if (!_on && _relay.isOnline) _relay.restart();
    }
  }

  // --- sending --------------------------------------------------------------

  SendDecision _decide() => decideSend(
    navigating: _isNavigating(),
    stationary: _stationary,
    onlineRecipients: _recipients,
    speedMps: _latest?.speedMps,
    batteryPercent: _batteryPercent,
  );

  LocationDemand _demand(SendDecision decision) => LocationDemand(
    effort: decision.effort,
    // The sensor is never read slower than the "slow" pace while positions
    // are being sent, so that setting off after a stop is noticed soon.
    interval: decision.send && decision.interval > SendRules.slowInterval
        ? SendRules.slowInterval
        : decision.interval,
    background: _notice,
  );

  /// Looks at everything and either sends now, sets a timer for the next
  /// send, or waits for something to change.
  void _pump() {
    if (!_on) return;
    final decision = _decide();
    _lease?.update(_demand(decision));
    _lowBattery = decision.lowBattery;
    _sendTimer?.cancel();
    _sendTimer = null;
    _publish();
    if (!decision.send || !_announced || !_relay.isOnline || _sending) return;

    final now = _clock.monotonicMs();
    final last = _lastSentAt;
    // A new position goes out as soon as the interval allows. Without one,
    // the engine waits for the heartbeat and then measures again.
    final wait = _unsent || decision.interval > ShareRules.heartbeat
        ? decision.interval
        : ShareRules.heartbeat;
    var due = last == null ? now : last + wait.inMilliseconds;
    if (_retryAt > due) due = _retryAt;
    if (due > now) {
      _sendTimer = Timer(Duration(milliseconds: due - now), _pump);
      return;
    }
    _sending = true;
    final run = _run;
    unawaited(
      _queue.add(() => _send(run, decision)).whenComplete(() {
        _sending = false;
        _pump();
      }),
    );
  }

  Future<void> _send(int run, SendDecision decision) async {
    if (run != _run || !_announced || !_relay.isOnline) return;
    var fix = _unsent ? _latest : null;
    if (fix != null &&
        _clock.monotonicMs() - _latestAt >
            ShareRules.reuseFixFor.inMilliseconds) {
      fix = null;
    }
    if (fix == null) {
      // Arrives through the sensor's stream as well, so it becomes the
      // latest position.
      fix = await _location.fresh();
      if (run != _run) return;
      if (fix == null) {
        // An old position is never passed off as a current one.
        _positionMissing = true;
        _retryAt =
            _clock.monotonicMs() + ShareRules.measureAgainAfter.inMilliseconds;
        return;
      }
    }
    final sid = _sid;
    final key = _key;
    final myId = _identity.userId;
    if (sid == null || key == null || myId == null) return;
    // Taken before the wait below: a number is never used twice with one
    // key, even when the position it was taken for is dropped.
    final seq = ++_seq;
    final box = await sealLocation(
      sessionKey: key,
      senderId: myId,
      sid: sid,
      seq: seq,
      payload: LocationPayload(
        lat: fix.point.lat,
        lon: fix.point.lon,
        accuracyMeters: fix.accuracyMeters,
        speedMps: fix.speedMps,
        headingDegrees: fix.headingDegrees,
        fixTimeMs: fix.timeMs,
        nextSeconds: decision.interval.inSeconds,
      ),
    );
    // Stopped, or a new key was made, while the position was being sealed:
    // it does not leave the device.
    if (run != _run || sid != _sid || !_announced) return;
    final now = _clock.monotonicMs();
    if (_relay.sendNow(ClientFrames.loc(sid: sid, seq: seq, box: box))) {
      _lastSentAt = now;
      _lastSentWall = _clock.now();
      _positionMissing = false;
      if (identical(fix, _latest)) _unsent = false;
    } else {
      _retryAt = now + ShareRules.retryAfter.inMilliseconds;
    }
  }

  void _publish() {
    _state.value = ShareState(
      on: _on,
      announced: _announced,
      recipients: _recipients,
      lowBattery: _on && _lowBattery,
      positionMissing: _on && _positionMissing,
      lastSentAt: _on ? _lastSentWall : null,
    );
  }
}
