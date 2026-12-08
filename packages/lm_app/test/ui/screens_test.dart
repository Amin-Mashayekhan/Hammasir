import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_app/src/ui/onboarding/onboarding_screen.dart';
import 'package:lm_app/src/ui/people/people_screen.dart';
import 'package:lm_app/src/ui/search/search_screen.dart';
import 'package:lm_app/src/ui/settings/settings_screen.dart';
import 'package:lm_app/testing.dart';
import 'package:lm_core/lm_core.dart';

import 'support/ui_world.dart';

void main() {
  final fa = textsOf(AppLanguage.fa);
  final ar = textsOf(AppLanguage.ar);
  final en = textsOf(AppLanguage.en);

  group('first run', () {
    uiTest('nothing is built or connected before the user accepts', (
      tester,
      world,
    ) async {
      final device = await world.device(
        settings: const AppSettings(relayUrl: testRelayUrl),
      );
      await world.show(device);

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(FakeMapSurface), findsNothing);
      expect(world.relay.userIds, isEmpty);
      expect(device.fake.location.requests, 0);
      expect(find.text(fa.onboardingTitle), findsOneWidget);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
        const Locale('fa'),
      );
      expect(
        Directionality.of(tester.element(find.byType(OnboardingScreen))),
        TextDirection.rtl,
      );

      await tapKey(tester, 'language-en');
      await world.settle();
      expect(find.text(en.onboardingTitle), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(OnboardingScreen))),
        TextDirection.ltr,
      );
      expect(world.relay.userIds, isEmpty);

      // The button is below everything the user is told.
      await scrollTo(tester, 'onboarding-accept', OnboardingScreen);
      expect(find.text(en.onboardingAccept), findsOneWidget);
      await tapKey(tester, 'onboarding-accept');
      await world.settle();
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(FakeMapSurface), findsOneWidget);
      expect(device.core.settings.value.onboarded, isTrue);
      expect(world.relay.userIds, hasLength(1));
    });
    uiTest('Arabic can be chosen on the first page and reads right to left', (
      tester,
      world,
    ) async {
      final device = await world.device(
        settings: const AppSettings(relayUrl: testRelayUrl),
      );
      await world.show(device);
      expect(find.text('العربية'), findsOneWidget);

      await tapKey(tester, 'language-ar');
      await world.settle();
      expect(find.text(ar.onboardingTitle), findsOneWidget);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
        const Locale('ar'),
      );
      expect(
        Directionality.of(tester.element(find.byType(OnboardingScreen))),
        TextDirection.rtl,
      );
      expect(device.core.settings.value.language, AppLanguage.ar);
      expect(world.relay.userIds, isEmpty);
    });

    uiTest('a first run speaks the device language; the choice then stays', (
      tester,
      world,
    ) async {
      final device = await world.device(
        firstRun: true,
        deviceLanguages: const ['de', 'ar', 'en'],
      );
      await world.show(device);
      expect(find.text(ar.onboardingTitle), findsOneWidget);
      expect(device.core.settings.value.language, AppLanguage.ar);

      await scrollTo(tester, 'onboarding-accept', OnboardingScreen);
      await tapKey(tester, 'onboarding-accept');
      await world.settle();
      expect(find.text(ar.shareTitleOff), findsOneWidget);

      // The device is switched to English; the app keeps what was stored.
      await tester.pumpWidget(const SizedBox());
      device.close();
      device.fake.deviceLanguages = const ['en'];
      await device.open();
      await world.show(device);
      expect(find.text(ar.shareTitleOff), findsOneWidget);
      expect(device.core.settings.value.language, AppLanguage.ar);
    });

    uiTest('a device in a language the app does not have opens in Persian', (
      tester,
      world,
    ) async {
      final device = await world.device(
        firstRun: true,
        deviceLanguages: const ['de', 'tr'],
      );
      await world.show(device);
      expect(find.text(fa.onboardingTitle), findsOneWidget);
    });
  });

  group('the sharing switch', () {
    uiTest('explains first, then shows the bar with Stop until stopped', (
      tester,
      world,
    ) async {
      final a = await world.device();
      final b = await world.device();
      await world.match(a, b);
      await world.show(a);

      expect(find.text(fa.shareTitleOff), findsOneWidget);
      expect(byKey('share-bar'), findsNothing);

      await tapKey(tester, 'share-toggle');
      await world.turnPage();
      expect(find.text(fa.shareExplainWho), findsOneWidget);
      expect(find.text(fa.shareExplainBackground), findsOneWidget);
      expect(a.core.share.state.value.on, isFalse);
      expect(world.relay.isSharing(a.id), isFalse);

      await tapKey(tester, 'share-confirm');
      await world.turnPage();
      expect(a.core.settings.value.shareExplained, isTrue);
      expect(a.core.share.state.value.on, isTrue);
      expect(world.relay.isSharing(a.id), isTrue);
      expect(byKey('share-bar'), findsOneWidget);
      expect(find.text(fa.shareOnTitle(1)), findsOneWidget);
      expect(find.text(fa.shareLineRecipients(1)), findsOneWidget);
      expect(find.text(fa.shareStop), findsOneWidget);
      // The notice the system shows is in the user's language.
      expect(
        a.fake.location.watches.last.background?.title,
        fa.shareNoticeTitle,
      );

      await tapKey(tester, 'share-stop');
      await world.settle();
      expect(byKey('share-bar'), findsNothing);
      expect(find.text(fa.shareTitleOff), findsOneWidget);
      expect(a.core.share.state.value.on, isFalse);
      expect(world.relay.isSharing(a.id), isFalse);

      // The second time there is nothing left to explain.
      await tapKey(tester, 'share-toggle');
      await world.turnPage();
      expect(find.text(fa.shareExplainWho), findsNothing);
      expect(byKey('share-bar'), findsOneWidget);
      expect(world.relay.isSharing(a.id), isTrue);
    });

    uiTest('cancelling the explanation switches nothing on', (
      tester,
      world,
    ) async {
      final a = await world.device();
      await world.show(a);
      await tapKey(tester, 'share-toggle');
      await world.turnPage();
      await tester.tap(find.text(fa.cancel));
      await world.turnPage();

      expect(a.core.share.state.value.on, isFalse);
      expect(a.core.settings.value.shareExplained, isFalse);
      expect(byKey('share-bar'), findsNothing);
    });

    uiTest('with no people it says nobody can see it and leads to People', (
      tester,
      world,
    ) async {
      final a = await world.device(
        settings: const AppSettings(
          onboarded: true,
          shareExplained: true,
          relayUrl: testRelayUrl,
        ),
      );
      await world.show(a);
      await tapKey(tester, 'share-toggle');
      await world.settle();

      expect(find.text(fa.shareOnNobody), findsOneWidget);
      await tapKey(tester, 'share-add-people');
      await world.turnPage();
      expect(find.byType(PeopleScreen), findsOneWidget);
    });

    uiTest('where sending stops with the screen off, it says so', (
      tester,
      world,
    ) async {
      final a = await world.device(
        capabilities: const PlatformCapabilities(
          sharesWithScreenOff: false,
          keysInSystemKeyStore: false,
          sendsOwnUserAgent: false,
        ),
      );
      await world.show(a);
      await tapKey(tester, 'share-toggle');
      await world.turnPage();

      expect(find.text(fa.shareExplainForeground), findsOneWidget);
      expect(find.text(fa.shareExplainBackground), findsNothing);
    });

    uiTest('a refused permission is said in words and nothing is shared', (
      tester,
      world,
    ) async {
      final a = await world.device(
        settings: const AppSettings(
          onboarded: true,
          shareExplained: true,
          relayUrl: testRelayUrl,
        ),
      );
      a.fake.location
        ..access = LocationAccess.denied
        ..onRequest = LocationAccess.denied;
      await world.show(a);

      await tapKey(tester, 'share-toggle');
      await world.turnPage();
      expect(find.text(fa.locationDenied), findsOneWidget);
      expect(byKey('share-bar'), findsNothing);
      expect(a.core.share.state.value.on, isFalse);
      expect(world.relay.isSharing(a.id), isFalse);

      // Refused for good: the way out is the device's settings.
      a.fake.location.access = LocationAccess.deniedForever;
      await tapKey(tester, 'share-toggle');
      await world.turnPage();
      expect(find.text(fa.locationDeniedForever), findsOneWidget);
      await tester.tap(find.text(fa.openDeviceSettings));
      await world.settle();
      expect(a.fake.location.settingsOpened, 1);
      expect(a.core.share.state.value.on, isFalse);

      a.fake.location.access = LocationAccess.serviceOff;
      await tapKey(tester, 'share-toggle');
      await world.turnPage();
      expect(find.text(fa.locationServiceOff), findsOneWidget);
    });
  });

  group('the map', () {
    uiTest('shows a match while they share, and as old once they are gone', (
      tester,
      world,
    ) async {
      final a = await world.device();
      final b = await world.device();
      await world.match(a, b);
      await world.show(a);
      final marker = byKey('marker:${MapIds.peer(b.id)}');
      expect(marker, findsNothing);

      await b.startSharing();
      await b.fix(35.71, 51.40);
      expect(marker, findsOneWidget);
      PeerMarker shown() => tester.widget<PeerMarker>(
        find.descendant(of: marker, matching: find.byType(PeerMarker)),
      );
      expect(shown().old, isFalse);
      expect(find.byIcon(Icons.history), findsNothing);

      world.relay.drop(b.id);
      await world.settle();
      b.close();
      await world.elapse(const Duration(minutes: 4));

      expect(marker, findsOneWidget);
      expect(shown().old, isTrue);
      expect(find.byIcon(Icons.history), findsOneWidget);
      expect(find.text(FaText.ago(const Duration(minutes: 4))), findsOneWidget);
    });

    uiTest('removes the marker when the other one presses Stop', (
      tester,
      world,
    ) async {
      final a = await world.device();
      final b = await world.device();
      await world.match(a, b);
      await world.show(a);
      await b.startSharing();
      await b.fix(35.71, 51.40);
      expect(byKey('marker:${MapIds.peer(b.id)}'), findsOneWidget);

      b.core.stopSharing();
      await world.settle();
      expect(byKey('marker:${MapIds.peer(b.id)}'), findsNothing);
    });

    uiTest('shows this device once its position is known', (
      tester,
      world,
    ) async {
      final a = await world.device();
      await world.show(a);
      expect(a.fake.location.isWatching, isTrue);
      expect(a.fake.location.requests, 0, reason: 'asked without a tap');
      expect(byKey('marker:${MapIds.me}'), findsNothing);

      await a.fix(35.70, 51.39);
      expect(byKey('marker:${MapIds.me}'), findsOneWidget);
    });

    uiTest('opens the data owners page from the attribution line', (
      tester,
      world,
    ) async {
      final a = await world.device();
      await world.show(a);
      expect(
        find.text('OpenFreeMap © OpenMapTiles · Data from OpenStreetMap'),
        findsOneWidget,
      );
      await tapKey(tester, 'attribution');
      await world.settle();
      expect(a.fake.links.opened, [AppConfig.osmCopyrightUrl]);
    });

    uiTest('says so when the device cannot draw the map, and keeps that '
        'sentence over a later loading failure', (tester, world) async {
      final a = await world.device();
      await world.show(a);
      MapSurfaceConfig config() =>
          tester.widget<FakeMapSurface>(find.byType(FakeMapSurface)).config;

      config().onCannotDraw!('no Vulkan');
      await world.settle();
      expect(byKey('map-error-cannotDraw'), findsOneWidget);
      expect(find.text(fa.mapCannotDraw), findsOneWidget);

      config().onError!('no network');
      await world.settle();
      expect(byKey('map-error-cannotDraw'), findsOneWidget);
      expect(byKey('map-error-notLoaded'), findsNothing);

      // The rest of the screen still works.
      expect(byKey('share-toggle'), findsOneWidget);
      await tester.tap(find.byTooltip(fa.close).last);
      await world.settle();
      expect(byKey('map-error-cannotDraw'), findsNothing);
    });

    uiTest('a hidden app lets go of the relay and the sensor', (
      tester,
      world,
    ) async {
      final a = await world.device();
      await world.show(a);
      expect(world.relay.isConnected(a.id), isTrue);
      expect(a.fake.location.isWatching, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await world.settle();
      expect(world.relay.isConnected(a.id), isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await world.settle();
      expect(world.relay.isConnected(a.id), isFalse);
      expect(a.fake.location.isWatching, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await world.settle();
      expect(world.relay.isConnected(a.id), isTrue);
      expect(a.fake.location.isWatching, isTrue);
    });

    uiTest('says when the relay does not know the account, and replaces it '
        'only after a yes', (tester, world) async {
      final a = await world.device();
      final oldId = a.id;
      await world.show(a);
      expect(byKey('connection-banner'), findsNothing);

      world.relay.forgetUser(oldId);
      await world.elapse(const Duration(seconds: 30));
      expect(a.core.relay.status.value.halt, RelayHalt.authFailed);
      expect(find.text(fa.relayAuthFailed), findsOneWidget);

      await tapKey(tester, 'connection-action');
      await world.turnPage();
      expect(find.text(fa.replaceAccountBody), findsOneWidget);
      await tester.tap(find.text(fa.cancel));
      await world.turnPage();
      expect(a.core.identity.userId, oldId);

      await tapKey(tester, 'connection-action');
      await world.turnPage();
      await tester.tap(find.text(fa.relayAuthFailedAction).last);
      await world.turnPage();
      expect(a.core.identity.userId, isNot(oldId));
      expect(a.core.relay.status.value.isOnline, isTrue);
      expect(byKey('connection-banner'), findsNothing);
    });
  });

  group('people', () {
    uiTest('adding by id: hints while typing, a sentence per refusal, and '
        'both sides list each other after the other accepts', (
      tester,
      world,
    ) async {
      final a = await world.device();
      final b = await world.device();
      await world.show(a);
      await tapKey(tester, 'open-people');
      await world.turnPage();

      expect(find.text(displayId(a.id)), findsOneWidget);
      expect(find.text(fa.emptyPeople), findsOneWidget);
      FilledButton send() => tester.widget<FilledButton>(byKey('add-id-send'));
      expect(send().onPressed, isNull);

      await typeInto(tester, 'add-id-field', 'abc');
      await tester.pump();
      expect(find.text(fa.idProblemLength), findsOneWidget);
      expect(send().onPressed, isNull);

      final badCharacter = '${b.id.substring(0, 8)}!';
      expect(UserId.problemOf(badCharacter), UserIdProblem.badCharacter);
      await typeInto(tester, 'add-id-field', badCharacter);
      await tester.pump();
      expect(find.text(fa.idProblemCharacter), findsOneWidget);
      expect(send().onPressed, isNull);

      final last = b.id[8];
      final other =
          userIdAlphabet[(userIdAlphabet.indexOf(last) + 1) %
              userIdAlphabet.length];
      final badCheck = '${b.id.substring(0, 8)}$other';
      expect(UserId.problemOf(badCheck), UserIdProblem.badCheck);
      await typeInto(tester, 'add-id-field', badCheck);
      await tester.pump();
      expect(find.text(fa.idProblemCheck), findsOneWidget);
      expect(send().onPressed, isNull);

      // One's own id is well formed; the relay's answer has its sentence.
      await typeInto(tester, 'add-id-field', displayId(a.id));
      await tester.pump();
      expect(send().onPressed, isNotNull);
      await tapKey(tester, 'add-id-send');
      await world.settle();
      expect(find.text(fa.errSelf), findsOneWidget);

      // Typed in lower case with dashes, as people do.
      await typeInto(tester, 'add-id-field', displayId(b.id).toLowerCase());
      await tester.pump();
      expect(find.text(fa.errSelf), findsNothing);
      await tapKey(tester, 'add-id-send');
      await world.turnPage();
      expect(find.text(fa.requestSent), findsOneWidget);
      expect(find.text(fa.sectionOutgoing), findsOneWidget);
      expect(byKey('outgoing-${b.id}'), findsOneWidget);
      expect(find.text(fa.outgoingExplain), findsOneWidget);

      // Asking twice has its own sentence too.
      await typeInto(tester, 'add-id-field', b.id);
      await tester.pump();
      await tapKey(tester, 'add-id-send');
      await world.settle();
      expect(find.text(fa.errAlreadyAsked), findsOneWidget);

      // The other device sees the request and accepts it.
      await world.show(b);
      expect(
        tester.widget<IconButton>(byKey('open-people')).tooltip,
        contains(fa.incomingBadge(1)),
      );
      await tapKey(tester, 'open-people');
      await world.turnPage();
      expect(find.text(fa.sectionIncoming), findsOneWidget);
      expect(byKey('incoming-${a.id}'), findsOneWidget);
      await tapKey(tester, 'accept-${a.id}');
      await world.settle();
      expect(byKey('incoming-${a.id}'), findsNothing);
      expect(byKey('person-${a.id}'), findsOneWidget);
      expect(world.relay.areMatched(a.id, b.id), isTrue);

      await world.show(a);
      await tapKey(tester, 'open-people');
      await world.turnPage();
      expect(byKey('person-${b.id}'), findsOneWidget);
      expect(byKey('outgoing-${b.id}'), findsNothing);
      expect(find.text(fa.emptyPeople), findsNothing);
      expect(find.text(fa.statusOnline), findsOneWidget);
    });

    uiTest('a person can be renamed on this device, checked and removed', (
      tester,
      world,
    ) async {
      final a = await world.device();
      final b = await world.device();
      await world.match(a, b);
      await world.show(a);
      await tapKey(tester, 'open-people');
      await world.turnPage();

      await tester.tap(byKey('person-${b.id}'));
      await world.turnPage();
      await tapKey(tester, 'person-rename');
      await world.turnPage();
      expect(find.text(fa.renameHint), findsOneWidget);
      await typeInto(tester, 'rename-field', 'سارا');
      await tapKey(tester, 'rename-save');
      await world.turnPage();
      expect(find.text('سارا'), findsOneWidget);
      expect(a.core.people.state.value.nicknames[b.id], 'سارا');
      // The name stayed here: the relay was never told.
      expect(
        world.relay.received.where((r) => '${r.frame}'.contains('سارا')),
        isEmpty,
      );

      // Both devices show the same safety code.
      await tester.tap(byKey('person-${b.id}'));
      await world.turnPage();
      await tapKey(tester, 'person-safetyCode');
      await world.turnPage();
      final code = tester.widget<SelectableText>(byKey('safety-code')).data!;
      expect(code, matches(RegExp(r'^\d{4} \d{4} \d{4}$')));
      final me = b.core.identity.state.value!;
      final them = b.core.people.state.value.matchOf(a.id)!;
      expect(
        code,
        await b.run(
          safetyCode(
            userIdA: me.userId!,
            signPubA: me.signPub,
            encPubA: me.encPub,
            userIdB: them.userId,
            signPubB: them.signPub,
            encPubB: them.encPub,
          ),
        ),
      );
      await tester.tap(find.text(fa.close));
      await world.turnPage();

      // Removing asks first.
      await tester.tap(byKey('person-${b.id}'));
      await world.turnPage();
      await tapKey(tester, 'person-remove');
      await world.turnPage();
      expect(find.text(fa.removeTitle('سارا')), findsOneWidget);
      expect(world.relay.areMatched(a.id, b.id), isTrue);
      await tester.tap(find.widgetWithText(FilledButton, fa.remove));
      await world.turnPage();
      expect(world.relay.areMatched(a.id, b.id), isFalse);
      expect(byKey('person-${b.id}'), findsNothing);
      expect(find.text(fa.emptyPeople), findsOneWidget);
    });

    uiTest('without a relay address the page says so', (tester, world) async {
      final a = await world.device(
        settings: const AppSettings(onboarded: true),
      );
      await world.show(a);
      await tapKey(tester, 'open-people');
      await world.turnPage();

      expect(byKey('people-relay-note'), findsOneWidget);
      expect(find.text(fa.relayNoEndpoint), findsOneWidget);
      expect(find.text(fa.myIdMissing), findsOneWidget);
    });
  });

  group('search', () {
    uiTest('has a sentence for every state and every kind of failure', (
      tester,
      world,
    ) async {
      FutureOr<http.Response> Function(http.Request request) answer = (_) =>
          jsonAnswer(placesAnswer);
      final requests = <http.Request>[];
      final a = await world.device(
        httpClient: MockClient((request) async {
          requests.add(request);
          return await answer(request);
        }),
      );
      await a.fix(35.70, 51.39);
      await world.show(a);

      await tapKey(tester, 'open-search');
      await world.turnPage();
      expect(find.byType(SearchScreen), findsOneWidget);
      // First the user is told where the text goes; nothing was sent yet.
      expect(find.text(fa.searchExplainBody), findsOneWidget);
      await tapKey(tester, 'search-confirm');
      await world.turnPage();
      expect(a.core.settings.value.searchExplained, isTrue);
      expect(find.text(fa.searchIdle), findsOneWidget);
      expect(requests, isEmpty);

      Future<void> type(String text, {Duration? wait}) async {
        await typeInto(tester, 'search-field', text);
        await tester.pump();
        await world.elapse(wait ?? const Duration(seconds: 1));
      }

      await typeInto(tester, 'search-field', 'az');
      await tester.pump();
      expect(find.text(fa.searchTooShort(FaText.digits('3'))), findsOneWidget);
      expect(requests, isEmpty);

      await typeInto(tester, 'search-field', 'azadi');
      await tester.pump();
      expect(find.text(fa.searchLoading), findsOneWidget);
      await world.elapse(const Duration(seconds: 1));
      expect(find.text('برج آزادی'), findsOneWidget);
      expect(find.text('پارک لاله'), findsOneWidget);
      expect(find.text(fa.searchLoading), findsNothing);
      expect(requests, hasLength(1));

      answer = (_) => jsonAnswer('{"features":[]}');
      await type('tabriz');
      expect(find.text(fa.searchEmpty), findsOneWidget);

      answer = (r) => throw http.ClientException('down', r.url);
      await type('offline');
      expect(find.text(fa.searchFailOffline), findsOneWidget);
      expect(byKey('search-retry'), findsOneWidget);

      answer = (_) => jsonAnswer('', 429);
      await type('busy one');
      expect(find.text(fa.searchFailBusy), findsOneWidget);

      answer = (_) => jsonAnswer('', 403);
      await type('refused');
      expect(find.text(fa.searchFailRefused), findsOneWidget);

      answer = (_) => jsonAnswer('<html>');
      await type('unknown');
      expect(find.text(fa.searchFailUnknown), findsOneWidget);

      answer = (_) => Completer<http.Response>().future;
      await type('timeout', wait: const Duration(seconds: 12));
      expect(find.text(fa.searchFailTimeout), findsOneWidget);

      // Choosing a result closes the page and asks for the route to it.
      answer = (_) => jsonAnswer(placesAnswer);
      await type('azadi tower');
      await tester.tap(byKey('search-result-0'));
      await world.turnPage();
      expect(find.byType(SearchScreen), findsNothing);
      expect(a.core.route.state.value.destination?.name, 'برج آزادی');
      expect(byKey('route-panel'), findsOneWidget);
      expect(find.text(fa.routeTo('برج آزادی')), findsOneWidget);
    });

    uiTest('declining the explanation closes the page and sends nothing', (
      tester,
      world,
    ) async {
      final requests = <http.Request>[];
      final a = await world.device(
        httpClient: MockClient((request) async {
          requests.add(request);
          return jsonAnswer(placesAnswer);
        }),
      );
      await world.show(a);
      await tapKey(tester, 'open-search');
      await world.turnPage();
      await tester.tap(find.text(fa.cancel));
      await world.turnPage();

      expect(find.byType(SearchScreen), findsNothing);
      expect(a.core.settings.value.searchExplained, isFalse);
      expect(requests, isEmpty);
    });
  });

  group('route', () {
    uiTest('says why there is no route: no position, then no routing server', (
      tester,
      world,
    ) async {
      final a = await world.device();
      await world.show(a);

      await tester.longPressAt(const Offset(400, 260));
      await world.settle();
      expect(byKey('route-panel'), findsOneWidget);
      expect(find.text(fa.routeTo(fa.selectedPoint)), findsOneWidget);
      expect(find.text(fa.routeProblemNoPosition), findsOneWidget);

      await a.fix(35.7009, 51.3912);
      await tapKey(tester, 'route-retry');
      await world.settle();
      expect(find.text(fa.routeProblemNoEngine), findsOneWidget);
      expect(byKey('route-retry'), findsNothing);

      await tapKey(tester, 'route-open-settings');
      await world.turnPage();
      expect(find.byType(SettingsScreen), findsOneWidget);
    });

    uiTest('previews the route, navigates along it and stops', (
      tester,
      world,
    ) async {
      final requests = <http.Request>[];
      final a = await world.device(
        settings: const AppSettings(
          onboarded: true,
          relayUrl: testRelayUrl,
          routingUrl: 'https://routing.test',
        ),
        httpClient: MockClient((request) async {
          requests.add(request);
          return jsonAnswer(routeAnswer());
        }),
      );
      await world.show(a);
      await a.fix(routeShape.first.lat, routeShape.first.lon);

      await tester.longPressAt(const Offset(400, 260));
      await world.settle();
      expect(requests.single.url.host, 'routing.test');
      expect(
        tester.widget<Text>(byKey('route-summary')).data,
        '${FaText.distance(432)} · ${FaText.duration(311)}',
      );
      expect(byKey('line:${MapIds.route}'), findsOneWidget);
      expect(byKey('marker:${MapIds.destination}'), findsOneWidget);

      // Another way of travelling asks again.
      await tapKey(tester, 'mode-foot');
      await world.settle();
      expect(requests, hasLength(2));
      expect(a.core.settings.value.travelMode, TravelMode.foot);

      await tapKey(tester, 'route-steps');
      await world.turnPage();
      final plan = a.core.route.state.value.plan!;
      expect(find.text(FaText.guidance(plan.maneuvers[1])), findsOneWidget);
      await tester.tap(find.byTooltip(fa.close));
      await world.turnPage();

      await tapKey(tester, 'route-start');
      await world.settle();
      expect(a.core.nav.state.value.active, isTrue);
      expect(byKey('route-panel'), findsNothing);
      expect(byKey('nav-banner'), findsOneWidget);
      final nav = a.core.nav.state.value;
      expect(
        tester.widget<Text>(byKey('nav-instruction')).data,
        FaText.guidance(
          nav.nextManeuver!,
          distanceMeters: nav.progress!.distanceToNextManeuver,
        ),
      );

      await tapKey(tester, 'nav-stop');
      await world.settle();
      expect(a.core.nav.state.value.active, isFalse);
      expect(byKey('nav-banner'), findsNothing);
      expect(byKey('route-panel'), findsOneWidget);

      await tapKey(tester, 'route-close');
      await world.settle();
      expect(byKey('route-panel'), findsNothing);
      expect(byKey('line:${MapIds.route}'), findsNothing);
    });
  });

  group('settings', () {
    Future<void> openSettings(WidgetTester tester, UiWorld world) async {
      await tapKey(tester, 'open-settings');
      await world.turnPage();
    }

    uiTest('deleting the account takes two taps and ends at the first page', (
      tester,
      world,
    ) async {
      final a = await world.device();
      final b = await world.device();
      await world.match(a, b);
      final id = a.id;
      await world.show(a);
      await openSettings(tester, world);

      await scrollTo(tester, 'settings-delete', SettingsScreen);
      await tapKey(tester, 'settings-delete');
      await world.turnPage();
      FilledButton confirm() =>
          tester.widget<FilledButton>(byKey('delete-confirm'));
      expect(confirm().onPressed, isNull);
      expect(world.relay.userIds, contains(id));

      await tapKey(tester, 'delete-check');
      expect(confirm().onPressed, isNotNull);
      await tapKey(tester, 'delete-confirm');
      await world.turnPage();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.byType(FakeMapSurface), findsNothing);
      expect(world.relay.userIds, isNot(contains(id)));
      expect(world.relay.areMatched(id, b.id), isFalse);
      expect(a.core.identity.userId, isNull);
      expect(a.fake.vault.values, isEmpty);
      expect(a.core.settings.value.onboarded, isFalse);
    });

    uiTest('an account that cannot be deleted now stays, and the page says '
        'why', (tester, world) async {
      final a = await world.device();
      final id = a.id;
      await world.show(a);
      await openSettings(tester, world);
      world.relay.reachable = false;
      world.relay.dropAll();
      await world.settle();

      await scrollTo(tester, 'settings-delete', SettingsScreen);
      await tapKey(tester, 'settings-delete');
      await world.turnPage();
      await tapKey(tester, 'delete-check');
      await tapKey(tester, 'delete-confirm');
      await world.turnPage();

      expect(find.text(fa.deleteFailOffline), findsOneWidget);
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(a.core.identity.userId, id);
      expect(a.core.settings.value.onboarded, isTrue);
    });

    uiTest('checks and saves the two addresses, and tests the connection', (
      tester,
      world,
    ) async {
      final a = await world.device();
      await world.show(a);
      await openSettings(tester, world);
      expect(find.text(fa.relayStatusLabel(fa.relayOnline)), findsOneWidget);

      await tapKey(tester, 'settings-relay-test');
      await world.settle();
      expect(byKey('settings-relay-test-result'), findsOneWidget);
      expect(find.text(fa.relayTestFail), findsNothing);

      await typeInto(
        tester,
        'settings-relay-field',
        'https://not-a-relay.test',
      );
      await tapKey(tester, 'settings-relay-save');
      await world.settle();
      expect(
        find.text(fa.relayAddressInvalid, skipOffstage: false),
        findsOneWidget,
      );
      expect(a.core.settings.value.relayUrl, testRelayUrl);

      await scrollTo(tester, 'settings-routing-save', SettingsScreen);
      await typeInto(tester, 'settings-routing-field', 'routing.test');
      await tapKey(tester, 'settings-routing-save');
      await world.settle();
      expect(
        find.text(fa.routingAddressInvalid, skipOffstage: false),
        findsOneWidget,
      );
      expect(a.core.settings.value.routingUrl, isNull);

      await typeInto(
        tester,
        'settings-routing-field',
        ' https://routing.test/ ',
      );
      await tapKey(tester, 'settings-routing-save');
      await world.turnPage();
      expect(find.text(fa.saved), findsOneWidget);
      expect(a.core.settings.value.routingUrl, 'https://routing.test/');
    });

    uiTest('changes the language of everything at once', (tester, world) async {
      final a = await world.device();
      await world.show(a);
      await openSettings(tester, world);
      expect(find.text(fa.settingsTitle), findsOneWidget);

      await tapKey(tester, 'language-en');
      await world.settle();
      expect(find.text(en.settingsTitle), findsOneWidget);
      expect(a.core.settings.value.language, AppLanguage.en);

      await tester.pageBack();
      await world.turnPage();
      expect(find.text(en.shareTitleOff), findsOneWidget);

      await openSettings(tester, world);
      await tapKey(tester, 'language-ar');
      await world.settle();
      expect(find.text(ar.settingsTitle), findsOneWidget);
      expect(a.core.settings.value.language, AppLanguage.ar);
      expect(
        Directionality.of(tester.element(find.text(ar.settingsTitle))),
        TextDirection.rtl,
      );
    });
  });
}
