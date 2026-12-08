@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

void main() {
  final table = jsonDecode(
    File('test/data/guidance_ar.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  List<List<dynamic>> section(String name) =>
      (table[name] as List).cast<List<dynamic>>();

  test('the guidance table has as many rows as the Persian one asks for', () {
    expect(section('rows').length, greaterThanOrEqualTo(60));
  });

  test('every kind of maneuver appears in the table', () {
    final covered = {for (final row in section('rows')) row[0]};
    for (final kind in ManeuverKind.values) {
      expect(covered, contains(kind.name), reason: kind.name);
    }
  });

  group('guidance sentences', () {
    final rows = section('rows');
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final kind = ManeuverKind.values.byName(row[0] as String);
      final street = row[1] as String?;
      final exit = row[2] as int?;
      final distance = (row[3] as num?)?.toDouble();
      test('row $i: ${kind.name} / $street / $exit / $distance', () {
        final maneuver = Maneuver(
          kind: kind,
          streetName: street,
          roundaboutExit: exit,
          lengthMeters: 0,
          durationSeconds: 0,
          beginShapeIndex: 0,
          endShapeIndex: 0,
          // The engine's own sentence is never used for Arabic.
          engineText: 'Turn somewhere.',
        );
        expect(ArText.guidance(maneuver, distanceMeters: distance), row[4]);
      });
    }
  });

  test('distances', () {
    for (final row in section('distances')) {
      expect(
        ArText.distance((row[0] as num).toDouble()),
        row[1],
        reason: '${row[0]} m',
      );
    }
    expect(ArText.distance(-5), '0 م');
    expect(ArText.distance(double.nan), '0 م');
  });

  test('durations', () {
    for (final row in section('durations')) {
      expect(
        ArText.duration((row[0] as num).toDouble()),
        row[1],
        reason: '${row[0]} s',
      );
    }
    expect(ArText.duration(double.infinity), 'أقل من دقيقة');
  });

  test('ages', () {
    for (final row in section('ages')) {
      expect(
        ArText.ago(Duration(seconds: row[0] as int)),
        row[1],
        reason: '${row[0]} s',
      );
    }
  });

  test('ordinals', () {
    expect(ArText.ordinal(1), 'الأول');
    expect(ArText.ordinal(10), 'العاشر');
    expect(ArText.ordinal(12), 'رقم 12');
  });

  test('Arabic text uses Arabic letter forms, never the Persian ones', () {
    final all = [
      for (final row in section('rows')) row[4] as String,
      for (final row in section('distances')) row[1] as String,
      for (final row in section('durations')) row[1] as String,
      for (final row in section('ages')) row[1] as String,
    ];
    for (final text in all) {
      expect(RegExp('[یکگچپژ۰-۹]').hasMatch(text), isFalse, reason: text);
    }
  });
}
