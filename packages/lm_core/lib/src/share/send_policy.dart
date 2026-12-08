import 'package:lm_core/src/geo/geo.dart';
import 'package:meta/meta.dart';

/// How precise a position the app asks the device for.
enum LocationEffort {
  /// GPS-grade; used while positions are being sent or the user navigates.
  high,

  /// Cheapest the device offers; used when nobody is there to receive.
  low,
}

/// The numbers of the sending rules, named and in one place.
///
/// Source: plan §9 "battery and quota". They exist for two budgets at once:
/// the phone's battery and the relay's free daily quota (each message costs
/// a twentieth of a request).
abstract final class SendRules {
  /// Above this speed the sender is taken to be in a vehicle.
  static const double fastSpeedMps = 10 / 3.6; // 10 km/h

  static const Duration fastInterval = Duration(seconds: 5);
  static const Duration slowInterval = Duration(seconds: 10);
  static const Duration stationaryInterval = Duration(seconds: 60);

  /// Moving less than this far ...
  static const double stationaryRadiusMeters = 20;

  /// ... for this long counts as standing still.
  static const Duration stationaryWindow = Duration(minutes: 2);

  /// At or below this battery level every interval is doubled.
  static const int lowBatteryPercent = 15;
  static const int lowBatteryFactor = 2;
}

/// What the sharing engine should do next.
@immutable
class SendDecision {
  const SendDecision({
    required this.send,
    required this.interval,
    required this.effort,
    required this.lowBattery,
  });

  /// False when no match is connected: sending to nobody burns battery and
  /// quota for nothing.
  final bool send;

  /// Least time between two positions.
  final Duration interval;

  final LocationEffort effort;

  /// True when the intervals were stretched because the battery is low; the
  /// screen tells the user once.
  final bool lowBattery;

  @override
  bool operator ==(Object other) =>
      other is SendDecision &&
      other.send == send &&
      other.interval == interval &&
      other.effort == effort &&
      other.lowBattery == lowBattery;

  @override
  int get hashCode => Object.hash(send, interval, effort, lowBattery);

  @override
  String toString() =>
      'SendDecision(send: $send, interval: $interval, effort: $effort, '
      'lowBattery: $lowBattery)';
}

/// Decides how often positions are sent. A pure function of its inputs.
///
/// [speedMps] and [batteryPercent] are null when the device does not report
/// them; an unknown speed counts as slow and an unknown battery as full.
SendDecision decideSend({
  required bool navigating,
  required bool stationary,
  required int onlineRecipients,
  double? speedMps,
  int? batteryPercent,
}) {
  final lowBattery =
      batteryPercent != null && batteryPercent <= SendRules.lowBatteryPercent;
  final factor = lowBattery ? SendRules.lowBatteryFactor : 1;

  final Duration base;
  if (navigating || (speedMps != null && speedMps > SendRules.fastSpeedMps)) {
    base = SendRules.fastInterval;
  } else if (stationary) {
    base = SendRules.stationaryInterval;
  } else {
    base = SendRules.slowInterval;
  }

  if (onlineRecipients <= 0) {
    return SendDecision(
      send: false,
      interval: base * factor,
      // Navigation still needs precise positions for itself.
      effort: navigating ? LocationEffort.high : LocationEffort.low,
      lowBattery: lowBattery,
    );
  }
  return SendDecision(
    send: true,
    interval: base * factor,
    effort: LocationEffort.high,
    lowBattery: lowBattery,
  );
}

/// Tells whether the device has stayed within a small circle for a while.
///
/// Holds the positions of the last [SendRules.stationaryWindow]. Time comes
/// in with every call; the tracker reads no clock.
class StationaryTracker {
  final List<({int atMs, GeoPoint point})> _window = [];

  /// Adds a position taken at [atMs] and returns whether the device now
  /// counts as standing still.
  bool add(GeoPoint point, int atMs) {
    // A clock that jumped backwards makes the old window meaningless.
    if (_window.isNotEmpty && atMs < _window.last.atMs) _window.clear();
    _window.add((atMs: atMs, point: point));
    final windowMs = SendRules.stationaryWindow.inMilliseconds;
    // Keep one sample at or before the start of the window, so that the
    // window is known to be fully covered.
    while (_window.length > 1 && _window[1].atMs <= atMs - windowMs) {
      _window.removeAt(0);
    }
    return isStationary(atMs);
  }

  /// Whether every position of the last two minutes lies within 20 m of the
  /// oldest of them. False until two minutes of positions exist.
  bool isStationary(int nowMs) {
    if (_window.isEmpty) return false;
    final oldest = _window.first;
    if (nowMs - oldest.atMs < SendRules.stationaryWindow.inMilliseconds) {
      return false;
    }
    for (final sample in _window) {
      if (distanceMeters(oldest.point, sample.point) >
          SendRules.stationaryRadiusMeters) {
        return false;
      }
    }
    return true;
  }

  void reset() => _window.clear();
}
