import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:lm_app/l10n/gen/app_localizations.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_app/testing.dart';
import 'package:lm_core/lm_core.dart';

import '../../support/world.dart' show testNotice, testRelayUrl;

export '../../support/world.dart' show testNotice, testRelayUrl;

/// The texts of a language, to compare what is on screen with.
AppLocalizations textsOf(AppLanguage language) =>
    lookupAppLocalizations(Locale(language.code));

const AppSettings onboardedSettings = AppSettings(
  onboarded: true,
  relayUrl: testRelayUrl,
);

/// A relay and any number of imaginary devices on the fake time of a
/// widget test. One of the devices at a time is shown on the test screen.
class UiWorld {
  UiWorld(this.tester) {
    final start = tester.binding.clock.now();
    clock = ElapsedClock(() => tester.binding.clock.now().difference(start));
    relay = FakeRelay(nowMs: () => clock.now().millisecondsSinceEpoch);
  }

  final WidgetTester tester;
  late final ElapsedClock clock;
  late final FakeRelay relay;
  final List<UiDevice> _devices = [];

  /// Lets what is already due happen and be drawn.
  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 5));
    }
  }

  /// Lets a page or dialog finish coming in or going out.
  Future<void> turnPage() async {
    // Two steps: a message that replaces another one first lets the old
    // one leave and only then comes in.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await settle();
  }

  Future<void> elapse(Duration time) async {
    await tester.pump(time);
    await settle();
  }

  /// A device with the app opened on it (not yet shown).
  /// With [firstRun] nothing is stored on it yet, as after installing,
  /// and [settings] is not used.
  Future<UiDevice> device({
    AppSettings settings = onboardedSettings,
    bool firstRun = false,
    List<String> deviceLanguages = const ['fa'],
    http.Client? httpClient,
    PlatformCapabilities capabilities = const PlatformCapabilities.all(),
  }) async {
    final fake = FakeDevice(
      clock: clock,
      transport: relay,
      randomSeed: 40 + 17 * _devices.length,
      httpClient: httpClient,
      capabilities: capabilities,
    )..deviceLanguages = deviceLanguages;
    if (!firstRun) {
      fake.store.documents[SettingsController.storeName] = jsonEncode(
        settings.toJson(),
      );
    }
    final device = UiDevice(this, fake);
    _devices.add(device);
    await device.open();
    return device;
  }

  /// Puts [device]'s app on the test screen.
  Future<void> show(UiDevice device) async {
    await tester.pumpWidget(
      HammasirApp(key: ValueKey(device), core: device.core),
    );
    await settle();
  }

  Future<void> match(UiDevice a, UiDevice b) async {
    await a.run(a.core.people.ask(b.id));
    await b.run(b.core.people.accept(a.id));
    expect(relay.areMatched(a.id, b.id), isTrue);
  }

  /// Takes the app off the screen and closes every device, so that no
  /// timer outlives the test.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    for (final device in _devices) {
      device.close();
    }
    await settle();
  }
}

class UiDevice {
  UiDevice(this.world, this.fake);

  final UiWorld world;
  final FakeDevice fake;
  late AppCore core;
  bool _open = false;

  String get id => core.identity.userId!;

  Future<void> open() async {
    AppCore? opened;
    unawaited(AppCore.open(fake.services).then((value) => opened = value));
    await world.settle();
    core = opened!;
    _open = true;
  }

  /// Closes the app on this device, as when the system kills it.
  void close() {
    if (!_open) return;
    _open = false;
    unawaited(core.dispose());
  }

  /// Runs [action] to its end on fake time and returns its result.
  Future<T> run<T>(Future<T> action) async {
    late T result;
    var done = false;
    unawaited(
      action.then((value) {
        result = value;
        done = true;
      }),
    );
    await world.settle();
    expect(done, isTrue, reason: 'the action did not finish');
    return result;
  }

