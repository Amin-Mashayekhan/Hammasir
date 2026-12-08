import 'package:flutter/widgets.dart';
import 'package:lm_app/src/settings/settings_controller.dart';
import 'package:lm_core/lm_core.dart';

/// English wording of distances, times and turn instructions: the
/// counterpart of the core's `FaText` and `ArText`. Kept as plain functions so the
/// wording is tested without any widget.
abstract final class EnText {
  /// Same rounding as the Persian text: metres to 10 (to 50 from 300 m),
  /// kilometres with one decimal below 10 km.
  static String distance(double meters) {
    final m = meters.isFinite && meters > 0 ? meters : 0.0;
    if (m < 10) return '${m.round()} m';
    if (m < 300) return '${(m / 10).round() * 10} m';
    if (m < 975) return '${(m / 50).round() * 50} m';
    final km = m / 1000;
    if (km < 9.95) {
      final text = km.toStringAsFixed(1);
      final short = text.endsWith('.0')
          ? text.substring(0, text.length - 2)
          : text;
      return '$short km';
    }
    return '${km.round()} km';
  }

  static String duration(double seconds) {
    final s = seconds.isFinite && seconds > 0 ? seconds : 0.0;
    if (s < 60) return 'less than 1 min';
    final minutes = (s / 60).round();
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0 ? '$hours h' : '$hours h $rest min';
  }

  static String ago(Duration age) {
    final s = age.inSeconds;
    if (s < 10) return 'just now';
    if (s < 60) return '$s s ago';
    if (s < 3600) return '${s ~/ 60} min ago';
    if (s < 86400) return '${s ~/ 3600} h ago';
    return '${s ~/ 86400} d ago';
  }

  /// The routing engine's own sentence when it gave one, otherwise a plain
  /// sentence for the kind of maneuver. With [distanceMeters] of 30 m or
  /// more the sentence starts with the distance.
  static String guidance(Maneuver maneuver, {double? distanceMeters}) {
    final given = maneuver.engineText?.trim();
    final action = given == null || given.isEmpty ? _action(maneuver) : given;
    final ahead = distanceMeters;
    if (ahead == null || ahead < 30 || maneuver.kind == ManeuverKind.depart) {
      return action;
    }
    return 'In ${distance(ahead)}: $action';
  }

  static String _action(Maneuver m) {
    final street = m.streetName?.trim();
    final named = street != null && street.isNotEmpty;
    final onto = named ? ' onto $street' : '';
    return switch (m.kind) {
      ManeuverKind.depart => named ? 'Set off on $street.' : 'Set off.',
      ManeuverKind.arrive => 'You have arrived.',
      ManeuverKind.arriveRight => 'Your destination is on the right.',
      ManeuverKind.arriveLeft => 'Your destination is on the left.',
      ManeuverKind.nameChange => 'Continue$onto.',
      ManeuverKind.continueStraight => 'Continue straight$onto.',
      ManeuverKind.slightRight => 'Bear right$onto.',
      ManeuverKind.right => 'Turn right$onto.',
      ManeuverKind.sharpRight => 'Turn sharp right$onto.',
      ManeuverKind.uTurn => 'Make a U-turn$onto.',
      ManeuverKind.sharpLeft => 'Turn sharp left$onto.',
      ManeuverKind.left => 'Turn left$onto.',
      ManeuverKind.slightLeft => 'Bear left$onto.',
      ManeuverKind.rampStraight => 'Take the ramp$onto.',
      ManeuverKind.rampRight => 'Take the ramp on the right$onto.',
      ManeuverKind.rampLeft => 'Take the ramp on the left$onto.',
      ManeuverKind.exitRight => 'Take the exit on the right$onto.',
      ManeuverKind.exitLeft => 'Take the exit on the left$onto.',
      ManeuverKind.keepStraight => 'Keep straight$onto.',
      ManeuverKind.keepRight => 'Keep right$onto.',
      ManeuverKind.keepLeft => 'Keep left$onto.',
      ManeuverKind.merge => 'Merge$onto.',
      ManeuverKind.mergeRight => 'Merge to the right$onto.',
      ManeuverKind.mergeLeft => 'Merge to the left$onto.',
      ManeuverKind.roundaboutEnter =>
        m.roundaboutExit == null || m.roundaboutExit! < 1
            ? 'Enter the roundabout.'
            : 'Enter the roundabout and take exit ${m.roundaboutExit}.',
      ManeuverKind.roundaboutExit => 'Leave the roundabout$onto.',
      ManeuverKind.ferryEnter => 'Board the ferry.',
      ManeuverKind.ferryExit => 'Leave the ferry.',
      ManeuverKind.other => 'Continue$onto.',
    };
  }
}

/// Numbers, distances, times and instructions in the language on screen.
///
/// Persian is written with Persian digits; Arabic and English keep Latin
/// ones, as the formatting library does for counts inside the texts
/// (decision 0010).
@immutable
class Fmt {
  const Fmt(this.language);

  factory Fmt.of(BuildContext context) =>
      Fmt(AppLanguage.ofCode(Localizations.localeOf(context).languageCode));

  final AppLanguage language;

  /// Latin digits in [text] become Persian ones when the screen is Persian.
  String digits(String text) => switch (language) {
    AppLanguage.fa => FaText.digits(text),
    AppLanguage.ar || AppLanguage.en => text,
  };

  String distance(double meters) => switch (language) {
    AppLanguage.fa => FaText.distance(meters),
    AppLanguage.ar => ArText.distance(meters),
    AppLanguage.en => EnText.distance(meters),
  };

  String duration(double seconds) => switch (language) {
    AppLanguage.fa => FaText.duration(seconds),
    AppLanguage.ar => ArText.duration(seconds),
    AppLanguage.en => EnText.duration(seconds),
  };

  String ago(Duration age) => switch (language) {
    AppLanguage.fa => FaText.ago(age),
    AppLanguage.ar => ArText.ago(age),
    AppLanguage.en => EnText.ago(age),
  };

  String guidance(
    Maneuver maneuver, {
    double? distanceMeters,
  }) => switch (language) {
    AppLanguage.fa => FaText.guidance(maneuver, distanceMeters: distanceMeters),
    AppLanguage.ar => ArText.guidance(maneuver, distanceMeters: distanceMeters),
    AppLanguage.en => EnText.guidance(maneuver, distanceMeters: distanceMeters),
  };
}
