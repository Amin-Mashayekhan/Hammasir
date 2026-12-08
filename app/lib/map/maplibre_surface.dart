import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hammasir/map/map_start_watch.dart';
import 'package:lm_app/lm_app.dart';
import 'package:lm_core/lm_core.dart';
import 'package:maplibre/maplibre.dart';

/// The map of the app, drawn by MapLibre. The only file that knows the map
/// package: screens describe what to show with a [MapSurfaceConfig].
class MapLibreSurface extends StatefulWidget {
  const MapLibreSurface({required this.config, super.key});

  /// The [MapSurfaceBuilder] of this renderer.
  static Widget builder(BuildContext context, MapSurfaceConfig config) =>
      MapLibreSurface(config: config);

  final MapSurfaceConfig config;

  @override
  State<MapLibreSurface> createState() => _MapLibreSurfaceState();
}

class _MapLibreSurfaceState extends State<MapLibreSurface> {
  /// Space kept free around a set of points the camera is fitted to.
  static const EdgeInsets _fitPadding = EdgeInsets.fromLTRB(56, 120, 56, 200);

  /// Fitting two points that are close together stops zooming in here.
  static const double _fitMaxZoom = 16;

  static const CameraAnimation _animation = CameraAnimation.ease(
    duration: Duration(milliseconds: 600),
  );

  MapController? _controller;
  StreamSubscription<MapCameraCommand>? _commands;

  /// The newest command that arrived before the map existed.
  MapCameraCommand? _pending;

  /// The map layers of the lines last drawn, so that a rebuild with the
  /// same line does not convert thousands of points again.
  final Map<String, ({MapLine line, PolylineLayer layer})> _lineLayers = {};

  /// Waits for the map package's report that this map could not be made.
  late final MapStartWatch _startWatch = MapStartWatch(_onStartFailure);

  @override
  void initState() {
    super.initState();
    _listen();
    _startWatch.start();
  }

  @override
  void didUpdateWidget(MapLibreSurface old) {
    super.didUpdateWidget(old);
    if (!identical(old.config.camera, widget.config.camera)) {
      unawaited(_commands?.cancel());
      _listen();
    }
  }

  @override
  void dispose() {
    _startWatch.stop();
    unawaited(_commands?.cancel());
    super.dispose();
  }

  void _onStartFailure(FlutterErrorDetails details) {
    // With more than one map open, every map that has not started yet hears
    // of the failure; the app shows one map.
    if (!mounted || _controller != null) return;
    widget.config.onCannotDraw?.call(details.exceptionAsString());
  }

  void _listen() {
    _commands = widget.config.camera.commands.listen((command) {
      final controller = _controller;
      if (controller == null) {
        _pending = command;
      } else {
        unawaited(_run(controller, command));
      }
    });
  }

  void _onCreated(MapController controller) {
    _controller = controller;
    _startWatch.stop();
    final pending = _pending;
    _pending = null;
    if (pending != null) unawaited(_run(controller, pending));
  }

  Future<void> _run(MapController controller, MapCameraCommand command) async {
    final update = switch (command) {
      CameraMoveTo(:final point, :final zoom) => CameraUpdate.position(
        center: _geo(point),
        zoom: zoom,
      ),
      CameraFit(:final points) => CameraUpdate.points(
        points.map(_geo).toList(growable: false),
        padding: _fitPadding,
        maxZoom: _fitMaxZoom,
      ),
    };
    try {
      await controller.animateCamera(update, animation: _animation);
    } on Exception {
      // The map was closed in the meantime; there is nothing left to move
      // and nothing the user needs to hear about.
    }
  }

  List<Layer> _layers(List<MapLine> lines) {
    final ids = <String>{};
    final layers = <Layer>[];
    for (final line in lines) {
      if (line.points.length < 2 || !ids.add(line.id)) continue;
      final known = _lineLayers[line.id];
      final PolylineLayer layer;
      if (known != null &&
          identical(known.line.points, line.points) &&
          known.line.color == line.color &&
          known.line.width == line.width) {
        layer = known.layer;
      } else {
        layer = PolylineLayer(
          id: 'hammasir-line-${line.id}',
          polylines: [
            Feature(
              geometry: LineString.from(
                line.points.map(_geo).toList(growable: false),
              ),
            ),
          ],
          color: .literal(line.color),
          width: .literal(line.width),
        );
        _lineLayers[line.id] = (line: line, layer: layer);
      }
      layers.add(layer);
    }
    _lineLayers.removeWhere((id, _) => !ids.contains(id));
    return layers;
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    return MapLibreMap(
      options: MapOptions(
        style: MapStyle.url(config.styleUrl),
        initCamera: CameraUpdate.position(
          center: _geo(config.initialCenter),
          zoom: config.initialZoom,
        ),
        // A flat map: tilting adds nothing to finding a person or a road.
        maxPitch: 0,
      ),
      onMapCreated: _onCreated,
      onLongClick: (event) =>
          config.onLongPress?.call(GeoPoint(event.point.lat, event.point.lon)),
      onCameraMoveStart: (event) {
        if (event.reason == CameraChangeReason.gesture) {
          config.onMovedByUser?.call();
        }
      },
      onError: (event) => config.onError?.call(event.message),
      layers: _layers(config.scene.lines),
      children: [
        WidgetLayer(
          allowInteraction: true,
          markers: [
            for (final marker in config.scene.markers)
              Marker(
                point: _geo(marker.point),
                size: marker.size,
                child: KeyedSubtree(
                  key: ValueKey<String>(marker.id),
                  child: marker.child,
                ),
              ),
          ],
        ),
        const MapCompass(hideIfRotatedNorth: true),
        // The copyright notice of the map data is drawn by the screen, where
        // it stays clear of the panels and can be tapped.
      ],
    );
  }

  static Geographic _geo(GeoPoint point) =>
      Geographic(lon: point.lon, lat: point.lat);
}
