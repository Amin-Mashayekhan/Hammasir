import 'dart:async';

/// Runs asynchronous tasks one after another, in the order they were added.
///
/// The engines use it so that two steps that both wait for something (a
/// signature, an answer of the relay) can never interleave.
class SerialQueue {
  Future<void> _tail = Future<void>.value();

  /// Adds [task]. A task that throws does not stop the queue; the error
  /// goes to the zone's handler, so it is seen and not swallowed.
  Future<void> add(Future<void> Function() task) {
    final next = _tail.then((_) async {
      try {
        await task();
      } on Object catch (error, stack) {
        Zone.current.handleUncaughtError(error, stack);
      }
    });
    _tail = next;
    return next;
  }
}
