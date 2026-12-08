import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lm_app/l10n/gen/app_localizations.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_core/lm_core.dart';

const Color routeColor = Color(0xFF123456);

const Person sara = Person(
  userId: 'ABCDEFGH2',
  signPub: 'sign',
  encPub: 'enc',
  sinceMs: 1,
);
const Person omid = Person(
  userId: 'MNPQRSTU3',
  signPub: 'sign',
  encPub: 'enc',
  sinceMs: 2,
);

PeerView viewAt(
  GeoPoint point, {
  PeerStatus status = PeerStatus.sharing,
  Duration age = const Duration(seconds: 3),
}) => PeerView(
  status: status,
  fix: PeerFix(
    point: point,
    accuracyMeters: 10,
    serverAtMs: 1000,
    nextSeconds: 5,
  ),
  age: age,
);

MapScene sceneOf({
  PeopleState people = const PeopleState(),
  Map<String, PeerView> peers = const {},
  GeoPoint? me,
  RoutePlan? route,
  GeoPoint? destination,
  void Function(String userId)? onPeerTap,
}) => buildMapScene(
  people: people,
  peers: peers,
  routeColor: routeColor,
  me: me,
  route: route,
  destination: destination,
  onPeerTap: onPeerTap,
);

PeerMarker peerMarkerOf(MapScene scene, Person person) =>
    scene.markers
            .singleWhere((marker) => marker.id == MapIds.peer(person.userId))
            .child
        as PeerMarker;

