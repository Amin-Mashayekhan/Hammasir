import 'dart:math' as math;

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

import 'support/ui_world.dart';

/// Walks through every screen, panel and dialog of the app in one
/// language on the screen the test was given. Any widget that does not
/// fit reports an error, which fails the step that showed it.
Future<void> walkThroughTheApp(
  WidgetTester tester,
  UiWorld world,
  AppLanguage language,
) async {
  final l = textsOf(language);
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;

  void check(String what) {
    expect(
      tester.takeException(),
      isNull,
      reason: '$what does not fit (${language.code}, $size)',
    );
  }

  /// Scrolls the list of [page] from top to bottom, checking on the way.
  Future<void> readThrough(Type page, String what) async {
    final position = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(page),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    check(what);
    var guard = 0;
    while (position.pixels < position.maxScrollExtent && guard++ < 200) {
      position.jumpTo(
        math.min(
          position.pixels + position.viewportDimension * 0.8,
          position.maxScrollExtent,
        ),
      );
      await tester.pump();
      check('$what, scrolled to ${position.pixels.round()}');
    }
    position.jumpTo(0);
    await tester.pump();
  }

  Future<void> back() async {
    await tester.tap(find.byType(BackButton).last);
    await world.turnPage();
  }

  Future<void> cancelDialog() async {
    await tester.ensureVisible(find.text(l.cancel).last);
    await tester.tap(find.text(l.cancel).last);
    await world.turnPage();
  }

  // The first-run page.
  final fresh = await world.device(
    settings: AppSettings(language: language, relayUrl: testRelayUrl),
  );
  await world.show(fresh);
  await readThrough(OnboardingScreen, 'first-run page');

  // A device in the middle of things: a match, a request each way, a
  // routing server and a search service.
  var routingWorks = true;
  var searchWorks = true;
  final a = await world.device(
    settings: AppSettings(
      language: language,
      onboarded: true,
      relayUrl: testRelayUrl,
      routingUrl: 'https://routing.test',
    ),
    httpClient: MockClient((request) async {
      if (request.url.host == 'routing.test') {
        return routingWorks ? jsonAnswer(routeAnswer()) : jsonAnswer('', 503);
      }
      if (!searchWorks) throw http.ClientException('down', request.url);
      return jsonAnswer(placesAnswer);
    }),
    capabilities: const PlatformCapabilities(
      sharesWithScreenOff: false,
      keysInSystemKeyStore: false,
      sendsOwnUserAgent: false,
    ),
  );
  final b = await world.device();
  final c = await world.device();
  final d = await world.device();
  final e = await world.device();
  await world.match(a, b);
  await c.run(c.core.people.ask(a.id));
  await a.run(a.core.people.ask(d.id));
  await a.run(a.core.people.block(e.id));
  a.core.people.rename(b.id, 'Maryam Hosseini-Tabatabaei of the north office');

  await world.show(a);
  await a.fix(routeShape.first.lat, routeShape.first.lon);
  check('map');

  // A match on the map, current and then old.
  await b.startSharing();
  await b.fix(35.7012, 51.3915);
  expect(byKey('marker:${MapIds.peer(b.id)}'), findsOneWidget);
  check('map with a person');

  // The route to a point: found, its steps, navigation, and not found.
  final onMap = Offset(size.width / 2, size.height * 0.33);
  await tester.longPressAt(onMap);
  await world.settle();
  expect(byKey('route-summary'), findsOneWidget);
  check('route panel');
  await tapKey(tester, 'route-steps');
  await world.turnPage();
  check('route steps');
  await tester.tap(find.byTooltip(l.close));
  await world.turnPage();

  await tapKey(tester, 'route-start');
  await world.settle();
  expect(byKey('nav-banner'), findsOneWidget);
  check('navigation');
  tester.widget<FakeMapSurface>(find.byType(FakeMapSurface)).config
    ..onMovedByUser!()
    ..onError!('no network');
  await world.settle();
  expect(byKey('nav-recenter'), findsOneWidget);
  expect(byKey('map-error-notLoaded'), findsOneWidget);
  check('navigation with the map moved and failed');
  await tapKey(tester, 'nav-recenter');
  await tapKey(tester, 'nav-stop');
  await world.settle();

  routingWorks = false;
  await tapKey(tester, 'mode-bicycle');
  await world.settle();
  expect(byKey('route-problem'), findsOneWidget);
  check('route panel with a failure');
  await tapKey(tester, 'route-close');
  await world.settle();

  // Sharing: the explanation, the bar, and the bar while the relay is
  // out of reach.
  // On the small screen the switch's row is taller than what is in view;
  // the switch itself is what a finger would look for.
  final shareSwitch = find.descendant(
    of: byKey('share-toggle'),
    matching: find.byType(Switch),
  );
  await tester.ensureVisible(shareSwitch);
  await tester.pump();
  await tester.tap(shareSwitch);
  await world.turnPage();
  expect(byKey('share-confirm'), findsOneWidget);
  check('sharing explanation');
  await tapKey(tester, 'share-confirm');
  await world.turnPage();
  expect(byKey('share-bar'), findsOneWidget);
  check('sharing bar');

  world.relay
    ..reachable = false
    ..dropAll();
  await world.elapse(const Duration(seconds: 3));
  expect(byKey('connection-banner'), findsOneWidget);
  check('sharing bar and banner without the relay');

  // People, cut off from the relay and then connected.
  await tapKey(tester, 'open-people');
  await world.turnPage();
  expect(byKey('people-relay-note'), findsOneWidget);
  await readThrough(PeopleScreen, 'people page without the relay');
  world.relay.reachable = true;
  await world.elapse(const Duration(minutes: 2));
  expect(a.core.relay.status.value.isOnline, isTrue);
  await b.fix(35.7013, 51.3916);
  await readThrough(PeopleScreen, 'people page');

  await typeInto(tester, 'add-id-field', a.id);
  await tapKey(tester, 'add-id-send');
  await world.settle();
  check('people page with a refused request');
  await typeInto(tester, 'add-id-field', 'abc');
  check('people page with a hint');

  Future<void> openPerson() async {
    // On a small screen with large text the person's row is far below
    // what the list has built.
    await scrollTo(tester, 'person-${b.id}', PeopleScreen);
    await tapKey(tester, 'person-${b.id}');
    await world.turnPage();
  }

  await openPerson();
  check('person menu');
  await tapKey(tester, 'person-rename');
  await world.turnPage();
  check('rename dialog');
  await cancelDialog();
  await openPerson();
  await tapKey(tester, 'person-safetyCode');
  await world.turnPage();
  expect(byKey('safety-code'), findsOneWidget);
  check('safety code dialog');
  await tester.tap(find.text(l.close));
  await world.turnPage();
  await openPerson();
  await tapKey(tester, 'person-remove');
  await world.turnPage();
  check('remove dialog');
  await cancelDialog();
  await openPerson();
  await tapKey(tester, 'person-block');
  await world.turnPage();
  check('block dialog');
  await cancelDialog();
  await back();

  // Search: the explanation, results and a failure.
  await tapKey(tester, 'open-search');
  await world.turnPage();
  check('search explanation');
  await tapKey(tester, 'search-confirm');
  await world.turnPage();
  check('search page');
  await typeInto(tester, 'search-field', 'az');
  check('search page, too short');
  await typeInto(tester, 'search-field', 'azadi');
  check('search page, searching');
  await world.elapse(const Duration(seconds: 1));
  expect(byKey('search-result-0'), findsOneWidget);
  check('search results');
  searchWorks = false;
  await typeInto(tester, 'search-field', 'tabriz');
  await world.elapse(const Duration(seconds: 1));
  expect(a.core.search.state.value.phase, SearchPhase.failed);
  check('search failure');
  // With large text the button is below what the list has built.
  await tester.scrollUntilVisible(
    byKey('search-retry'),
    100,
    scrollable: find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pump();
  check('search failure, scrolled to the button');
  expect(find.byType(SearchScreen), findsOneWidget);
  await back();

  // Settings and about, with every message they can show.
  await tapKey(tester, 'open-settings');
  await world.turnPage();
  await readThrough(SettingsScreen, 'settings page');
  // With large text in a longer language the button is below what the
  // list has built.
  await scrollTo(tester, 'settings-relay-test', SettingsScreen);
  await tapKey(tester, 'settings-relay-test');
  await world.settle();
  await typeInto(tester, 'settings-relay-field', 'not an address');
  await tapKey(tester, 'settings-relay-save');
  await world.settle();
  await scrollTo(tester, 'settings-routing-save', SettingsScreen);
  await typeInto(tester, 'settings-routing-field', 'not an address');
  await tapKey(tester, 'settings-routing-save');
  await world.settle();
  await readThrough(SettingsScreen, 'settings page with messages');
  await scrollTo(tester, 'settings-delete', SettingsScreen);
  await tapKey(tester, 'settings-delete');
  await world.turnPage();
  check('delete account dialog');
  await tapKey(tester, 'delete-check');
  check('delete account dialog, ticked');
  await cancelDialog();
  await back();

  // A person's old position, and the map after the other one is gone.
  world.relay.drop(b.id);
  await world.settle();
  b.close();
  await world.elapse(const Duration(minutes: 4));
  expect(find.byIcon(Icons.history), findsOneWidget);
  check('map with an old position');

  // The relay no longer knows this account.
  world.relay.forgetUser(a.id);
  await world.elapse(const Duration(seconds: 30));
  expect(a.core.relay.status.value.halt, RelayHalt.authFailed);
  check('banner for an unknown account');
  await tapKey(tester, 'connection-action');
  await world.turnPage();
  check('new account dialog');
  await cancelDialog();
  check('the end');
}

void main() {
  const screens = [
    (
      name: 'a small phone with text at twice its size',
      size: Size(320, 480),
      textScale: 2.0,
    ),
    (name: 'a desktop window', size: Size(1280, 800), textScale: 1.0),
  ];

  for (final language in AppLanguage.values) {
    for (final screen in screens) {
      uiTest('everything fits in ${language.code} on ${screen.name}', (
        tester,
        world,
      ) async {
        tester.view
          ..physicalSize = screen.size
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = screen.textScale;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        await walkThroughTheApp(tester, world, language);
      });
    }
  }
}
