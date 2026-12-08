// The app's engines against a real relay over a real WebSocket.
//
// Everything else in the test suites talks to an in-memory relay written
// from the same specification. This file is the check that the client and
// the real server (`server/`) understand each other.
//
// It needs a relay to talk to and is skipped without one:
//
//   (cd server && npm run dev:node)
//   HAMMASIR_E2E_RELAY=ws://127.0.0.1:8787/v1/ws flutter test test/relay_e2e_test.dart
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hammasir/platform/device_services.dart';
import 'package:hammasir/platform/web_socket_transport.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_app/testing.dart';
import 'package:lm_core/lm_core.dart';

const _notice = BackgroundNotice(title: 'Sharing', text: 'Position is shared');

class _Device {
  final FakeLocationSource location = FakeLocationSource();
  late final AppCore core;

  Future<void> open(String relayUrl) async {
    final store = MemoryJsonStore();
    store.documents[SettingsController.storeName] = jsonEncode(
      AppSettings(onboarded: true, relayUrl: relayUrl).toJson(),
    );
    core = await AppCore.open(
      PlatformServices(
        clock: SystemClock(),
        random: secureRandomBytes(),
        jitter: plainJitter(),
        location: location,
        transport: const WebSocketTransport(),
        vault: MemoryKeyVault(),
        store: store,
        battery: FakeBattery(),
        links: FakeLinks(),
        httpClient: MockClient((_) async => http.Response('', 503)),
        mapSurface: FakeMapSurface.builder,
        capabilities: const PlatformCapabilities.all(),
        deviceLanguages: () => const ['fa'],
      ),
    );
  }

  String get id => core.identity.userId!;

  PeerView? viewOf(_Device other) => core.peers.views.value[other.id];

  void fix(double lat, double lon) => location.emit(
    DeviceFix(
      point: GeoPoint(lat, lon),
      accuracyMeters: 6,
      timeMs: DateTime.now().millisecondsSinceEpoch,
    ),
  );
}

/// Waits until [condition] holds; fails with [what] after ten seconds.
Future<void> until(bool Function() condition, String what) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > const Duration(seconds: 10)) {
      fail('did not happen within 10 s: $what');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  final relayUrl = Platform.environment['HAMMASIR_E2E_RELAY'];

  test(
    'two devices: register, match, share, stop, share again, remove',
    () async {
      // The test binding answers every HTTP request itself; this test is the
      // one place that needs the real network stack.
      HttpOverrides.global = null;

      final a = _Device();
      final b = _Device();
      final c = _Device();
      await Future.wait([
        for (final d in [a, b, c]) d.open(relayUrl!),
      ]);
      addTearDown(() async {
        for (final d in [a, b, c]) {
          await d.core.dispose();
        }
      });

      await until(
        () => [a, b, c].every((d) => d.core.relay.isOnline),
        'all three devices online',
      );
      expect(UserId.tryParse(a.id), isNotNull);
      expect({a.id, b.id, c.id}, hasLength(3));

      // Match a with b. c is a stranger for the whole test.
      expect(await a.core.people.ask(b.id), isNull);
      await until(
        () => b.core.people.state.value.incoming.any((r) => r.userId == a.id),
        'b sees the request of a',
      );
      expect(await b.core.people.accept(a.id), isNull);
      await until(
        () => a.core.people.state.value.isMatch(b.id),
        'a sees the match',
      );
      expect(b.viewOf(a)!.status, PeerStatus.online);

      // a shares; b sees the position; c sees nothing.
      expect(await a.core.share.start(notice: _notice), ShareStart.started);
      a.fix(35.7000, 51.4000);
      await until(() => b.viewOf(a)?.fix != null, 'b sees the position of a');
      expect(b.viewOf(a)!.status, PeerStatus.sharing);
      expect(b.viewOf(a)!.fix!.point.lat, closeTo(35.7000, 1e-5));
      expect(b.viewOf(a)!.fix!.point.lon, closeTo(51.4000, 1e-5));
      expect(c.core.peers.views.value, isEmpty);

      // a stops; the marker is gone on b's side.
      a.core.share.stop();
      await until(() => b.viewOf(a)?.fix == null, 'the marker of a is gone');
      expect(b.viewOf(a)!.status, PeerStatus.online);

      // Sharing again works and uses a new session.
      expect(await a.core.share.start(notice: _notice), ShareStart.started);
      a.fix(35.7100, 51.4100);
      await until(() => b.viewOf(a)?.fix != null, 'b sees a again');
      expect(b.viewOf(a)!.fix!.point.lat, closeTo(35.7100, 1e-5));

      // b removes a while a is sharing: b's marker goes at once, and a has
      // nobody left to send to.
      expect(await b.core.people.remove(a.id), isNull);
      expect(b.viewOf(a), isNull);
      await until(
        () => !a.core.people.state.value.isMatch(b.id),
        'a learns that it was removed',
      );
      await until(
        () => a.core.share.state.value.recipients == 0,
        'a has no recipients left',
      );
      a.fix(35.7200, 51.4200);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(b.core.peers.views.value, isEmpty);

      // Deleting the account ends the session on the relay.
      expect(await a.core.deleteAccount(), isNull);
      expect(a.core.identity.state.value, isNull);
    },
    skip: relayUrl == null
        ? 'set HAMMASIR_E2E_RELAY to the address of a running relay'
        : false,
  );
}
