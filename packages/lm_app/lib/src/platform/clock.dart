/// The only way the app reads time. Everything above this layer takes a
/// [Clock], so every rule that depends on time can be tested without
/// waiting.
abstract interface class Clock {
  /// The device's wall clock. For display and for values written to disk.
  /// The user can change it, so it is never used to measure an interval.
  DateTime now();

  /// Milliseconds that only move forward. For intervals and ages.
  int monotonicMs();
}

/// The real clock.
class SystemClock implements Clock {
  SystemClock() : _watch = Stopwatch()..start();

  final Stopwatch _watch;

  @override
  DateTime now() => DateTime.now();

  @override
  int monotonicMs() => _watch.elapsedMilliseconds;
}
