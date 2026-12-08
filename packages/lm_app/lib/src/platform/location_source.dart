import 'package:lm_core/lm_core.dart';
import 'package:meta/meta.dart';

/// Whether the app may read the device's position right now.
enum LocationAccess {
  granted,

  /// Not granted; the system will still show its question when asked.
  denied,

  /// Refused for good: only the system settings can change it.
  deniedForever,

  /// The device's location service itself is switched off.
  serviceOff,

  /// This device or browser has no way to give a position.
  unsupported,
}

/// One position from the device.
@immutable
class DeviceFix {
  const DeviceFix({
    required this.point,
    required this.accuracyMeters,
    required this.timeMs,
    this.speedMps,
    this.headingDegrees,
  });

  final GeoPoint point;
  final double accuracyMeters;
  final double? speedMps;
  final double? headingDegrees;

  /// When the device measured it, on the device's wall clock.
  final int timeMs;
}

/// What the system shows while positions are read with the app in the
/// background. On Android this is the foreground-service notification; it is
/// never hidden.
@immutable
class BackgroundNotice {
  const BackgroundNotice({required this.title, required this.text});

  final String title;
  final String text;

  @override
  bool operator ==(Object other) =>
      other is BackgroundNotice && other.title == title && other.text == text;

  @override
  int get hashCode => Object.hash(title, text);
}

/// The device's position sensor.
///
/// The app never asks for "always" access: positions are read only while
/// the app is open, or while sharing is on and the notice is showing.
abstract interface class LocationSource {
  Future<LocationAccess> check();

  /// Shows the system's question when that is still possible.
  Future<LocationAccess> request();

  /// Positions until the subscription is cancelled. [background] set means
  /// "keep delivering with the screen off", with that notice showing.
  Stream<DeviceFix> watch({
    required LocationEffort effort,
    required Duration interval,
    BackgroundNotice? background,
  });

  /// One fresh position, or null when none could be had in reasonable time.
  Future<DeviceFix?> current();

  /// Opens the system page where the user can change the permission.
  Future<void> openSettings();
}
