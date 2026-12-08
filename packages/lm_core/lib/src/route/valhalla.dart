import 'dart:convert';

import 'package:lm_core/src/geo/geo.dart';
import 'package:lm_core/src/route/route.dart';

/// Translation between this app's route model and the Valhalla route API.
///
/// Field names and maneuver codes are taken from Valhalla's own reference
/// (valhalla.github.io/valhalla/api/route/api-reference/, read 2026-12-08).
/// Pure text in, values out: the HTTP call lives in the app library.
abstract final class Valhalla {
  /// The `costing` value for each mode.
  ///
  /// `motor_scooter` is used for motorcycles: Valhalla marks its
  /// `motorcycle` costing as beta (plan §10, to be settled by spike S3).
  static String costingOf(TravelMode mode) => switch (mode) {
    TravelMode.car => 'auto',
    TravelMode.motorcycle => 'motor_scooter',
    TravelMode.bicycle => 'bicycle',
    TravelMode.foot => 'pedestrian',
  };

  /// The JSON body of a route request.
  static String requestBody({
    required GeoPoint from,
    required GeoPoint to,
    required TravelMode mode,
    String language = 'en-US',
  }) => jsonEncode({
    'locations': [
      {'lat': from.lat, 'lon': from.lon},
      {'lat': to.lat, 'lon': to.lon},
    ],
    'costing': costingOf(mode),
    'units': 'kilometers',
    'language': language,
  });

  /// Maneuver `type` codes of the reference, in order from 0.
  static const List<ManeuverKind> _kinds = [
    ManeuverKind.other, // 0 kNone
    ManeuverKind.depart, // 1 kStart
    ManeuverKind.depart, // 2 kStartRight
    ManeuverKind.depart, // 3 kStartLeft
    ManeuverKind.arrive, // 4 kDestination
    ManeuverKind.arriveRight, // 5 kDestinationRight
    ManeuverKind.arriveLeft, // 6 kDestinationLeft
    ManeuverKind.nameChange, // 7 kBecomes
    ManeuverKind.continueStraight, // 8 kContinue
    ManeuverKind.slightRight, // 9 kSlightRight
    ManeuverKind.right, // 10 kRight
    ManeuverKind.sharpRight, // 11 kSharpRight
    ManeuverKind.uTurn, // 12 kUturnRight
    ManeuverKind.uTurn, // 13 kUturnLeft
    ManeuverKind.sharpLeft, // 14 kSharpLeft
    ManeuverKind.left, // 15 kLeft
    ManeuverKind.slightLeft, // 16 kSlightLeft
    ManeuverKind.rampStraight, // 17 kRampStraight
    ManeuverKind.rampRight, // 18 kRampRight
    ManeuverKind.rampLeft, // 19 kRampLeft
    ManeuverKind.exitRight, // 20 kExitRight
    ManeuverKind.exitLeft, // 21 kExitLeft
    ManeuverKind.keepStraight, // 22 kStayStraight
    ManeuverKind.keepRight, // 23 kStayRight
    ManeuverKind.keepLeft, // 24 kStayLeft
    ManeuverKind.merge, // 25 kMerge
    ManeuverKind.roundaboutEnter, // 26 kRoundaboutEnter
    ManeuverKind.roundaboutExit, // 27 kRoundaboutExit
    ManeuverKind.ferryEnter, // 28 kFerryEnter
    ManeuverKind.ferryExit, // 29 kFerryExit
    ManeuverKind.other, // 30 kTransit
    ManeuverKind.other, // 31 kTransitTransfer
    ManeuverKind.other, // 32 kTransitRemainOn
    ManeuverKind.other, // 33 kTransitConnectionStart
    ManeuverKind.other, // 34 kTransitConnectionTransfer
    ManeuverKind.other, // 35 kTransitConnectionDestination
    ManeuverKind.other, // 36 kPostTransitConnectionDestination
    ManeuverKind.mergeRight, // 37 kMergeRight
    ManeuverKind.mergeLeft, // 38 kMergeLeft
    ManeuverKind.other, // 39 kElevatorEnter
    ManeuverKind.other, // 40 kStepsEnter
    ManeuverKind.other, // 41 kEscalatorEnter
    ManeuverKind.other, // 42 kBuildingEnter
    ManeuverKind.other, // 43 kBuildingExit
  ];

