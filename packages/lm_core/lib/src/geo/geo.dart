import 'dart:math' as math;

import 'package:meta/meta.dart';

/// Mean Earth radius in metres (IUGG mean radius R1).
const double earthRadiusMeters = 6371008.8;

/// A position on the Earth in decimal degrees (WGS 84).
@immutable
class GeoPoint {
  const GeoPoint(this.lat, this.lon);

  final double lat;
  final double lon;

  /// Whether both values are finite and inside the valid ranges.
  bool get isValid =>
      lat.isFinite && lon.isFinite && lat.abs() <= 90 && lon.abs() <= 180;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lon == lon;

  @override
  int get hashCode => Object.hash(lat, lon);

  @override
  String toString() => 'GeoPoint($lat, $lon)';
}

double _rad(double degrees) => degrees * math.pi / 180;

/// Great-circle distance between [a] and [b] in metres (haversine).
double distanceMeters(GeoPoint a, GeoPoint b) {
  final dLat = _rad(b.lat - a.lat);
  final dLon = _rad(b.lon - a.lon);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.lat)) *
          math.cos(_rad(b.lat)) *
          math.pow(math.sin(dLon / 2), 2);
  return 2 * earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
}

/// Initial bearing from [a] to [b] in degrees, 0 = north, clockwise, [0, 360).
double bearingDegrees(GeoPoint a, GeoPoint b) {
  final lat1 = _rad(a.lat);
  final lat2 = _rad(b.lat);
  final dLon = _rad(b.lon - a.lon);
  final y = math.sin(dLon) * math.cos(lat2);
  final x =
      math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

/// Decodes an encoded polyline. Valhalla uses [precision] 6, OSRM 5.
///
/// Throws [FormatException] when the text is cut off or decodes to a point
/// outside the valid ranges.
List<GeoPoint> decodePolyline(String encoded, {int precision = 6}) {
  final factor = math.pow(10, precision).toDouble();
  final points = <GeoPoint>[];
  var index = 0;
  var lat = 0;
  var lon = 0;

  int next() {
    var result = 0;
    var shift = 0;
    while (true) {
      if (index >= encoded.length) {
        throw const FormatException('polyline ends inside a value');
      }
      final byte = encoded.codeUnitAt(index++) - 63;
      if (byte < 0 || byte > 63) {
        throw const FormatException('polyline holds an invalid character');
      }
      // Multiplication instead of a shift keeps this exact when compiled to
      // JavaScript, where bit operations work on 32 bits only.
      result += (byte & 0x1f) * math.pow(2, shift).toInt();
      shift += 5;
      if (byte < 0x20) break;
    }
    return result.isOdd ? -((result + 1) ~/ 2) : result ~/ 2;
  }

  while (index < encoded.length) {
    lat += next();
    lon += next();
    final point = GeoPoint(lat / factor, lon / factor);
    if (!point.isValid) {
      throw const FormatException('polyline decodes to an invalid point');
    }
    points.add(point);
  }
  return points;
}

/// The point of a polyline that is nearest to a position.
@immutable
class PolylineProjection {
  const PolylineProjection({
    required this.segmentIndex,
    required this.fraction,
    required this.point,
    required this.distanceMeters,
  });

  /// Index of the segment's first point.
  final int segmentIndex;

  /// Where on the segment the nearest point lies, 0 (start) to 1 (end).
  final double fraction;

  final GeoPoint point;

  /// Distance from the position to [point].
  final double distanceMeters;
}

/// Finds the point of [line] nearest to [position], looking at the segments
/// from [fromSegment] up to (not including) [toSegment].
///
/// Each segment is treated as flat (local equirectangular projection), which
/// is exact enough for the short segments of a road route.
PolylineProjection projectOnPolyline(
  List<GeoPoint> line,
  GeoPoint position, {
  int fromSegment = 0,
  int? toSegment,
}) {
  if (line.isEmpty) throw ArgumentError.value(line, 'line', 'is empty');
  if (line.length == 1) {
    return PolylineProjection(
      segmentIndex: 0,
      fraction: 0,
      point: line.first,
      distanceMeters: distanceMeters(line.first, position),
    );
  }
  final last = line.length - 1;
  final start = fromSegment.clamp(0, last - 1);
  final end = (toSegment ?? last).clamp(start + 1, last);
  final cosLat = math.cos(_rad(position.lat));

  var bestIndex = start;
  var bestFraction = 0.0;
  var bestDistance2 = double.infinity;
  for (var i = start; i < end; i++) {
    final a = line[i];
    final b = line[i + 1];
    // Metres relative to the position; x east, y north.
    final ax = _rad(a.lon - position.lon) * cosLat * earthRadiusMeters;
    final ay = _rad(a.lat - position.lat) * earthRadiusMeters;
    final bx = _rad(b.lon - position.lon) * cosLat * earthRadiusMeters;
    final by = _rad(b.lat - position.lat) * earthRadiusMeters;
    final dx = bx - ax;
    final dy = by - ay;
    final length2 = dx * dx + dy * dy;
    final t = length2 == 0
        ? 0.0
        : ((-ax * dx - ay * dy) / length2).clamp(0.0, 1.0);
    final px = ax + t * dx;
    final py = ay + t * dy;
    final d2 = px * px + py * py;
    if (d2 < bestDistance2) {
      bestDistance2 = d2;
      bestIndex = i;
      bestFraction = t;
    }
  }
  final a = line[bestIndex];
  final b = line[bestIndex + 1];
  return PolylineProjection(
    segmentIndex: bestIndex,
    fraction: bestFraction,
    point: GeoPoint(
      a.lat + (b.lat - a.lat) * bestFraction,
      a.lon + (b.lon - a.lon) * bestFraction,
    ),
    distanceMeters: math.sqrt(bestDistance2),
  );
}

/// Running length of [line] in metres: element `i` is the distance from the
/// first point to point `i`.
List<double> cumulativeMeters(List<GeoPoint> line) {
  final result = List<double>.filled(line.length, 0);
  for (var i = 1; i < line.length; i++) {
    result[i] = result[i - 1] + distanceMeters(line[i - 1], line[i]);
  }
  return result;
}
