@TestOn('vm')
library;

import 'package:lm_core/lm_core.dart';
import 'package:test/test.dart';

import '../support/vectors.dart';

void main() {
  final ids = vector('ids.json');

  test('the alphabet has 31 symbols and none of the look-alikes', () {
    expect(userIdAlphabet, ids['alphabet']);
    expect(userIdAlphabet.length, 31);
    expect(userIdAlphabet.split('').toSet().length, 31);
    for (final c in '0O1IL'.split('')) {
      expect(userIdAlphabet.contains(c), isFalse, reason: c);
    }
  });

  test('check characters match the shared vectors', () {
    for (final row in (ids['valid'] as List).cast<Map<String, dynamic>>()) {
      final body = row['body'] as String;
      final check = row['check'] as String;
      expect(UserId.checkCharacter(body), check, reason: body);
      expect(UserId.tryParse('$body$check')?.value, '$body$check');
    }
  });

  test('invalid ids are refused for the stated reason', () {
    for (final row in (ids['invalid'] as List).cast<Map<String, dynamic>>()) {
      final input = row['input'] as String;
      expect(UserId.problemOf(input)?.name, row['problem'], reason: '"$input"');
      expect(UserId.tryParse(input), isNull);
    }
  });

  test('every single wrong character is caught', () {
    const id = 'K7P29QX47';
    expect(UserId.tryParse(id), isNotNull);
    for (var i = 0; i < id.length; i++) {
      for (final c in userIdAlphabet.split('')) {
        if (c == id[i]) continue;
        final wrong = id.replaceRange(i, i + 1, c);
        expect(UserId.tryParse(wrong), isNull, reason: wrong);
      }
    }
  });

  test('every swap of two neighbours is caught', () {
    const id = 'K7P29QX47';
    for (var i = 0; i < id.length - 1; i++) {
      if (id[i] == id[i + 1]) continue;
      final swapped = id.replaceRange(i, i + 2, '${id[i + 1]}${id[i]}');
      expect(UserId.tryParse(swapped), isNull, reason: swapped);
    }
  });

  test('typed forms are normalised: case, dashes, spaces, Persian digits', () {
    const id = 'K7P29QX47';
    expect(UserId.tryParse('k7p-29q-x47')?.value, id);
    expect(UserId.tryParse('  K7P 29Q X47 ')?.value, id);
    expect(UserId.tryParse('K۷P-۲۹Q-X۴۷')?.value, id);
    expect(UserId.tryParse('K٧P٢٩QX٤٧')?.value, id);
    expect(UserId.tryParse('K7P‌29Q‏X47')?.value, id);
    expect(UserId.parse(id).display, 'K7P-29Q-X47');
    expect(() => UserId.parse('nope'), throwsFormatException);
  });
}
