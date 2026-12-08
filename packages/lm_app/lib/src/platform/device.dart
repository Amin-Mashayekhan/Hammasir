import 'package:meta/meta.dart';

/// The battery level, where the device tells.
abstract interface class BatterySource {
  /// 0..100, or null when unknown (desktops, most browsers).
  Future<int?> percent();
}

/// Opens a link outside the app.
abstract interface class LinkOpener {
  /// False when nothing on the device could open it.
  Future<bool> open(Uri uri);
}

/// What this device and build can do. Code asks about a capability, never
/// about the name of a platform.
@immutable
class PlatformCapabilities {
  const PlatformCapabilities({
    required this.sharesWithScreenOff,
    required this.keysInSystemKeyStore,
    required this.sendsOwnUserAgent,
  });

  /// Everything on: used by tests that do not care.
  const PlatformCapabilities.all()
    : sharesWithScreenOff = true,
      keysInSystemKeyStore = true,
      sendsOwnUserAgent = true;

  /// Positions keep flowing after the screen goes off (Android with its
  /// notice). Where false, the screen says that sharing pauses when the app
  /// is not in front.
  final bool sharesWithScreenOff;

  /// Private keys are protected by the system's key store. In a browser
  /// they are only as safe as the browser's own storage.
  final bool keysInSystemKeyStore;

  /// The app can name itself in the `User-Agent` of its requests. A browser
  /// does not allow that.
  final bool sendsOwnUserAgent;
}
