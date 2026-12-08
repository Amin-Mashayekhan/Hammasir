import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

void main() {
  // North for ~100 m, east for ~199 m, north again for ~133 m.
  final plan = RoutePlan(
    mode: TravelMode.foot,
    shape: const [
      GeoPoint(35.700900, 51.391200),
      GeoPoint(35.701800, 51.391200),
      GeoPoint(35.701800, 51.393400),
      GeoPoint(35.703000, 51.393400),
    ],
    maneuvers: const [
      Maneuver(
        kind: ManeuverKind.depart,
        lengthMeters: 100,
        durationSeconds: 72,
        beginShapeIndex: 0,
        endShapeIndex: 1,
      ),
      Maneuver(
        kind: ManeuverKind.right,
        lengthMeters: 199,
        durationSeconds: 143,
        beginShapeIndex: 1,
        endShapeIndex: 2,
      ),
      Maneuver(
        kind: ManeuverKind.left,
        lengthMeters: 133,
        durationSeconds: 96,
        beginShapeIndex: 2,
        endShapeIndex: 3,
      ),
      Maneuver(
        kind: ManeuverKind.arrive,
        lengthMeters: 0,
        durationSeconds: 0,
        beginShapeIndex: 3,
        endShapeIndex: 3,
      ),
    ],
    lengthMeters: 432,
    durationSeconds: 311,
  );
  final total = plan.cumulative.last;

  test('at the start: the first turn is next, nothing travelled', () {
    final p = progressOn(plan, plan.origin);
    expect(p.travelledMeters, closeTo(0, 0.01));
    expect(p.remainingMeters, closeTo(total, 0.01));
    expect(p.remainingSeconds, closeTo(311, 0.01));
    expect(p.nextManeuverIndex, 1, reason: 'depart is already behind');
    expect(p.distanceToNextManeuver, closeTo(plan.cumulative[1], 0.01));
    expect(p.arrived, isFalse);
    expect(p.offRoute, isFalse);
  });

  test('half way along the second leg', () {
    final p = progressOn(plan, const GeoPoint(35.701800, 51.392300));
    expect(p.segmentIndex, 1);
    expect(p.nextManeuverIndex, 2);
    expect(
      p.distanceToNextManeuver,
      closeTo((plan.cumulative[2] - plan.cumulative[1]) / 2, 1),
    );
    expect(p.remainingSeconds, lessThan(311));
    expect(p.remainingSeconds, greaterThan(0));
  });

  test('a position beside the road is pulled onto it', () {
    // About 20 m north of the east-going leg.
    final p = progressOn(plan, const GeoPoint(35.701980, 51.392300));
    expect(p.snapped.lat, closeTo(35.7018, 1e-6));
    expect(p.deviationMeters, closeTo(20, 1));
    expect(p.offRoute, isFalse);
  });

  test('more than 50 m away is off the route', () {
    // About 67 m north of the east-going leg.
    final p = progressOn(plan, const GeoPoint(35.702400, 51.392300));
    expect(p.deviationMeters, greaterThan(50));
    expect(p.offRoute, isTrue);
    expect(p.arrived, isFalse);
  });

  test('a vague position widens the corridor', () {
    final p = progressOn(
      plan,
      const GeoPoint(35.702400, 51.392300),
      accuracyMeters: 40,
    );
    expect(p.offRoute, isFalse, reason: '67 m is inside 2 x 40 m');
  });

  test('within 30 m of the end is arrived; no maneuver is left', () {
    final p = progressOn(plan, const GeoPoint(35.702800, 51.393400));
    expect(p.remainingMeters, lessThan(30));
    expect(p.arrived, isTrue);
    expect(p.offRoute, isFalse);
    final atEnd = progressOn(plan, plan.destination);
    expect(atEnd.nextManeuverIndex, isNull);
    expect(atEnd.remainingMeters, closeTo(0, 0.01));
    expect(atEnd.remainingSeconds, closeTo(0, 0.01));
  });

  test('near the end in distance but far off the line is not arrived', () {
    // 200 m east of the destination.
    final p = progressOn(plan, const GeoPoint(35.703000, 51.395600));
    expect(p.remainingMeters, lessThan(30));
    expect(p.arrived, isFalse);
    expect(p.offRoute, isTrue);
  });

  test('the hint keeps the match on the part being travelled', () {
    // A route that comes back along the same street: out east, back west.
    final outAndBack = RoutePlan(
      mode: TravelMode.car,
      shape: const [
        GeoPoint(35.7, 51.40),
        GeoPoint(35.7, 51.41),
        GeoPoint(35.7, 51.40),
      ],
      maneuvers: const [],
      lengthMeters: 1808,
      durationSeconds: 200,
    );
    const position = GeoPoint(35.7, 51.405);
    final returning = progressOn(outAndBack, position, hintSegment: 1);
    expect(returning.segmentIndex, 1);
    final leaving = progressOn(outAndBack, position, hintSegment: 0);
    expect(leaving.segmentIndex, 0);
  });

  test('a position that jitters backwards over a corner is still matched', () {
    // Last known on the east-going leg, now clearly back on the first leg.
    final p = progressOn(
      plan,
      const GeoPoint(35.701300, 51.391200),
      hintSegment: 1,
    );
    expect(p.segmentIndex, 0);
    expect(p.deviationMeters, closeTo(0, 0.5));
  });

  group('OffRouteDetector', () {
    NavProgress at(GeoPoint point) => progressOn(plan, point);
    const on = GeoPoint(35.701800, 51.392300);
    const off = GeoPoint(35.702400, 51.392300);

    test('asks for a new route only after three positions in a row', () {
      final detector = OffRouteDetector();
      expect(detector.add(at(off)), isFalse);
      expect(detector.add(at(off)), isFalse);
      expect(detector.add(at(off)), isTrue);
      // Starts counting again, so the app does not ask on every position.
      expect(detector.add(at(off)), isFalse);
    });

    test('one position back on the route clears the count', () {
      final detector = OffRouteDetector();
      expect(detector.add(at(off)), isFalse);
      expect(detector.add(at(off)), isFalse);
      expect(detector.add(at(on)), isFalse);
      expect(detector.add(at(off)), isFalse);
      expect(detector.add(at(off)), isFalse);
      expect(detector.add(at(off)), isTrue);
    });

    test('reset clears the count', () {
      final detector = OffRouteDetector()
        ..add(at(off))
        ..add(at(off))
        ..reset();
      expect(detector.add(at(off)), isFalse);
    });
  });
}
