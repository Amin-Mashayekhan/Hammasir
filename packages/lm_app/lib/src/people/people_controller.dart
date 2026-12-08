import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/platform/storage.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_app/src/util/serial_queue.dart';
import 'package:lm_core/lm_core.dart';

/// Someone this account is matched with.
@immutable
class Person {
  const Person({
    required this.userId,
    required this.signPub,
    required this.encPub,
    required this.sinceMs,
  });

  final String userId;
  final String signPub;
  final String encPub;
  final int sinceMs;
}

/// A request for a match, in either direction. [userId] is the other side.
@immutable
class MatchRequest {
  const MatchRequest({required this.userId, required this.atMs});

  final String userId;
  final int atMs;
}

@immutable
class PeopleState {
  const PeopleState({
    this.synced = false,
    this.matches = const [],
    this.incoming = const [],
    this.outgoing = const [],
    this.blocked = const [],
    this.nicknames = const {},
  });

  /// True once the relay's list has arrived on the current connection.
  /// While false, the lists are what was known before.
  final bool synced;
  final List<Person> matches;
  final List<MatchRequest> incoming;

  /// Ids this device has asked. The relay never says what became of a
  /// request, so this list lives on the device only.
  final List<MatchRequest> outgoing;
  final List<String> blocked;

  /// Names the user gave to ids. They never leave the device.
  final Map<String, String> nicknames;

  bool isMatch(String userId) => matches.any((m) => m.userId == userId);

  Person? matchOf(String userId) {
    for (final match in matches) {
      if (match.userId == userId) return match;
    }
    return null;
  }

  /// The nickname, or the id written for people.
  String nameOf(String userId) =>
      nicknames[userId] ?? (UserId.tryParse(userId)?.display ?? userId);

  PeopleState copyWith({
    bool? synced,
    List<Person>? matches,
    List<MatchRequest>? incoming,
    List<MatchRequest>? outgoing,
    List<String>? blocked,
    Map<String, String>? nicknames,
  }) => PeopleState(
    synced: synced ?? this.synced,
    matches: matches ?? this.matches,
    incoming: incoming ?? this.incoming,
    outgoing: outgoing ?? this.outgoing,
    blocked: blocked ?? this.blocked,
    nicknames: nicknames ?? this.nicknames,
  );
}

/// Why an action on the people screen did not happen. Each has its own
/// sentence on screen.
enum PeopleError {
  offline,
  timeout,
  badId,
  self,
  alreadyMatched,
  alreadyAsked,
  blockedByMe,
  matchLimit,
  rateLimited,
  noRequest,
  unknown,
}

/// A change in who is matched; the sharing side reacts to it.
@immutable
sealed class PeopleChange {
  const PeopleChange(this.userId);

  final String userId;
}

class MatchAdded extends PeopleChange {
  const MatchAdded(super.userId);
}

class MatchRemoved extends PeopleChange {
  const MatchRemoved(super.userId);
}

/// Owns the lists of the people screen: matches, requests, blocks and
/// nicknames. The only writer of [state].
class PeopleController {
  PeopleController({
    required RelayClient relay,
    required this._store,
    required this._clock,
    required this._selfId,
  }) : _relay = relay {
    _subscription = relay.messages.listen(_onMessage);
    relay.status.addListener(_onRelayStatus);
  }

  static const String storeName = 'people';
  static const int maxNicknameLength = 40;

  final RelayClient _relay;
  final JsonStore _store;
  final Clock _clock;
  final String? Function() _selfId;
  late final StreamSubscription<ServerMessage> _subscription;

  final ValueNotifier<PeopleState> _state = ValueNotifier(const PeopleState());
  final StreamController<PeopleChange> _changes =
      StreamController<PeopleChange>.broadcast(sync: true);
  final SerialQueue _saves = SerialQueue();

  ValueListenable<PeopleState> get state => _state;

  /// Delivered synchronously, after [state] already shows the change.
  Stream<PeopleChange> get changes => _changes.stream;

