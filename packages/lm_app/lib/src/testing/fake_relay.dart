import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:lm_app/src/platform/realtime_transport.dart';
import 'package:lm_core/lm_core.dart';

/// A relay that lives in memory and follows `protocol/PROTOCOL.md`, for
/// tests that run several simulated devices against each other.
///
/// It is a second, small implementation of the protocol, written from the
/// specification and not from the real server, so a client that only works
/// against one of the two shows a misreading of the specification. It
/// checks signatures for real. It is not the real server: limits on
/// requests per hour and accounts per address are left out.
class FakeRelay implements RealtimeTransport {
  FakeRelay({required this._nowMs});

  final int Function() _nowMs;

  /// When false, new connections fail as with no network.
  bool reachable = true;

  /// When true, the next good `register` is carried out but its answer
  /// never arrives: the connection is lost first.
  bool loseNextRegisterAnswer = false;

  /// What `hello` announces; change to test an outdated app.
  int protoMin = 1;
  int protoMax = 1;

  /// Every frame the relay received, in order, with the account that sent
  /// it (null before the handshake finished).
  final List<({String? userId, Map<String, dynamic> frame})> received = [];

  /// How many `loc` frames clients have handed to their connection,
  /// counted at the instant of the hand-over (before the frame "arrives").
  int locsHandedOver = 0;

  /// Every `loc` the relay forwarded: who sent it and who got it.
  final List<({String from, String to})> forwarded = [];

  final Map<String, ({String signPub, String encPub})> _users = {};
  final Map<String, int> _matches = {};
  final Map<String, int> _requests = {};
  final Set<String> _blocks = {};
  final Map<String, FakeRelaySocket> _live = {};
  final List<FakeRelaySocket> _sockets = [];
  int _made = 0;
  int _idsMade = 0;

  Iterable<String> get userIds => _users.keys;

  bool isConnected(String userId) => _live.containsKey(userId);

  bool isSharing(String userId) => _live[userId]?._sharing ?? false;

  bool areMatched(String a, String b) => _matches.containsKey(_pair(a, b));

  /// The `loc` frames received from [userId], oldest first.
  List<Map<String, dynamic>> locsFrom(String userId) => [
    for (final entry in received)
      if (entry.userId == userId && entry.frame['t'] == 'loc') entry.frame,
  ];

  /// Cuts every connection the way a lost network does: no close code.
  void dropAll() {
    for (final socket in _sockets.toList()) {
      _closeFromServer(socket, null);
    }
  }

  /// Cuts one account's connection with [code] (null: like a lost network).
  void drop(String userId, [int? code]) {
    final socket = _live[userId];
    if (socket != null) _closeFromServer(socket, code);
  }

  /// Pushes [body] to [userId] as if the relay had sent it. For tests of
  /// what a client does with frames a dishonest relay could make up.
  void inject(String userId, Map<String, Object?> body) =>
      _live[userId]?._push(body);

  /// Forgets an account as if the relay's data had been reset.
  void forgetUser(String userId) {
    drop(userId);
    _removeUser(userId);
  }

  @override
  RealtimeSocket open(Uri uri) {
    final socket = FakeRelaySocket._(this, connected: reachable);
    if (!reachable) return socket;
    _sockets.add(socket);
    socket
      .._nonce = b64(
        Uint8List.fromList(List.generate(32, (i) => (_made * 7 + i) & 0xff)),
      )
      .._openedAt = _nowMs();
    _made++;
    socket._push({
      't': 'hello',
      'nonce': socket._nonce,
      'now': _nowMs(),
      'proto': {'min': protoMin, 'max': protoMax},
      'app': {'min': '0.1.0', 'latest': '0.1.0', 'url': 'https://example.org'},
    });
    return socket;
  }

  // --- frames ---------------------------------------------------------------

  Future<void> _onFrame(FakeRelaySocket socket, String text) async {
    if (socket._closed) return;
    if (text == 'ping') {
      socket._raw('pong');
      return;
    }
    if (utf8.encode(text).length > maxFrameBytes) {
      socket._push({'t': 'err', 'code': 'too_large'});
      return;
    }
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      socket._push({'t': 'err', 'code': 'bad_request'});
      return;
    }
    if (json is! Map<String, dynamic>) {
      socket._push({'t': 'err', 'code': 'bad_request'});
      return;
    }
    final frame = json;
    received.add((userId: socket._userId, frame: frame));
    final id = json['id'];
    final type = json['t'];
    if (json['v'] != 1) {
      socket._push({'t': 'err', 'code': 'version', 'min': 1, 'max': 1});
      _closeFromServer(socket, CloseCodes.versionUnsupported);
      return;
    }
    final me = socket._userId;
    if (me == null) {
      await _handshake(socket, json);
      return;
    }
    if (type == 'loc') {
      _loc(socket, me, json);
      return;
    }
    if (id is! int) {
      socket._push({'t': 'err', 'code': 'bad_request'});
      return;
    }
    void ok() => socket._push({'t': 'ok', 're': id});
    void err(String code) => socket._push({'t': 'err', 're': id, 'code': code});
    String? idOf(String field) {
      final value = frame[field];
      return value is String && UserId.problemOf(value) == null ? value : null;
    }