void main() {
  const here = GeoPoint(35.70, 51.39);
  const there = GeoPoint(35.71, 51.40);

  group('buildMapScene', () {
    test('with nothing known draws nothing', () {
      final scene = sceneOf();
      expect(scene.markers, isEmpty);
      expect(scene.lines, isEmpty);
    });

    test('draws a marker only for a match that has a position', () {
      final scene = sceneOf(
        people: const PeopleState(matches: [sara, omid]),
        peers: {
          sara.userId: viewAt(there),
          omid.userId: const PeerView(status: PeerStatus.online),
          // Someone who is not (or no longer) a match.
          'WXYZ23456': viewAt(here),
        },
      );
      expect(scene.markers.map((m) => m.id), [MapIds.peer(sara.userId)]);
      expect(scene.markers.single.point, there);
      expect(scene.markers.single.size, PeerMarker.size);
    });

    test('a current position is not old; any other one is, with its age', () {
      final scene = sceneOf(
        people: const PeopleState(matches: [sara, omid]),
        peers: {
          sara.userId: viewAt(there),
          omid.userId: viewAt(
            here,
            status: PeerStatus.offline,
            age: const Duration(minutes: 4),
          ),
        },
      );
      expect(peerMarkerOf(scene, sara).old, isFalse);
      expect(peerMarkerOf(scene, omid).old, isTrue);
      expect(peerMarkerOf(scene, omid).age, const Duration(minutes: 4));

      final stale = sceneOf(
        people: const PeopleState(matches: [sara]),
        peers: {sara.userId: viewAt(there, status: PeerStatus.sharingStale)},
      );
      expect(peerMarkerOf(stale, sara).old, isTrue);
    });

    test('names a marker by the nickname, else by the id', () {
      final people = PeopleState(
        matches: const [sara, omid],
        nicknames: {sara.userId: 'سارا'},
      );
      final scene = sceneOf(
        people: people,
        peers: {sara.userId: viewAt(there), omid.userId: viewAt(here)},
      );
      expect(peerMarkerOf(scene, sara).label, 'س');
      expect(peerMarkerOf(scene, sara).name, 'سارا');
      expect(peerMarkerOf(scene, omid).label, 'MN');
      expect(peerMarkerOf(scene, omid).name, people.nameOf(omid.userId));
    });

    test('a tap on a marker tells whose it is', () {
      final tapped = <String>[];
      final scene = sceneOf(
        people: const PeopleState(matches: [sara]),
        peers: {sara.userId: viewAt(there)},
        onPeerTap: tapped.add,
      );
      peerMarkerOf(scene, sara).onTap!();
      expect(tapped, [sara.userId]);
    });

    test('puts the destination below and this device on top', () {
      final scene = sceneOf(
        people: const PeopleState(matches: [sara]),
        peers: {sara.userId: viewAt(there)},
        me: here,
        destination: there,
      );
      expect(scene.markers.map((m) => m.id), [
        MapIds.destination,
        MapIds.peer(sara.userId),
        MapIds.me,
      ]);
      expect(scene.markers.last.point, here);
      expect(scene.markers.last.child, isA<MeMarker>());
      expect(scene.markers.first.child, isA<DestinationMarker>());
    });

    test('draws the route as one line', () {
      RoutePlan plan(List<GeoPoint> shape) => RoutePlan(
        mode: TravelMode.car,
        shape: shape,
        maneuvers: const [],
        lengthMeters: 100,
        durationSeconds: 60,
      );
      final scene = sceneOf(route: plan(const [here, there]));
      expect(scene.lines.single.id, MapIds.route);
      expect(scene.lines.single.points, const [here, there]);
      expect(scene.lines.single.color, routeColor);

      expect(sceneOf(route: plan(const [here])).lines, isEmpty);
    });
  });

  group('a person on the map', () {
    Future<void> pump(WidgetTester tester, PeerMarker marker, String code) =>
        tester.pumpWidget(
          MaterialApp(
            locale: Locale(code),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Center(
              child: SizedBox.fromSize(size: PeerMarker.size, child: marker),
            ),
          ),
        );

    testWidgets('an old position carries a clock sign and its age', (
      tester,
    ) async {
      await pump(
        tester,
        const PeerMarker(
          name: 'سارا',
          label: 'س',
          old: true,
          age: Duration(minutes: 4),
        ),
        'fa',
      );
      expect(find.byIcon(Icons.history), findsOneWidget);
      expect(find.text(FaText.ago(const Duration(minutes: 4))), findsOneWidget);
      expect(find.text('س'), findsOneWidget);
      final fa = lookupAppLocalizations(const Locale('fa'));
      expect(
        tester.widget<Tooltip>(find.byType(Tooltip)).message,
        'سارا · ${fa.statusLastSeen(FaText.ago(const Duration(minutes: 4)))}',
      );

      await pump(
        tester,
        const PeerMarker(
          name: 'Sara',
          label: 'S',
          old: true,
          age: Duration(minutes: 4),
        ),
        'en',
      );
      expect(find.text('4 min ago'), findsOneWidget);

      await pump(
        tester,
        const PeerMarker(
          name: 'سارة',
          label: 'س',
          old: true,
          age: Duration(minutes: 4),
        ),
        'ar',
      );
      expect(find.text('منذ 4 دقائق'), findsOneWidget);
    });

    testWidgets('a current position carries neither', (tester) async {
      await pump(
        tester,
        const PeerMarker(
          name: 'Sara',
          label: 'S',
          old: false,
          age: Duration(seconds: 3),
        ),
        'en',
      );
      expect(find.byIcon(Icons.history), findsNothing);
      expect(find.text('just now'), findsNothing);
      expect(find.text('S'), findsOneWidget);
    });
  });

  group('the wording of each language', () {
    test('Persian has Persian digits; Arabic and English keep Latin ones', () {
      expect(const Fmt(AppLanguage.fa).digits('20'), '۲۰');
      expect(const Fmt(AppLanguage.ar).digits('20'), '20');
      expect(const Fmt(AppLanguage.en).digits('20'), '20');
    });

    test('each language uses its own sentences', () {
      const turn = Maneuver(
        kind: ManeuverKind.right,
        lengthMeters: 100,
        durationSeconds: 10,
        beginShapeIndex: 0,
        endShapeIndex: 1,
        engineText: 'Turn right.',
      );
      for (final language in AppLanguage.values) {
        final fmt = Fmt(language);
        final expected = switch (language) {
          AppLanguage.fa => (
            FaText.distance(1540),
            FaText.duration(311),
            FaText.ago(const Duration(minutes: 4)),
            FaText.guidance(turn, distanceMeters: 200),
          ),
          AppLanguage.ar => (
            '1.5 كم',
            '5 دقائق',
            'منذ 4 دقائق',
            'بعد 200 م، انعطف يمينًا',
          ),
          AppLanguage.en => (
            '1.5 km',
            '5 min',
            '4 min ago',
            'In 200 m: Turn right.',
          ),
        };
        expect(
          (
            fmt.distance(1540),
            fmt.duration(311),
            fmt.ago(const Duration(minutes: 4)),
            fmt.guidance(turn, distanceMeters: 200),
          ),
          expected,
          reason: language.code,
        );
      }
    });
  });

  group('English wording', () {
    test('rounds distances like the Persian wording does', () {
      expect(EnText.distance(4), '4 m');
      expect(EnText.distance(123), '120 m');
      expect(EnText.distance(432), '450 m');
      expect(EnText.distance(1540), '1.5 km');
      expect(EnText.distance(2000), '2 km');
      expect(EnText.distance(12400), '12 km');
      expect(EnText.distance(double.nan), '0 m');
    });

    test('says how long', () {
      expect(EnText.duration(20), 'less than 1 min');
      expect(EnText.duration(311), '5 min');
      expect(EnText.duration(3600), '1 h');
      expect(EnText.duration(5400), '1 h 30 min');
    });

    test('says how long ago', () {
      expect(EnText.ago(const Duration(seconds: 4)), 'just now');
      expect(EnText.ago(const Duration(seconds: 40)), '40 s ago');
      expect(EnText.ago(const Duration(minutes: 4)), '4 min ago');
      expect(EnText.ago(const Duration(hours: 3)), '3 h ago');
      expect(EnText.ago(const Duration(days: 2)), '2 d ago');
    });

    test('uses the engine sentence, or its own for the kind of turn', () {
      Maneuver turn({String? engineText, String? street}) => Maneuver(
        kind: ManeuverKind.right,
        lengthMeters: 100,
        durationSeconds: 10,
        beginShapeIndex: 0,
        endShapeIndex: 1,
        streetName: street,
        engineText: engineText,
      );
      expect(
        EnText.guidance(turn(engineText: 'Turn right onto A.')),
        'Turn right onto A.',
      );
      expect(
        EnText.guidance(turn(street: 'Fatemi')),
        'Turn right onto Fatemi.',
      );
      expect(EnText.guidance(turn()), 'Turn right.');
      expect(
        EnText.guidance(turn(), distanceMeters: 200),
        'In 200 m: Turn right.',
      );
      expect(EnText.guidance(turn(), distanceMeters: 12), 'Turn right.');
    });

    test('has a sentence for every kind of maneuver', () {
      for (final kind in ManeuverKind.values) {
        final text = EnText.guidance(
          Maneuver(
            kind: kind,
            lengthMeters: 0,
            durationSeconds: 0,
            beginShapeIndex: 0,
            endShapeIndex: 0,
          ),
        );
        expect(text, isNotEmpty, reason: kind.name);
      }
    });
  });
}
