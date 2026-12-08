import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/platform/device.dart';
import 'package:lm_app/src/platform/location_source.dart';
import 'package:lm_app/src/platform/map_surface.dart';
import 'package:lm_app/src/platform/platform_services.dart';
import 'package:lm_app/src/platform/realtime_transport.dart';
import 'package:lm_app/src/platform/storage.dart';
import 'package:lm_core/lm_core.dart';

/// A clock that moves only when told to.
class ManualClock implements Clock {
  ManualClock([DateTime? start])
    : _start = start ?? DateTime.utc(2026, 12, 8, 9);

  final DateTime _start;
  Duration _elapsed = Duration.zero;

  void advance(Duration by) => _elapsed += by;

  @override
  DateTime now() => _start.add(_elapsed);

  @override
  int monotonicMs() => _elapsed.inMilliseconds;
}

/// A clock driven by a function, for tests that run inside a fake-time
/// zone: pass that zone's elapsed time.
class ElapsedClock implements Clock {
  ElapsedClock(this._elapsed, [DateTime? start])
    : _start = start ?? DateTime.utc(2026, 12, 8, 9);

  final Duration Function() _elapsed;
  final DateTime _start;

  @override
  DateTime now() => _start.add(_elapsed());

  @override
  int monotonicMs() => _elapsed().inMilliseconds;
}

/// One call of [LocationSource.watch] that is still open.
class FakeWatch {
  FakeWatch(this.effort, this.interval, this.background);

  final LocationEffort effort;
  final Duration interval;
  final BackgroundNotice? background;
}

/// A position sensor the test drives by hand.
class FakeLocationSource implements LocationSource {
  /// What [check] answers.
  LocationAccess access = LocationAccess.granted;

  /// What [request] changes [access] to when it is still `denied`.
  LocationAccess onRequest = LocationAccess.granted;

  /// What [current] answers; null means "could not get one".
  DeviceFix? currentFix;

  int requests = 0;
  int currentCalls = 0;
  int settingsOpened = 0;

  final List<StreamController<DeviceFix>> _open = [];

  /// The open subscriptions, oldest first. The app keeps at most one.
  final List<FakeWatch> watches = [];

  bool get isWatching => watches.isNotEmpty;

  /// Delivers a position to whoever is watching.
  void emit(DeviceFix fix) {
    for (final controller in _open.toList()) {
      controller.add(fix);
    }
  }

  void fail(Object error) {
    for (final controller in _open.toList()) {
      controller.addError(error);
    }
  }

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<LocationAccess> request() async {
    requests++;
    if (access == LocationAccess.denied) access = onRequest;
    return access;
  }

  @override
  Stream<DeviceFix> watch({
    required LocationEffort effort,
    required Duration interval,
    BackgroundNotice? background,
  }) {
    final watch = FakeWatch(effort, interval, background);
    late final StreamController<DeviceFix> controller;
    controller = StreamController<DeviceFix>(
      sync: true,
      onListen: () {
        watches.add(watch);
        _open.add(controller);
      },
      onCancel: () {
        watches.remove(watch);
        _open.remove(controller);
      },
    );
    return controller.stream;
  }

  @override
  Future<DeviceFix?> current() async {
    currentCalls++;
    return currentFix;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

class MemoryKeyVault implements KeyVault {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

/// Keeps documents as JSON text, so that anything a real store could not
/// write fails here too.
class MemoryJsonStore implements JsonStore {
  final Map<String, String> documents = {};

  @override
  Future<Object?> read(String name) async {
    final text = documents[name];
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(String name, Object? value) async =>
      documents[name] = jsonEncode(value);

  @override
  Future<void> delete(String name) async => documents.remove(name);
}

class FakeBattery implements BatterySource {
  int? level;

  @override
  Future<int?> percent() async => level;
}

class FakeLinks implements LinkOpener {
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

/// A transport with no network behind it: every connection fails.
class DeadTransport implements RealtimeTransport {
  @override
  RealtimeSocket open(Uri uri) => _DeadSocket();
}

class _DeadSocket implements RealtimeSocket {
  @override
  Future<void> get ready => Future<void>.error(StateError('no network'));

  @override
  Stream<String> get frames => const Stream<String>.empty();

  @override
  int? get closeCode => null;

  @override
  void send(String frame) => throw StateError('closed');

  @override
  Future<void> close([int code = 1000]) async {}
}

/// Bytes that are the same on every run: 1, 2, 3 ... Fine for tests; never
/// for a real key.
RandomBytes countingRandom([int seed = 0]) {
  var next = seed;
  return (length) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = next = (next * 31 + 17) & 0xff;
      next += i;
    }
    return bytes;
  };
}

/// Stands in for the map engine: shows what it was asked to draw as plain
/// widgets, so tests can look for markers and lines.
class FakeMapSurface extends StatelessWidget {
  const FakeMapSurface(this.config, {super.key});

  final MapSurfaceConfig config;

  static Widget builder(BuildContext context, MapSurfaceConfig config) =>
      FakeMapSurface(config);

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onLongPress: () => config.onLongPress?.call(config.initialCenter),
    child: Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xFFE8EEF2))),
        for (final line in config.scene.lines)
          SizedBox.shrink(key: ValueKey('line:${line.id}')),
        for (final (index, marker) in config.scene.markers.indexed)
          Positioned(
            key: ValueKey('marker:${marker.id}'),
            left: 16.0 + 8 * index,
            top: 120.0 + 56 * index,
            width: marker.size.width,
            height: marker.size.height,
            child: marker.child,
          ),
      ],
    ),
  );
}

/// A full set of fakes for one imaginary device.
class FakeDevice {
  FakeDevice({
    required this.clock,
    required this.transport,
    http.Client? httpClient,
    int randomSeed = 0,
    this.capabilities = const PlatformCapabilities.all(),
  }) : random = countingRandom(randomSeed),
       httpClient = httpClient ?? _noHttp();

  final Clock clock;
  final RealtimeTransport transport;
  final RandomBytes random;
  final http.Client httpClient;
  final PlatformCapabilities capabilities;
  final FakeLocationSource location = FakeLocationSource();
  final MemoryKeyVault vault = MemoryKeyVault();
  final MemoryJsonStore store = MemoryJsonStore();
  final FakeBattery battery = FakeBattery();
  final FakeLinks links = FakeLinks();

  /// The languages the imaginary device is set to, most preferred first.
  List<String> deviceLanguages = const ['fa'];

  PlatformServices get services => PlatformServices(
    clock: clock,
    random: random,
    jitter: () => 0.5,
    location: location,
    transport: transport,
    vault: vault,
    store: store,
    battery: battery,
    links: links,
    httpClient: httpClient,
    mapSurface: FakeMapSurface.builder,
    capabilities: capabilities,
    deviceLanguages: () => deviceLanguages,
  );

  static http.Client _noHttp() => _FailingClient();
}

class _FailingClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      Future.error(http.ClientException('no network in tests', request.url));
}
