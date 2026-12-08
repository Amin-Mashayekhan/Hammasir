import 'package:http/http.dart' as http;
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/platform/device.dart';
import 'package:lm_app/src/platform/location_source.dart';
import 'package:lm_app/src/platform/map_surface.dart';
import 'package:lm_app/src/platform/realtime_transport.dart';
import 'package:lm_app/src/platform/storage.dart';
import 'package:lm_core/lm_core.dart';

/// Every door from the app to the outside world, in one bundle.
///
/// The runner fills it with the real services of its platform; tests fill
/// it with the fakes of `package:lm_app/testing.dart`. Nothing above this
/// bundle imports a plugin or `dart:io`.
class PlatformServices {
  const PlatformServices({
    required this.clock,
    required this.random,
    required this.jitter,
    required this.location,
    required this.transport,
    required this.vault,
    required this.store,
    required this.battery,
    required this.links,
    required this.httpClient,
    required this.mapSurface,
    required this.capabilities,
    required this.deviceLanguages,
  });

  final Clock clock;

  /// Bytes from the system's secure random source: keys, session ids.
  final RandomBytes random;

  /// A number in [0, 1) that needs no secrecy (reconnect spreading).
  final double Function() jitter;

  final LocationSource location;
  final RealtimeTransport transport;
  final KeyVault vault;
  final JsonStore store;
  final BatterySource battery;
  final LinkOpener links;

  /// Used for place search and routing only. Never for the relay.
  final http.Client httpClient;

  final MapSurfaceBuilder mapSurface;
  final PlatformCapabilities capabilities;

  /// The device's languages in its order of preference, as language codes
  /// (`fa`, `ar`, `en` …). Read once, at start, to choose the language of
  /// a first run.
  final List<String> Function() deviceLanguages;
}
