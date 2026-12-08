@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

void main() {
  final table = jsonDecode(
    File('test/data/guidance_fa.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('the guidance table has at least the 60 rows the plan asks for', () {
    expect((table['rows'] as List).length, greaterThanOrEqualTo(60));
  });

  test('every kind of maneuver appears in the table', () {
    final covered = {for (final row in table['rows'] as List) (row as List)[0]};
    for (final kind in ManeuverKind.values) {
      expect(covered, contains(kind.name), reason: kind.name);
    }
  });

  group('guidance sentences', () {
    final rows = (table['rows'] as List).cast<List<dynamic>>();
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final kind = ManeuverKind.values.byName(row[0] as String);
      final street = row[1] as String?;
      final exit = row[2] as int?;
      final distance = (row[3] as num?)?.toDouble();
      final expected = row[4] as String;
      test('row $i: ${kind.name} / $street / $exit / $distance', () {
        final maneuver = Maneuver(
          kind: kind,
          streetName: street,
          roundaboutExit: exit,
          lengthMeters: 0,
          durationSeconds: 0,
          beginShapeIndex: 0,
          endShapeIndex: 0,
        );
        expect(FaText.guidance(maneuver, distanceMeters: distance), expected);
      });
    }
  });

  test('distances', () {
    for (final row in (table['distances'] as List).cast<List<dynamic>>()) {
      expect(
        FaText.distance((row[0] as num).toDouble()),
        row[1],
        reason: '${row[0]} m',
      );
    }
    expect(FaText.distance(-5), '۰ متر');
    expect(FaText.distance(double.nan), '۰ متر');
  });

  test('durations', () {
    for (final row in (table['durations'] as List).cast<List<dynamic>>()) {
      expect(
        FaText.duration((row[0] as num).toDouble()),
        row[1],
        reason: '${row[0]} s',
      );
    }
  });

  test('ages', () {
    expect(FaText.ago(Duration.zero), 'هم‌اکنون');
    expect(FaText.ago(const Duration(seconds: 9)), 'هم‌اکنون');
    expect(FaText.ago(const Duration(seconds: 45)), '۴۵ ثانیه پیش');
    expect(FaText.ago(const Duration(seconds: 61)), '۱ دقیقه پیش');
    expect(
      FaText.ago(const Duration(minutes: 59, seconds: 59)),
      '۵۹ دقیقه پیش',
    );
    expect(FaText.ago(const Duration(hours: 2, minutes: 10)), '۲ ساعت پیش');
    expect(FaText.ago(const Duration(days: 3, hours: 4)), '۳ روز پیش');
  });

  test('digits: Latin digits become Persian, the decimal point too', () {
    expect(FaText.digits('0123456789'), '۰۱۲۳۴۵۶۷۸۹');
    expect(FaText.digits('3.5 km'), '۳٫۵ km');
    expect(FaText.digits('v1.2.3'), 'v۱٫۲٫۳');
    expect(FaText.digits('end.'), 'end.');
    expect(FaText.digits('.5'), '.۵');
  });

  test('ordinals', () {
    expect(FaText.ordinal(1), 'اول');
    expect(FaText.ordinal(10), 'دهم');
    expect(FaText.ordinal(12), '۱۲م');
  });
}
