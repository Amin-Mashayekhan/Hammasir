import 'package:lm_core/src/route/route.dart';

/// The forms of one counted word; see `ArText._counted`.
typedef _Words = ({
  String one,
  String two,
  String few,
  String many,
  String hundred,
});

/// Arabic wording that follows rules: distances, durations, ages and the
/// sentence for each maneuver.
///
/// Digits stay Latin, as the formatting library writes numbers for `ar`, so
/// that a count inside a translated sentence and a distance next to it look
/// the same (decision 0010). Counted words follow Arabic number agreement;
/// see [_counted]. The reference table `test/data/guidance_ar.json` is the
/// specification of this file.
abstract final class ArText {
  /// A distance as people say it, with the same rounding as the Persian
  /// and English text: metres rounded to 10 (to 50 from 300 m up), from
  /// 1 km kilometres with one decimal below 10 km.
  static String distance(double meters) {
    final m = meters.isFinite && meters > 0 ? meters : 0.0;
    if (m < 10) return '${m.round()} م';
    if (m < 300) return '${(m / 10).round() * 10} م';
    if (m < 975) return '${(m / 50).round() * 50} م';
    final km = m / 1000;
    if (km < 9.95) {
      final text = km.toStringAsFixed(1);
      return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text} كم';
    }
    return '${km.round()} كم';
  }

  /// A travel time: "أقل من دقيقة", "12 دقيقة", "ساعة واحدة و5 دقائق".
  static String duration(double seconds) {
    final s = seconds.isFinite && seconds > 0 ? seconds : 0.0;
    if (s < 60) return 'أقل من دقيقة';
    final minutes = (s / 60).round();
    if (minutes < 60) return _counted(minutes, _minutes);
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    final whole = _counted(hours, _hours);
    return rest == 0 ? whole : '$whole و${_counted(rest, _minutes)}';
  }

  /// How long ago something happened: "الآن", "منذ 45 ثانية",
  /// "منذ دقيقتين", "منذ 3 ساعات", "منذ 15 يومًا".
  static String ago(Duration age) {
    final s = age.inSeconds;
    if (s < 10) return 'الآن';
    if (s < 60) return 'منذ ${_counted(s, _secondsAgo)}';
    if (s < 3600) return 'منذ ${_counted(s ~/ 60, _minutesAgo)}';
    if (s < 86400) return 'منذ ${_counted(s ~/ 3600, _hoursAgo)}';
    return 'منذ ${_counted(s ~/ 86400, _daysAgo)}';
  }

  /// The words for one thing counted: alone for 1 and 2, and the noun that
  /// follows 3 to 10, 11 to 99, and 100 (also 0, 101, 102 …).
  static const _Words _minutes = (
    one: 'دقيقة واحدة',
    two: 'دقيقتان',
    few: 'دقائق',
    many: 'دقيقة',
    hundred: 'دقيقة',
  );
  static const _Words _hours = (
    one: 'ساعة واحدة',
    two: 'ساعتان',
    few: 'ساعات',
    many: 'ساعة',
    hundred: 'ساعة',
  );
  // After "منذ" the noun is in the genitive: the dual ends in -ين.
  static const _Words _secondsAgo = (
    one: 'ثانية',
    two: 'ثانيتين',
    few: 'ثوانٍ',
    many: 'ثانية',
    hundred: 'ثانية',
  );
  static const _Words _minutesAgo = (
    one: 'دقيقة',
    two: 'دقيقتين',
    few: 'دقائق',
    many: 'دقيقة',
    hundred: 'دقيقة',
  );
  static const _Words _hoursAgo = (
    one: 'ساعة',
    two: 'ساعتين',
    few: 'ساعات',
    many: 'ساعة',
    hundred: 'ساعة',
  );
  static const _Words _daysAgo = (
    one: 'يوم',
    two: 'يومين',
    few: 'أيام',
    many: 'يومًا',
    hundred: 'يوم',
  );

  /// [n] things in Arabic number agreement. The rule goes by the last two
  /// digits, as the language does: 103 takes the plural like 3, 111 the
  /// singular like 11; 1 and 2 are said with the word alone.
  static String _counted(int n, _Words w) {
    if (n == 1) return w.one;
    if (n == 2) return w.two;
    final last = n % 100;
    if (last >= 3 && last <= 10) return '$n ${w.few}';
    if (last >= 11) return '$n ${w.many}';
    return '$n ${w.hundred}';
  }

  static const List<String> _ordinals = [
    'الأول',
    'الثاني',
    'الثالث',
    'الرابع',
    'الخامس',
    'السادس',
    'السابع',
    'الثامن',
    'التاسع',
    'العاشر',
  ];

  /// "الأول" … "العاشر" (for المخرج, which is masculine), then "رقم 11".
  static String ordinal(int n) =>
      n >= 1 && n <= _ordinals.length ? _ordinals[n - 1] : 'رقم $n';

  /// The sentence for [maneuver].
  ///
  /// With [distanceMeters] (how far ahead it is) the sentence starts with
  /// "بعد …،"; without it, it reads as an entry of the list of steps. The
  /// same moments as in Persian are said without a distance: below 30 m,
  /// setting off, and leaving a roundabout.
  static String guidance(Maneuver maneuver, {double? distanceMeters}) {
    final street = _cleanName(maneuver.streetName);
    final ahead = distanceMeters;
    if (ahead == null || ahead < 30 || _isImmediate(maneuver.kind)) {
      return _action(maneuver, street);
    }
    if (_isArrival(maneuver.kind)) {
      final side = switch (maneuver.kind) {
        ManeuverKind.arriveRight => '؛ وجهتك على اليمين',
        ManeuverKind.arriveLeft => '؛ وجهتك على اليسار',
        _ => '',
      };
      return 'بعد ${distance(ahead)}، تصل إلى وجهتك$side';
    }
    return 'بعد ${distance(ahead)}، ${_action(maneuver, street)}';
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
        street == null ? sentence : '$sentence إلى $street';
    String toward(String sentence) =>
        street == null ? sentence : '$sentence باتجاه $street';
    return switch (m.kind) {
      ManeuverKind.depart => street == null ? 'انطلق' : 'انطلق في $street',
      ManeuverKind.arrive => 'وصلت إلى وجهتك',
      ManeuverKind.arriveRight => 'وصلت إلى وجهتك؛ وجهتك على اليمين',
      ManeuverKind.arriveLeft => 'وصلت إلى وجهتك؛ وجهتك على اليسار',
      ManeuverKind.nameChange =>
        street == null ? 'تابع للأمام' : 'تابع في $street',
      ManeuverKind.continueStraight =>
        street == null ? 'تابع للأمام' : 'تابع للأمام في $street',
      ManeuverKind.slightRight => onto('اتجه يمينًا قليلًا'),
      ManeuverKind.right => onto('انعطف يمينًا'),
      ManeuverKind.sharpRight => onto('انعطف يمينًا بحدة'),
      ManeuverKind.uTurn => 'استدر للخلف',
      ManeuverKind.sharpLeft => onto('انعطف يسارًا بحدة'),
      ManeuverKind.left => onto('انعطف يسارًا'),
      ManeuverKind.slightLeft => onto('اتجه يسارًا قليلًا'),
      ManeuverKind.rampStraight =>
        street == null ? 'اسلك المنحدر أمامك' : 'اسلك المنحدر إلى $street',
      ManeuverKind.rampRight => onto('اسلك المنحدر على اليمين'),
      ManeuverKind.rampLeft => onto('اسلك المنحدر على اليسار'),
      ManeuverKind.exitRight => toward('اسلك المخرج على اليمين'),
      ManeuverKind.exitLeft => toward('اسلك المخرج على اليسار'),
      ManeuverKind.keepStraight => toward('عند التفرع، تابع للأمام'),
      ManeuverKind.keepRight => toward('عند التفرع، الزم اليمين'),
      ManeuverKind.keepLeft => toward('عند التفرع، الزم اليسار'),
      ManeuverKind.merge => 'اندمج في ${street ?? 'الطريق الرئيسي'}',
      ManeuverKind.mergeRight =>
        'اندمج من اليمين في ${street ?? 'الطريق الرئيسي'}',
      ManeuverKind.mergeLeft =>
        'اندمج من اليسار في ${street ?? 'الطريق الرئيسي'}',
      ManeuverKind.roundaboutEnter => _roundabout(m.roundaboutExit),
      ManeuverKind.roundaboutExit => onto('اخرج من الدوّار'),
      ManeuverKind.ferryEnter => 'اركب العبّارة',
      ManeuverKind.ferryExit => 'انزل من العبّارة',
      ManeuverKind.other => 'تابع المسار',
    };
  }

  static String _roundabout(int? exit) => exit == null || exit < 1
      ? 'ادخل الدوّار'
      : 'ادخل الدوّار واسلك المخرج ${ordinal(exit)}';
}