  /// Reads nicknames and the list of asked ids from the device.
  Future<void> load() async {
    final json = await _store.read(storeName);
    if (json is! Map<String, dynamic>) return;
    final nicknames = <String, String>{};
    final rawNames = json['nicknames'];
    if (rawNames is Map<String, dynamic>) {
      rawNames.forEach((id, name) {
        if (name is String && name.isNotEmpty) nicknames[id] = name;
      });
    }
    final outgoing = <MatchRequest>[];
    final rawOutgoing = json['outgoing'];
    if (rawOutgoing is List) {
      for (final item in rawOutgoing) {
        if (item is! Map<String, dynamic>) continue;
        final to = item['to'];
        final at = item['at'];
        if (to is String && at is int) {
          outgoing.add(MatchRequest(userId: to, atMs: at));
        }
      }
    }
    _state.value = _state.value.copyWith(
      nicknames: nicknames,
      outgoing: outgoing,
    );
  }

  // --- actions --------------------------------------------------------------

  /// Asks the owner of the id typed in [input] for a match.
  Future<PeopleError?> ask(String input) async {
    final id = UserId.tryParse(input)?.value;
    if (id == null) return PeopleError.badId;
    final now = _state.value;
    if (id == _selfId()) return PeopleError.self;
    if (now.isMatch(id)) return PeopleError.alreadyMatched;
    if (now.blocked.contains(id)) return PeopleError.blockedByMe;
    if (now.outgoing.any((r) => r.userId == id)) {
      return PeopleError.alreadyAsked;
    }
    final error = await _send((n) => ClientFrames.request(id: n, to: id));
    if (error != null) return error;
    // The other side may have been waiting for this very request; then the
    // match is already there and nothing is pending.
    if (!_state.value.isMatch(id)) {
      _update(
        outgoing: [
          ..._state.value.outgoing.where((r) => r.userId != id),
          MatchRequest(userId: id, atMs: _clock.now().millisecondsSinceEpoch),
        ],
        save: true,
      );
    }
    return null;
  }

  Future<PeopleError?> cancel(String userId) async {
    final error = await _send((n) => ClientFrames.cancel(id: n, to: userId));
    if (error != null) return error;
    _update(
      outgoing: _state.value.outgoing.where((r) => r.userId != userId).toList(),
      save: true,
    );
    return null;
  }

  Future<PeopleError?> accept(String userId) =>
      _send((n) => ClientFrames.accept(id: n, from: userId));

  Future<PeopleError?> reject(String userId) async {
    final error = await _send((n) => ClientFrames.reject(id: n, from: userId));
    if (error != null) return error;
    _update(incoming: _without(_state.value.incoming, userId));
    return null;
  }

  /// Ends a match. From the moment the relay answers, it forwards nothing
  /// of this account to [userId] any more.
  Future<PeopleError?> remove(String userId) async {
    final error = await _send((n) => ClientFrames.remove(id: n, user: userId));
    if (error != null) return error;
    _dropMatch(userId);
    return null;
  }

  Future<PeopleError?> block(String userId) async {
    final error = await _send((n) => ClientFrames.block(id: n, user: userId));
    if (error != null) return error;
    final now = _state.value;
    _update(
      blocked: [...now.blocked.where((b) => b != userId), userId],
      incoming: _without(now.incoming, userId),
      outgoing: _without(now.outgoing, userId),
      save: true,
    );
    _dropMatch(userId);
    return null;
  }

  Future<PeopleError?> unblock(String userId) async {
    final error = await _send((n) => ClientFrames.unblock(id: n, user: userId));
    if (error != null) return error;
    _update(blocked: _state.value.blocked.where((b) => b != userId).toList());
    return null;
  }

  /// Gives [userId] a name on this device; an empty name removes it.
  void rename(String userId, String name) {
    final trimmed = name.trim();
    final nicknames = Map<String, String>.of(_state.value.nicknames);
    if (trimmed.isEmpty) {
      nicknames.remove(userId);
    } else {
      nicknames[userId] = trimmed.length > maxNicknameLength
          ? trimmed.substring(0, maxNicknameLength)
          : trimmed;
    }
    _update(nicknames: nicknames, save: true);
  }

  /// Forgets everything, on the device too (after the account was deleted).
  Future<void> reset() async {
    for (final match in _state.value.matches) {
      _changes.add(MatchRemoved(match.userId));
    }
    _state.value = const PeopleState();
    await _saves.add(() => _store.delete(storeName));
  }

