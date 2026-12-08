import 'dart:async';

import 'package:lm_app/src/identity/identity_controller.dart';
import 'package:lm_app/src/location/location_hub.dart';
import 'package:lm_app/src/people/people_controller.dart';
import 'package:lm_app/src/platform/map_surface.dart';
import 'package:lm_app/src/platform/platform_services.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_app/src/route/route_controller.dart';
import 'package:lm_app/src/route/route_engine.dart';
import 'package:lm_app/src/search/place_search.dart';
import 'package:lm_app/src/search/search_controller.dart';
import 'package:lm_app/src/settings/settings_controller.dart';
import 'package:lm_app/src/share/peers_controller.dart';
import 'package:lm_app/src/share/share_engine.dart';
import 'package:lm_core/lm_core.dart';

/// Why an account action did not happen.
enum AccountError { offline, timeout, unknown }

/// Everything behind the screens, wired together once.
///
/// Each part owns one piece of state and is its only writer; the screens
/// read those states and call the parts' methods. Nothing here knows about
/// widgets.
class AppCore {
  AppCore._(this.platform, this.settings) {
    identity = IdentityController(
      vault: platform.vault,
      random: platform.random,
    );
    relay = RelayClient(
      transport: platform.transport,
      clock: platform.clock,
      authenticator: identity,
      jitter: platform.jitter,
      endpoint: () => settings.value.relayUri,
    );
    people = PeopleController(
      relay: relay,
      store: platform.store,
      clock: platform.clock,
      selfId: () => identity.userId,
    );
    peers = PeersController(
      relay: relay,
      people: people,
      identity: identity,
      clock: platform.clock,
    );
    location = LocationHub(source: platform.location, clock: platform.clock);
    final sendUserAgent = platform.capabilities.sendsOwnUserAgent;
    routeEngine = ValhallaHttpEngine(
      platform.httpClient,
      endpoint: () => settings.value.routingUri,
      sendUserAgent: sendUserAgent,
    );
    nav = NavController(
      engine: routeEngine,
      location: location,
      clock: platform.clock,
      onActiveChanged: () => share.refresh(),
    );
    share = ShareEngine(
      relay: relay,
      people: people,
      peers: peers,
      identity: identity,
      location: location,
      battery: platform.battery,
      clock: platform.clock,
      random: platform.random,
      isNavigating: () => nav.isNavigating,
    );
    route = RouteController(
      engine: routeEngine,
      location: location,
      initialMode: settings.value.travelMode,
      onModeChanged: (mode) =>
          unawaited(settings.update((s) => s.copyWith(travelMode: mode))),
    );
    search = SearchController(
      typing: PhotonSearch(platform.httpClient, sendUserAgent: sendUserAgent),
      fallback: NominatimSearch(
        platform.httpClient,
        sendUserAgent: sendUserAgent,
      ),
      clock: platform.clock,
      languageCode: () => settings.value.language.code,
      near: () => location.state.value.fix?.point,
    );
  }

  /// Reads what is stored on the device and builds the app's parts. Opens
  /// no connection unless the first-run page was accepted earlier.
  static Future<AppCore> open(PlatformServices platform) async {
    final settings = SettingsController(
      store: platform.store,
      deviceLanguages: platform.deviceLanguages,
    );
    await settings.load();
    final core = AppCore._(platform, settings);
    await core.identity.load();
    await core.people.load();
    if (settings.value.onboarded) core.relay.start();
    return core;
  }

  final PlatformServices platform;
  final SettingsController settings;
  late final IdentityController identity;
  late final RelayClient relay;
  late final PeopleController people;
  late final PeersController peers;
  late final LocationHub location;
  late final RouteEngine routeEngine;
  late final NavController nav;
  late final ShareEngine share;
  late final RouteController route;
  late final SearchController search;
  final MapCamera camera = MapCamera();

  bool _visible = true;

  /// The user accepted the first-run page: from now on the app may talk to
  /// the relay.
  Future<void> completeOnboarding() async {
    await settings.update((s) => s.copyWith(onboarded: true));
    relay.start();
  }

  /// Sets the relay address typed in the settings (null or empty: this
  /// build's own) and reconnects.
  Future<void> setRelayUrl(String? url) async {
    final text = url?.trim() ?? '';
    share.stop();
    await settings.update(
      (s) => s.copyWith(relayUrl: () => text.isEmpty ? null : text),
    );
    if (settings.value.onboarded) relay.restart();
  }

  Future<void> setRoutingUrl(String? url) {
    final text = url?.trim() ?? '';
    return settings.update(
      (s) => s.copyWith(routingUrl: () => text.isEmpty ? null : text),
    );
  }

  /// The app came to the front or left it. A hidden app that is not
  /// sharing has no reason to hold a connection.
  void setVisible({required bool visible}) {
    _visible = visible;
    if (!settings.value.onboarded) return;
    if (visible) {
      relay.start();
    } else if (!share.state.value.on) {
      relay.stop();
    }
  }

  /// Switches sharing off and, when the app is hidden, lets go of the
  /// connection it was only keeping for sharing.
  void stopSharing() {
    share.stop();
    if (!_visible) relay.stop();
  }

  /// Deletes the account on the relay and everything about it on this
  /// device. The app is back at its first-run page afterwards.
  Future<AccountError?> deleteAccount() async {
    final userId = identity.userId;
    share.stop();
    nav.stop();
    if (userId != null) {
      try {
        await relay.request(
          (id) => ClientFrames.deleteAccount(id: id, confirm: userId),
        );
      } on RelayException catch (error) {
        return switch (error.code) {
          RelayException.offline => AccountError.offline,
          RelayException.timeout => AccountError.timeout,
          _ => AccountError.unknown,
        };
      }
    }
    await _forgetAccount();
    await settings.reset();
    return null;
  }

  /// For an account the relay no longer knows ([RelayHalt.authFailed]):
  /// forgets it on this device and registers a new one. Matches of the old
  /// account are gone.
  Future<void> replaceLostAccount() async {
    share.stop();
    await _forgetAccount();
    relay.restart();
  }

  Future<void> _forgetAccount() async {
    relay.stop();
    await identity.forget();
    await people.reset();
  }

  Future<void> dispose() async {
    await share.dispose();
    await nav.dispose();
    route.dispose();
    search.dispose();
    await peers.dispose();
    await people.dispose();
    await relay.dispose();
    await location.dispose();
    await camera.dispose();
    identity.dispose();
    settings.dispose();
  }
}
