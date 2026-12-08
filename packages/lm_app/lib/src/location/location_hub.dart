import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/platform/location_source.dart';
import 'package:lm_core/lm_core.dart';

/// What one part of the app needs from the position sensor.
@immutable
class LocationDemand {
  const LocationDemand({
    required this.effort,
    required this.interval,
    this.background,
  });

  final LocationEffort effort;
  final Duration interval;

  /// Set when positions are needed with the screen off.
  final BackgroundNotice? background;

  @override
  bool operator ==(Object other) =>
      other is LocationDemand &&
      other.effort == effort &&
      other.interval == interval &&
      other.background == background;

  @override
  int get hashCode => Object.hash(effort, interval, background);
}

@immutable
class LocationState {
  const LocationState({
    this.fix,
    this.receivedAtMs,
    this.access,
    this.failed = false,
  });

  /// The latest position; null until one arrived.
  final DeviceFix? fix;

  /// When [fix] arrived, on the monotonic clock.
  final int? receivedAtMs;

  /// The last known answer to "may the app read positions"; null until it
  /// was asked.
  final LocationAccess? access;

  /// The sensor reported an error since the last position.
  final bool failed;
}

/// A part of the app holding the sensor open. Release it when done.
class LocationLease {
  LocationLease._(this._hub, this._demand);

  final LocationHub _hub;
  LocationDemand _demand;
  bool _released = false;

  void update(LocationDemand demand) {
    if (_released || demand == _demand) return;
    _demand = demand;
    _hub._reconcile();
  }

  void release() {
    if (_released) return;
    _released = true;
    _hub._leases.remove(this);
    _hub._reconcile();
  }
}

/// The one reader of the device's position. Screens and engines ask it for
/// a lease; it keeps a single subscription that satisfies all of them and
/// closes it when the last lease is gone. The only writer of [state].
class LocationHub {
  LocationHub({required this._source, required this._clock});

  final LocationSource _source;
  final Clock _clock;
  final List<LocationLease> _leases = [];
  final ValueNotifier<LocationState> _state = ValueNotifier(
    const LocationState(),
  );
  final StreamController<DeviceFix> _fixes =
      StreamController<DeviceFix>.broadcast(sync: true);
  StreamSubscription<DeviceFix>? _subscription;
  LocationDemand? _active;
  bool _disposed = false;

  ValueListenable<LocationState> get state => _state;

  /// Every position as it arrives.
  Stream<DeviceFix> get fixes => _fixes.stream;

  /// Whether the sensor is being read right now.
  bool get isActive => _subscription != null;

  Future<LocationAccess> checkAccess() async =>
      _setAccess(await _source.check());

  /// Asks the user when the system still allows asking.
  Future<LocationAccess> requestAccess() async {
    final access = _setAccess(await _source.request());
    if (access == LocationAccess.granted) _reconcile();
    return access;
  }

  Future<void> openSettings() => _source.openSettings();

  /// Starts (or keeps) reading positions for the caller.
  LocationLease acquire(LocationDemand demand) {
    final lease = LocationLease._(this, demand);
    _leases.add(lease);
    _reconcile();
    return lease;
  }

  /// One position measured now, or null. Also becomes the latest fix.
  Future<DeviceFix?> fresh() async {
    try {
      final fix = await _source.current();
      if (fix != null) _onFix(fix);
      return fix;
    } on Object {
      return null;
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _leases.clear();
    await _subscription?.cancel();
    _subscription = null;
    await _fixes.close();
    _state.dispose();
  }

  LocationAccess _setAccess(LocationAccess access) {
    if (_disposed) return access;
    final now = _state.value;
    if (now.access != access) {
      _state.value = LocationState(
        fix: now.fix,
        receivedAtMs: now.receivedAtMs,
        access: access,
        failed: now.failed,
      );
    }
    return access;
  }

  /// The strongest of all demands: best effort, shortest interval, and the
  /// background notice if anyone needs one.
  LocationDemand? _wanted() {
    if (_leases.isEmpty) return null;
    var effort = LocationEffort.low;
    var interval = _leases.first._demand.interval;
    BackgroundNotice? background;
    for (final lease in _leases) {
      final demand = lease._demand;
      if (demand.effort == LocationEffort.high) effort = LocationEffort.high;
      if (demand.interval < interval) interval = demand.interval;
      background ??= demand.background;
    }
    return LocationDemand(
      effort: effort,
      interval: interval,
      background: background,
    );
  }

  void _reconcile() {
    if (_disposed) return;
    final wanted = _wanted();
    if (wanted == _active && (_subscription != null || wanted == null)) return;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _active = wanted;
    if (wanted == null) return;
    _subscription = _source
        .watch(
          effort: wanted.effort,
          interval: wanted.interval,
          background: wanted.background,
        )
        .listen(_onFix, onError: _onError);
  }

  void _onFix(DeviceFix fix) {
    if (_disposed || !fix.point.isValid) return;
    _state.value = LocationState(
      fix: fix,
      receivedAtMs: _clock.monotonicMs(),
      access: LocationAccess.granted,
    );
    _fixes.add(fix);
  }

  void _onError(Object error) {
    if (_disposed) return;
    final now = _state.value;
    _state.value = LocationState(
      fix: now.fix,
      receivedAtMs: now.receivedAtMs,
      access: now.access,
      failed: true,
    );
    // The stream is dead after an error on most platforms; the next change
    // of demand, or a granted permission, opens a new one.
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(checkAccess());
  }
}
