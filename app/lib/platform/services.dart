import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:hammasir/map/maplibre_surface.dart';
import 'package:hammasir/platform/device_services.dart';
import 'package:hammasir/platform/geolocator_location_source.dart';
import 'package:hammasir/platform/json_store_io.dart'
    if (dart.library.js_interop) 'package:hammasir/platform/json_store_web.dart';
import 'package:hammasir/platform/secure_key_vault.dart';
import 'package:hammasir/platform/web_socket_transport.dart';
import 'package:http/http.dart' as http;
import 'package:lm_app/lm_app.dart';

/// Everything the app needs from the device it runs on. The one place
/// where plugins are chosen; the rest of the app sees only interfaces.
Future<PlatformServices> createPlatformServices() async => PlatformServices(
  clock: SystemClock(),
  random: secureRandomBytes(),
  jitter: plainJitter(),
  location: GeolocatorLocationSource(),
  transport: const WebSocketTransport(),
  vault: const SecureKeyVault(),
  store: await openJsonStore(),
  battery: const DeviceBattery(),
  links: const SystemLinkOpener(),
  httpClient: http.Client(),
  mapSurface: MapLibreSurface.builder,
  capabilities: platformCapabilities(),
  deviceLanguages: () => [
    for (final locale in PlatformDispatcher.instance.locales)
      locale.languageCode,
  ],
);

/// What this platform can and cannot do; the screens say so where it
/// matters. The table with the reasons is `docs/capabilities.md`.
PlatformCapabilities platformCapabilities() {
  if (kIsWeb) {
    return const PlatformCapabilities(
      // A tab in the background is slowed down or stopped by the browser.
      sharesWithScreenOff: false,
      // A page has no key store of the system; keys sit in site storage.
      keysInSystemKeyStore: false,
      // Browsers do not let a page set its own User-Agent.
      sendsOwnUserAgent: false,
    );
  }
  return PlatformCapabilities(
    // Only Android is set up (foreground service with a notification) to
    // keep reading positions when the app is not in front.
    sharesWithScreenOff: defaultTargetPlatform == TargetPlatform.android,
    keysInSystemKeyStore: true,
    sendsOwnUserAgent: true,
  );
}
