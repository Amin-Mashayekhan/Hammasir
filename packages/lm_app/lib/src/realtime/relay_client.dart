import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/platform/realtime_transport.dart';
import 'package:lm_core/lm_core.dart';

/// Where the connection to the relay stands.
enum RelayPhase {
  /// Not connected and not trying; [RelayStatus.halt] says why.
  stopped,
  connecting,
  handshaking,

  /// Authenticated and the first snapshot has arrived.
  online,

  /// Lost; a new attempt is scheduled.
  waiting,
}

/// Why the client is not trying to connect.
enum RelayHalt {
  none,

  /// [RelayClient.start] has not been called (or `stop` was).
  notStarted,

  /// No relay address is set up on this device.
  noEndpoint,

  /// The relay no longer speaks this app's protocol version.
  updateRequired,

  /// The relay does not know this account (deleted, or the relay's data
  /// was reset).
  authFailed,

  /// The same account connected from somewhere else.
  replaced,
}

@immutable
class RelayStatus {
  const RelayStatus({
    required this.phase,
    this.halt = RelayHalt.none,
    this.attempt = 0,
    this.appMin,
    this.appLatest,
    this.appUrl,
  });

  final RelayPhase phase;
  final RelayHalt halt;

  /// How many attempts in a row have failed.
  final int attempt;

  /// What the relay says about app versions; null until it said so.
  final String? appMin;
  final String? appLatest;
  final String? appUrl;

  bool get isOnline => phase == RelayPhase.online;

  @override
  bool operator ==(Object other) =>
      other is RelayStatus &&
      other.phase == phase &&
      other.halt == halt &&
      other.attempt == attempt &&
      other.appMin == appMin &&
      other.appLatest == appLatest &&
      other.appUrl == appUrl;

  @override
  int get hashCode =>
      Object.hash(phase, halt, attempt, appMin, appLatest, appUrl);

  @override
  String toString() => 'RelayStatus($phase, $halt, attempt $attempt)';
}

/// A request to the relay did not succeed. [code] is the relay's own error
/// code, or one of [offline] and [timeout].
class RelayException implements Exception {
  const RelayException(this.code);

  static const String offline = 'offline';
  static const String timeout = 'timeout';

  final String code;

  @override
  String toString() => 'RelayException($code)';
}

/// Proves to the relay who this device is.
abstract interface class RelayAuthenticator {
  /// The `register` or `auth` frame answering the relay's [nonce].
  Future<String> handshakeFrame({required int id, required String nonce});

  /// The relay accepted the handshake for [userId].
  void onAuthenticated(String userId);
}

/// The numbers of the connection, named and in one place.
abstract final class RelayRules {
  static const Duration requestTimeout = Duration(seconds: 15);
  static const Duration handshakeTimeout = Duration(seconds: 20);
  static const Duration maxBackoff = Duration(seconds: 60);

  /// Attempts wait 1, 2, 4 ... seconds, each spread by this share either
  /// way so that many devices do not come back in the same instant.
  static const double backoffSpread = 0.2;

  static const Duration keepAliveTick = Duration(seconds: 15);

  /// Silence after which the client asks "are you there".
  static const Duration pingAfter = Duration(seconds: 30);

  /// Silence after which the connection is taken to be dead.
  static const Duration deadAfter = Duration(seconds: 75);

  static const Duration pingTimeout = Duration(seconds: 10);
}

/// The one connection to the relay: connects, proves identity, reconnects,
/// matches replies to requests. The only writer of [status].
class RelayClient {
  RelayClient({
    required this._transport,
    required this._clock,
    required this._authenticator,
    required this._jitter,
    required this._endpoint,
  });

  final RealtimeTransport _transport;
  final Clock _clock;
  final RelayAuthenticator _authenticator;
  final double Function() _jitter;
  final Uri? Function() _endpoint;

  final ValueNotifier<RelayStatus> _status = ValueNotifier(
    const RelayStatus(phase: RelayPhase.stopped, halt: RelayHalt.notStarted),
  );
  final StreamController<ServerMessage> _messages =
      StreamController<ServerMessage>.broadcast(sync: true);

  RealtimeSocket? _socket;
  StreamSubscription<String>? _frames;
  Timer? _retryTimer;
  Timer? _handshakeTimer;
  Timer? _keepAlive;

  /// Grows with every connection attempt; anything that belongs to an older
  /// attempt is ignored.
  int _connection = 0;
  bool _wanted = false;
  bool _authenticated = false;
  bool _disposed = false;
  int _attempt = 0;
  int _nextId = 1;
  int? _handshakeId;
  int _lastFrameAt = 0;
  int? _serverAtSync;
  int _monotonicAtSync = 0;
  Completer<void>? _pong;
  final Map<int, Completer<OkMessage>> _pending = {};
  final Map<int, Timer> _pendingTimers = {};

  ValueListenable<RelayStatus> get status => _status;

