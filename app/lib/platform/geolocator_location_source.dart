import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hammasir/platform/device_services.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_core/lm_core.dart';

/// The device's position through the `geolocator` plugin.
///
/// Only "while the app is in use" access is ever asked for. On Android a
/// [BackgroundNotice] turns the subscription into a foreground service with
/// a notification that stays for as long as positions are read; the app
/// never asks for background location access. On the other platforms
/// positions are read only while the app is open and in front.
///
/// Windows needs two corrections, both from `geolocator_windows` 0.3.0
/// (`windows/geolocator_plugin.cpp`): its "check" is itself the request
/// (`OnCheckPermission` calls `RequestAccessAsync`), and the positions it
/// gives carry their time in seconds and a speed and heading of 0 when they
/// are unknown. See [check] and [fixFromPosition].
class GeolocatorLocationSource implements LocationSource {
  GeolocatorLocationSource();

  /// How long a single "where am I now" may take.
  static const Duration _currentTimeout = Duration(seconds: 10);

  /// Used when the device gives a position without saying how good it is.
  static const double unknownAccuracyMeters = 1000;

  bool get _android => AndroidDevice.isThisDevice;

  bool get _windows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Whether the user has asked for position access during this run.
  bool _askedHere = false;

  bool get _apple =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// On Windows the plugin cannot look without asking, and newer versions
  /// of Windows show their question to desktop apps. Until the user asks
  /// during this run the answer is "not granted, can be asked", and nothing
  /// is sent to the system; so each run starts with the position off until
  /// the user presses the position button or turns sharing on.
  @override
  Future<LocationAccess> check() {
    if (_windows && !_askedHere) return Future.value(LocationAccess.denied);
    return _guarded(() async {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceOff;
      }
      return _access(await Geolocator.checkPermission());
    });
  }

  @override
  Future<LocationAccess> request() {
    _askedHere = true;
    return _guarded(() async {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationAccess.serviceOff;
      }
      return _access(await Geolocator.requestPermission());
    });
  }

  @override
  Stream<DeviceFix> watch({
    required LocationEffort effort,
    required Duration interval,
    BackgroundNotice? background,
  }) async* {
    if (_android && background != null) {
      // Android 13 and later show the notification of the foreground
      // service only with this permission. Without it the service still
      // runs and the system lists it among the active apps.
      await AndroidDevice.askForNotifications();
    }
    yield* Geolocator.getPositionStream(
      locationSettings: _settings(effort, interval, background),
    ).map(_fix);
  }

  @override
  Future<DeviceFix?> current() async {
    // Asking the device without access would raise the system's question
    // at a moment the user did not choose.
    if (await check() != LocationAccess.granted) return null;
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: _currentTimeout,
        ),
      );
      return _fix(position);
    } on TimeoutException {
      return null;
    } on LocationServiceDisabledException {
      return null;
    } on PermissionDeniedException {
      return null;
    } on PositionUpdateException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
    } on PlatformException {
      // No settings page on this platform.
    } on MissingPluginException {
      // The same.
      // A platform without the plugin answers with an Error.
      // ignore: avoid_catching_errors
    } on UnimplementedError {
      // The same.
    }
  }

  LocationSettings _settings(
    LocationEffort effort,
    Duration interval,
    BackgroundNotice? background,
  ) {
    final accuracy = switch (effort) {
      LocationEffort.high => LocationAccuracy.high,
      LocationEffort.low => LocationAccuracy.low,
    };
    if (kIsWeb) return WebSettings(accuracy: accuracy);
    if (_android) {
      return AndroidSettings(
        accuracy: accuracy,
        intervalDuration: interval,
        foregroundNotificationConfig: background == null
            ? null
            : ForegroundNotificationConfig(
                notificationTitle: background.title,
                notificationText: background.text,
                notificationChannelName: background.title,
                setOngoing: true,
                // Keeps the processor awake between positions so that they
                // are also sent with the screen off.
                enableWakeLock: true,
              ),
      );
    }
    if (_apple) {
      return AppleSettings(
        accuracy: accuracy,
        activityType: ActivityType.otherNavigation,
        // Reading in the background is not set up for these platforms.
        allowBackgroundLocationUpdates: false,
      );
    }
    return LocationSettings(accuracy: accuracy);
  }

  static LocationAccess _access(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine => LocationAccess.denied,
      };

  static Future<LocationAccess> _guarded(
    Future<LocationAccess> Function() ask,
  ) async {
    try {
      return await ask();
    } on PermissionRequestInProgressException {
      return LocationAccess.denied;
    } on PermissionDefinitionsNotFoundException {
      return LocationAccess.unsupported;
    } on MissingPluginException {
      return LocationAccess.unsupported;
      // A platform without the plugin answers with an Error.
      // ignore: avoid_catching_errors
    } on UnimplementedError {
      return LocationAccess.unsupported;
    } on PlatformException {
      return LocationAccess.unsupported;
    }
  }

  DeviceFix _fix(Position position) =>
      fixFromPosition(position, zeroMeansUnknown: _windows);
}

/// The first moment of the year 2000, in milliseconds since 1970. No real
/// position is older.
const int _year2000Ms = 946684800000;

/// Turns the plugin's [position] into the app's [DeviceFix].
///
/// [zeroMeansUnknown]: the device reports a speed or heading of exactly 0
/// when it does not know it (Windows); those are dropped rather than taken
/// as "standing still, facing north". A time before the year 2000 was given
/// in seconds where milliseconds were expected (Windows) and is scaled.
@visibleForTesting
DeviceFix fixFromPosition(Position position, {required bool zeroMeansUnknown}) {
  final speed = position.speed;
  final heading = position.heading;
  final accuracy = position.accuracy;
  final timeMs = position.timestamp.millisecondsSinceEpoch;
  bool known(double value) => !(zeroMeansUnknown && value == 0);
  return DeviceFix(
    point: GeoPoint(position.latitude, position.longitude),
    accuracyMeters: position.hasAccuracy && accuracy.isFinite && accuracy > 0
        ? accuracy
        : GeolocatorLocationSource.unknownAccuracyMeters,
    timeMs: timeMs > 0 && timeMs < _year2000Ms ? timeMs * 1000 : timeMs,
    speedMps: position.hasSpeed && speed.isFinite && speed >= 0 && known(speed)
        ? speed
        : null,
    headingDegrees:
        position.hasHeading &&
            heading.isFinite &&
            heading >= 0 &&
            heading < 360 &&
            known(heading)
        ? heading
        : null,
  );
}
