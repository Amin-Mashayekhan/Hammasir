import 'dart:convert';

import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

import '../support/polyline.dart';

/// The answers below are written by hand from the shape Valhalla documents
/// (valhalla.github.io/valhalla/api/route/api-reference/). They are NOT
/// recorded from a server: the public demo server could not be reached from
/// the development network. Until a real answer has been run through this
/// parser, treat it as verified against the documentation only.
void main() {
  const shape = [
    GeoPoint(35.700900, 51.391200),
    GeoPoint(35.701800, 51.391200),
    GeoPoint(35.701800, 51.393400),
    GeoPoint(35.703000, 51.393400),
  ];

  String answer({Object? summary, Object? maneuvers, Object? shapeText}) =>
      jsonEncode({
        'trip': {
          'locations': const <Object>[],
          'legs': [
            {
              'maneuvers':
                  maneuvers ??
                  [
                    {
                      'type': 1,
                      'instruction': 'Drive north on Kargar Street.',
                      'street_names': ['خیابان کارگر', 'Kargar Street'],
                      'length': 0.1,
                      'time': 14.2,
                      'begin_shape_index': 0,
                      'end_shape_index': 1,
                    },
                    {
                      'type': 10,
                      'instruction': 'Turn right onto Keshavarz Boulevard.',
                      'street_names': ['بلوار کشاورز'],
                      'length': 0.199,
                      'time': 31,
                      'begin_shape_index': 1,
                      'end_shape_index': 2,
                    },
                    {
                      'type': 26,
                      'instruction': 'Enter the roundabout and take exit 2.',
                      'roundabout_exit_count': 2,
                      'length': 0.133,
                      'time': 20,
                      'begin_shape_index': 2,
                      'end_shape_index': 3,
                    },
                    {
                      'type': 5,
                      'instruction': 'Your destination is on the right.',
                      'length': 0,
                      'time': 0,
                      'begin_shape_index': 3,
                      'end_shape_index': 3,
                    },
                  ],
              'summary': {'length': 0.432, 'time': 65.2},
              'shape': shapeText ?? encodePolyline6(shape),
            },
          ],
          'summary': summary ?? {'length': 0.432, 'time': 65.2},
          'status': 0,
          'status_message': 'Found route between points',
          'units': 'kilometers',
          'language': 'en-US',
        },
      });

  RouteResult parse(String body, {int status = 200}) => Valhalla.parseResponse(
    statusCode: status,
    body: body,
    mode: TravelMode.car,
  );

  test('a route answer becomes a plan', () {
    final result = parse(answer());
    expect(result, isA<RouteFound>());
    final plan = (result as RouteFound).plan;
    expect(plan.mode, TravelMode.car);
    expect(plan.shape, shape);
    expect(plan.lengthMeters, closeTo(432, 1e-9));
    expect(plan.durationSeconds, 65.2);
    expect(plan.maneuvers.map((m) => m.kind), [
      ManeuverKind.depart,
      ManeuverKind.right,
      ManeuverKind.roundaboutEnter,
      ManeuverKind.arriveRight,
    ]);
    expect(plan.maneuvers[0].streetName, 'خیابان کارگر');
    expect(plan.maneuvers[0].lengthMeters, closeTo(100, 1e-9));
    expect(
      plan.maneuvers[1].engineText,
      'Turn right onto Keshavarz Boulevard.',
    );
    expect(plan.maneuvers[1].beginShapeIndex, 1);
    expect(plan.maneuvers[2].roundaboutExit, 2);
    expect(plan.maneuvers[2].streetName, isNull);
    expect(plan.cumulative.last, closeTo(432, 8));
  });

  test('every documented maneuver code maps to a kind', () {
    const expected = {
      1: ManeuverKind.depart,
      4: ManeuverKind.arrive,
      6: ManeuverKind.arriveLeft,
      7: ManeuverKind.nameChange,
      8: ManeuverKind.continueStraight,
      9: ManeuverKind.slightRight,
      11: ManeuverKind.sharpRight,
      12: ManeuverKind.uTurn,
      13: ManeuverKind.uTurn,
      14: ManeuverKind.sharpLeft,
      15: ManeuverKind.left,
      16: ManeuverKind.slightLeft,
      17: ManeuverKind.rampStraight,
      18: ManeuverKind.rampRight,
      19: ManeuverKind.rampLeft,
      20: ManeuverKind.exitRight,
      21: ManeuverKind.exitLeft,
      22: ManeuverKind.keepStraight,
      23: ManeuverKind.keepRight,
      24: ManeuverKind.keepLeft,
      25: ManeuverKind.merge,
      27: ManeuverKind.roundaboutExit,
      28: ManeuverKind.ferryEnter,
      29: ManeuverKind.ferryExit,
      30: ManeuverKind.other,
      37: ManeuverKind.mergeRight,
      38: ManeuverKind.mergeLeft,
      43: ManeuverKind.other,
    };
    expected.forEach((code, kind) {
      expect(Valhalla.kindOf(code), kind, reason: 'code $code');
    });
    expect(Valhalla.kindOf(44), ManeuverKind.other);
    expect(Valhalla.kindOf(-1), ManeuverKind.other);
    expect(Valhalla.kindOf('10'), ManeuverKind.other);
    expect(Valhalla.kindOf(null), ManeuverKind.other);
  });

  test('error answers map to the failure the user is told about', () {
    String error(int code) => jsonEncode({
      'error_code': code,
      'error': 'text',
      'status_code': 400,
      'status': 'Bad Request',
    });
    RouteFailure failure(String body, int status) =>
        (parse(body, status: status) as RouteNotFound).failure;

    expect(failure(error(171), 400), RouteFailure.outsideCoverage);
    expect(failure(error(170), 400), RouteFailure.outsideCoverage);
    expect(failure(error(442), 400), RouteFailure.noRoute);
    expect(failure(error(154), 400), RouteFailure.noRoute);
    expect(failure(error(999), 400), RouteFailure.unknown);
    expect(failure('Too Many Requests', 429), RouteFailure.busy);
    expect(failure('<html>bad gateway</html>', 503), RouteFailure.busy);
    expect(failure('', 504), RouteFailure.timeout);
    expect(failure('', 500), RouteFailure.unknown);
    expect(failure('[]', 200), RouteFailure.unknown);
    expect(failure('{}', 200), RouteFailure.unknown);
  });

  test('a broken success answer is "unknown", never an exception', () {
    RouteFailure failure(String body) => (parse(body) as RouteNotFound).failure;
    expect(failure(answer(summary: 'none')), RouteFailure.unknown);
    expect(failure(answer(shapeText: 7)), RouteFailure.unknown);
    expect(failure(answer(shapeText: '')), RouteFailure.unknown);
    expect(failure(answer(shapeText: '\u0001')), RouteFailure.unknown);
    expect(failure(answer(maneuvers: 'none')), RouteFailure.unknown);
    expect(failure('{"trip":{"legs":[]}}'), RouteFailure.unknown);
    expect(failure('{"trip":7}'), RouteFailure.unknown);
  });

  test('maneuver fields that are missing or odd fall back safely', () {
    final plan = (parse(
      answer(
        maneuvers: [
          {'type': 99, 'street_names': <Object>[], 'length': 'x'},
          'nonsense',
          {
            'type': 15,
            'street_names': ['  ', 7, 'خیابان فاطمی'],
            'begin_shape_index': 500,
            'roundabout_exit_count': 0,
          },
        ],
      ),
    ) as RouteFound).plan;
    expect(plan.maneuvers, hasLength(2));
    expect(plan.maneuvers[0].kind, ManeuverKind.other);
    expect(plan.maneuvers[0].lengthMeters, 0);
    expect(plan.maneuvers[1].streetName, 'خیابان فاطمی');
    expect(plan.maneuvers[1].beginShapeIndex, shape.length - 1);
    expect(plan.maneuvers[1].roundaboutExit, isNull);
  });

  test('the request names the costing of each mode', () {
    Map<String, dynamic> body(TravelMode mode) => jsonDecode(
      Valhalla.requestBody(from: shape.first, to: shape.last, mode: mode),
    ) as Map<String, dynamic>;
    expect(body(TravelMode.car)['costing'], 'auto');
    expect(body(TravelMode.motorcycle)['costing'], 'motor_scooter');
    expect(body(TravelMode.bicycle)['costing'], 'bicycle');
    expect(body(TravelMode.foot)['costing'], 'pedestrian');
    expect(body(TravelMode.car)['units'], 'kilometers');
    expect(body(TravelMode.car)['locations'], [
      {'lat': 35.7009, 'lon': 51.3912},
      {'lat': 35.703, 'lon': 51.3934},
    ]);
  });
}
