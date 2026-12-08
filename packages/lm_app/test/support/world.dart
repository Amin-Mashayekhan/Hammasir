import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:lm_app/lm_app.dart';
import 'package:lm_app/testing.dart';
import 'package:lm_core/lm_core.dart';

const String testRelayUrl = 'ws://relay.test/v1/ws';

const BackgroundNotice testNotice = BackgroundNotice(
  title: 'Sharing',
  text: 'Your position is being shared',
);

/// A relay and any number of simulated devices on one fake clock.
class World {
  World(this.async, {Duration relayClockAhead = Duration.zero})
    : clock = ElapsedClock(() => async.elapsed) {
    relay = FakeRelay(
      nowMs: () =>
          clock.now().millisecondsSinceEpoch + relayClockAhead.inMilliseconds,
    );
  }

  final FakeAsync async;
  final ElapsedClock clock;
  late final FakeRelay relay;
  int _devices = 0;

  /// Lets everything that is already due happen.
  void settle() {
    for (var i = 0; i < 6; i++) {
      async
        ..flushMicrotasks()
        ..elapse(const Duration(milliseconds: 5));
    }
    async.flushMicrotasks();
  }

  void elapse(Duration time) {
    async.elapse(time);
    settle();
  }

  /// A device that has accepted the first-run page and is connected.
  TestDevice device({http.Client? httpClient, bool onboarded = true}) {
    final fake = FakeDevice(
      clock: clock,
      transport: relay,
      randomSeed: 40 + 17 * _devices++,
      httpClient: httpClient,
    );
    final device = TestDevice(this, fake);
    if (onboarded) {
      fake.store.documents[SettingsController.storeName] = jsonEncode(
        const AppSettings(onboarded: true, relayUrl: testRelayUrl).toJson(),
      );
    }
    device.open();
    return device;
  }

  /// Makes [a] and [b] a match.
  void match(TestDevice a, TestDevice b) {
    a.run(a.core.people.ask(b.id));
    b.run(b.core.people.accept(a.id));
    expect(relay.areMatched(a.id, b.id), isTrue);
  }
}

class TestDevice {
  TestDevice(this.world, this.fake);

  final World world;
  final FakeDevice fake;
  late AppCore core;

  String get id => core.identity.userId!;

  ShareState get share => core.share.state.value;

  /// What this device shows for [other].
  PeerView? viewOf(TestDevice other) => core.peers.views.value[other.id];

  /// Starts the app on this device (again), reading what it stored.
  void open() {
    AppCore? opened;
    unawaited(AppCore.open(fake.services).then((value) => opened = value));
    world.settle();
    core = opened!;
  }

  /// Closes the app, as when the system kills it.
  void close() {
    var done = false;
    unawaited(core.dispose().then((_) => done = true));
    world.settle();
    expect(done, isTrue, reason: 'closing the app did not finish');
  }

  /// Runs [action] to its end and returns its result.
  T run<T>(Future<T> action) {
    late T result;
    var done = false;
    unawaited(
      action.then((value) {
        result = value;
        done = true;
      }),
    );
    world.settle();
    expect(done, isTrue, reason: 'the action did not finish');
    return result;
  }

  void startSharing() =>
      expect(run(core.share.start(notice: testNotice)), ShareStart.started);

  /// A position from this device's sensor.
  void fix(double lat, double lon, {double? speed, double accuracy = 8}) {
    fake.location.emit(
      DeviceFix(
        point: GeoPoint(lat, lon),
        accuracyMeters: accuracy,
        speedMps: speed,
        timeMs: world.clock.now().millisecondsSinceEpoch,
      ),
    );
    world.settle();
  }
}

/// Runs [body] with a fresh [World] on fake time.
void inWorld(void Function(World world) body, {Duration? relayClockAhead}) {
  fakeAsync((async) {
    body(World(async, relayClockAhead: relayClockAhead ?? Duration.zero));
  });
}
