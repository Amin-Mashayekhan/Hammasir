import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_core/lm_core.dart';

import 'support/world.dart';

/// Encodes a line the way the routing engine does (6 decimal digits).
String encode6(List<GeoPoint> points) {
  final out = StringBuffer();
  var lastLat = 0;
  var lastLon = 0;
  void write(int delta) {
    var value = delta < 0 ? -2 * delta - 1 : 2 * delta;
    while (value >= 0x20) {
      out.writeCharCode((0x20 | (value % 0x20)) + 63);
      value ~/= 0x20;
    }
    out.writeCharCode(value + 63);
  }

  for (final point in points) {
    final lat = (point.lat * 1e6).round();
    final lon = (point.lon * 1e6).round();
    write(lat - lastLat);
    write(lon - lastLon);
    lastLat = lat;
    lastLon = lon;
  }
  return out.toString();
}

// North for ~100 m, east for ~199 m, north again for ~133 m.
const List<GeoPoint> shape = [
  GeoPoint(35.700900, 51.391200),
  GeoPoint(35.701800, 51.391200),
  GeoPoint(35.701800, 51.393400),
  GeoPoint(35.703000, 51.393400),
];

const Place destination = Place(
  name: 'Destination',
  point: GeoPoint(35.703000, 51.393400),
);

/// An answer in the shape the engine documents; written by hand.
String routeAnswer(List<GeoPoint> line) => jsonEncode({
  'trip': {
    'legs': [
      {
        'shape': encode6(line),
        'maneuvers': [
          {'type': 1, 'begin_shape_index': 0, 'end_shape_index': 1},
          {
            'type': 10,
            'instruction': 'Turn right.',
            'begin_shape_index': 1,
            'end_shape_index': 2,
          },
          {'type': 15, 'begin_shape_index': 2, 'end_shape_index': 3},
          {'type': 4, 'begin_shape_index': 3, 'end_shape_index': 3},
        ],
      },
    ],
    'summary': {'length': 0.432, 'time': 311},
  },
});

class Engine {
  final List<http.Request> requests = [];
  http.Response Function(http.Request request) answer = (_) =>
      http.Response(routeAnswer(shape), 200);

  late final MockClient client = MockClient((request) async {
    requests.add(request);
    return answer(request);
  });
}