  /// Everything the relay pushes once the connection is [RelayPhase.online],
  /// starting with the `state` snapshot of each connection. Delivered
  /// synchronously, in order.
  Stream<ServerMessage> get messages => _messages.stream;

  bool get isOnline => _status.value.isOnline;

  /// The relay's clock as best known: its last reported time plus the time
  /// that has passed on this device's monotonic clock. Before the first
  /// connection it is the device's own clock.
  int serverNowMs() {
    final synced = _serverAtSync;
    if (synced == null) return _clock.now().millisecondsSinceEpoch;
    return synced + (_clock.monotonicMs() - _monotonicAtSync);
  }

  /// Connect and stay connected.
  void start() {
    if (_disposed) return;
    _wanted = true;
    final phase = _status.value.phase;
    if (phase == RelayPhase.stopped || phase == RelayPhase.waiting) {
      _attempt = 0;
      _connect();
    }
  }

  /// Disconnect and stay disconnected.
  void stop() {
    _wanted = false;
    _dropConnection();
    _setStatus(RelayPhase.stopped, halt: RelayHalt.notStarted);
  }

  /// Drop the current connection, if any, and connect afresh. For "use this
  /// device" after [RelayHalt.replaced], after a change of address, and to
  /// make the relay forget this connection's state.
  void restart() {
    if (_disposed) return;
    _wanted = true;
    _attempt = 0;
    _dropConnection();
    _connect();
  }

  /// Sends a request and waits for the relay's answer. [build] gets the id
  /// the frame must carry. Throws [RelayException].
  Future<OkMessage> request(
    String Function(int id) build, {
    Duration timeout = RelayRules.requestTimeout,
  }) async {
    final socket = _socket;
    if (!isOnline || socket == null) {
      throw const RelayException(RelayException.offline);
    }
    final id = _nextId++;
    final completer = Completer<OkMessage>();
    _pending[id] = completer;
    _pendingTimers[id] = Timer(
      timeout,
      () => _fail(id, RelayException.timeout),
    );
    try {
      socket.send(build(id));
    } on Object {
      _fail(id, RelayException.offline);
    }
    return await completer.future;
  }

  /// Sends a frame that expects no answer (`loc`). False when it could not
  /// be handed to the connection; nothing is queued for later.
  bool sendNow(String frame) {
    final socket = _socket;
    if (!isOnline || socket == null) return false;
    try {
      socket.send(frame);
      return true;
    } on Object {
      return false;
    }
  }

  /// Time for one message to go to the relay and back; null when it did
  /// not come back.
  Future<Duration?> ping() async {
    final socket = _socket;
    if (!isOnline || socket == null) return null;
    final started = _clock.monotonicMs();
    final pong = _pong ??= Completer<void>();
    try {
      socket.send('ping');
      await pong.future.timeout(RelayRules.pingTimeout);
    } on Object {
      return null;
    }
    return Duration(milliseconds: _clock.monotonicMs() - started);
  }

  Future<void> dispose() async {
    _disposed = true;
    _wanted = false;
    _dropConnection();
    await _messages.close();
    _status.dispose();
  }

  // --- connection ---------------------------------------------------------

  void _connect() {
    _retryTimer?.cancel();
    final uri = _endpoint();
    if (uri == null) {
      _setStatus(RelayPhase.stopped, halt: RelayHalt.noEndpoint);
      return;
    }
    final connection = ++_connection;
    _authenticated = false;
    _handshakeId = null;
    _setStatus(RelayPhase.connecting);
    final RealtimeSocket socket;
    try {
      socket = _transport.open(uri);
    } on Object {
      _onClosed(connection, null);
      return;
    }
    _socket = socket;
    _lastFrameAt = _clock.monotonicMs();
    _frames = socket.frames.listen(
      (frame) => _onFrame(connection, frame),
      onError: (Object _) => _onClosed(connection, socket.closeCode),
      onDone: () => _onClosed(connection, socket.closeCode),
    );
    unawaited(
      socket.ready.then<void>(
        (_) {},
        onError: (Object _) => _onClosed(connection, socket.closeCode),
      ),
    );
    _handshakeTimer = Timer(RelayRules.handshakeTimeout, () {
      if (connection == _connection && !isOnline) _onClosed(connection, null);
    });
  }

  /// Ends the current connection without scheduling a new one.
  void _dropConnection() {
    _connection++;
    _retryTimer?.cancel();
    _handshakeTimer?.cancel();
    _keepAlive?.cancel();
    unawaited(_frames?.cancel());
    _frames = null;
    final socket = _socket;
    _socket = null;
    if (socket != null) unawaited(_closeQuietly(socket));
    _authenticated = false;
    _pong = null;
    _failAll();
  }

  static Future<void> _closeQuietly(RealtimeSocket socket) async {
    try {
      await socket.close();
    } on Object {
      // Already gone; that is what was wanted.
    }
  }

