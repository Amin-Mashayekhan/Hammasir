import 'package:lm_core/src/route/route.dart';

/// Persian wording that follows rules: digits, distances, durations and the
/// sentence for each maneuver.
///
/// Neither Valhalla nor OSRM ships Persian guidance text, so the sentences
/// are built here from the kind of maneuver. The reference table
/// `test/data/guidance_fa.json` is the specification of this file.
abstract final class FaText {
  static const String _digits = '۰۱۲۳۴۵۶۷۸۹';

  /// Replaces Latin digits with Persian ones and `.` between digits with the
  /// Persian decimal separator.
  static String digits(String text) {
    final out = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      if (unit >= 0x30 && unit <= 0x39) {
        out.write(_digits[unit - 0x30]);
      } else if (unit == 0x2E &&
          i > 0 &&
          i < text.length - 1 &&
          _isDigit(text.codeUnitAt(i - 1)) &&
          _isDigit(text.codeUnitAt(i + 1))) {
        out.write('٫');
      } else {
        out.writeCharCode(unit);
      }
    }
    return out.toString();
  }

  static bool _isDigit(int unit) => unit >= 0x30 && unit <= 0x39;

  /// A distance as people say it: below 1 km in metres rounded to 10 (to 50
  /// from 300 m up), from 1 km in kilometres with one decimal below 10 km.
  static String distance(double meters) {
    final m = meters.isFinite && meters > 0 ? meters : 0.0;
    if (m < 10) return '${digits('${m.round()}')} متر';
    if (m < 300) return '${digits('${(m / 10).round() * 10}')} متر';
    if (m < 975) return '${digits('${(m / 50).round() * 50}')} متر';
    final km = m / 1000;
    if (km < 9.95) {
      final text = km.toStringAsFixed(1);
      return '${digits(text.endsWith('.0') ? text.substring(0, text.length - 2) : text)} کیلومتر';
    }
    return '${digits('${km.round()}')} کیلومتر';
  }

  /// A travel time: "کمتر از ۱ دقیقه", "۱۲ دقیقه", "۱ ساعت و ۵ دقیقه".
  static String duration(double seconds) {
    final s = seconds.isFinite && seconds > 0 ? seconds : 0.0;
    if (s < 60) return 'کمتر از ${digits('1')} دقیقه';
    final minutes = (s / 60).round();
    if (minutes < 60) return '${digits('$minutes')} دقیقه';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (rest == 0) return '${digits('$hours')} ساعت';
    return '${digits('$hours')} ساعت و ${digits('$rest')} دقیقه';
  }

  /// How long ago something happened: "هم‌اکنون", "۴۵ ثانیه پیش",
  /// "۳ دقیقه پیش", "۲ ساعت پیش", "۳ روز پیش".
  static String ago(Duration age) {
    final s = age.inSeconds;
    if (s < 10) return 'هم‌اکنون';
    if (s < 60) return '${digits('$s')} ثانیه پیش';
    if (s < 3600) return '${digits('${s ~/ 60}')} دقیقه پیش';
    if (s < 86400) return '${digits('${s ~/ 3600}')} ساعت پیش';
    return '${digits('${s ~/ 86400}')} روز پیش';
  }

  static const List<String> _ordinals = [
    'اول',
    'دوم',
    'سوم',
    'چهارم',
    'پنجم',
    'ششم',
    'هفتم',
    'هشتم',
    'نهم',
    'دهم',
  ];

  /// "اول" … "دهم", then the number followed by "م".
  static String ordinal(int n) =>
      n >= 1 && n <= _ordinals.length ? _ordinals[n - 1] : '${digits('$n')}م';

  /// The sentence for [maneuver].
  ///
  /// With [distanceMeters] (how far ahead it is) the sentence starts with the
  /// distance; without it, it reads as an entry of the list of steps.
  static String guidance(Maneuver maneuver, {double? distanceMeters}) {
    final street = _cleanName(maneuver.streetName);
    final action = _action(maneuver, street);
    final ahead = distanceMeters;
    // "Now" below 30 m: at walking pace that is the next few steps, and a
    // distance read out that late is already wrong.
    if (ahead == null || ahead < 30 || _isImmediate(maneuver.kind)) {
      return action;
    }
    if (_isArrival(maneuver.kind)) {
      final side = switch (maneuver.kind) {
        ManeuverKind.arriveRight => '؛ مقصد سمت راست شماست',
        ManeuverKind.arriveLeft => '؛ مقصد سمت چپ شماست',
        _ => '',
      };
      return '${distance(ahead)} تا مقصد$side';
    }
    return '${distance(ahead)} دیگر، $action';
  }

  static bool _isImmediate(ManeuverKind kind) =>
      kind == ManeuverKind.depart || kind == ManeuverKind.roundaboutExit;

  static bool _isArrival(ManeuverKind kind) =>
      kind == ManeuverKind.arrive ||
      kind == ManeuverKind.arriveRight ||
      kind == ManeuverKind.arriveLeft;

  static String? _cleanName(String? name) {
    final trimmed = name?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static String _action(Maneuver m, String? street) {
    String onto(String sentence) =>
        street == null ? sentence : '$sentence و وارد $street شوید';
    return switch (m.kind) {
      ManeuverKind.depart =>
        street == null ? 'حرکت کنید' : 'در $street حرکت کنید',
      ManeuverKind.arrive => 'به مقصد رسیدید',
      ManeuverKind.arriveRight => 'به مقصد رسیدید؛ مقصد سمت راست شماست',
      ManeuverKind.arriveLeft => 'به مقصد رسیدید؛ مقصد سمت چپ شماست',
      ManeuverKind.nameChange =>
        street == null ? 'مستقیم ادامه دهید' : 'مسیر را در $street ادامه دهید',
      ManeuverKind.continueStraight =>
        street == null ? 'مستقیم ادامه دهید' : 'مستقیم در $street ادامه دهید',
      ManeuverKind.slightRight => onto('کمی به راست بروید'),
      ManeuverKind.right => onto('به راست بپیچید'),
      ManeuverKind.sharpRight => onto('کاملاً به راست بپیچید'),
      ManeuverKind.uTurn => 'دور بزنید',
      ManeuverKind.sharpLeft => onto('کاملاً به چپ بپیچید'),
      ManeuverKind.left => onto('به چپ بپیچید'),
      ManeuverKind.slightLeft => onto('کمی به چپ بروید'),
      ManeuverKind.rampStraight =>
        street == null ? 'مستقیم وارد رمپ شوید' : 'از رمپ وارد $street شوید',
      ManeuverKind.rampRight =>
        street == null
            ? 'از سمت راست وارد رمپ شوید'
            : 'از رمپ سمت راست وارد $street شوید',
      ManeuverKind.rampLeft =>
        street == null
            ? 'از سمت چپ وارد رمپ شوید'
            : 'از رمپ سمت چپ وارد $street شوید',
      ManeuverKind.exitRight =>
        street == null
            ? 'از خروجی سمت راست خارج شوید'
            : 'از خروجی سمت راست به سمت $street خارج شوید',
      ManeuverKind.exitLeft =>
        street == null
            ? 'از خروجی سمت چپ خارج شوید'
            : 'از خروجی سمت چپ به سمت $street خارج شوید',
      ManeuverKind.keepStraight =>
        street == null
            ? 'در دوراهی مستقیم بروید'
            : 'در دوراهی مستقیم به سمت $street بروید',
      ManeuverKind.keepRight =>
        street == null
            ? 'در دوراهی سمت راست بمانید'
            : 'در دوراهی سمت راست بمانید، به سمت $street',
      ManeuverKind.keepLeft =>
        street == null
            ? 'در دوراهی سمت چپ بمانید'
            : 'در دوراهی سمت چپ بمانید، به سمت $street',
      ManeuverKind.merge =>
        street == null ? 'وارد مسیر اصلی شوید' : 'وارد $street شوید',
      ManeuverKind.mergeRight =>
        street == null
            ? 'از سمت راست وارد مسیر اصلی شوید'
            : 'از سمت راست وارد $street شوید',
      ManeuverKind.mergeLeft =>
        street == null
            ? 'از سمت چپ وارد مسیر اصلی شوید'
            : 'از سمت چپ وارد $street شوید',
      ManeuverKind.roundaboutEnter => _roundabout(m.roundaboutExit),
      ManeuverKind.roundaboutExit =>
        street == null
            ? 'از میدان خارج شوید'
            : 'از میدان خارج و وارد $street شوید',
      ManeuverKind.ferryEnter => 'سوار کشتی شوید',
      ManeuverKind.ferryExit => 'از کشتی پیاده شوید',
      ManeuverKind.other => 'مسیر را ادامه دهید',
    };
  }

  static String _roundabout(int? exit) => exit == null || exit < 1
      ? 'وارد میدان شوید'
      : 'وارد میدان شوید و از خروجی ${ordinal(exit)} خارج شوید';
}
