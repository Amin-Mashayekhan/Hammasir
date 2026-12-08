import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:lm_core/lm_core.dart';

/// Something drawn at a place on the map. The widget comes from this
/// library, so how a marker looks is decided (and tested) here; the map
/// engine only puts it at [point].
@immutable
class MapMarker {
  const MapMarker({
    required this.id,
    required this.point,
    required this.size,
    required this.child,
  });

  final String id;
  final GeoPoint point;
  final Size size;
  final Widget child;
}

/// A line on the map (a route).
@immutable
class MapLine {
  const MapLine({
    required this.id,
    required this.points,
    required this.color,
    required this.width,
  });

  final String id;
  final List<GeoPoint> points;
  final Color color;
  final double width;
}

/// Everything the app wants drawn on top of the base map, as plain data.
/// The screen builds a new scene whenever its state changes; the surface
/// draws exactly that.
@immutable
class MapScene {
  const MapScene({this.markers = const [], this.lines = const []});

  final List<MapMarker> markers;
  final List<MapLine> lines;
}

/// A request to move the visible part of the map.
@immutable
sealed class MapCameraCommand {
  const MapCameraCommand();
}

class CameraMoveTo extends MapCameraCommand {
  const CameraMoveTo(this.point, {this.zoom});

  final GeoPoint point;

  /// Null keeps the current zoom unless it is further out than a street
  /// view, then the surface zooms in.
  final double? zoom;
}

class CameraFit extends MapCameraCommand {
  const CameraFit(this.points);

  final List<GeoPoint> points;
}

/// Carries camera requests from the screens to whichever map surface is on
/// screen. The screens never hold the engine's own controller.
class MapCamera {
  final StreamController<MapCameraCommand> _commands =
      StreamController<MapCameraCommand>.broadcast(sync: true);

  Stream<MapCameraCommand> get commands => _commands.stream;

  void moveTo(GeoPoint point, {double? zoom}) =>
      _commands.add(CameraMoveTo(point, zoom: zoom));

  void fit(List<GeoPoint> points) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      moveTo(points.first);
    } else {
      _commands.add(CameraFit(points));
    }
  }

  Future<void> dispose() => _commands.close();
}

/// What the screen hands to the map surface.
@immutable
class MapSurfaceConfig {
  const MapSurfaceConfig({
    required this.styleUrl,
    required this.initialCenter,
    required this.initialZoom,
    required this.scene,
    required this.camera,
    this.onLongPress,
    this.onMovedByUser,
    this.onError,
    this.onCannotDraw,
  });

  final String styleUrl;
  final GeoPoint initialCenter;
  final double initialZoom;
  final MapScene scene;
  final MapCamera camera;
  final void Function(GeoPoint point)? onLongPress;

  /// The user dragged or zoomed the map; "follow me" switches off.
  final VoidCallback? onMovedByUser;

  /// The base map could not be loaded (no network, style missing ...).
  final void Function(String message)? onError;

  /// The map engine cannot draw on this device at all, for example on a
  /// computer whose graphics driver lacks what the engine needs. The map
  /// area stays empty; everything else in the app still works. Called at
  /// most once per surface, and never once the map has been drawn.
  final void Function(String reason)? onCannotDraw;
}

/// Builds the map widget. The real one wraps the map engine and lives in
/// the runner; tests use a plain widget that lists what it was given.
typedef MapSurfaceBuilder = Widget Function(
  BuildContext context,
  MapSurfaceConfig config,
);
