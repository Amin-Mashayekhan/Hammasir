import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/location/location_hub.dart';
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/platform/location_source.dart';
import 'package:lm_app/src/route/route_engine.dart';
import 'package:lm_app/src/search/place_search.dart';
import 'package:lm_core/lm_core.dart';

enum RoutePhase { idle, loading, ready, failed }

/// Why there is no route on screen.
enum RouteProblem {
  /// The device's own position is not known, so there is no start.
  noPosition,
  offline,
  timeout,
  busy,
  outsideCoverage,
  noRoute,
  noEngine,
  unknown;

  static RouteProblem of(RouteFailure failure) => switch (failure) {
    RouteFailure.offline => offline,
    RouteFailure.timeout => timeout,
    RouteFailure.busy => busy,
    RouteFailure.outsideCoverage => outsideCoverage,
    RouteFailure.noRoute => noRoute,
    RouteFailure.noEngine => noEngine,
    RouteFailure.unknown => unknown,
  };
}

@immutable
class RouteState {
  const RouteState({
    required this.mode,
    this.phase = RoutePhase.idle,
    this.destination,
    this.plan,
    this.problem,
  });

  final TravelMode mode;
  final RoutePhase phase;
  final Place? destination;

  /// Set when [phase] is [RoutePhase.ready].
  final RoutePlan? plan;

  /// Set when [phase] is [RoutePhase.failed].
  final RouteProblem? problem;
}

/// Owns the route preview: destination, travel mode and the computed
/// route. The only writer of [state].
class RouteController {
  RouteController({
    required this._engine,
    required this._location,
    required TravelMode initialMode,
    required this._onModeChanged,
  }) : _state = ValueNotifier(RouteState(mode: initialMode));

  final RouteEngine _engine;
  final LocationHub _location;
  final void Function(TravelMode mode) _onModeChanged;
  final ValueNotifier<RouteState> _state;

  /// Grows with every new question; an answer to an older one is dropped.
  int _question = 0;

  ValueListenable<RouteState> get state => _state;

  /// Computes the route from the device's position to [destination].
  Future<void> routeTo(Place destination) => _compute(destination, _mode);

  /// Changes the travel mode and, when a destination is set, computes the
  /// route again.
  Future<void> setMode(TravelMode mode) {
    if (mode == _mode) return Future.value();
    _onModeChanged(mode);
    final destination = _state.value.destination;
    if (destination == null) {
      _state.value = RouteState(mode: mode);
      return Future.value();
    }
    return _compute(destination, mode);
  }

  /// Asks again after a failure.
  Future<void> retry() {
    final destination = _state.value.destination;
    return destination == null ? Future.value() : _compute(destination, _mode);
  }

  void clear() {
    _question++;
    _state.value = RouteState(mode: _mode);
  }

  void dispose() {
    _question++;
    _state.dispose();
  }

  TravelMode get _mode => _state.value.mode;

  Future<void> _compute(Place destination, TravelMode mode) async {
    final question = ++_question;
    _state.value = RouteState(
      mode: mode,
      phase: RoutePhase.loading,
      destination: destination,
    );
    final from = _location.state.value.fix ?? await _location.fresh();
    if (question != _question) return;
    if (from == null) {
      _state.value = RouteState(
        mode: mode,
        phase: RoutePhase.failed,
        destination: destination,
        problem: RouteProblem.noPosition,
      );
      return;
    }
    final result = await _engine.route(
      from: from.point,
      to: destination.point,
      mode: mode,
    );
    if (question != _question) return;
    _state.value = switch (result) {
      RouteFound(:final plan) => RouteState(
        mode: mode,
        phase: RoutePhase.ready,
        destination: destination,
        plan: plan,
      ),
      RouteNotFound(:final failure) => RouteState(
        mode: mode,
        phase: RoutePhase.failed,
        destination: destination,
        problem: RouteProblem.of(failure),
      ),
    };
  }
}

@immutable
class NavState {
  const NavState({
    this.plan,
    this.destination,
    this.progress,
    this.rerouting = false,
    this.rerouteFailed = false,
  });

  /// The route being followed; null when not navigating.
  final RoutePlan? plan;
  final Place? destination;

  /// Null until the first position after the start.
  final NavProgress? progress;

  /// A new route is being computed because the traveller left the old one.
  final bool rerouting;

