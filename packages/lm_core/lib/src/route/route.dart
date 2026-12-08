import 'package:lm_core/src/geo/geo.dart';
import 'package:meta/meta.dart';

/// How the user travels. A value of this enum, never a display string,
/// identifies the mode everywhere in the code.
enum TravelMode { car, motorcycle, bicycle, foot }

/// What the traveller has to do at one point of a route, independent of the
/// routing engine that produced it.
enum ManeuverKind {
  depart,
  arrive,
  arriveRight,
  arriveLeft,
  nameChange,
  continueStraight,
  slightRight,
  right,
  sharpRight,
  uTurn,
  sharpLeft,
  left,
  slightLeft,
  rampStraight,
  rampRight,
  rampLeft,
  exitRight,
  exitLeft,
  keepStraight,
  keepRight,
  keepLeft,
  merge,
  mergeRight,
  mergeLeft,
  roundaboutEnter,
  roundaboutExit,
  ferryEnter,
  ferryExit,

  /// Anything this app has no sentence for (transit, lifts, stairs ...).
  other,
}

@immutable
class Maneuver {
  const Maneuver({
    required this.kind,
    required this.lengthMeters,
    required this.durationSeconds,
    required this.beginShapeIndex,
    required this.endShapeIndex,
    this.streetName,
    this.roundaboutExit,
    this.engineText,
  });

  final ManeuverKind kind;

  /// The street the traveller is on after the maneuver; null when unnamed.
  final String? streetName;

  /// Which exit to take, counted from the entry; only for
  /// [ManeuverKind.roundaboutEnter].
  final int? roundaboutExit;

  /// Distance travelled from this maneuver to the next one.
  final double lengthMeters;
  final double durationSeconds;

  /// Index into [RoutePlan.shape] where the maneuver happens.
  final int beginShapeIndex;
  final int endShapeIndex;

  /// The engine's own sentence, in the language it was asked for. Shown when
  /// the app has no sentence of its own for the user's language.
  final String? engineText;
}

/// A computed route.
@immutable
class RoutePlan {
  RoutePlan({
    required this.mode,
    required this.shape,
    required this.maneuvers,
    required this.lengthMeters,
    required this.durationSeconds,
  }) : cumulative = cumulativeMeters(shape);

  final TravelMode mode;
  final List<GeoPoint> shape;
  final List<Maneuver> maneuvers;
  final double lengthMeters;
  final double durationSeconds;

  /// Distance along [shape] from its first point to each point.
  final List<double> cumulative;

  GeoPoint get origin => shape.first;
  GeoPoint get destination => shape.last;
}

/// Why no route came back. Each has its own message on screen.
enum RouteFailure {
  /// The device has no network (or the engine could not be reached).
  offline,

  /// The engine did not answer in time.
  timeout,

  /// The engine answers, but is overloaded or refused the request.
  busy,

  /// A point is too far from any road the engine knows, or outside its data.
  outsideCoverage,

  /// Both points are fine, but nothing connects them for this mode.
  noRoute,

  /// No routing engine is set up on this device.
  noEngine,

  /// The answer could not be understood.
  unknown,
}

/// Either a route or the reason there is none. Failures are values, so the
/// caller has to handle both.
@immutable
sealed class RouteResult {
  const RouteResult();
}

class RouteFound extends RouteResult {
  const RouteFound(this.plan);

  final RoutePlan plan;
}

class RouteNotFound extends RouteResult {
  const RouteNotFound(this.failure);

  final RouteFailure failure;
}
