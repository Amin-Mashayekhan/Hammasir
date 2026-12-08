import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hammasir/platform/geolocator_location_source.dart';
import 'package:lm_app/lm_app.dart';

void main() {
  // 2026-12-08 12:00:00 UTC.
  const seconds = 1796731200;

  // The map that `geolocator_windows` 0.3.0 sends
  // (`LocationToEncodableMap` in `windows/geolocator_plugin.cpp`): the time
  // in seconds, and heading and speed always present, 0 when unknown.
  Map<String, Object> fromWindows({double heading = 0, double speed = 0}) => {
    'latitude': 35.7,
    'longitude': 51.4,
    'timestamp': seconds,
    'altitude': 0.0,
    'altitude_accuracy': 0.0,
    'accuracy': 25.0,
    'heading': heading,
    'speed': speed,
    'is_mocked': false,
  };

  test('a Windows position gets its real time back, and an unknown heading '
      'and speed stay unknown', () {
    final fix = fixFromPosition(
      Position.fromMap(fromWindows()),
      zeroMeansUnknown: true,
    );
    expect(fix.timeMs, seconds * 1000);
    expect(fix.headingDegrees, isNull);
    expect(fix.speedMps, isNull);
    expect(fix.accuracyMeters, 25);
    expect(fix.point.lat, 35.7);
  });

  test('a Windows position with a measured heading and speed keeps them', () {
    final fix = fixFromPosition(
      Position.fromMap(fromWindows(heading: 90, speed: 3.5)),
      zeroMeansUnknown: true,
    );
    expect(fix.headingDegrees, 90);
    expect(fix.speedMps, 3.5);
  });

  test('elsewhere a 0 is a measurement and a time in milliseconds is kept', () {
    final fix = fixFromPosition(
      Position.fromMap({
        ...fromWindows(),
        'timestamp': seconds * 1000,
        'has_heading': true,
        'has_speed': true,
      }),
      zeroMeansUnknown: false,
    );
    expect(fix.timeMs, seconds * 1000);
    expect(fix.headingDegrees, 0);
    expect(fix.speedMps, 0);
  });

  test('a position without an accuracy is taken as a rough one', () {
    final map = fromWindows()..remove('accuracy');
    final fix = fixFromPosition(Position.fromMap(map), zeroMeansUnknown: true);
    expect(fix.accuracyMeters, GeolocatorLocationSource.unknownAccuracyMeters);
  });

  group('on Windows', () {
    // In tests no plugin answers, so any call that reaches the system ends
    // as "unsupported"; "denied" means nothing was sent.
    TestWidgetsFlutterBinding.ensureInitialized();
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.windows);
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test(
      'looking does not reach the system until the user has asked',
      () async {
        final source = GeolocatorLocationSource();
        expect(await source.check(), LocationAccess.denied);
        expect(await source.current(), isNull);

        expect(await source.request(), LocationAccess.unsupported);
        expect(await source.check(), LocationAccess.unsupported);
      },
    );
  });

  test('elsewhere looking goes to the system at once', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(
      await GeolocatorLocationSource().check(),
      LocationAccess.unsupported,
    );
  });
}