  Future<void> dispose() async {
    _relay.status.removeListener(_onRelayStatus);
    unawaited(_subscription.cancel());
    await _changes.close();
    _state.dispose();
  }

  // --- relay ----------------------------------------------------------------

  void _onRelayStatus() {
    if (!_relay.isOnline && _state.value.synced) _update(synced: false);
  }

  void _onMessage(ServerMessage message) {
    switch (message) {
      case StateMessage():
        _onSnapshot(message);
      case RequestMessage(:final from, :final at):
        _update(
          incoming: [
            ..._without(_state.value.incoming, from),
            MatchRequest(userId: from, atMs: at),
          ],
        );
      case RequestGoneMessage(:final from):
        _update(incoming: _without(_state.value.incoming, from));
      case MatchedMessage(:final user):
        final now = _state.value;
        final known = now.isMatch(user.userId);
        _update(
          matches: [
            ...now.matches.where((m) => m.userId != user.userId),
            _person(user),
          ],
          incoming: _without(now.incoming, user.userId),
          outgoing: _without(now.outgoing, user.userId),
          save: true,
        );
        if (!known) _changes.add(MatchAdded(user.userId));
      case UnmatchedMessage(:final userId):
        _dropMatch(userId);
      default:
        break;
    }
  }

  void _onSnapshot(StateMessage snapshot) {
    final before = _state.value;
    final matches = snapshot.matches.map(_person).toList();
    final ids = {for (final m in matches) m.userId};
    final outgoing = before.outgoing
        .where(
          (r) =>
              !ids.contains(r.userId) && !snapshot.blocked.contains(r.userId),
        )
        .toList();
    _update(
      synced: true,
      matches: matches,
      incoming: [
        for (final r in snapshot.incoming)
          MatchRequest(userId: r.from, atMs: r.at),
      ],
      blocked: snapshot.blocked,
      outgoing: outgoing,
      save: outgoing.length != before.outgoing.length,
    );
    for (final old in before.matches) {
      if (!ids.contains(old.userId)) _changes.add(MatchRemoved(old.userId));
    }
    for (final match in matches) {
      if (!before.isMatch(match.userId)) {
        _changes.add(MatchAdded(match.userId));
      }
    }
  }

  void _dropMatch(String userId) {
    final now = _state.value;
    if (!now.isMatch(userId)) return;
    _update(matches: now.matches.where((m) => m.userId != userId).toList());
    _changes.add(MatchRemoved(userId));
  }

  // --- helpers --------------------------------------------------------------

  static Person _person(WireMatch match) => Person(
    userId: match.userId,
    signPub: match.signPub,
    encPub: match.encPub,
    sinceMs: match.since,
  );

  static List<MatchRequest> _without(List<MatchRequest> list, String userId) =>
      list.where((r) => r.userId != userId).toList();

  Future<PeopleError?> _send(String Function(int id) build) async {
    try {
      await _relay.request(build);
      return null;
    } on RelayException catch (error) {
      return switch (error.code) {
        RelayException.offline => PeopleError.offline,
        RelayException.timeout => PeopleError.timeout,
        'bad_id' => PeopleError.badId,
        'self' => PeopleError.self,
        'already_matched' => PeopleError.alreadyMatched,
        'match_limit' => PeopleError.matchLimit,
        'rate_limited' => PeopleError.rateLimited,
        'no_request' => PeopleError.noRequest,
        _ => PeopleError.unknown,
      };
    }
  }

  void _update({
    bool? synced,
    List<Person>? matches,
    List<MatchRequest>? incoming,
    List<MatchRequest>? outgoing,
    List<String>? blocked,
    Map<String, String>? nicknames,
    bool save = false,
  }) {
    final next = _state.value.copyWith(
      synced: synced,
      matches: matches,
      incoming: incoming,
      outgoing: outgoing,
      blocked: blocked,
      nicknames: nicknames,
    );
    _state.value = next;
    if (!save) return;
    final document = {
      'v': 1,
      'nicknames': next.nicknames,
      'outgoing': [
        for (final r in next.outgoing) {'to': r.userId, 'at': r.atMs},
      ],
    };
    unawaited(_saves.add(() => _store.write(storeName, document)));
  }
}
