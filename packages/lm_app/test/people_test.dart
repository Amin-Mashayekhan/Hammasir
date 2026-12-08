import 'package:flutter_test/flutter_test.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_core/lm_core.dart';

import 'support/world.dart';

void main() {
  test('a mistyped id is refused on the device, nothing is sent', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      final before = world.relay.received.length;
      // One character of a real id changed.
      final wrong = b.id.replaceRange(0, 1, b.id[0] == 'Z' ? 'Y' : 'Z');

      expect(a.run(a.core.people.ask('')), PeopleError.badId);
      expect(a.run(a.core.people.ask('ABC')), PeopleError.badId);
      expect(a.run(a.core.people.ask(wrong)), PeopleError.badId);
      expect(a.run(a.core.people.ask(a.id)), PeopleError.self);
      expect(world.relay.received, hasLength(before));
    });
  });

  test('ask, see, accept: both sides list each other', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();

      // Typed the way people write it: dashes, lower case, Persian digits.
      final typed = UserId.parse(b.id).display.toLowerCase();
      expect(a.run(a.core.people.ask(typed)), isNull);
      expect(a.core.people.state.value.outgoing.single.userId, b.id);
      expect(b.core.people.state.value.incoming.single.userId, a.id);

      expect(b.run(b.core.people.accept(a.id)), isNull);
      expect(a.core.people.state.value.isMatch(b.id), isTrue);
      expect(b.core.people.state.value.isMatch(a.id), isTrue);
      expect(a.core.people.state.value.outgoing, isEmpty);
      expect(b.core.people.state.value.incoming, isEmpty);
      expect(a.viewOf(b)!.status, PeerStatus.online);
    });
  });

  test('asking twice is caught on the device', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      expect(a.run(a.core.people.ask(b.id)), isNull);
      expect(a.run(a.core.people.ask(b.id)), PeopleError.alreadyAsked);
      world.match(a, b);
      expect(a.run(a.core.people.ask(b.id)), PeopleError.alreadyMatched);
    });
  });

  test('two people asking each other are matched at once', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      expect(a.run(a.core.people.ask(b.id)), isNull);
      expect(b.run(b.core.people.ask(a.id)), isNull);

      expect(a.core.people.state.value.isMatch(b.id), isTrue);
      expect(b.core.people.state.value.isMatch(a.id), isTrue);
      expect(a.core.people.state.value.outgoing, isEmpty);
      expect(b.core.people.state.value.outgoing, isEmpty);
    });
  });

  test('a rejected request: the asker is not told', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      a.run(a.core.people.ask(b.id));

      expect(b.run(b.core.people.reject(a.id)), isNull);
      expect(b.core.people.state.value.incoming, isEmpty);
      expect(a.core.people.state.value.outgoing.single.userId, b.id);
    });
  });

  test('asking an id that does not exist looks the same as any other', () {
    inWorld((world) {
      final a = world.device();
      const nobody = 'ABCDEFGHB';
      expect(UserId.tryParse(nobody), isNotNull);

      expect(a.run(a.core.people.ask(nobody)), isNull);
      expect(a.core.people.state.value.outgoing.single.userId, nobody);
    });
  });

  test('a cancelled request disappears on the other side', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      a.run(a.core.people.ask(b.id));

      expect(a.run(a.core.people.cancel(b.id)), isNull);
      expect(a.core.people.state.value.outgoing, isEmpty);
      expect(b.core.people.state.value.incoming, isEmpty);
    });
  });

  test('blocking removes the request and stops new ones; unblock undoes', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      a.run(a.core.people.ask(b.id));

      expect(b.run(b.core.people.block(a.id)), isNull);
      expect(b.core.people.state.value.incoming, isEmpty);
      expect(b.core.people.state.value.blocked, [a.id]);
      expect(b.run(b.core.people.ask(a.id)), PeopleError.blockedByMe);

      // The blocked side cannot tell: its request is accepted as always.
      a.run(a.core.people.cancel(b.id));
      expect(a.run(a.core.people.ask(b.id)), isNull);
      expect(b.core.people.state.value.incoming, isEmpty);

      expect(b.run(b.core.people.unblock(a.id)), isNull);
      expect(b.core.people.state.value.blocked, isEmpty);
    });
  });

  test('requests made while the other side was away arrive on connect', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device()..close();
      a.run(a.core.people.ask(b.id));

      b.open();
      expect(b.core.people.state.value.synced, isTrue);
      expect(b.core.people.state.value.incoming.single.userId, a.id);
    });
  });

  test('a match removed while this device was away is gone on connect', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      b.close();
      a.run(a.core.people.remove(b.id));

      b.open();
      expect(b.core.people.state.value.matches, isEmpty);
      expect(b.viewOf(a), isNull);
    });
  });

  test('nicknames and asked ids stay on the device and survive a restart', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      final c = world.device();
      world.match(a, b);
      a.run(a.core.people.ask(c.id));
      a.core.people
        ..rename(b.id, '  Sara of the mountains  ')
        ..rename(c.id, 'x' * 100);
      world.settle();

      expect(a.core.people.state.value.nameOf(b.id), 'Sara of the mountains');
      expect(
        a.core.people.state.value.nicknames[c.id],
        hasLength(PeopleController.maxNicknameLength),
      );
      final sent = world.relay.received.map((e) => '${e.frame}').join('\n');
      expect(sent, isNot(contains('Sara')));

      a
        ..close()
        ..open();
      expect(a.core.people.state.value.nameOf(b.id), 'Sara of the mountains');
      expect(a.core.people.state.value.outgoing.single.userId, c.id);

      a.core.people.rename(b.id, ' ');
      expect(
        a.core.people.state.value.nameOf(b.id),
        UserId.parse(b.id).display,
      );
    });
  });

  test('the lists are marked as not current while the relay is away', () {
    inWorld((world) {
      final a = world.device();
      final b = world.device();
      world.match(a, b);
      world.relay
        ..reachable = false
        ..dropAll();
      world.settle();

      expect(a.core.people.state.value.synced, isFalse);
      expect(a.core.people.state.value.isMatch(b.id), isTrue);
      expect(a.viewOf(b)!.status, PeerStatus.offline);
    });
  });
}
