import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/app_core.dart';
import 'package:lm_app/src/identity/identity_controller.dart';
import 'package:lm_app/src/location/location_hub.dart';
import 'package:lm_app/src/people/people_controller.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_app/src/route/route_controller.dart';
import 'package:lm_app/src/search/search_controller.dart';
import 'package:lm_app/src/settings/settings_controller.dart';
import 'package:lm_app/src/share/share_engine.dart';
import 'package:lm_core/lm_core.dart';

/// The app's parts. Given a value by `HammasirApp`; widgets read state
/// through the providers below and call the parts' methods to change it.
final appCoreProvider = Provider<AppCore>(
  (ref) => throw StateError('appCoreProvider has no value outside the app'),
);

/// Turns one of the core's listenable states into a provider: reads the
/// value, and asks to be read again whenever it changes. This is all the
/// state management the screens have; the state itself lives in the core.
Provider<T> _watching<T>(ValueListenable<T> Function(AppCore core) pick) =>
    Provider<T>((ref) {
      final listenable = pick(ref.watch(appCoreProvider));
      void changed() => ref.invalidateSelf();
      listenable.addListener(changed);
      ref.onDispose(() => listenable.removeListener(changed));
      return listenable.value;
    });

final Provider<AppSettings> settingsProvider = _watching(
  (core) => core.settings.state,
);
final Provider<RelayStatus> relayStatusProvider = _watching(
  (core) => core.relay.status,
);
final Provider<Identity?> identityProvider = _watching(
  (core) => core.identity.state,
);
final Provider<PeopleState> peopleProvider = _watching(
  (core) => core.people.state,
);
final Provider<Map<String, PeerView>> peerViewsProvider = _watching(
  (core) => core.peers.views,
);
final Provider<ShareState> shareProvider = _watching(
  (core) => core.share.state,
);
final Provider<LocationState> locationStateProvider = _watching(
  (core) => core.location.state,
);
final Provider<RouteState> routeProvider = _watching(
  (core) => core.route.state,
);
final Provider<NavState> navProvider = _watching((core) => core.nav.state);
final Provider<SearchState> searchProvider = _watching(
  (core) => core.search.state,
);
