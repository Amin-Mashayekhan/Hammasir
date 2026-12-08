import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lm_app/lm_app.dart';

/// The names a message expects to be filled in, including the number a
/// plural chooses by: `{name}` and `{count, plural, …}`.
Set<String> placeholdersOf(String message) => {
  for (final match in RegExp(r'\{([A-Za-z_]\w*)\s*[,}]').allMatches(message))
    match.group(1)!,
};

Map<String, dynamic> readArb(String language) =>
    jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync())
        as Map<String, dynamic>;

Map<String, String> messagesOf(Map<String, dynamic> arb) => {
  for (final entry in arb.entries)
    if (!entry.key.startsWith('@')) entry.key: entry.value as String,
};

void main() {
  group('the text files', () {
    final fa = readArb('fa');
    final faMessages = messagesOf(fa);
    final others = {
      for (final code in ['ar', 'en']) code: messagesOf(readArb(code)),
    };
    final all = {'fa': faMessages, ...others};

    test('are one for each language the app offers', () {
      final files = Directory('lib/l10n')
          .listSync()
          .whereType<File>()
          .map((file) => file.uri.pathSegments.last)
          .where((name) => name.endsWith('.arb'))
          .toSet();
      expect(files, {for (final code in all.keys) 'app_$code.arb'});
      expect({for (final l in AppLanguage.values) l.code}, all.keys.toSet());
    });

    test('have the same keys', () {
      expect(faMessages, isNotEmpty);
      for (final MapEntry(key: code, value: messages) in others.entries) {
        expect(
          messages.keys.toSet().difference(faMessages.keys.toSet()),
          isEmpty,
          reason: 'only in $code',
        );
        expect(
          faMessages.keys.toSet().difference(messages.keys.toSet()),
          isEmpty,
          reason: 'missing in $code',
        );
      }
    });

    test('have no empty text', () {
      for (final MapEntry(key: code, value: messages) in all.entries) {
        for (final entry in messages.entries) {
          expect(entry.value.trim(), isNotEmpty, reason: '$code ${entry.key}');
        }
      }
    });

    test('ask for the same placeholders', () {
      for (final MapEntry(key: code, value: messages) in others.entries) {
        for (final key in faMessages.keys) {
          expect(
            placeholdersOf(messages[key]!),
            placeholdersOf(faMessages[key]!),
            reason: '$code $key',
          );
        }
      }
    });

    test('the template describes every placeholder it uses', () {
      for (final entry in faMessages.entries) {
        final used = placeholdersOf(entry.value);
        final meta = fa['@${entry.key}'] as Map<String, dynamic>?;
        final described =
            (meta?['placeholders'] as Map<String, dynamic>?)?.keys.toSet() ??
            <String>{};
        expect(described, used, reason: entry.key);
      }
    });

    test('Persian text has no Latin digits and no Arabic letter forms', () {
      for (final entry in faMessages.entries) {
        // Addresses of protocols are written as they are typed.
        final text = entry.value.replaceAll(RegExp(r'\{[^}]*\}'), '');
        expect(
          RegExp('[0-9]').hasMatch(text),
          isFalse,
          reason: '${entry.key}: Latin digit',
        );
        expect(
          RegExp('[يك٠-٩]').hasMatch(text),
          isFalse,
          reason: '${entry.key}: Arabic yeh, kaf or digit',
        );
      }
    });

    test('Arabic text has Latin digits and no Persian letter forms', () {
      // Latin digits, as the formatting library writes counts for "ar"
      // (decision 0010); the Persian letters and digits are easy to type
      // by mistake on a Persian keyboard.
      for (final entry in others['ar']!.entries) {
        expect(
          RegExp('[یکگچپژ۰-۹٠-٩]').hasMatch(entry.value),
          isFalse,
          reason: entry.key,
        );
      }
    });

    test('Arabic counts give every form the language has', () {
      const forms = ['zero', 'one', 'two', 'few', 'many', 'other'];
      final plurals = others['ar']!.entries.where(
        (entry) => entry.value.contains(', plural,'),
      );
      expect(plurals, isNotEmpty);
      for (final entry in plurals) {
        for (final form in forms) {
          expect(entry.value, contains(' $form{'), reason: entry.key);
        }
      }
    });
  });

  group('the source of the screens', () {
    final files = Directory('lib/src/ui')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();

    /// What is left of a string literal once `$name` and `${…}` are gone.
    String fixedPart(String literal) =>
        literal.replaceAll(RegExp(r'\$\{[^}]*\}|\$\w+'), '');

    bool hasLetter(String text) =>
        RegExp(r'\p{L}', unicode: true).hasMatch(text);

    test('is there', () => expect(files.length, greaterThan(10)));

    test('never reads the time itself', () {
      for (final file in files) {
        expect(
          file.readAsStringSync().contains('DateTime.now('),
          isFalse,
          reason: file.path,
        );
      }
    });

    test('shows no text written in the code', () {
      // A string literal handed straight to a text widget, or to one of
      // the named arguments that end up on screen or in a screen reader.
      final shown = [
        RegExp(
          r'''\b(?:Text|SelectableText)\(\s*(?:const\s+)?r?(['"])(.*?)\1''',
          dotAll: true,
        ),
        RegExp(
          r'''\b(?:tooltip|message|labelText|hintText|helperText|errorText|'''
          r'''semanticLabel|semanticsLabel|label|title|applicationName)\s*:'''
          r'''\s*r?(['"])(.*?)\1''',
          dotAll: true,
        ),
      ];
      for (final file in files) {
        final source = file.readAsStringSync();
        for (final pattern in shown) {
          for (final match in pattern.allMatches(source)) {
            expect(
              hasLetter(fixedPart(match.group(2)!)),
              isFalse,
              reason: '${file.path}: ${match.group(0)}',
            );
          }
        }
      }
    });

    test('imports no plugin and nothing of the machine', () {
      const allowed = [
        'dart:async',
        'package:flutter/',
        'package:flutter_riverpod/',
        'package:lm_app/',
        'package:lm_core/',
      ];
      final import = RegExp(r'''^import\s+['"]([^'"]+)['"]''', multiLine: true);
      for (final file in files) {
        for (final match in import.allMatches(file.readAsStringSync())) {
          final target = match.group(1)!;
          expect(
            allowed.any(target.startsWith),
            isTrue,
            reason: '${file.path} imports $target',
          );
        }
      }
    });
  });
}
