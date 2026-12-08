import 'dart:convert';

import 'package:lm_core/src/protocol/wire.dart';
import 'package:meta/meta.dart';

/// A match as the relay describes it.
@immutable
class WireMatch {
  const WireMatch({
    required this.userId,
    required this.signPub,
    required this.encPub,
    required this.since,
    required this.online,
    required this.sharing,
  });

  final String userId;
  final String signPub;
  final String encPub;
  final int since;
  final bool online;
  final bool sharing;

  static WireMatch? _from(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final userId = json['userId'];
    final signPub = json['signPub'];
    final encPub = json['encPub'];
    if (userId is! String || signPub is! String || encPub is! String) {
      return null;
    }
    return WireMatch(
      userId: userId,
      signPub: signPub,
      encPub: encPub,
      since: _int(json['since']) ?? 0,
      online: json['online'] == true,
      sharing: json['sharing'] == true,
    );
  }
}

int? _int(Object? value) =>
    value is num && value.isFinite ? value.toInt() : null;

/// Everything the relay can send. Parsed leniently: unknown fields are
/// ignored and anything malformed becomes [UnknownMessage], so that a bad
/// frame can never throw into the connection engine.
@immutable
sealed class ServerMessage {
  const ServerMessage();

  /// Parses one text frame.
  static ServerMessage parse(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return const UnknownMessage('not json');
    }
    if (json is! Map<String, dynamic>) {
      return const UnknownMessage('not object');
    }
    final type = json['t'];
    if (type is! String) return const UnknownMessage('no type');
    return _parsers[type]?.call(json) ?? UnknownMessage(type);
  }

  static final Map<String, ServerMessage? Function(Map<String, dynamic>)>
  _parsers = {
    'hello': HelloMessage._from,
    'ok': OkMessage._from,
    'err': ErrMessage._from,
    'state': StateMessage._from,
    'request': RequestMessage._from,
    'request_gone': RequestGoneMessage._from,
    'matched': MatchedMessage._from,
    'unmatched': UnmatchedMessage._from,
    'presence': PresenceMessage._from,
    'recipients': RecipientsMessage._from,
    'share_key': ShareKeyMessage._from,
    'key_req': KeyRequestMessage._from,
    'loc': LocMessage._from,
  };
}

/// A frame the client does not understand. Dropped.
class UnknownMessage extends ServerMessage {
  const UnknownMessage(this.what);

  final String what;
}

class HelloMessage extends ServerMessage {
  const HelloMessage({
    required this.nonce,
    required this.now,
    required this.protoMin,
    required this.protoMax,
    this.appMin,
    this.appLatest,
    this.appUrl,
  });

  final String nonce;
  final int now;
  final int protoMin;
  final int protoMax;
  final String? appMin;
  final String? appLatest;
  final String? appUrl;

  static HelloMessage? _from(Map<String, dynamic> json) {
    final nonce = json['nonce'];
    final now = _int(json['now']);
    final proto = json['proto'];
    if (nonce is! String || now == null) return null;
    final app = json['app'];
    String? field(String name) {
      final value = app is Map<String, dynamic> ? app[name] : null;
      return value is String ? value : null;
    }

    return HelloMessage(
      nonce: nonce,
      now: now,
      protoMin: proto is Map<String, dynamic> ? _int(proto['min']) ?? 1 : 1,
      protoMax: proto is Map<String, dynamic> ? _int(proto['max']) ?? 1 : 1,
      appMin: field('min'),
      appLatest: field('latest'),
      appUrl: field('url'),
    );
  }
}

class OkMessage extends ServerMessage {
  const OkMessage({required this.re, required this.fields});

  final int re;

  /// The whole reply, for result fields such as `userId`.
  final Map<String, dynamic> fields;

  static OkMessage? _from(Map<String, dynamic> json) {
    final re = _int(json['re']);
    return re == null ? null : OkMessage(re: re, fields: json);
  }
}

class ErrMessage extends ServerMessage {
  const ErrMessage({required this.code, this.re});

