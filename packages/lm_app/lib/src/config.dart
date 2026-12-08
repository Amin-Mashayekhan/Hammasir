import 'package:lm_core/lm_core.dart';

/// Addresses and numbers that are the same for every user.
///
/// This file is the closed list of places the app talks to. Nothing in it
/// is a secret: the app holds no key or token of any service.
abstract final class AppConfig {
  /// The app's version, shown on the about screen and sent in the
  /// `User-Agent`. A test keeps it equal to `app/pubspec.yaml`.
  static const String version = '0.1.0';

  /// The relay this build connects to unless the user set another one.
  /// Given at build time (`--dart-define=HAMMASIR_RELAY_URL=wss://…/v1/ws`);
  /// empty means "not set up", and the people screen says so.
  static const String defaultRelayUrl = String.fromEnvironment(
    'HAMMASIR_RELAY_URL',
  );

  /// The routing engine of this build. There is deliberately no public
  /// server here: public demo servers forbid use by a published app.
  static const String defaultRoutingUrl = String.fromEnvironment(
    'HAMMASIR_ROUTING_URL',
  );

  /// Base map: OpenFreeMap, free and without a key, OpenStreetMap data.
  static const String mapStyleUrl =
      'https://tiles.openfreemap.org/styles/liberty';

  /// Place search while typing. Photon allows that; fair use applies.
  static final Uri photonUrl = Uri.parse('https://photon.komoot.io/api/');

  /// Place search as a fallback, only when the user presses "search".
  /// Its policy forbids search-as-you-type and more than one request a
  /// second.
  static final Uri nominatimUrl = Uri.parse(
    'https://nominatim.openstreetmap.org/search',
  );

  /// Where the base map's data and the search results come from; shown on
  /// the map and the about screen as their licences require.
  static final Uri osmCopyrightUrl = Uri.parse(
    'https://www.openstreetmap.org/copyright',
  );
  static final Uri openFreeMapUrl = Uri.parse('https://openfreemap.org');

  static const String userAgent = 'Hammasir/$version';

  /// Tehran, until the device's own position is known.
  static const GeoPoint initialCenter = GeoPoint(35.6892, 51.3890);
  static const double initialZoom = 11;

  /// Zoom used when the map jumps to a person or a place.
  static const double placeZoom = 15;
}
