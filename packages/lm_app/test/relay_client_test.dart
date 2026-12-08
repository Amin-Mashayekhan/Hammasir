import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_core/lm_core.dart';

import 'support/world.dart';

void main() {
  test('a new device registers once and gets an id; keys are stored', () {
    inWorld((world) {
      final a = world.device();

      expect(a.core.relay.status.value.phase, RelayPhase.online);
      expect(UserId.tryParse(a.id), isNotNull);
      final stored = jsonDecode(
        a.fake.vault.values[IdentityController.vaultKey]!,
      ) as Map<String, dynamic>;
      expect(stored['userId'], a.id);
      expect(world.relay.userIds, [a.id]);
    });
  });

  test(
    'a lost answer to the first registration does not make two accounts',
    () {
      inWorld((world) {
        world.relay.loseNextRegisterAnswer = true;
        final a = world.device();
        world.elapse(const Duration(seconds: 10));

        expect(a.core.relay.isOnline, isTrue);
        expect(world.relay.userIds, [a.id]);
        expect(
          world.relay.received.where((e) => e.frame['t'] == 'register'),
          hasLength(2),
        );
      });
    },
  );

  test('the next start proves the same identity instead of a new one', () {
    inWorld((world) {
      final a = world.device();
      final id = a.id;
      a
        ..close()
        ..open();

      expect(a.id, id);
      expect(world.relay.userIds, [id]);
      expect(
        world.relay.received.map((e) => e.frame['t']),
        containsAllInOrder(['register', 'auth']),
      );
    });
  });

  test('nothing connects before the first-run page is accepted', () {
    inWorld((world) {
      final a = world.device(onboarded: false);
      world.elapse(const Duration(minutes: 5));

      expect(a.core.relay.status.value.halt, RelayHalt.notStarted);
      expect(world.relay.received, isEmpty);
      expect(a.fake.vault.values, isEmpty, reason: 'no keys made yet');

      a
        ..run(a.core.setRelayUrl(testRelayUrl))
        ..run(a.core.completeOnboarding());
      expect(a.core.relay.isOnline, isTrue);
    });
  });

  test('no relay address: stopped with that reason, no attempts', () {
    inWorld((world) {
      final a = world.device(onboarded: false);
      a.run(a.core.completeOnboarding());

      expect(a.core.relay.status.value.phase, RelayPhase.stopped);
      expect(a.core.relay.status.value.halt, RelayHalt.noEndpoint);

      a.run(a.core.setRelayUrl(testRelayUrl));
      expect(a.core.relay.isOnline, isTrue);
    });
  });

  test('attempts back off 1, 2, 4 ... 60 seconds and recover', () {
    inWorld((world) {
      final a = world.device();
      world.relay
        ..reachable = false
        ..dropAll();
      world.settle();
      expect(a.core.relay.status.value.phase, RelayPhase.waiting);

      // With the jitter fixed at its middle the waits are exact.
      final attempts = <int>[];
      void onStatus() {
        final status = a.core.relay.status.value;
        if (status.phase == RelayPhase.connecting) {
          attempts.add(world.async.elapsed.inSeconds);
        }
      }

      a.core.relay.status.addListener(onStatus);
      world.elapse(const Duration(minutes: 5));
      a.core.relay.status.removeListener(onStatus);

      final gaps = [
        for (var i = 1; i < attempts.length; i++) attempts[i] - attempts[i - 1],
      ];
      expect(gaps.take(6), [2, 4, 8, 16, 32, 60]);
      expect(gaps.skip(6).every((g) => g == 60), isTrue);

      world.relay.reachable = true;
      world.elapse(const Duration(seconds: 61));
      expect(a.core.relay.isOnline, isTrue);
      expect(a.core.relay.status.value.attempt, 0);
    });
  });

  test('replaced by another connection: stops until the user acts', () {
    inWorld((world) {
      final a = world.device();
      world.relay.drop(a.id, CloseCodes.replaced);
      world.elapse(const Duration(minutes: 3));

      expect(a.core.relay.status.value.phase, RelayPhase.stopped);
      expect(a.core.relay.status.value.halt, RelayHalt.replaced);

      a.core.relay.restart();
      world.settle();
      expect(a.core.relay.isOnline, isTrue);
    });
  });

  test('an account the relay does not know: stops, then can be replaced', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      final oldId = a.id;
      world.relay.forgetUser(oldId);
      world.elapse(const Duration(seconds: 5));

      expect(a.core.relay.status.value.halt, RelayHalt.authFailed);
      world.elapse(const Duration(minutes: 3));
      expect(a.core.relay.status.value.phase, RelayPhase.stopped);

      a.run(a.core.replaceLostAccount());
      expect(a.core.relay.isOnline, isTrue);
      expect(a.id, isNot(oldId));
      expect(a.core.people.state.value.matches, isEmpty);
    });
  });

  test('a relay that speaks only a newer protocol: update required', () {
    inWorld((world) {
      world.relay
        ..protoMin = 2
        ..protoMax = 3;
      final a = world.device();
      world.elapse(const Duration(minutes: 3));

      expect(a.core.relay.status.value.phase, RelayPhase.stopped);
      expect(a.core.relay.status.value.halt, RelayHalt.updateRequired);
      expect(world.relay.received, isEmpty, reason: 'it did not even try');
    });
  });

  test('a request fails with "offline" when the connection is lost', () {
    inWorld((world) {
      final a = world.device();
      world.relay
        ..reachable = false
        ..dropAll();
      world.settle();

      expect(a.run(a.core.people.ask('ABC-DEF-GHB')), PeopleError.offline);
    });
  });

  test(
    'an idle connection is kept and checked; time to the relay is known',
    () {
      inWorld((world) {
        final a = world.device();
        world.elapse(const Duration(minutes: 10));

        expect(a.core.relay.isOnline, isTrue);
        expect(a.run(a.core.relay.ping()), isNotNull);
      });
    },
  );

  test('the relay clock is followed, not the device clock', () {
    inWorld((world) {
      final a = world.device();
      world.elapse(const Duration(seconds: 90));

      final device = world.clock.now().millisecondsSinceEpoch;
      final offset = a.core.relay.serverNowMs() - device;
      expect(offset, closeTo(const Duration(hours: 2).inMilliseconds, 1000));
    }, relayClockAhead: const Duration(hours: 2));
  });

  test('a hidden app that is not sharing lets go of the connection', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);

      a.core.setVisible(visible: false);
      world.settle();
      expect(world.relay.isConnected(a.id), isFalse);
      expect(b.viewOf(a)!.status, PeerStatus.offline);

      a.core.setVisible(visible: true);
      world.settle();
      expect(world.relay.isConnected(a.id), isTrue);

      // While sharing, hiding the app keeps the connection.
      a
        ..startSharing()
        ..core.setVisible(visible: false);
      world.settle();
      expect(world.relay.isConnected(a.id), isTrue);
      a.core.stopSharing();
      world.settle();
      expect(world.relay.isConnected(a.id), isFalse);
    });
  });

  test('deleting the account wipes the relay and the device', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      a.core.people.rename(b.id, 'Sara');
      world.settle();
      final id = a.id;

      expect(a.run(a.core.deleteAccount()), isNull);
      world.elapse(const Duration(minutes: 2));

      expect(world.relay.userIds, [b.id]);
      expect(a.fake.vault.values, isEmpty);
      expect(a.fake.store.documents.keys, [SettingsController.storeName]);
      expect(a.core.settings.value.onboarded, isFalse);
      expect(a.core.identity.state.value, isNull);
      expect(a.core.relay.status.value.phase, RelayPhase.stopped);
      expect(b.core.people.state.value.matches, isEmpty);
      expect(world.relay.isConnected(id), isFalse);
    });
  });

  test('deleting the account while offline changes nothing', () {
    inWorld((world) {
      final a = world.device();
      world.relay
        ..reachable = false
        ..dropAll();
      world.settle();

      expect(a.run(a.core.deleteAccount()), AccountError.offline);
      expect(a.core.identity.userId, isNotNull);
      expect(a.core.settings.value.onboarded, isTrue);
    });
  });
}
