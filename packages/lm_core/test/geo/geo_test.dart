import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

import '../support/polyline.dart';

void main() {
  const tehran = GeoPoint(35.6892, 51.3890);
  const mashhad = GeoPoint(36.2605, 59.6168);

  group('distanceMeters', () {
    test('zero for the same point', () {
      expect(distanceMeters(tehran, tehran), 0);
    });

    test('one degree of latitude is about 111.2 km', () {
      expect(
        distanceMeters(const GeoPoint(35, 51), const GeoPoint(36, 51)),
        closeTo(111195, 10),
      );
    });

    test('Tehran to Mashhad is about 740 km in a straight line', () {
      // Independent figure: the great-circle distance between the two city
      // centres is commonly given as roughly 740 km.
      expect(distanceMeters(tehran, mashhad), closeTo(741000, 5000));
    });

    test('is symmetric', () {
      expect(
        distanceMeters(tehran, mashhad),
        closeTo(distanceMeters(mashhad, tehran), 1e-6),
      );
    });
  });

  group('bearingDegrees', () {
    test('the four main directions', () {
      const o = GeoPoint(35, 51);
      expect(bearingDegrees(o, const GeoPoint(36, 51)), closeTo(0, 0.01));
      expect(bearingDegrees(o, const GeoPoint(35, 52)), closeTo(90, 0.5));
      expect(bearingDegrees(o, const GeoPoint(34, 51)), closeTo(180, 0.01));
      expect(bearingDegrees(o, const GeoPoint(35, 50)), closeTo(270, 0.5));
    });
  });

  group('decodePolyline', () {
    test('the documented example of the polyline format (precision 5)', () {
      // From Google's "Encoded Polyline Algorithm Format" page.
      final points = decodePolyline(
        '_p~iF~ps|U_ulLnnqC_mqNvxq`@',
        precision: 5,
      );
      expect(points, const [
        GeoPoint(38.5, -120.2),
        GeoPoint(40.7, -120.95),
        GeoPoint(43.252, -126.453),
      ]);
    });

    test('precision 6 round trip, including negative and large values', () {
      const line = [
        GeoPoint(35.700912, 51.391234),
        GeoPoint(35.700913, 51.391233),
        GeoPoint(-33.868820, 151.209296),
        GeoPoint(89.999999, -179.999999),
        GeoPoint(0, 0),
      ];
      expect(decodePolyline(encodePolyline6(line)), line);
    });

    test('empty text is an empty line', () {
      expect(decodePolyline(''), isEmpty);
    });

    test('cut-off or invalid text throws FormatException', () {
      final good = encodePolyline6(const [GeoPoint(35.7, 51.39)]);
      expect(
        () => decodePolyline(good.substring(0, good.length - 1)),
        throwsFormatException,
      );
      expect(() => decodePolyline('\u0001\u0002'), throwsFormatException);
      // Decodes to a latitude above 90.
      expect(
        () => decodePolyline(encodePolyline6(const [GeoPoint(123, 0)])),
        throwsFormatException,
      );
    });
  });

  group('projectOnPolyline', () {
    // A line going east along latitude 35.7, about 904 m per 0.01 degree.
    const line = [
      GeoPoint(35.7, 51.40),
      GeoPoint(35.7, 51.41),
      GeoPoint(35.7, 51.42),
    ];

    test('a point north of the middle of the first segment', () {
      final p = projectOnPolyline(line, const GeoPoint(35.7009, 51.405));
      expect(p.segmentIndex, 0);
      expect(p.fraction, closeTo(0.5, 0.001));
      expect(p.point.lat, closeTo(35.7, 1e-9));
      expect(p.point.lon, closeTo(51.405, 1e-6));
      expect(p.distanceMeters, closeTo(100, 1));
    });

    test('before the start and after the end clamp to the ends', () {
      final before = projectOnPolyline(line, const GeoPoint(35.7, 51.39));
      expect(before.segmentIndex, 0);
      expect(before.fraction, 0);
      final after = projectOnPolyline(line, const GeoPoint(35.7, 51.43));
      expect(after.segmentIndex, 1);
      expect(after.fraction, 1);
    });

    test('the search window limits which segments are looked at', () {
      final p = projectOnPolyline(
        line,
        const GeoPoint(35.7, 51.405),
        fromSegment: 1,
      );
      expect(p.segmentIndex, 1);
      expect(p.fraction, 0);
    });

    test('a line of one point and a repeated point do not divide by zero', () {
      final single = projectOnPolyline(const [
        GeoPoint(35.7, 51.4),
      ], const GeoPoint(35.7, 51.41));
      expect(single.distanceMeters, closeTo(903, 5));
      final repeated = projectOnPolyline(const [
        GeoPoint(35.7, 51.4),
        GeoPoint(35.7, 51.4),
      ], const GeoPoint(35.7, 51.4));
      expect(repeated.distanceMeters, 0);
      expect(() => projectOnPolyline(const [], tehran), throwsArgumentError);
    });
  });

  test('cumulativeMeters adds up the segment lengths', () {
    const line = [
      GeoPoint(35.7, 51.40),
      GeoPoint(35.7, 51.41),
      GeoPoint(35.71, 51.41),
    ];
    final sums = cumulativeMeters(line);
    expect(sums[0], 0);
    expect(sums[1], closeTo(distanceMeters(line[0], line[1]), 1e-9));
    expect(sums[2], closeTo(sums[1] + distanceMeters(line[1], line[2]), 1e-9));
    expect(cumulativeMeters(const []), isEmpty);
  });

  test('GeoPoint validity', () {
    expect(const GeoPoint(90, 180).isValid, isTrue);
    expect(const GeoPoint(90.1, 0).isValid, isFalse);
    expect(const GeoPoint(0, -180.1).isValid, isFalse);
    expect(const GeoPoint(double.nan, 0).isValid, isFalse);
  });
}
