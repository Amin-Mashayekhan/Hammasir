/// Opens the one long-lived connection to the relay.
abstract interface class RealtimeTransport {
  RealtimeSocket open(Uri uri);
}

/// One WebSocket. Text frames only.
abstract interface class RealtimeSocket {
  /// Completes when the connection is open; fails when it could not be
  /// opened.
  Future<void> get ready;

  /// Incoming text frames. Closes when the connection ends, for any reason.
  Stream<String> get frames;

  /// The close code the other side gave; null while open or when the
  /// connection simply dropped.
  int? get closeCode;

  void send(String frame);

  Future<void> close([int code = 1000]);
}