  void _onClosed(int connection, int? code) {
    if (connection != _connection || _disposed) return;
    _dropConnection();
    if (!_wanted) {
      _setStatus(RelayPhase.stopped, halt: RelayHalt.notStarted);
      return;
    }
    switch (code) {
      case CloseCodes.versionUnsupported:
        _setStatus(RelayPhase.stopped, halt: RelayHalt.updateRequired);
      case CloseCodes.authFailed:
        _setStatus(RelayPhase.stopped, halt: RelayHalt.authFailed);
      case CloseCodes.replaced:
        _setStatus(RelayPhase.stopped, halt: RelayHalt.replaced);
      default:
        _scheduleRetry();
    }
  }

  void _scheduleRetry() {
    final seconds = math.min(
      RelayRules.maxBackoff.inSeconds,
      1 << math.min(_attempt, 6),
    );
    _attempt++;
    final spread =
        1 - RelayRules.backoffSpread + 2 * RelayRules.backoffSpread * _jitter();
    _setStatus(RelayPhase.waiting);
    _retryTimer = Timer(
      Duration(milliseconds: (seconds * 1000 * spread).round()),
      _connect,
    );
  }

  // --- frames -------------------------------------------------------------

  void _onFrame(int connection, String text) {
    if (connection != _connection) return;
    _lastFrameAt = _clock.monotonicMs();
    if (text == 'pong') {
      _pong?.complete();
      _pong = null;
      return;
    }
    final message = ServerMessage.parse(text);
    switch (message) {
      case HelloMessage():
        unawaited(_onHello(connection, message));
      case OkMessage(:final re) when re == _handshakeId:
        final userId = message.fields['userId'];
        if (userId is String) {
          _authenticated = true;
          _authenticator.onAuthenticated(userId);
        }
      case OkMessage(:final re):
        _pendingTimers.remove(re)?.cancel();
        _pending.remove(re)?.complete(message);
      case ErrMessage(:final re?) when re == _handshakeId:
        // The relay closes the connection next; the close code says why.
        break;
      case ErrMessage(:final re?):
        _fail(re, message.code);
      case StateMessage():
        if (!_authenticated) return;
        _syncClock(message.now);
        _handshakeTimer?.cancel();
        _attempt = 0;
        _startKeepAlive(connection);
        _setStatus(RelayPhase.online);
        _messages.add(message);
      case UnknownMessage():
        // A newer relay may send types this version does not know.
        break;
      default:
        if (isOnline) _messages.add(message);
    }
  }

  Future<void> _onHello(int connection, HelloMessage hello) async {
    _syncClock(hello.now);
    if (protocolVersion < hello.protoMin || protocolVersion > hello.protoMax) {
      _dropConnection();
      _setStatus(
        RelayPhase.stopped,
        halt: RelayHalt.updateRequired,
        hello: hello,
      );
      return;
    }
    _setStatus(RelayPhase.handshaking, hello: hello);
    final id = _nextId++;
    _handshakeId = id;
    final String frame;
    try {
      frame = await _authenticator.handshakeFrame(id: id, nonce: hello.nonce);
    } on Object {
      _onClosed(connection, null);
      return;
    }
    if (connection != _connection) return;
    try {
      _socket?.send(frame);
    } on Object {
      _onClosed(connection, null);
    }
  }

  void _syncClock(int serverNow) {
    _serverAtSync = serverNow;
    _monotonicAtSync = _clock.monotonicMs();
  }

  void _startKeepAlive(int connection) {
    _keepAlive?.cancel();
    _keepAlive = Timer.periodic(RelayRules.keepAliveTick, (_) {
      if (connection != _connection) return;
      final silence = _clock.monotonicMs() - _lastFrameAt;
      if (silence >= RelayRules.deadAfter.inMilliseconds) {
        _onClosed(connection, null);
      } else if (silence >= RelayRules.pingAfter.inMilliseconds) {
        try {
          _socket?.send('ping');
        } on Object {
          _onClosed(connection, null);
        }
      }
    });
  }

  // --- requests -----------------------------------------------------------

  void _fail(int id, String code) {
    _pendingTimers.remove(id)?.cancel();
    _pending.remove(id)?.completeError(RelayException(code));
  }

  void _failAll() {
    for (final id in _pending.keys.toList()) {
      _fail(id, RelayException.offline);
    }
  }

  void _setStatus(
    RelayPhase phase, {
    RelayHalt halt = RelayHalt.none,
    HelloMessage? hello,
  }) {
    if (_disposed) return;
    final old = _status.value;
    _status.value = RelayStatus(
      phase: phase,
      halt: halt,
      attempt: _attempt,
      appMin: hello?.appMin ?? old.appMin,
      appLatest: hello?.appLatest ?? old.appLatest,
      appUrl: hello?.appUrl ?? old.appUrl,
    );
  }
}
