import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hammasir/map/map_start_watch.dart';

void main() {
  // The label below is the one `maplibre_native` 0.4.1 gives its report when
  // it cannot create a map (`MapLibreMapStateNative._create`); it was seen on
  // a Windows computer without a Vulkan driver on 2026-12-08.
  FlutterErrorDetails report({String? library, String? context}) =>
      FlutterErrorDetails(
        exception: Exception('the Vulkan loader is not available'),
        library: library,
        context: context == null ? null : ErrorDescription(context),
      );

  test('the map package reporting that it could not create a map is a '
      'failed start', () {
    expect(
      isMapStartFailure(
        report(library: 'maplibre_native', context: 'while creating the map'),
      ),
      isTrue,
    );
  });

  test('other reports are not', () {
    expect(
      isMapStartFailure(
        report(library: 'maplibre_native', context: 'while loading a tile'),
      ),
      isFalse,
    );
    expect(
      isMapStartFailure(
        report(library: 'widgets library', context: 'while creating the map'),
      ),
      isFalse,
    );
    expect(isMapStartFailure(report()), isFalse);
  });

  group('MapStartWatch', watchTests);
}

void watchTests() {
  final failure = FlutterErrorDetails(
    exception: Exception('the Vulkan loader is not available'),
    library: 'maplibre_native',
    context: ErrorDescription('while creating the map'),
  );
  final other = FlutterErrorDetails(
    exception: Exception('a tile did not arrive'),
    library: 'maplibre_native',
  );

  late void Function(FlutterErrorDetails)? original;
  late List<FlutterErrorDetails> reached;
  void before(FlutterErrorDetails details) => reached.add(details);

  setUp(() {
    original = FlutterError.onError;
    reached = [];
    FlutterError.onError = before;
    MapStartWatch.resetForTest();
  });
  tearDown(() {
    MapStartWatch.resetForTest();
    FlutterError.onError = original;
  });

  test('a failed start reaches the watch once, and the handler from '
      'before in any case', () {
    final heard = <FlutterErrorDetails>[];
    final watch = MapStartWatch(heard.add)..start();

    FlutterError.reportError(other);
    expect(heard, isEmpty);
    expect(reached, [other]);

    FlutterError.reportError(failure);
    FlutterError.reportError(failure);
    expect(heard, [failure]);
    expect(reached, [other, failure, failure]);
    expect(watch.isActive, isFalse);
  });

  test('a watch stopped before any failure, as when the map has started, '
      'hears nothing more and lets everything through', () {
    final heard = <FlutterErrorDetails>[];
    MapStartWatch(heard.add)
      ..start()
      ..stop()
      ..stop();
    FlutterError.reportError(failure);
    expect(heard, isEmpty);
    expect(reached, [failure]);
  });

  test('many maps, opened and closed in any order, put the handler in '
      'front only once and keep no closed map', () {
    final a = MapStartWatch((_) {})..start();
    final ours = FlutterError.onError;
    final b = MapStartWatch((_) {})..start();
    expect(FlutterError.onError, ours, reason: 'installed twice');
    a.stop();
    b.stop();
    final c = MapStartWatch((_) {})..start();
    expect(FlutterError.onError, ours);
    expect([a.isActive, b.isActive, c.isActive], [false, false, true]);

    FlutterError.reportError(other);
    expect(reached, [other], reason: 'a report went through twice');
  });

  test('a handler set by someone else later can pass reports on, and a new '
      'map does not make a circle', () {
    final heard = <FlutterErrorDetails>[];
    MapStartWatch((_) {}).start();
    final ours = FlutterError.onError!;
    final later = <FlutterErrorDetails>[];
    FlutterError.onError = (d) {
      later.add(d);
      ours(d);
    };

    MapStartWatch(heard.add).start();
    FlutterError.reportError(failure);
    expect(later, [failure]);
    expect(reached, [failure]);
    expect(heard, [failure]);
  });

  test('reports silenced on purpose stay silent', () {
    FlutterError.onError = null;
    final heard = <FlutterErrorDetails>[];
    MapStartWatch(heard.add).start();
    FlutterError.reportError(failure);
    expect(heard, [failure]);
    expect(reached, isEmpty);
  });

  test('a screen that throws while being told does not swallow the '
      'report', () {
    MapStartWatch((_) => throw StateError('screen broke')).start();
    FlutterError.reportError(failure);
    expect(reached.first, failure);
    expect(reached.last.library, 'hammasir map surface');
    expect(reached.last.exception, isA<StateError>());
  });
}
