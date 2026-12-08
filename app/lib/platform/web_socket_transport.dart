import 'dart:async';

import 'package:lm_app/lm_app.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// The relay connection over a real WebSocket, on every platform.
class WebSocketTransport implements RealtimeTransport {
  const WebSocketTransport();

  @override
  RealtimeSocket open(Uri uri) => _Socket(WebSocketChannel.connect(uri));
}

class _Socket implements RealtimeSocket {
  _Socket(this._channel);

  /// How long a polite close may take before it is given up on.
  static const Duration _closeTimeout = Duration(seconds: 3);

  final WebSocketChannel _channel;
  bool _closed = false;

  @override
  Future<void> get ready => _channel.ready;

  /// Text frames only; the protocol has no binary frames.
  @override
  late final Stream<String> frames = _channel.stream
      .where((frame) => frame is String)
      .cast<String>();

  @override
  int? get closeCode => _channel.closeCode;

  @override
  void send(String frame) {
    if (_closed) return;
    _channel.sink.add(frame);
  }

  @override
  Future<void> close([int code = 1000]) async {
    if (_closed) return;
    _closed = true;
    try {
      await _channel.sink.close(code).timeout(_closeTimeout);
    } on TimeoutException {
      // The other side is gone; there is nobody left to say goodbye to.
    } on WebSocketChannelException {
      // It never opened.
    }
  }
}
