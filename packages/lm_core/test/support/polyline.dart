import 'package:lm_core/lm_core.dart';

/// Encodes points as a polyline with 6 decimal digits, the way Valhalla
/// does. Test-only: the app never encodes.
String encodePolyline6(List<GeoPoint> points) {
  final out = StringBuffer();
  var lastLat = 0;
  var lastLon = 0;
  void write(int delta) {
    var value = delta < 0 ? -2 * delta - 1 : 2 * delta;
    while (value >= 0x20) {
      out.writeCharCode((0x20 | (value % 0x20)) + 63);
      value ~/= 0x20;
    }
    out.writeCharCode(value + 63);
  }

  for (final point in points) {
    final lat = (point.lat * 1e6).round();
    final lon = (point.lon * 1e6).round();
    write(lat - lastLat);
    write(lon - lastLon);
    lastLat = lat;
    lastLon = lon;
  }
  return out.toString();
}
