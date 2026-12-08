import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_app/testing.dart';
import 'package:lm_core/lm_core.dart';

void main() {
  group('settings', () {
    test('a fresh install: Persian, nothing accepted, no addresses', () {
      const settings = AppSettings();
      expect(settings.language, AppLanguage.fa);
      expect(settings.onboarded, isFalse);
      expect(settings.shareExplained, isFalse);
      expect(settings.searchExplained, isFalse);
      expect(settings.relayUri, isNull);
      expect(settings.routingUri, isNull);
    });

    test('what is written is read back', () async {
      final store = MemoryJsonStore();
      final first = SettingsController(store: store);
      await first.load();
      await first.update(
        (s) => s.copyWith(
          language: AppLanguage.en,
          onboarded: true,
          shareExplained: true,
          travelMode: TravelMode.bicycle,
          relayUrl: () => 'wss://relay.example/v1/ws',
        ),
      );

      final second = SettingsController(store: store);
      await second.load();
      expect(second.value.language, AppLanguage.en);
      expect(second.value.onboarded, isTrue);
      expect(second.value.shareExplained, isTrue);
      expect(second.value.searchExplained, isFalse);
      expect(second.value.travelMode, TravelMode.bicycle);
      expect(second.value.relayUri, Uri.parse('wss://relay.example/v1/ws'));
    });

    test('a damaged or foreign document opens as defaults', () {
      expect(AppSettings.fromJson(null).onboarded, isFalse);
      expect(AppSettings.fromJson('text').language, AppLanguage.fa);
      final odd = AppSettings.fromJson(const {
        'language': 'xx',
        'onboarded': 'yes',
        'travelMode': 7,
        'relayUrl': 12,
      });
      expect(odd.language, AppLanguage.fa);
      expect(odd.onboarded, isFalse);
      expect(odd.travelMode, TravelMode.car);
      expect(odd.relayUrl, isNull);
    });

    test('a first run takes the first device language the app has', () {
      expect(AppLanguage.firstOf(const ['de', 'ar', 'en']), AppLanguage.ar);
      expect(AppLanguage.firstOf(const ['EN', 'fa']), AppLanguage.en);
      expect(AppLanguage.firstOf(const ['de', 'tr']), AppLanguage.fa);
      expect(AppLanguage.firstOf(const []), AppLanguage.fa);
    });

    test('the device language is used only until a language is stored', () {
      expect(
        AppSettings.fromJson(null, language: AppLanguage.ar).language,
        AppLanguage.ar,
      );
      expect(
        AppSettings.fromJson(const {
          'onboarded': true,
        }, language: AppLanguage.ar).language,
        AppLanguage.ar,
      );
      expect(
        AppSettings.fromJson(const {
          'language': 'en',
        }, language: AppLanguage.ar).language,
        AppLanguage.en,
      );
    });

    test('each language is stored by its code and read back', () {
      for (final language in AppLanguage.values) {
        final json = AppSettings(language: language).toJson();
        expect(json['language'], language.code);
        expect(AppSettings.fromJson(json).language, language);
      }
      expect(AppLanguage.values.map((l) => l.code), ['fa', 'ar', 'en']);
    });

    test('only real addresses of the right kind are used', () {
      Uri? relay(String url) => AppSettings(relayUrl: url).relayUri;
      Uri? routing(String url) => AppSettings(routingUrl: url).routingUri;

      expect(relay('wss://a.example/v1/ws'), isNotNull);
      expect(relay(' ws://127.0.0.1:8787/v1/ws '), isNotNull);
      expect(relay('https://a.example'), isNull);
      expect(relay('a.example'), isNull);
      expect(relay('wss://'), isNull);
      expect(relay(''), isNull);
      expect(routing('https://r.example/valhalla'), isNotNull);
      expect(routing('http://localhost:8002'), isNotNull);
      expect(routing('wss://r.example'), isNull);
      expect(routing('not a url'), isNull);
    });

    test('reset keeps only the language', () async {
      final controller = SettingsController(store: MemoryJsonStore());
      await controller.update(
        (s) => s.copyWith(
          language: AppLanguage.en,
          onboarded: true,
          relayUrl: () => 'wss://relay.example/v1/ws',
        ),
      );
      await controller.reset();
      expect(controller.value.language, AppLanguage.en);
      expect(controller.value.onboarded, isFalse);
      expect(controller.value.relayUrl, isNull);
    });
  });

  test('the version in the code is the one of the app package', () {
    final pubspec = File('../../app/pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([0-9.]+)\+',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(AppConfig.version, version);
  });

  group('LocationHub', () {
    late FakeLocationSource source;
    late LocationHub hub;

    setUp(() {
      source = FakeLocationSource();
      hub = LocationHub(source: source, clock: ManualClock());
    });

    DeviceFix fix(double lat) =>
        DeviceFix(point: GeoPoint(lat, 51.39), accuracyMeters: 5, timeMs: 0);

    test('reads the sensor only while someone holds a lease', () {
      expect(source.isWatching, isFalse);
      final lease = hub.acquire(
        const LocationDemand(
          effort: LocationEffort.low,
          interval: Duration(seconds: 10),
        ),
      );
      expect(source.watches, hasLength(1));
      source.emit(fix(35.7));
      expect(hub.state.value.fix!.point.lat, 35.7);

      lease
        ..release()
        ..release();
      expect(source.isWatching, isFalse);
      // The last position is still known, for the map.
      expect(hub.state.value.fix, isNotNull);
    });

    test('several demands share one subscription at the strongest setting', () {
      const notice = BackgroundNotice(title: 't', text: 'x');
      final map = hub.acquire(
        const LocationDemand(
          effort: LocationEffort.low,
          interval: Duration(seconds: 10),
        ),
      );
      final share = hub.acquire(
        const LocationDemand(
          effort: LocationEffort.high,
          interval: Duration(seconds: 5),
          background: notice,
        ),
      );
      expect(source.watches, hasLength(1));
      expect(source.watches.single.effort, LocationEffort.high);
      expect(source.watches.single.interval, const Duration(seconds: 5));
      expect(source.watches.single.background, notice);

      share.release();
      expect(source.watches.single.effort, LocationEffort.low);
      expect(source.watches.single.interval, const Duration(seconds: 10));
      expect(source.watches.single.background, isNull);
      map.release();
    });

    test('an unchanged demand does not restart the sensor', () {
      const demand = LocationDemand(
        effort: LocationEffort.high,
        interval: Duration(seconds: 5),
      );
      final lease = hub.acquire(demand);
      final first = source.watches.single;
      lease.update(demand);
      hub.acquire(demand);
      expect(source.watches.single, same(first));
    });

    test('every listener gets every position; impossible ones are dropped', () {
      final seen = <double>[];
      hub.fixes.listen((f) => seen.add(f.point.lat));
      hub.acquire(
        const LocationDemand(
          effort: LocationEffort.high,
          interval: Duration(seconds: 5),
        ),
      );
      source
        ..emit(fix(35.7))
        ..emit(fix(123))
        ..emit(fix(35.8));
      expect(seen, [35.7, 35.8]);
    });

    test('a sensor error is recorded and the next demand reopens it', () async {
      final lease = hub.acquire(
        const LocationDemand(
          effort: LocationEffort.high,
          interval: Duration(seconds: 5),
        ),
      );
      source
        ..emit(fix(35.7))
        ..access = LocationAccess.deniedForever
        ..fail(StateError('permission revoked'));
      await Future<void>.delayed(Duration.zero);

      expect(hub.state.value.failed, isTrue);
      expect(hub.state.value.access, LocationAccess.deniedForever);
      expect(hub.isActive, isFalse);

      source.access = LocationAccess.granted;
      expect(await hub.requestAccess(), LocationAccess.granted);
      expect(hub.isActive, isTrue);
      lease.release();
    });

    test('asking for the permission remembers the answer', () async {
      source
        ..access = LocationAccess.denied
        ..onRequest = LocationAccess.deniedForever;
      expect(await hub.checkAccess(), LocationAccess.denied);
      expect(await hub.requestAccess(), LocationAccess.deniedForever);
      expect(hub.state.value.access, LocationAccess.deniedForever);
      expect(source.requests, 1);
    });
  });

  test('settings JSON has a version field for later changes', () {
    final json = jsonDecode(jsonEncode(const AppSettings().toJson())) as Map;
    expect(json['v'], 1);
  });
}
