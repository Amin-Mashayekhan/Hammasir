// The app's core promise, checked from the client side with simulated
// devices and an in-memory relay:
//
//   A user's position is visible only while they have switched sharing on,
//   and only to people they accepted. Stopping, or removing a person, takes
//   effect at once. A position on screen is current or clearly marked old.
//
// The same promise is tested on the server in
// server/test/core_promise.test.ts.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_core/lm_core.dart';

import 'support/world.dart';

void main() {
  test('a match sees the position; nobody else is sent anything', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      final stranger = world.device();
      world.match(a, b);

      a
        ..startSharing()
        ..fix(35.7001, 51.3901);

      final view = b.viewOf(a)!;
      expect(view.status, PeerStatus.sharing);
      expect(view.fix!.point, const GeoPoint(35.7001, 51.3901));
      expect(view.markerIsOld, isFalse);
      expect(world.relay.forwarded, [(from: a.id, to: b.id)]);
      expect(stranger.core.peers.views.value, isEmpty);
    });
  });

  test('the relay never sees a position in clear', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.712345, 51.398765);

      final frames = world.relay.received.map((e) => '${e.frame}').join('\n');
      expect(world.relay.locsFrom(a.id), hasLength(1));
      expect(frames, isNot(contains('35.71')));
      expect(frames, isNot(contains('51.39')));
    });
  });

  test('nothing is sent before sharing is switched on', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      // The map reads the sensor, but that is not sharing.
      final lease = a.core.location.acquire(
        const LocationDemand(
          effort: LocationEffort.high,
          interval: Duration(seconds: 5),
        ),
      );
      a.fix(35.7, 51.39);
      world.elapse(const Duration(minutes: 5));
      lease.release();

      expect(world.relay.locsFrom(a.id), isEmpty);
      expect(world.relay.isSharing(a.id), isFalse);
      expect(b.viewOf(a)!.hasMarker, isFalse);
    });
  });

  test('stopping removes the marker at once and nothing more is sent', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.7, 51.39);
      expect(b.viewOf(a)!.hasMarker, isTrue);

      a.core.share.stop();
      world.settle();

      expect(b.viewOf(a)!.status, PeerStatus.online);
      expect(b.viewOf(a)!.hasMarker, isFalse);
      expect(world.relay.isSharing(a.id), isFalse);
      expect(a.fake.location.isWatching, isFalse);

      final sent = world.relay.locsFrom(a.id).length;
      a.fake.location.currentFix = DeviceFix(
        point: const GeoPoint(35.8, 51.5),
        accuracyMeters: 5,
        timeMs: world.clock.now().millisecondsSinceEpoch,
      );
      world.elapse(const Duration(minutes: 10));
      expect(world.relay.locsFrom(a.id), hasLength(sent));
    });
  });

  test('a position being encrypted when sharing stops never leaves', () {
    // Encrypting takes many small steps. Sharing is stopped after each
    // possible number of steps in turn; whatever the moment, nothing may be
    // handed to the connection once stop() has returned.
    var stoppedMidWay = 0;
    for (var steps = 0; steps < 80; steps++) {
      inWorld((world) {
        final a = world.device();
        final b = world.device();
        world.match(a, b);
        a.startSharing();

        int? handedOverAtStop;
        void after(int hops, void Function() action) => hops == 0
            ? action()
            : scheduleMicrotask(() => after(hops - 1, action));

        a.fake.location.emit(
          DeviceFix(
            point: const GeoPoint(35.7, 51.39),
            accuracyMeters: 5,
            timeMs: world.clock.now().millisecondsSinceEpoch,
          ),
        );
        after(steps, () {
          a.core.share.stop();
          handedOverAtStop = world.relay.locsHandedOver;
        });
        world.elapse(const Duration(minutes: 2));

        expect(
          world.relay.locsHandedOver,
          handedOverAtStop,
          reason: 'stopped after $steps steps',
        );
        if (handedOverAtStop == 0) {
          stoppedMidWay++;
          expect(b.viewOf(a)!.hasMarker, isFalse);
        }
      });
    }
    // The loop did cover both sides of the moment the position leaves.
    expect(stoppedMidWay, inInclusiveRange(1, 79));
  });

  test('removing a person: their marker of me is gone, they get no more', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      final c = world.device();
      world
        ..match(a, b)
        ..match(a, c);
      a
        ..startSharing()
        ..fix(35.7, 51.39);
      expect(b.viewOf(a)!.hasMarker, isTrue);
      final oldSid = world.relay.locsFrom(a.id).last['sid'];

      expect(a.run(a.core.people.remove(b.id)), isNull);

      expect(b.viewOf(a), isNull, reason: 'no longer a match: no entry');
      world.relay.forwarded.clear();
      world.elapse(const Duration(seconds: 30));
      a.fix(35.71, 51.40);

      expect(world.relay.forwarded, isNotEmpty);
      expect(world.relay.forwarded.every((f) => f.to == c.id), isTrue);
      expect(c.viewOf(a)!.fix!.point, const GeoPoint(35.71, 51.40));
      // The one who left holds a key that opens nothing new.
      expect(world.relay.locsFrom(a.id).last['sid'], isNot(oldSid));
    });
  });

  test('being removed by a person also makes a new key', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      final c = world.device();
      world
        ..match(a, b)
        ..match(a, c);
      a
        ..startSharing()
        ..fix(35.7, 51.39);
      final oldSid = world.relay.locsFrom(a.id).last['sid'];

      expect(b.run(b.core.people.remove(a.id)), isNull);
      world.elapse(const Duration(seconds: 30));
      a.fix(35.71, 51.40);

      expect(world.relay.locsFrom(a.id).last['sid'], isNot(oldSid));
      expect(c.viewOf(a)!.fix!.point, const GeoPoint(35.71, 51.40));
      expect(b.viewOf(a), isNull);
    });
  });

  test('blocking ends the match like removing does', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.7, 51.39);

      expect(a.run(a.core.people.block(b.id)), isNull);
      world.relay.forwarded.clear();
      world.elapse(const Duration(seconds: 30));
      a.fix(35.71, 51.40);

      expect(b.viewOf(a), isNull);
      expect(world.relay.forwarded, isEmpty);
      expect(a.core.people.state.value.blocked, [b.id]);
    });
  });

  test('with nobody connected nothing is sent and the sensor idles', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      b.close();

      a
        ..startSharing()
        ..fix(35.7, 51.39);
      world.elapse(const Duration(minutes: 3));
      a.fix(35.7, 51.39);

      expect(a.share.on, isTrue);
      expect(a.share.recipients, 0);
      expect(world.relay.locsFrom(a.id), isEmpty);
      expect(a.fake.location.watches.single.effort, LocationEffort.low);

      // The match comes back: the newest position goes out, and only that.
      b.open();
      expect(world.relay.locsFrom(a.id), hasLength(1));
      expect(b.viewOf(a)!.fix!.point, const GeoPoint(35.7, 51.39));
      expect(a.fake.location.watches.single.effort, LocationEffort.high);

      world.elapse(const Duration(seconds: 11));
      a.fix(35.7002, 51.3902);
      expect(world.relay.locsFrom(a.id), hasLength(2));
      expect(b.viewOf(a)!.fix!.point, const GeoPoint(35.7002, 51.3902));
    });
  });

  test('a match that goes offline stays where last seen, marked old', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.7, 51.39);

      world.relay.drop(a.id);
      world.settle();
      a.close();
      world.elapse(const Duration(minutes: 4));

      final view = b.viewOf(a)!;
      expect(view.status, PeerStatus.offline);
      expect(view.hasMarker, isTrue);
      expect(view.markerIsOld, isTrue);
      expect(view.age!.inMinutes, 4);
    });
  });

  test('silence longer than announced marks the position old', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.7, 51.39, speed: 1);
      expect(b.viewOf(a)!.status, PeerStatus.sharing);

      // The sensor goes quiet and cannot give a fresh position either.
      world.elapse(const Duration(seconds: 50));
      expect(b.viewOf(a)!.status, PeerStatus.sharing);
      world.elapse(const Duration(seconds: 20));

      expect(b.viewOf(a)!.status, PeerStatus.sharingStale);
      expect(b.viewOf(a)!.markerIsOld, isTrue);
      expect(a.share.positionMissing, isTrue);
      // An old position was not sent again as if it were current.
      expect(world.relay.locsFrom(a.id), hasLength(1));
    });
  });

  test('standing still keeps the marker current by measuring again', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.7, 51.39);
      // This sensor reports only changes; asked directly it still answers.
      a.fake.location.currentFix = DeviceFix(
        point: const GeoPoint(35.7, 51.39),
        accuracyMeters: 6,
        timeMs: world.clock.now().millisecondsSinceEpoch,
      );

      world.elapse(const Duration(minutes: 10));

      expect(b.viewOf(a)!.status, PeerStatus.sharing);
      expect(a.share.positionMissing, isFalse);
      // About one a minute once it counts as standing still, not one
      // every ten seconds.
      expect(world.relay.locsFrom(a.id).length, inInclusiveRange(10, 25));
    });
  });

  test('after a lost connection only the newest position is sent', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.70, 51.39, speed: 8);
      final before = world.relay.locsFrom(a.id).length;

      world.relay
        ..reachable = false
        ..dropAll();
      world.settle();
      expect(a.core.relay.isOnline, isFalse);
      expect(b.viewOf(a)!.status, PeerStatus.offline);
      for (var i = 1; i <= 6; i++) {
        world.elapse(const Duration(seconds: 5));
        a.fix(35.70 + i / 1000, 51.39, speed: 8);
      }
      expect(world.relay.locsFrom(a.id), hasLength(before));

      world.relay.reachable = true;
      world.elapse(const Duration(seconds: 70));
      a.fix(35.707, 51.39, speed: 8);

      expect(a.core.relay.isOnline, isTrue);
      expect(a.share.announced, isTrue);
      final after = world.relay.locsFrom(a.id).length - before;
      expect(after, lessThanOrEqualTo(3), reason: 'no backlog was replayed');
      expect(b.viewOf(a)!.status, PeerStatus.sharing);
      expect(b.viewOf(a)!.fix!.point, const GeoPoint(35.707, 51.39));
    });
  });

  test('sharing does not come back on its own after the app restarts', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.7, 51.39)
        ..close()
        ..open();
      world.elapse(const Duration(minutes: 2));

      expect(a.share.on, isFalse);
      expect(world.relay.isSharing(a.id), isFalse);
      expect(a.fake.location.isWatching, isFalse);
      expect(b.viewOf(a)!.hasMarker, isFalse);
    });
  });

  test('without the permission sharing does not start', () {
    inWorld((world) {
      final a = world.device();
      a.fake.location
        ..access = LocationAccess.denied
        ..onRequest = LocationAccess.deniedForever;

      expect(
        a.run(a.core.share.start(notice: testNotice)),
        ShareStart.permissionDeniedForever,
      );
      expect(a.share.on, isFalse);
      expect(world.relay.isSharing(a.id), isFalse);
    });
  });

  test('each reason the device cannot give a position has its own answer', () {
    inWorld((world) {
      final a = world.device();
      ShareStart startWith(LocationAccess answer) {
        a.fake.location
          ..access = answer
          ..onRequest = answer;
        return a.run(a.core.share.start(notice: testNotice));
      }

      expect(startWith(LocationAccess.denied), ShareStart.permissionDenied);
      expect(
        startWith(LocationAccess.serviceOff),
        ShareStart.locationServiceOff,
      );
      expect(startWith(LocationAccess.unsupported), ShareStart.unsupported);
      expect(a.share.on, isFalse);
      expect(a.fake.location.isWatching, isFalse);
      expect(world.relay.isSharing(a.id), isFalse);

      // Once access is given, the same switch works.
      expect(startWith(LocationAccess.granted), ShareStart.started);
    });
  });

  group('a dishonest relay', () {
    test('cannot replay an old position', () {
      inWorld((world) {
        final a = world.device();
        final b = world.device();
        world.match(a, b);
        a
          ..startSharing()
          ..fix(35.70, 51.39, speed: 8);
        final first = world.relay.locsFrom(a.id).single;
        world.elapse(const Duration(seconds: 6));
        a.fix(35.71, 51.39, speed: 8);
        expect(b.viewOf(a)!.fix!.point, const GeoPoint(35.71, 51.39));

        world.relay.inject(b.id, {
          't': 'loc',
          'from': a.id,
          'sid': first['sid'],
          'seq': first['seq'],
          'box': first['box'],
          'at': world.clock.now().millisecondsSinceEpoch + 60000,
        });
        world.settle();

        expect(b.viewOf(a)!.fix!.point, const GeoPoint(35.71, 51.39));
      });
    });

    test('cannot hand a receiver a key of its own', () {
      inWorld((world) {
        final a = world.device();
        final b = world.device();
        final attacker = world.device();
        world.match(a, b);

        // The relay seals a key of its own to B and claims A sent it. It
        // can sign only with a key that is not A's.
        final sid = b64(List.filled(16, 9));
        final key = List.filled(32, 7);
        late SealedSessionKey forged;
        late String box;
        final attackerKeys = attacker.core.identity.state.value!.keys;
        final bEnc = b.core.identity.state.value!.keys.encPublic;
        b.run(
          Future(() async {
            forged = await sealSessionKey(
              sender: attackerKeys,
              senderId: a.id,
              recipientId: b.id,
              recipientEncPublic: bEnc,
              sid: sid,
              sessionKey: key,
              random: Uint8List.new,
            );
            box = await sealLocation(
              sessionKey: key,
              senderId: a.id,
              sid: sid,
              seq: 1,
              payload: const LocationPayload(
                lat: 1,
                lon: 1,
                accuracyMeters: 1,
                fixTimeMs: 0,
                nextSeconds: 10,
              ),
            );
          }),
        );
        world.relay
          ..inject(b.id, {
            't': 'presence',
            'userId': a.id,
            'online': true,
            'sharing': true,
          })
          ..inject(b.id, {
            't': 'share_key',
            'from': a.id,
            'sid': sid,
            'key': forged.key,
            'sig': forged.sig,
          })
          ..inject(b.id, {
            't': 'loc',
            'from': a.id,
            'sid': sid,
            'seq': 1,
            'box': box,
            'at': world.clock.now().millisecondsSinceEpoch,
          });
        world.settle();

        expect(b.viewOf(a)!.hasMarker, isFalse);
      });
    });

    test('cannot show a position of someone who is not a match', () {
      inWorld((world) {
        final a = world.device();
        final b = world.device();
        world.relay
          ..inject(b.id, {
            't': 'presence',
            'userId': a.id,
            'online': true,
            'sharing': true,
          })
          ..inject(b.id, {
            't': 'loc',
            'from': a.id,
            'sid': 'AAAAAAAAAAAAAAAAAAAAAA',
            'seq': 1,
            'box': 'AAAA',
            'at': 1,
          });
        world.settle();

        expect(b.core.peers.views.value, isEmpty);
      });
    });
  });

  test('age is measured on the relay clock, not the device clock', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a
        ..startSharing()
        ..fix(35.7, 51.39);

      // The relay's clock is an hour ahead of both devices' clocks; a
      // device that trusted its own clock would call this an hour old.
      expect(b.viewOf(a)!.status, PeerStatus.sharing);
      expect(b.viewOf(a)!.age!.inSeconds, lessThan(5));
    }, relayClockAhead: const Duration(hours: 1));
  });
}