  Future<void> startSharing() async => expect(
    await run(core.share.start(notice: testNotice)),
    ShareStart.started,
  );

  /// A position from this device's sensor.
  Future<void> fix(double lat, double lon, {double? speed}) async {
    fake.location.emit(
      DeviceFix(
        point: GeoPoint(lat, lon),
        accuracyMeters: 8,
        speedMps: speed,
        timeMs: world.clock.now().millisecondsSinceEpoch,
      ),
    );
    await world.settle();
  }
}

/// A widget test with a [UiWorld] that is closed whatever happens.
void uiTest(
  String description,
  Future<void> Function(WidgetTester tester, UiWorld world) body,
) {
  testWidgets(description, (tester) async {
    final world = UiWorld(tester);
    try {
      await body(tester, world);
    } finally {
      await world.close();
    }
  });
}

Finder byKey(String key) => find.byKey(ValueKey(key));

/// Scrolls the widget with [key] into view. It must be built already
/// (on screen or just outside it); see [scrollTo] for one further away.
Future<void> reveal(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key), skipOffstage: false));
  await tester.pump();
}

/// Scrolls the list of the page of type [page] until the widget with
/// [key] is on screen.
Future<void> scrollTo(WidgetTester tester, String key, Type page) async {
  await tester.scrollUntilVisible(
    byKey(key),
    200,
    scrollable: find
        .descendant(of: find.byType(page), matching: find.byType(Scrollable))
        .first,
  );
  await tester.pump();
}

/// Taps the widget with [key], scrolling it into view first.
Future<void> tapKey(WidgetTester tester, String key) async {
  await reveal(tester, key);
  await tester.tap(byKey(key));
  await tester.pump();
}

/// Types [text] into the field with [key], scrolling it into view first.
Future<void> typeInto(WidgetTester tester, String key, String text) async {
  await reveal(tester, key);
  await tester.enterText(byKey(key), text);
  await tester.pump();
}

http.Response jsonAnswer(String body, [int status = 200]) =>
    http.Response.bytes(
      utf8.encode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Two places in the shape the typing search service answers with;
/// written by hand.
const String placesAnswer = '''
{"type":"FeatureCollection","features":[
 {"type":"Feature","geometry":{"type":"Point","coordinates":[51.3380,35.6997]},
  "properties":{"name":"برج آزادی","street":"میدان آزادی","city":"تهران"}},
 {"type":"Feature","geometry":{"type":"Point","coordinates":[51.41,35.72]},
  "properties":{"name":"پارک لاله","street":"خیابان فاطمی","city":"تهران"}}
]}''';

// North for ~100 m, east for ~199 m, north again for ~133 m.
const List<GeoPoint> routeShape = [
  GeoPoint(35.700900, 51.391200),
  GeoPoint(35.701800, 51.391200),
  GeoPoint(35.701800, 51.393400),
  GeoPoint(35.703000, 51.393400),
];

/// Encodes a line the way the routing engine does (6 decimal digits).
String encodeLine(List<GeoPoint> points) {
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

/// A route along [routeShape] in the shape the routing engine documents;
/// written by hand.
String routeAnswer() => jsonEncode({
  'trip': {
    'legs': [
      {
        'shape': encodeLine(routeShape),
        'maneuvers': [
          {
            'type': 1,
            'length': 0.1,
            'begin_shape_index': 0,
            'end_shape_index': 1,
          },
          {
            'type': 10,
            'instruction': 'Turn right onto Fatemi Street.',
            'street_names': ['Fatemi Street'],
            'length': 0.199,
            'begin_shape_index': 1,
            'end_shape_index': 2,
          },
          {
            'type': 15,
            'length': 0.133,
            'begin_shape_index': 2,
            'end_shape_index': 3,
          },
          {'type': 4, 'begin_shape_index': 3, 'end_shape_index': 3},
        ],
      },
    ],
    'summary': {'length': 0.432, 'time': 311},
  },
});