    switch (type) {
      case 'req':
        final to = idOf('to');
        if (to == null) return err('bad_id');
        if (to == me) return err('self');
        if (areMatched(me, to)) return err('already_matched');
        if (_matchCount(me) >= maxMatches) return err('match_limit');
        ok();
        if (!_users.containsKey(to)) return;
        if (_blocks.contains('$to>$me') || _blocks.contains('$me>$to')) return;
        if (_requests.containsKey('$to>$me')) {
          if (_matchCount(to) >= maxMatches) return;
          _requests
            ..remove('$to>$me')
            ..remove('$me>$to');
          _match(me, to);
        } else if (!_requests.containsKey('$me>$to')) {
          _requests['$me>$to'] = _nowMs();
          _live[to]?._push({'t': 'request', 'from': me, 'at': _nowMs()});
        }
      case 'cancel':
        final to = idOf('to');
        if (to == null) return err('bad_id');
        ok();
        if (_requests.remove('$me>$to') != null) {
          _live[to]?._push({'t': 'request_gone', 'from': me});
        }
      case 'accept':
        final from = idOf('from');
        if (from == null) return err('bad_id');
        if (!_requests.containsKey('$from>$me')) return err('no_request');
        if (_matchCount(me) >= maxMatches || _matchCount(from) >= maxMatches) {
          return err('match_limit');
        }
        _requests
          ..remove('$from>$me')
          ..remove('$me>$from');
        ok();
        _match(me, from);
      case 'reject':
        final from = idOf('from');
        if (from == null) return err('bad_id');
        _requests.remove('$from>$me');
        ok();
      case 'remove':
        final user = idOf('user');
        if (user == null) return err('bad_id');
        ok();
        if (_matches.remove(_pair(me, user)) != null) _unmatched(me, user);
      case 'block':
        final user = idOf('user');
        if (user == null) return err('bad_id');
        if (user == me) return err('self');
        _blocks.add('$me>$user');
        final wasMatched = _matches.remove(_pair(me, user)) != null;
        final mine = _requests.remove('$me>$user') != null;
        _requests.remove('$user>$me');
        ok();
        if (wasMatched) _unmatched(me, user);
        if (mine) _live[user]?._push({'t': 'request_gone', 'from': me});
      case 'unblock':
        final user = idOf('user');
        if (user == null) return err('bad_id');
        _blocks.remove('$me>$user');
        ok();
      case 'delete_account':
        if (json['confirm'] != me) return err('bad_request');
        ok();
        final others = _matchesOf(me);
        final asked = [
          for (final key in _requests.keys)
            if (key.startsWith('$me>')) key.substring(me.length + 1),
        ];
        _live.remove(me);
        socket._userId = null;
        _removeUser(me);
        for (final other in others) {
          _live[other]?._push({'t': 'unmatched', 'userId': me});
          _pushRecipients(other);
        }
        for (final other in asked) {
          _live[other]?._push({'t': 'request_gone', 'from': me});
        }
        _closeFromServer(socket, 1000);
      case 'share_start':
        final sid = json['sid'];
        final keys = json['keys'];
        if (sid is! String || keys is! Map<String, dynamic>) {
          return err('bad_request');
        }
        if (!socket._sharing) socket._lastLocAt = null;
        socket
          .._sharing = true
          .._sid = sid;
        ok();
        keys.forEach((to, value) {
          if (value is! Map<String, dynamic> || !areMatched(me, to)) return;
          _live[to]?._push({
            't': 'share_key',
            'from': me,
            'sid': sid,
            'key': value['key'],
            'sig': value['sig'],
          });
        });
        _pushPresence(me, online: true, sharing: true);
      case 'key':
        final to = idOf('to');
        if (to == null) return err('bad_request');
        ok();
        if (!socket._sharing || socket._sid != json['sid']) return;
        if (!areMatched(me, to)) return;
        _live[to]?._push({
          't': 'share_key',
          'from': me,
          'sid': json['sid'],
          'key': json['key'],
          'sig': json['sig'],
        });
      case 'key_req':
        final from = idOf('from');
        if (from == null) return err('bad_request');
        ok();
        if (areMatched(me, from)) {
          _live[from]?._push({'t': 'key_req', 'from': me});
        }
      case 'share_stop':
        final was = socket._sharing;
        socket
          .._sharing = false
          .._sid = null
          .._lastLocAt = null;
        ok();
        if (was) _pushPresence(me, online: true, sharing: false);
      default:
        err('unknown_type');
    }
  }

  Future<void> _handshake(
    FakeRelaySocket socket,
    Map<String, dynamic> json,
  ) async {
    final id = json['id'];
    final type = json['t'];
    final sig = json['sig'];
    void fail(String code, int closeCode) {
      socket._push({'t': 'err', 're': id, 'code': code});
      _closeFromServer(socket, closeCode);
    }

    if (id is! int || sig is! String) {
      return fail('bad_request', CloseCodes.authFailed);
    }
    if (_nowMs() - socket._openedAt > 30000) {
      _closeFromServer(socket, CloseCodes.handshakeTimeout);
      return;
    }
    final String userId;
    if (type == 'register') {
      final signPub = json['signPub'];
      final encPub = json['encPub'];
      if (signPub is! String || encPub is! String) {
        return fail('bad_request', CloseCodes.authFailed);
      }
      final good = await _verify(
        signPub,
        sig,
        registerSigningInput(
          nonce: socket._nonce,
          signPub: signPub,
          encPub: encPub,
        ),
      );
      if (!good) return fail('bad_signature', CloseCodes.authFailed);
      // Registering is safe to repeat (PROTOCOL.md 3): the same keys get
      // the account they already have.
      final known = _users.entries
          .where((e) => e.value.signPub == signPub)
          .firstOrNull;
      if (known == null) {
        userId = _newId();
        _users[userId] = (signPub: signPub, encPub: encPub);
      } else if (known.value.encPub == encPub) {
        userId = known.key;
      } else {
        return fail('bad_request', CloseCodes.authFailed);
      }
      if (loseNextRegisterAnswer) {
        loseNextRegisterAnswer = false;
        _closeFromServer(socket, null);
        return;
      }
    } else if (type == 'auth') {
      final claimed = json['userId'];
      if (claimed is! String) {
        return fail('bad_request', CloseCodes.authFailed);
      }
      final user = _users[claimed];
      final good =
          user != null &&
          await _verify(
            user.signPub,
            sig,
            authSigningInput(nonce: socket._nonce, userId: claimed),
          );
      if (!good) return fail('unknown_user', CloseCodes.authFailed);
      userId = claimed;
    } else {
      socket._push({'t': 'err', 're': id, 'code': 'bad_request'});
      return;
    }
    if (socket._closed) return;

    final old = _live[userId];
    final replaced = old != null && old != socket;
    if (replaced) {
      old._userId = null;
      _closeFromServer(old, CloseCodes.replaced, announce: false);
    }
    socket._userId = userId;
    _live[userId] = socket;
    socket
      .._push({'t': 'ok', 're': id, 'userId': userId})
      .._push({
        't': 'state',
        'now': _nowMs(),
        'userId': userId,
        'matches': [
          for (final other in _matchesOf(userId)) _view(userId, other),
        ],
        'incoming': [
          for (final entry in _requests.entries)
            if (entry.key.endsWith('>$userId'))
              {'from': entry.key.split('>').first, 'at': entry.value},
        ],
        'blocked': [
          for (final block in _blocks)
            if (block.startsWith('$userId>')) block.split('>').last,
        ],
        'recipients': _onlineMatches(userId),
      });
    for (final other in _matchesOf(userId)) {
      _live[other]?._push({
        't': 'presence',
        'userId': userId,
        'online': true,
        'sharing': false,
      });
      if (!replaced) _pushRecipients(other);
    }
  }

  void _loc(FakeRelaySocket socket, String me, Map<String, dynamic> json) {
    final sid = json['sid'];
    final seq = json['seq'];
    final box = json['box'];
    if (!socket._sharing || sid is! String || sid != socket._sid) {
      socket._push({'t': 'err', 'code': 'not_sharing'});
      return;
    }
    if (box is! String || seq is! int || seq < 1) {
      socket._push({'t': 'err', 'code': 'bad_request'});
      return;
    }
    if (box.length > 1024) {
      socket._push({'t': 'err', 'code': 'too_large'});
      return;
    }
    final now = _nowMs();
    final last = socket._lastLocAt;
    if (last != null && now - last < 2500) {
      socket._push({'t': 'err', 'code': 'rate'});
      return;
    }
    socket._lastLocAt = now;
    for (final other in _matchesOf(me)) {
      final to = _live[other];
      if (to == null) continue;
      forwarded.add((from: me, to: other));
      to._push({
        't': 'loc',
        'from': me,
        'sid': sid,
        'seq': seq,
        'box': box,
        'at': now,
      });
    }
  }

  // --- helpers --------------------------------------------------------------

  static Future<bool> _verify(String signPub, String sig, List<int> message) {
    try {
      return verifySignature(
        signPublic: unb64(signPub),
        message: message,
        signature: unb64(sig),
      );
    } on FormatException {
      return Future.value(false);
    }
  }

  String _newId() {
    var n = ++_idsMade;
    final chars = List.filled(8, userIdAlphabet[0]);
    for (var i = 7; i >= 0 && n > 0; i--) {
      chars[i] = userIdAlphabet[n % userIdAlphabet.length];
      n ~/= userIdAlphabet.length;
    }
    final body = chars.join();
    return '$body${UserId.checkCharacter(body)}';
  }

  static String _pair(String a, String b) =>
      a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

  List<String> _matchesOf(String userId) => [
    for (final key in _matches.keys)
      if (key.startsWith('$userId|'))
        key.substring(userId.length + 1)
      else if (key.endsWith('|$userId'))
        key.substring(0, key.length - userId.length - 1),
  ];

  int _matchCount(String userId) => _matchesOf(userId).length;

  int _onlineMatches(String userId) =>
      _matchesOf(userId).where(_live.containsKey).length;

  Map<String, Object?> _view(String viewer, String other) => {
    'userId': other,
    'signPub': _users[other]!.signPub,
    'encPub': _users[other]!.encPub,
    'since': _matches[_pair(viewer, other)],
    'online': _live.containsKey(other),
    'sharing': _live[other]?._sharing ?? false,
  };

  void _match(String a, String b) {
    _matches[_pair(a, b)] = _nowMs();
    for (final (x, y) in [(a, b), (b, a)]) {
      final socket = _live[x];
      if (socket == null) continue;
      socket._push({'t': 'matched', 'user': _view(x, y)});
      if (_live.containsKey(y)) _pushRecipients(x);
    }
  }

  void _unmatched(String actor, String other) {
    _live[actor]?._push({'t': 'unmatched', 'userId': other});
    _live[other]?._push({'t': 'unmatched', 'userId': actor});
    _pushRecipients(actor);
    _pushRecipients(other);
  }

  void _pushRecipients(String userId) => _live[userId]?._push({
    't': 'recipients',
    'online': _onlineMatches(userId),
  });

  void _pushPresence(
    String userId, {
    required bool online,
    required bool sharing,
  }) {
    for (final other in _matchesOf(userId)) {
      _live[other]?._push({
        't': 'presence',
        'userId': userId,
        'online': online,
        'sharing': sharing,
      });
    }
  }

  void _removeUser(String userId) {
    _users.remove(userId);
    _matches.removeWhere(
      (key, _) => key.startsWith('$userId|') || key.endsWith('|$userId'),
    );
    _requests.removeWhere(
      (key, _) => key.startsWith('$userId>') || key.endsWith('>$userId'),
    );
    _blocks.removeWhere(
      (key) => key.startsWith('$userId>') || key.endsWith('>$userId'),
    );
  }

  void _closeFromServer(
    FakeRelaySocket socket,
    int? code, {
    bool announce = true,
  }) {
    if (socket._closed) return;
    final userId = socket._userId;
    socket._end(code);
    _sockets.remove(socket);
    if (userId == null || _live[userId] != socket) return;
    _live.remove(userId);
    if (!announce) return;
    _pushPresence(userId, online: false, sharing: false);
    _matchesOf(userId).forEach(_pushRecipients);
  }
}