  /// The last attempt at a new route failed; the old one is still shown.
  final bool rerouteFailed;

  bool get active => plan != null;
  bool get arrived => progress?.arrived ?? false;

  /// The maneuver to announce next, or null (before the first position, or
  /// when only the arrival is left).
  Maneuver? get nextManeuver {
    final index = progress?.nextManeuverIndex;
    final route = plan;
    return index == null || route == null ? null : route.maneuvers[index];
  }
}

/// The numbers of navigation that are not part of matching a position to
/// the route.
abstract final class NavPolicy {
  static const Duration sensorInterval = Duration(seconds: 2);

  /// Least time between two requests for a new route.
  static const Duration rerouteGap = Duration(seconds: 10);
}

/// Follows a route: matches each position to it, notices leaving it and
/// asks for a new one. The only writer of [state].
class NavController {
  NavController({
    required this._engine,
    required this._location,
    required this._clock,
    required this._onActiveChanged,
  });

  final RouteEngine _engine;
  final LocationHub _location;
  final Clock _clock;
  final void Function() _onActiveChanged;

  final ValueNotifier<NavState> _state = ValueNotifier(const NavState());
  final OffRouteDetector _offRoute = OffRouteDetector();
  StreamSubscription<DeviceFix>? _fixes;
  LocationLease? _lease;
  int? _reroutedAt;

  /// Grows on every start and stop; an answer that belongs to an older
  /// journey is dropped.
  int _journey = 0;

  ValueListenable<NavState> get state => _state;

  bool get isNavigating => _state.value.active && !_state.value.arrived;

  void start(RoutePlan plan, Place destination) {
    _end();
    _journey++;
    _offRoute.reset();
    _reroutedAt = null;
    _state.value = NavState(plan: plan, destination: destination);
    _lease = _location.acquire(
      const LocationDemand(
        effort: LocationEffort.high,
        interval: NavPolicy.sensorInterval,
      ),
    );
    _fixes = _location.fixes.listen(_onFix);
    final known = _location.state.value.fix;
    if (known != null) _onFix(known);
    _onActiveChanged();
  }

  void stop() {
    if (!_state.value.active) return;
    _end();
    _journey++;
    _state.value = const NavState();
    _onActiveChanged();
  }

  Future<void> dispose() async {
    _end();
    _journey++;
    _state.dispose();
  }

  void _end() {
    unawaited(_fixes?.cancel());
    _fixes = null;
    _lease?.release();
    _lease = null;
  }

  void _onFix(DeviceFix fix) {
    final now = _state.value;
    final plan = now.plan;
    if (plan == null || now.arrived) return;
    final progress = progressOn(
      plan,
      fix.point,
      hintSegment: now.progress?.segmentIndex,
      accuracyMeters: fix.accuracyMeters,
    );
    _state.value = NavState(
      plan: plan,
      destination: now.destination,
      progress: progress,
      rerouting: now.rerouting,
      rerouteFailed: now.rerouteFailed,
    );
    if (progress.arrived) {
      // The sensor is no longer needed at full effort; the map keeps its
      // own lease.
      _end();
      _onActiveChanged();
      return;
    }
    if (_offRoute.add(progress)) unawaited(_reroute(fix.point));
  }

  Future<void> _reroute(GeoPoint from) async {
    final now = _state.value;
    final plan = now.plan;
    if (plan == null || now.rerouting) return;
    final at = _clock.monotonicMs();
    final last = _reroutedAt;
    if (last != null && at - last < NavPolicy.rerouteGap.inMilliseconds) {
      return;
    }
    _reroutedAt = at;
    final journey = _journey;
    _state.value = NavState(
      plan: plan,
      destination: now.destination,
      progress: now.progress,
      rerouting: true,
    );
    final result = await _engine.route(
      from: from,
      to: plan.destination,
      mode: plan.mode,
    );
    if (journey != _journey) return;
    final after = _state.value;
    if (after.arrived) return;
    switch (result) {
      case RouteFound(plan: final fresh):
        _offRoute.reset();
        _state.value = NavState(plan: fresh, destination: after.destination);
        final known = _location.state.value.fix;
        if (known != null) _onFix(known);
      case RouteNotFound():
        _state.value = NavState(
          plan: after.plan,
          destination: after.destination,
          progress: after.progress,
          rerouteFailed: true,
        );
    }
  }
}
