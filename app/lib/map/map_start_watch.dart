import 'package:flutter/foundation.dart';

/// Whether [details] is the map package reporting that it could not create
/// a map at all. On Windows and Linux the native engine needs a Vulkan
/// driver; on a computer without one, creation fails and the package reports
/// it through [FlutterError.reportError] instead of to a callback
/// (`maplibre_native` 0.4.1, `MapLibreMapStateNative._create`). Check this
/// label again whenever that package is upgraded.
bool isMapStartFailure(FlutterErrorDetails details) =>
    details.library == 'maplibre_native' &&
    (details.context?.toDescription() ?? '').contains('creating the map');

/// Tells a map surface that the map package could not create its map.
///
/// The first watch that starts puts one handler in front of
/// [FlutterError.onError] for the rest of the run; it is never taken out,
/// so a handler that something else sets later can pass reports on to it
/// without a chain that breaks or goes round in a circle. Watches only join
/// and leave a set. Every report first goes on to the handler that was there
/// before, whatever the watches do with it; a handler that was null (reports
/// silenced on purpose) stays silent.
final class MapStartWatch {
  MapStartWatch(this._onFailure);

  final void Function(FlutterErrorDetails details) _onFailure;

  static final Set<MapStartWatch> _active = {};
  static bool _installed = false;
  static void Function(FlutterErrorDetails details)? _before;

  /// Whether this watch is waiting for a failure.
  bool get isActive => _active.contains(this);

  void start() {
    _install();
    _active.add(this);
  }

  /// Stops this watch. Safe to call more than once.
  void stop() => _active.remove(this);

  static void _install() {
    if (_installed) return;
    _installed = true;
    _before = FlutterError.onError;
    FlutterError.onError = _handle;
  }

  /// Forgets the handler, for tests that put [FlutterError.onError] back
  /// after each test.
  @visibleForTesting
  static void resetForTest() {
    _active.clear();
    _installed = false;
    _before = null;
  }

  static void _handle(FlutterErrorDetails details) {
    _before?.call(details);
    if (_active.isEmpty || !isMapStartFailure(details)) return;
    for (final watch in _active.toList()) {
      watch.stop();
      try {
        watch._onFailure(details);
      } on Object catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'hammasir map surface',
            context: ErrorDescription(
              'while telling the screen that the map could not start',
            ),
          ),
        );
      }
    }
  }
}