void main() {
  test('no routing server set up: says so, asks nobody', () {
    inWorld((world) {
      final engine = Engine();
      final a = world.device(httpClient: engine.client);
      a
        ..fix(35.7009, 51.3912)
        ..run(a.core.route.routeTo(destination));

      // Without a lease the fix above went nowhere; the controller asked
      // the device for one and got none.
      expect(a.core.route.state.value.problem, RouteProblem.noPosition);

      a.fake.location.currentFix = const DeviceFix(
        point: GeoPoint(35.7009, 51.3912),
        accuracyMeters: 5,
        timeMs: 0,
      );
      a.run(a.core.route.retry());
      expect(a.core.route.state.value.phase, RoutePhase.failed);
      expect(a.core.route.state.value.problem, RouteProblem.noEngine);
      expect(engine.requests, isEmpty);
    });
  });

  test('a route is asked from the set server and shown', () {
    inWorld((world) {
      final engine = Engine();
      final a = world.device(httpClient: engine.client);
      a.fake.location.currentFix = const DeviceFix(
        point: GeoPoint(35.7009, 51.3912),
        accuracyMeters: 5,
        timeMs: 0,
      );
      a
        ..run(a.core.setRoutingUrl('https://routing.test/valhalla'))
        ..run(a.core.route.routeTo(destination));

      final state = a.core.route.state.value;
      expect(state.phase, RoutePhase.ready);
      expect(state.plan!.shape, shape);
      expect(state.plan!.maneuvers, hasLength(4));
      expect(state.destination, destination);

      final request = engine.requests.single;
      expect(request.method, 'POST');
      expect(request.url.toString(), 'https://routing.test/valhalla/route');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['costing'], 'auto');
      expect(body['locations'], [
        {'lat': 35.7009, 'lon': 51.3912},
        {'lat': 35.703, 'lon': 51.3934},
      ]);
      expect(request.headers['User-Agent'], AppConfig.userAgent);
    });
  });

  test('changing the travel mode asks again and is remembered', () {
    inWorld((world) {
      final engine = Engine();
      final a = world.device(httpClient: engine.client);
      a.fake.location.currentFix = const DeviceFix(
        point: GeoPoint(35.7009, 51.3912),
        accuracyMeters: 5,
        timeMs: 0,
      );
      a
        ..run(a.core.setRoutingUrl('https://routing.test/'))
        ..run(a.core.route.routeTo(destination))
        ..run(a.core.route.setMode(TravelMode.motorcycle));

      expect(engine.requests, hasLength(2));
      expect(
        (jsonDecode(engine.requests.last.body) as Map)['costing'],
        'motor_scooter',
      );
      expect(a.core.route.state.value.plan!.mode, TravelMode.motorcycle);

      a
        ..close()
        ..open();
      expect(a.core.route.state.value.mode, TravelMode.motorcycle);
    });
  });

  test('each failure of the engine is told apart', () {
    inWorld((world) {
      final engine = Engine();
      final a = world.device(httpClient: engine.client);
      a.fake.location.currentFix = const DeviceFix(
        point: GeoPoint(35.7009, 51.3912),
        accuracyMeters: 5,
        timeMs: 0,
      );
      a.run(a.core.setRoutingUrl('https://routing.test'));
      RouteProblem? problemWith(http.Response Function(http.Request) answer) {
        engine.answer = answer;
        a.run(a.core.route.routeTo(destination));
        return a.core.route.state.value.problem;
      }

      expect(
        problemWith((_) => http.Response('{"error_code":171}', 400)),
        RouteProblem.outsideCoverage,
      );
      expect(
        problemWith((_) => http.Response('{"error_code":442}', 400)),
        RouteProblem.noRoute,
      );
      expect(problemWith((_) => http.Response('', 429)), RouteProblem.busy);
      expect(
        problemWith((_) => throw http.ClientException('down')),
        RouteProblem.offline,
      );
      expect(
        problemWith((_) => http.Response('{"trip":{}}', 200)),
        RouteProblem.unknown,
      );
    });
  });

  test('no answer in twenty seconds is a timeout', () {
    inWorld((world) {
      final a = world.device(
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      a.fake.location.currentFix = const DeviceFix(
        point: GeoPoint(35.7009, 51.3912),
        accuracyMeters: 5,
        timeMs: 0,
      );
      a.run(a.core.setRoutingUrl('https://routing.test'));
      unawaited(a.core.route.routeTo(destination));
      world.elapse(const Duration(seconds: 19));
      expect(a.core.route.state.value.phase, RoutePhase.loading);
      world.elapse(const Duration(seconds: 2));
      expect(a.core.route.state.value.problem, RouteProblem.timeout);
    });
  });

  group('navigation', () {
    RoutePlan plan(World world, TestDevice a) {
      a.fake.location.currentFix = DeviceFix(
        point: shape.first,
        accuracyMeters: 5,
        timeMs: 0,
      );
      a
        ..run(a.core.setRoutingUrl('https://routing.test'))
        ..run(a.core.route.routeTo(destination));
      return a.core.route.state.value.plan!;
    }

    test('follows the traveller and arrives', () {
      inWorld((world) {
        final engine = Engine();
        final a = world.device(httpClient: engine.client);
        a.core.nav.start(plan(world, a), destination);
        expect(a.core.nav.isNavigating, isTrue);
        expect(a.fake.location.watches.single.effort, LocationEffort.high);

        a.fix(35.701300, 51.391200);
        var nav = a.core.nav.state.value;
        expect(nav.nextManeuver!.kind, ManeuverKind.right);
        expect(nav.progress!.distanceToNextManeuver, closeTo(56, 3));

        a.fix(35.701800, 51.392300);
        nav = a.core.nav.state.value;
        expect(nav.nextManeuver!.kind, ManeuverKind.left);

        a.fix(35.702900, 51.393400);
        nav = a.core.nav.state.value;
        expect(nav.arrived, isTrue);
        expect(a.core.nav.isNavigating, isFalse);
        expect(a.fake.location.isWatching, isFalse, reason: 'sensor let go');

        a.core.nav.stop();
        expect(a.core.nav.state.value.active, isFalse);
      });
    });

    test('three positions off the route ask for a new one, not more often', () {
      inWorld((world) {
        final engine = Engine();
        final a = world.device(httpClient: engine.client);
        a.core.nav.start(plan(world, a), destination);
        engine.requests.clear();
        const detour = [
          GeoPoint(35.702600, 51.392300),
          GeoPoint(35.703000, 51.393400),
        ];
        engine.answer = (_) => http.Response(routeAnswerOf(detour), 200);

        // About 90 m north of the east-going part.
        a
          ..fix(35.702600, 51.392300)
          ..fix(35.702600, 51.392300);
        expect(engine.requests, isEmpty);
        a.fix(35.702600, 51.392300);

        expect(engine.requests, hasLength(1));
        final nav = a.core.nav.state.value;
        expect(nav.plan!.shape, detour);
        expect(nav.rerouting, isFalse);
        expect(nav.progress!.offRoute, isFalse);

        // Off again straight away: the second request waits its turn.
        for (var i = 0; i < 6; i++) {
          a.fix(35.7040, 51.3900);
        }
        expect(engine.requests, hasLength(1));
        world.elapse(const Duration(seconds: 11));
        for (var i = 0; i < 3; i++) {
          a.fix(35.7040, 51.3900);
        }
        expect(engine.requests, hasLength(2));
      });
    });

    test('a failed new route keeps the old one and says so', () {
      inWorld((world) {
        final engine = Engine();
        final a = world.device(httpClient: engine.client);
        final first = plan(world, a);
        a.core.nav.start(first, destination);
        engine.answer = (_) => http.Response('', 503);
        for (var i = 0; i < 3; i++) {
          a.fix(35.702600, 51.392300);
        }

        final nav = a.core.nav.state.value;
        expect(nav.plan, same(first));
        expect(nav.rerouteFailed, isTrue);
        expect(nav.rerouting, isFalse);
      });
    });

    test('while navigating, positions are shared at the fast pace', () {
      inWorld((world) {
        final engine = Engine();
        final a = world.device(httpClient: engine.client);
        final b = world.device();
        world.match(a, b);
        final route = plan(world, a);
        a.fake.location.currentFix = null;
        a
          ..startSharing()
          ..fix(35.7009, 51.3912);
        expect(world.relay.locsFrom(a.id), hasLength(1));

        a.core.nav.start(route, destination);
        world.elapse(const Duration(seconds: 6));
        a.fix(35.70095, 51.3912);
        // Standing almost still, yet sent again after 5 s, not 10.
        expect(world.relay.locsFrom(a.id), hasLength(2));

        a.core.nav.stop();
        world.elapse(const Duration(seconds: 6));
        a.fix(35.7010, 51.3912);
        expect(world.relay.locsFrom(a.id), hasLength(2));
        world.elapse(const Duration(seconds: 5));
        a.fix(35.70105, 51.3912);
        expect(world.relay.locsFrom(a.id), hasLength(3));
      });
    });
  });
}

String routeAnswerOf(List<GeoPoint> line) => jsonEncode({
  'trip': {
    'legs': [
      {
        'shape': encode6(line),
        'maneuvers': [
          {'type': 1, 'begin_shape_index': 0, 'end_shape_index': 1},
          {'type': 4, 'begin_shape_index': 1, 'end_shape_index': 1},
        ],
      },
    ],
    'summary': {'length': 0.11, 'time': 80},
  },
});