  static ManeuverKind kindOf(Object? type) =>
      type is int && type >= 0 && type < _kinds.length
      ? _kinds[type]
      : ManeuverKind.other;

  /// Turns an HTTP answer into a result. Never throws: an answer that cannot
  /// be understood is [RouteFailure.unknown].
  static RouteResult parseResponse({
    required int statusCode,
    required String body,
    required TravelMode mode,
  }) {
    final Object? json;
    try {
      json = jsonDecode(body);
    } on FormatException {
      return RouteNotFound(_failureOfStatus(statusCode));
    }
    if (json is! Map<String, dynamic>) {
      return RouteNotFound(_failureOfStatus(statusCode));
    }
    if (statusCode != 200 || json['trip'] == null) {
      return RouteNotFound(_failureOf(statusCode, json['error_code']));
    }
    try {
      return RouteFound(_plan(json['trip'], mode));
    } on FormatException {
      return const RouteNotFound(RouteFailure.unknown);
    }
  }

  /// Internal error codes of the reference: 170/171 "no suitable edges near
  /// location", 154 "path distance exceeds the max distance limit", 442 "no
  /// path could be found for input".
  static RouteFailure _failureOf(int statusCode, Object? errorCode) {
    if (errorCode == 170 || errorCode == 171) {
      return RouteFailure.outsideCoverage;
    }
    if (errorCode == 442 || errorCode == 441) return RouteFailure.noRoute;
    if (errorCode == 154) return RouteFailure.noRoute;
    return _failureOfStatus(statusCode);
  }

  static RouteFailure _failureOfStatus(int statusCode) => switch (statusCode) {
    429 || 503 => RouteFailure.busy,
    504 => RouteFailure.timeout,
    _ => RouteFailure.unknown,
  };

  static RoutePlan _plan(Object? trip, TravelMode mode) {
    if (trip is! Map<String, dynamic>) throw const FormatException('trip');
    final legs = trip['legs'];
    if (legs is! List || legs.isEmpty) throw const FormatException('legs');
    final shape = <GeoPoint>[];
    final maneuvers = <Maneuver>[];
    for (final leg in legs) {
      if (leg is! Map<String, dynamic>) throw const FormatException('leg');
      final encoded = leg['shape'];
      if (encoded is! String) throw const FormatException('shape');
      final offset = shape.length;
      final points = decodePolyline(encoded);
      if (points.isEmpty) throw const FormatException('empty shape');
      shape.addAll(points);
      final list = leg['maneuvers'];
      if (list is! List) throw const FormatException('maneuvers');
      for (final item in list) {
        if (item is! Map<String, dynamic>) continue;
        maneuvers.add(_maneuver(item, offset, shape.length - 1));
      }
    }
    if (shape.length < 2) throw const FormatException('shape too short');
    final summary = trip['summary'];
    final length = summary is Map<String, dynamic> ? summary['length'] : null;
    final time = summary is Map<String, dynamic> ? summary['time'] : null;
    if (length is! num || time is! num) throw const FormatException('summary');
    return RoutePlan(
      mode: mode,
      shape: shape,
      maneuvers: maneuvers,
      lengthMeters: length * 1000,
      durationSeconds: time.toDouble(),
    );
  }

  static Maneuver _maneuver(Map<String, dynamic> json, int offset, int last) {
    final names = json['street_names'];
    final length = json['length'];
    final time = json['time'];
    final begin = json['begin_shape_index'];
    final end = json['end_shape_index'];
    final exit = json['roundabout_exit_count'];
    final text = json['instruction'];
    String? street;
    if (names is List) {
      final first = names.whereType<String>().where((n) => n.trim().isNotEmpty);
      if (first.isNotEmpty) street = first.first.trim();
    }
    return Maneuver(
      kind: kindOf(json['type']),
      streetName: street,
      roundaboutExit: exit is int && exit > 0 ? exit : null,
      lengthMeters: length is num ? length * 1000 : 0,
      durationSeconds: time is num ? time.toDouble() : 0,
      beginShapeIndex: ((begin is int ? begin : 0) + offset).clamp(0, last),
      endShapeIndex: ((end is int ? end : 0) + offset).clamp(0, last),
      engineText: text is String ? text : null,
    );
  }
}
