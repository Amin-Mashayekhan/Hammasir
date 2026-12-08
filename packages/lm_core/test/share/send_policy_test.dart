import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

void main() {
  // The reference table of the plan (§9, "battery and quota").
  group('decideSend, the plan table', () {
    final rows =
        <
          ({
            String name,
            bool navigating,
            bool stationary,
            double? speedKmh,
            int recipients,
            int? battery,
            bool send,
            int seconds,
            LocationEffort effort,
          })
        >[
          (
            name: 'navigating',
            navigating: true,
            stationary: false,
            speedKmh: 0,
            recipients: 1,
            battery: 80,
            send: true,
            seconds: 5,
            effort: LocationEffort.high,
          ),
          (
            name: 'faster than 10 km/h',
            navigating: false,
            stationary: false,
            speedKmh: 40,
            recipients: 2,
            battery: 80,
            send: true,
            seconds: 5,
            effort: LocationEffort.high,
          ),
          (
            name: 'exactly 10 km/h counts as slow',
            navigating: false,
            stationary: false,
            speedKmh: 10,
            recipients: 1,
            battery: 80,
            send: true,
            seconds: 10,
            effort: LocationEffort.high,
          ),
          (
            name: 'walking',
            navigating: false,
            stationary: false,
            speedKmh: 4,
            recipients: 1,
            battery: 80,
            send: true,
            seconds: 10,
            effort: LocationEffort.high,
          ),
          (
            name: 'speed unknown counts as slow',
            navigating: false,
            stationary: false,
            speedKmh: null,
            recipients: 1,
            battery: null,
            send: true,
            seconds: 10,
            effort: LocationEffort.high,
          ),
          (
            name: 'standing still',
            navigating: false,
            stationary: true,
            speedKmh: 0,
            recipients: 1,
            battery: 80,
            send: true,
            seconds: 60,
            effort: LocationEffort.high,
          ),
          (
            name: 'nobody is connected: do not send, cheap positioning',
            navigating: false,
            stationary: false,
            speedKmh: 40,
            recipients: 0,
            battery: 80,
            send: false,
            seconds: 5,
            effort: LocationEffort.low,
          ),
          (
            name: 'nobody is connected but navigating: still precise',
            navigating: true,
            stationary: false,
            speedKmh: 40,
            recipients: 0,
            battery: 80,
            send: false,
            seconds: 5,
            effort: LocationEffort.high,
          ),
          (
            name: 'battery at 15%: doubled',
            navigating: false,
            stationary: false,
            speedKmh: 40,
            recipients: 1,
            battery: 15,
            send: true,
            seconds: 10,
            effort: LocationEffort.high,
          ),
          (
            name: 'battery at 16%: not doubled',
            navigating: false,
            stationary: false,
            speedKmh: 40,
            recipients: 1,
            battery: 16,
            send: true,
            seconds: 5,
            effort: LocationEffort.high,
          ),
          (
            name: 'low battery, standing still',
            navigating: false,
            stationary: true,
            speedKmh: 0,
            recipients: 3,
            battery: 5,
            send: true,
            seconds: 120,
            effort: LocationEffort.high,
          ),
        ];

    for (final row in rows) {
      test(row.name, () {
        final decision = decideSend(
          navigating: row.navigating,
          stationary: row.stationary,
          onlineRecipients: row.recipients,
          speedMps: row.speedKmh == null ? null : row.speedKmh! / 3.6,
          batteryPercent: row.battery,
        );
        expect(decision.send, row.send);
        expect(decision.interval, Duration(seconds: row.seconds));
        expect(decision.effort, row.effort);
        expect(decision.lowBattery, row.battery != null && row.battery! <= 15);
      });
    }
  });

  group('StationaryTracker', () {
    const home = GeoPoint(35.7, 51.4);
    // About 11 m and 33 m north of home.
    const near = GeoPoint(35.7001, 51.4);
    const far = GeoPoint(35.7003, 51.4);

    test('is not stationary before two minutes of positions exist', () {
      final tracker = StationaryTracker();
      expect(tracker.add(home, 0), isFalse);
      expect(tracker.add(home, 60000), isFalse);
      expect(tracker.add(home, 119000), isFalse);
      expect(tracker.add(home, 120000), isTrue);
    });

    test('small jitter inside 20 m still counts as standing still', () {
      final tracker = StationaryTracker()
        ..add(home, 0)
        ..add(near, 60000);
      expect(tracker.add(home, 120000), isTrue);
    });

    test('moving more than 20 m ends it, and it takes two minutes again', () {
      final tracker = StationaryTracker()
        ..add(home, 0)
        ..add(home, 120000);
      expect(tracker.isStationary(120000), isTrue);
      expect(tracker.add(far, 130000), isFalse);
      // The far point leaves the two-minute window only after 250 s.
      expect(tracker.add(far, 200000), isFalse);
      expect(tracker.add(far, 250000), isTrue);
    });

    test('a clock that jumped back starts over', () {
      final tracker = StationaryTracker()
        ..add(home, 500000)
        ..add(home, 620000);
      expect(tracker.isStationary(620000), isTrue);
      expect(tracker.add(home, 1000), isFalse);
    });

    test('reset forgets everything', () {
      final tracker = StationaryTracker()
        ..add(home, 0)
        ..add(home, 120000)
        ..reset();
      expect(tracker.isStationary(120000), isFalse);
    });
  });
}