/// The client's end of a connection to a [FakeRelay].
class FakeRelaySocket implements RealtimeSocket {
  FakeRelaySocket._(this._relay, {required bool connected})
    : _connected = connected {
    if (!connected) {
      _closed = true;
      unawaited(_frames.close());
    }
  }

  final FakeRelay _relay;
  final bool _connected;
  final StreamController<String> _frames = StreamController<String>();

  String _nonce = '';
  int _openedAt = 0;
  String? _userId;
  bool _sharing = false;
  String? _sid;
  int? _lastLocAt;
  bool _closed = false;
  int? _closeCode;

  @override
  Future<void> get ready => _connected
      ? Future<void>.value()
      : Future<void>.error(StateError('no network'));

  @override
  Stream<String> get frames => _frames.stream;

  @override
  int? get closeCode => _closeCode;

  @override
  void send(String frame) {
    if (_closed) throw StateError('socket is closed');
    if (frame.contains('"t":"loc"')) _relay.locsHandedOver++;
    // Arrives "later", as over a network, but in order.
    scheduleMicrotask(() => unawaited(_relay._onFrame(this, frame)));
  }

  @override
  Future<void> close([int code = 1000]) async {
    _relay._closeFromServer(this, null);
  }

  void _push(Map<String, Object?> body) => _raw(jsonEncode({'v': 1, ...body}));

  void _raw(String text) {
    if (!_closed) _frames.add(text);
  }

  void _end(int? code) {
    _closed = true;
    _closeCode = code;
    unawaited(_frames.close());
  }
}
