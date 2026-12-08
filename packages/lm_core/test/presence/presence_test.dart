import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

PeerFix fix(int atSeconds, {int nx = 10}) => PeerFix(
  point: const GeoPoint(35.7, 51.4),
  accuracyMeters: 10,
  serverAtMs: atSeconds * 1000,
  nextSeconds: nx,
);

void main() {
  group('staleAfter', () {
    test('is never shorter than 60 s', () {
      expect(staleAfter(5), const Duration(seconds: 60));
      expect(staleAfter(10), const Duration(seconds: 60));
      expect(staleAfter(30), const Duration(seconds: 60));
      expect(staleAfter(-4), const Duration(seconds: 60));
    });

    test('follows the interval the sender announced, plus 30 s', () {
      expect(staleAfter(60), const Duration(seconds: 90));
      expect(staleAfter(120), const Duration(seconds: 150));
    });
  });

  // The reference table of the plan (§12, item 4): a sequence of events with
  // times, and what must be shown at each moment. Times are seconds on the
  // relay's clock.
  group('timeline of one match', () {
    var state = const PeerState();

    PeerView at(int seconds) => viewOf(state, seconds * 1000);

    setUp(() => state = const PeerState());

    test('never seen: offline, no marker', () {
      expect(at(0).status, PeerStatus.offline);
      expect(at(0).hasMarker, isFalse);
    });

    test('connects without sharing: online, no marker', () {
      state = state.onPresence(online: true, sharing: false);
      expect(at(1).status, PeerStatus.online);
      expect(at(1).hasMarker, isFalse);
    });

    test('starts sharing: no marker until the first position arrives', () {
      state = state.onPresence(online: true, sharing: true);
      expect(at(2).status, PeerStatus.sharing);
      expect(at(2).hasMarker, isFalse);
      state = state.onFix(fix(3));
      expect(at(3).status, PeerStatus.sharing);
      expect(at(3).hasMarker, isTrue);
      expect(at(3).markerIsOld, isFalse);
      expect(at(3).age, Duration.zero);
    });

    test('moving sender: current up to 60 s, old after', () {
      state = state.onPresence(online: true, sharing: true).onFix(fix(100));
      expect(at(160).status, PeerStatus.sharing);
      expect(at(161).status, PeerStatus.sharingStale);
      expect(at(161).markerIsOld, isTrue);
      expect(at(161).age, const Duration(seconds: 61));
      // The next position makes it current again.
      state = state.onFix(fix(170));
      expect(at(171).status, PeerStatus.sharing);
    });

    test('parked sender (one position a minute) does not flicker', () {
      state = state
          .onPresence(online: true, sharing: true)
          .onFix(fix(100, nx: 60));
      expect(at(160).status, PeerStatus.sharing);
      expect(at(175).status, PeerStatus.sharing);
      expect(at(190).status, PeerStatus.sharing);
      expect(at(191).status, PeerStatus.sharingStale);
    });

    test('switches sharing off: the marker goes at once', () {
      state = state.onPresence(online: true, sharing: true).onFix(fix(100));
      state = state.onPresence(online: true, sharing: false);
      expect(at(101).status, PeerStatus.online);
      expect(at(101).hasMarker, isFalse);
      expect(state.lastFix, isNull, reason: 'the last point is forgotten');
    });

    test('goes offline while sharing: last position stays, marked old', () {
      state = state.onPresence(online: true, sharing: true).onFix(fix(100));
      state = state.onPresence(online: false, sharing: false);
      expect(at(105).status, PeerStatus.offline);
      expect(at(105).hasMarker, isTrue);
      expect(at(105).markerIsOld, isTrue);
      expect(at(105).age, const Duration(seconds: 5));
    });

    test('comes back without sharing: the old position is forgotten', () {
      state = state.onPresence(online: true, sharing: true).onFix(fix(100));
      state = state.onPresence(online: false, sharing: false);
      state = state.onPresence(online: true, sharing: false);
      expect(at(200).status, PeerStatus.online);
      expect(at(200).hasMarker, isFalse);
    });

    test('comes back sharing: old position shown as old until a new one', () {
      state = state.onPresence(online: true, sharing: true).onFix(fix(100));
      state = state.onPresence(online: false, sharing: false);
      state = state.onPresence(online: true, sharing: true);
      expect(at(300).status, PeerStatus.sharingStale);
      state = state.onFix(fix(301));
      expect(at(302).status, PeerStatus.sharing);
    });

    test('a position repairs a missed presence message', () {
      state = state.onFix(fix(50));
      expect(state.online, isTrue);
      expect(state.sharing, isTrue);
      expect(at(51).status, PeerStatus.sharing);
    });

    test('a position older than the one shown is ignored', () {
      state = state.onFix(fix(100));
      final before = state;
      state = state.onFix(fix(90));
      expect(state, before);
    });

    test('a clock estimate that moved back never gives a negative age', () {
      state = state.onPresence(online: true, sharing: true).onFix(fix(100));
      expect(at(99).age, Duration.zero);
      expect(at(99).status, PeerStatus.sharing);
    });
  });
}