  /// The request this answers; null for an error about a `loc` or a frame
  /// without an id.
  final int? re;

  /// A code from `protocol/PROTOCOL.md`, for example `match_limit`.
  final String code;

  static ErrMessage? _from(Map<String, dynamic> json) {
    final code = json['code'];
    return code is String ? ErrMessage(code: code, re: _int(json['re'])) : null;
  }
}

class StateMessage extends ServerMessage {
  const StateMessage({
    required this.now,
    required this.userId,
    required this.matches,
    required this.incoming,
    required this.blocked,
    required this.recipients,
  });

  final int now;
  final String userId;
  final List<WireMatch> matches;
  final List<({String from, int at})> incoming;
  final List<String> blocked;
  final int recipients;

  static StateMessage? _from(Map<String, dynamic> json) {
    final userId = json['userId'];
    final now = _int(json['now']);
    if (userId is! String || now == null) return null;
    final matches = <WireMatch>[];
    final rawMatches = json['matches'];
    if (rawMatches is List) {
      for (final item in rawMatches) {
        final match = WireMatch._from(item);
        if (match != null) matches.add(match);
      }
    }
    final incoming = <({String from, int at})>[];
    final rawIncoming = json['incoming'];
    if (rawIncoming is List) {
      for (final item in rawIncoming) {
        if (item is Map<String, dynamic> && item['from'] is String) {
          incoming.add((
            from: item['from'] as String,
            at: _int(item['at']) ?? now,
          ));
        }
      }
    }
    final rawBlocked = json['blocked'];
    return StateMessage(
      now: now,
      userId: userId,
      matches: matches,
      incoming: incoming,
      blocked: rawBlocked is List
          ? rawBlocked.whereType<String>().toList()
          : const [],
      recipients: _int(json['recipients']) ?? 0,
    );
  }
}

class RequestMessage extends ServerMessage {
  const RequestMessage({required this.from, required this.at});

  final String from;
  final int at;

  static RequestMessage? _from(Map<String, dynamic> json) {
    final from = json['from'];
    return from is String
        ? RequestMessage(from: from, at: _int(json['at']) ?? 0)
        : null;
  }
}

class RequestGoneMessage extends ServerMessage {
  const RequestGoneMessage(this.from);

  final String from;

  static RequestGoneMessage? _from(Map<String, dynamic> json) {
    final from = json['from'];
    return from is String ? RequestGoneMessage(from) : null;
  }
}

class MatchedMessage extends ServerMessage {
  const MatchedMessage(this.user);

  final WireMatch user;

  static MatchedMessage? _from(Map<String, dynamic> json) {
    final user = WireMatch._from(json['user']);
    return user == null ? null : MatchedMessage(user);
  }
}

class UnmatchedMessage extends ServerMessage {
  const UnmatchedMessage(this.userId);

  final String userId;

  static UnmatchedMessage? _from(Map<String, dynamic> json) {
    final userId = json['userId'];
    return userId is String ? UnmatchedMessage(userId) : null;
  }
}

class PresenceMessage extends ServerMessage {
  const PresenceMessage({
    required this.userId,
    required this.online,
    required this.sharing,
  });

  final String userId;
  final bool online;
  final bool sharing;

  static PresenceMessage? _from(Map<String, dynamic> json) {
    final userId = json['userId'];
    if (userId is! String) return null;
    return PresenceMessage(
      userId: userId,
      online: json['online'] == true,
      sharing: json['sharing'] == true,
    );
  }
}

class RecipientsMessage extends ServerMessage {
  const RecipientsMessage(this.online);

  final int online;

  static RecipientsMessage? _from(Map<String, dynamic> json) {
    final online = _int(json['online']);
    return online == null ? null : RecipientsMessage(online);
  }
}

class ShareKeyMessage extends ServerMessage {
  const ShareKeyMessage({
    required this.from,
    required this.sid,
    required this.key,
    required this.sig,
  });

  final String from;
  final String sid;
  final String key;
  final String sig;

