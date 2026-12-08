import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_core/lm_core.dart';
import 'package:url_launcher/url_launcher.dart';

/// The app's own small channel to the Android activity
/// (`android/.../MainActivity.kt`). Only Android answers on it.
abstract final class AndroidDevice {
  static const MethodChannel _channel = MethodChannel('hammasir/device');

  static bool get isThisDevice =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Asks for the permission to show notifications (Android 13 and later).
  /// Returns whether they may be shown; false also when it could not ask.
  static Future<bool> askForNotifications() async {
    if (!isThisDevice) return false;
    try {
      return await _channel.invokeMethod<bool>('askForNotifications') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<int?> batteryPercent() async {
    if (!isThisDevice) return null;
    try {
      return await _channel.invokeMethod<int>('batteryPercent');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

/// The battery level, where the app can learn it: Android only for now.
/// Elsewhere positions are sent at the normal pace whatever the battery.
class DeviceBattery implements BatterySource {
  const DeviceBattery();

  @override
  Future<int?> percent() async {
    final level = await AndroidDevice.batteryPercent();
    return level != null && level >= 0 && level <= 100 ? level : null;
  }
}

/// Opens web links in the system browser, outside the app.
class SystemLinkOpener implements LinkOpener {
  const SystemLinkOpener();

  @override
  Future<bool> open(Uri uri) async {
    if (uri.scheme != 'https' && uri.scheme != 'http') return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      return false;
    }
  }
}

/// Random bytes from the operating system's generator, for keys.
RandomBytes secureRandomBytes() {
  final random = Random.secure();
  return (length) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return bytes;
  };
}

/// A number in [0, 1) for spreading reconnect attempts; no secret.
double Function() plainJitter() => Random().nextDouble;
