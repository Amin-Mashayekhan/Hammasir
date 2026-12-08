import 'package:meta/meta.dart';

/// The 31 symbols a user id is made of: digits and capital letters without
/// the look-alikes `0 O 1 I L`. Defined in `protocol/PROTOCOL.md` §2.
const String userIdAlphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

/// Number of characters before the check character.
const int userIdBodyLength = 8;

/// Why a typed id was not accepted. The screen turns each into its own message.
enum UserIdProblem { empty, wrongLength, badCharacter, badCheck }

/// A relay account id: 8 characters and 1 check character.
@immutable
class UserId {
  const UserId._(this.value);

  /// The 9 characters as sent on the wire: upper case, no dashes.
  final String value;

  /// For people: `XXX-XXX-XXX`.
  String get display =>
      '${value.substring(0, 3)}-${value.substring(3, 6)}-${value.substring(6)}';

  /// Makes typed or pasted text comparable: trims, removes spaces and dashes,
  /// turns Persian and Arabic-Indic digits into Latin ones, upper-cases.
  static String normalize(String input) {
    final out = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(0x30 + rune - 0x06F0); // Persian digits
      } else if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(0x30 + rune - 0x0660); // Arabic-Indic digits
      } else if (_isSeparator(rune)) {
        continue;
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString().toUpperCase();
  }

  static bool _isSeparator(int rune) =>
      rune == 0x20 || // space
      rune == 0x09 ||
      rune == 0x0A ||
      rune == 0x0D ||
      rune == 0xA0 || // no-break space
      rune == 0x200C || // zero-width non-joiner, common on Persian keyboards
      rune == 0x200F || // right-to-left mark
      rune == 0x200E || // left-to-right mark
      rune == 0x2D || // hyphen-minus
      rune == 0x2010 ||
      rune == 0x2011 ||
      rune == 0x2012 ||
      rune == 0x2013 ||
      rune == 0x2014 ||
      rune == 0x2212 || // minus sign
      rune == 0x5F; // underscore

  /// The check character for the first [userIdBodyLength] characters.
  ///
  /// Throws [ArgumentError] when [body] is not 8 alphabet characters.
  static String checkCharacter(String body) {
    if (body.length != userIdBodyLength) {
      throw ArgumentError.value(body, 'body', 'must be 8 characters');
    }
    var sum = 0;
    for (var i = 0; i < body.length; i++) {
      final v = userIdAlphabet.indexOf(body[i]);
      if (v < 0) throw ArgumentError.value(body, 'body', 'bad character');
      sum += (i + 1) * v;
    }
    const n = userIdAlphabet.length;
    return userIdAlphabet[(n - sum % n) % n];
  }

  /// What is wrong with [input], or null when it is a well-formed id.
  static UserIdProblem? problemOf(String input) {
    final text = normalize(input);
    if (text.isEmpty) return UserIdProblem.empty;
    for (var i = 0; i < text.length; i++) {
      if (!userIdAlphabet.contains(text[i])) return UserIdProblem.badCharacter;
    }
    if (text.length != userIdBodyLength + 1) return UserIdProblem.wrongLength;
    final body = text.substring(0, userIdBodyLength);
    if (checkCharacter(body) != text[userIdBodyLength]) {
      return UserIdProblem.badCheck;
    }
    return null;
  }

  /// The id in [input], or null when [input] is not a well-formed id.
  static UserId? tryParse(String input) =>
      problemOf(input) == null ? UserId._(normalize(input)) : null;

  /// The id in [input]; throws [FormatException] when it is not well formed.
  static UserId parse(String input) =>
      tryParse(input) ?? (throw FormatException('not a user id', input));

  @override
  bool operator ==(Object other) => other is UserId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}
