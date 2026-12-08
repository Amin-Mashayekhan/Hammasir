import 'dart:math' as math;

import 'package:lm_core/src/geo/geo.dart';
import 'package:lm_core/src/route/route.dart';
import 'package:meta/meta.dart';

/// The numbers of turn-by-turn progress, named and in one place.
abstract final class NavRules {
  /// Closer than this to the end of the route counts as arrived.
  static const double arrivalRadiusMeters = 30;

  /// Further than this from the route line counts as off the route ...
  static const double offRouteMeters = 50;

  /// ... unless the position itself is less certain than that: the limit
  /// grows to this many times the reported accuracy.
  static const double offRouteAccuracyFactor = 2;

  /// A single stray position must not trigger a new route.
  static const int offRouteFixesNeeded = 3;

  /// How many segments behind the last known one are searched again, so a
  /// position that jitters backwards is still matched.
  static const int searchBackSegments = 5;

  /// An earlier segment must be closer by at least this much to win over
  /// the part ahead.
  static const double backwardBiasMeters = 5;

  /// How many segments ahead are searched. Bounds the work per position on
  /// a long route and stops a jump to a later part of a route that crosses
  /// or doubles back on itself.
  static const int searchAheadSegments = 400;
}

/// Where the traveller is on a route.
@immutable
class NavProgress {
  const NavProgress({
    required this.snapped,
    required this.segmentIndex,
    required this.deviationMeters,
    required this.travelledMeters,
    required this.remainingMeters,
    required this.remainingSeconds,
    required this.nextManeuverIndex,
    required this.distanceToNextManeuver,
    required this.arrived,
    required this.offRoute,
  });

  /// The position pulled onto the route line.
  final GeoPoint snapped;
  final int segmentIndex;

  /// How far the real position is from the route line.
  final double deviationMeters;
  final double travelledMeters;
  final double remainingMeters;
  final double remainingSeconds;

  /// Index into `RoutePlan.maneuvers` of the next thing to do; null when
  /// the route has no maneuver ahead.
  final int? nextManeuverIndex;
  final double distanceToNextManeuver;
  final bool arrived;

  /// True when this single position is outside the corridor. Use
  /// [OffRouteDetector] to decide on a new route.
  final bool offRoute;
}

/// Matches [position] to [plan].
///
/// [hintSegment] is the segment of the previous position; with it only a
/// window around it is searched. [accuracyMeters] is the device's own
/// estimate of its error.
NavProgress progressOn(
  RoutePlan plan,
  GeoPoint position, {
  int? hintSegment,
  double accuracyMeters = 0,
}) {
  final projection = _match(plan.shape, position, hintSegment);
  final i = projection.segmentIndex;
  final segmentLength = plan.cumulative[i + 1] - plan.cumulative[i];
  final travelled = plan.cumulative[i] + segmentLength * projection.fraction;
  final total = plan.cumulative.last;
  final remaining = math.max<double>(0, total - travelled);

  int? next;
  var toNext = remaining;
  for (var m = 0; m < plan.maneuvers.length; m++) {
    final at = plan.cumulative[plan.maneuvers[m].beginShapeIndex];
    // The maneuver at the very start (depart) is behind as soon as the
    // traveller has moved a little.
    if (at > travelled + 1) {
      next = m;
      toNext = at - travelled;
      break;
    }
  }

  final corridor = math.max(
    NavRules.offRouteMeters,
    accuracyMeters * NavRules.offRouteAccuracyFactor,
  );
  return NavProgress(
    snapped: projection.point,
    segmentIndex: i,
    deviationMeters: projection.distanceMeters,
    travelledMeters: travelled,
    remainingMeters: remaining,
    // The engine's own time, scaled by the share of the distance left.
    remainingSeconds: total == 0
        ? 0
        : plan.durationSeconds * (remaining / total),
    nextManeuverIndex: next,
    distanceToNextManeuver: toNext,
    arrived:
        remaining <= NavRules.arrivalRadiusMeters &&
        projection.distanceMeters <= corridor,
    offRoute: projection.distanceMeters > corridor,
  );
}

/// Without a hint the whole line is searched. With one, the part from the
/// hint onwards is preferred: an earlier segment wins only when it is
/// clearly closer, so a route that doubles back along the same street does
/// not throw the traveller back to the outbound part.
PolylineProjection _match(List<GeoPoint> shape, GeoPoint position, int? hint) {
  if (hint == null) return projectOnPolyline(shape, position);
  final lastSegment = math.max(0, shape.length - 2);
  final from = hint.clamp(0, lastSegment);
  final ahead = projectOnPolyline(
    shape,
    position,
    fromSegment: from,
    toSegment: math.min(lastSegment + 1, from + NavRules.searchAheadSegments),
  );
  if (from == 0) return ahead;
  final behind = projectOnPolyline(
    shape,
    position,
    fromSegment: math.max(0, from - NavRules.searchBackSegments),
    toSegment: from,
  );
  return behind.distanceMeters + NavRules.backwardBiasMeters <
          ahead.distanceMeters
      ? behind
      : ahead;
}

/// Decides when a new route is needed: only after several positions in a row
/// lie outside the corridor.
class OffRouteDetector {
  int _count = 0;

  /// Takes the next progress value; true when a new route should be asked
  /// for. After returning true it starts counting again.
  bool add(NavProgress progress) {
    if (!progress.offRoute || progress.arrived) {
      _count = 0;
      return false;
    }
    _count++;
    if (_count < NavRules.offRouteFixesNeeded) return false;
    _count = 0;
    return true;
  }

  void reset() => _count = 0;
}