  static ShareKeyMessage? _from(Map<String, dynamic> json) {
    final from = json['from'];
    final sid = json['sid'];
    final key = json['key'];
    final sig = json['sig'];
    if (from is! String || sid is! String || key is! String || sig is! String) {
      return null;
    }
    return ShareKeyMessage(from: from, sid: sid, key: key, sig: sig);
  }
}

class KeyRequestMessage extends ServerMessage {
  const KeyRequestMessage(this.from);

  final String from;

  static KeyRequestMessage? _from(Map<String, dynamic> json) {
    final from = json['from'];
    return from is String ? KeyRequestMessage(from) : null;
  }
}

class LocMessage extends ServerMessage {
  const LocMessage({
    required this.from,
    required this.sid,
    required this.seq,
    required this.box,
    required this.at,
  });

  final String from;
  final String sid;
  final int seq;
  final String box;

  /// When the relay received it, on the relay's clock.
  final int at;

  static LocMessage? _from(Map<String, dynamic> json) {
    final from = json['from'];
    final sid = json['sid'];
    final box = json['box'];
    final seq = _int(json['seq']);
    final at = _int(json['at']);
    if (from is! String || sid is! String || box is! String) return null;
    if (seq == null || at == null) return null;
    return LocMessage(from: from, sid: sid, seq: seq, box: box, at: at);
  }
}

/// Builds the frames the client sends. One place, so that the shape of every
/// message is written exactly once on the Dart side.
abstract final class ClientFrames {
  static String _frame(String type, Map<String, Object?> fields, [int? id]) =>
      jsonEncode({'v': protocolVersion, 't': type, 'id': ?id, ...fields});

  static String register({
    required int id,
    required String signPub,
    required String encPub,
    required String sig,
  }) => _frame('register', {
    'signPub': signPub,
    'encPub': encPub,
    'sig': sig,
  }, id);

  static String auth({
    required int id,
    required String userId,
    required String sig,
  }) => _frame('auth', {'userId': userId, 'sig': sig}, id);

  static String request({required int id, required String to}) =>
      _frame('req', {'to': to}, id);

  static String cancel({required int id, required String to}) =>
      _frame('cancel', {'to': to}, id);

  static String accept({required int id, required String from}) =>
      _frame('accept', {'from': from}, id);

  static String reject({required int id, required String from}) =>
      _frame('reject', {'from': from}, id);

  static String remove({required int id, required String user}) =>
      _frame('remove', {'user': user}, id);

  static String block({required int id, required String user}) =>
      _frame('block', {'user': user}, id);

  static String unblock({required int id, required String user}) =>
      _frame('unblock', {'user': user}, id);

  static String deleteAccount({required int id, required String confirm}) =>
      _frame('delete_account', {'confirm': confirm}, id);

  static String shareStart({
    required int id,
    required String sid,
    required Map<String, ({String key, String sig})> keys,
  }) => _frame('share_start', {
    'sid': sid,
    'keys': {
      for (final entry in keys.entries)
        entry.key: {'key': entry.value.key, 'sig': entry.value.sig},
    },
  }, id);

  static String key({
    required int id,
    required String to,
    required String sid,
    required String key,
    required String sig,
  }) => _frame('key', {'to': to, 'sid': sid, 'key': key, 'sig': sig}, id);

  static String keyRequest({required int id, required String from}) =>
      _frame('key_req', {'from': from}, id);

  static String shareStop({required int id}) => _frame('share_stop', {}, id);

  /// The only frame without an id: it is not answered unless refused.
  static String loc({
    required String sid,
    required int seq,
    required String box,
  }) => _frame('loc', {'sid': sid, 'seq': seq, 'box': box});
}

/// Close codes of `protocol/PROTOCOL.md` §1.
abstract final class CloseCodes {
  static const int versionUnsupported = 4001;
  static const int authFailed = 4002;
  static const int replaced = 4003;
  static const int policy = 4008;
  static const int handshakeTimeout = 4009;
}
