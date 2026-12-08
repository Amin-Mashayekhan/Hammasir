// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'هم‌مسير';

  @override
  String get ok => 'حسنًا';

  @override
  String get cancel => 'إلغاء';

  @override
  String get close => 'إغلاق';

  @override
  String get save => 'حفظ';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get languageLabel => 'اللغة';

  @override
  String get onboardingTitle => 'مرحبًا بك في هم‌مسير';

  @override
  String get onboardingIntro =>
      'خريطة وتوجيه وعرض حيّ للموقع، فقط بين أشخاص قبِل بعضُهم بعضًا.';

  @override
  String get onboardingNote => 'لن يتصل التطبيق بأي مكان قبل أن توافق.';

  @override
  String get onboardingAccept => 'أوافق وأبدأ';

  @override
  String get disclosureTitle => 'ما الذي يرسله هذا التطبيق وإلى أين';

  @override
  String get disclosureMap =>
      'الخريطة: عندما تنظر إلى الخريطة، تُجلب أجزاء الخريطة لتلك المنطقة من OpenFreeMap.';

  @override
  String get disclosureSearch =>
      'البحث: فقط عندما تبحث، يُرسَل النص الذي تكتبه إلى خدمة Photon، وإلى Nominatim عند الحاجة.';

  @override
  String get disclosureRoute =>
      'التوجيه: فقط عندما تطلب مسارًا، تُرسَل نقطتا البداية والوجهة إلى خادم التوجيه.';

  @override
  String get disclosureShare =>
      'موقعك: فقط ما دمت قد شغّلت «مشاركة الموقع»، يُرسَل موقعك مشفّرًا عبر الخادم الوسيط، ولا يستطيع قراءته إلا من قبلتهم.';

  @override
  String get disclosureRelay =>
      'يعرف الخادم الوسيط مفاتيحك العامة ومعرّفك ومن ترتبط بهم، لكنه لا يرى أبدًا موقعك ولا اسمك ولا الأسماء التي تعطيها للآخرين.';

  @override
  String get searchHint => 'ابحث عن مكان';

  @override
  String get peopleTooltip => 'الرفاق';

  @override
  String get settingsTooltip => 'الإعدادات';

  @override
  String get myLocationTooltip => 'موقعي';

  @override
  String incomingBadge(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString طلب جديد',
      many: '$countString طلبًا جديدًا',
      few: '$countString طلبات جديدة',
      two: 'طلبان جديدان',
      one: 'طلب جديد',
      zero: 'لا طلبات جديدة',
    );
    return '$_temp0';
  }

  @override
  String get attributionTooltip => 'مصادر بيانات الخريطة';

  @override
  String get selectedPoint => 'النقطة المحددة';

  @override
  String get mapDestination => 'الوجهة';

  @override
  String get locationDenied => 'لم يُمنح إذن الوصول إلى الموقع.';

  @override
  String get locationDeniedForever =>
      'الوصول إلى الموقع متوقف لهذا التطبيق. فعّله من إعدادات الجهاز.';

  @override
  String get openDeviceSettings => 'إعدادات الجهاز';

  @override
  String get locationServiceOff => 'خدمة تحديد الموقع في الجهاز متوقفة.';

  @override
  String get locationUnsupported =>
      'هذا الجهاز أو المتصفح لا يستطيع تحديد الموقع.';

  @override
  String get mapLoadFailed =>
      'تعذّر تحميل الخريطة. تحقّق من الاتصال بالإنترنت.';

  @override
  String get mapCannotDraw =>
      'لا يمكن عرض الخريطة على هذا الجهاز؛ قد يفيد تحديث برنامج تشغيل الرسوميات. مشاركة موقعك وقائمة رفاقك ما زالتا تعملان.';

  @override
  String get shareTitleOff => 'مشاركة الموقع متوقفة';

  @override
  String get shareSubtitleOff => 'لا أحد يرى موقعك.';

  @override
  String get shareTurnOn => 'تشغيل مشاركة الموقع';

  @override
  String get shareStop => 'إيقاف';

  @override
  String get shareStopSemantic => 'إيقاف مشاركة الموقع';

  @override
  String shareOnTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يُشارَك موقعك مع $countString شخص',
      many: 'يُشارَك موقعك مع $countString شخصًا',
      few: 'يُشارَك موقعك مع $countString أشخاص',
      two: 'يُشارَك موقعك مع شخصين',
      one: 'يُشارَك موقعك مع شخص واحد',
      zero: 'يُشارَك موقعك مع $countString شخص',
    );
    return '$_temp0';
  }

  @override
  String get shareOnNobody =>
      'المشاركة مشغّلة، لكن ليس لديك رفاق بعد؛ لا أحد يرى موقعك.';

  @override
  String get shareAddPeople => 'إضافة رفاق';

  @override
  String shareLineRecipients(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString شخص متصلون الآن ويتلقون موقعك.',
      many: '$countString شخصًا متصلون الآن ويتلقون موقعك.',
      few: '$countString أشخاص متصلون الآن ويتلقون موقعك.',
      two: 'شخصان متصلان الآن ويتلقيان موقعك.',
      one: 'شخص واحد متصل الآن ويتلقى موقعك.',
      zero: 'لا أحد متصل الآن.',
    );
    return '$_temp0';
  }

  @override
  String get shareLineNobodyOnline => 'لا أحد منهم متصل الآن؛ لا يُرسَل شيء.';

  @override
  String get shareLineWaitingRelay => 'بانتظار الاتصال بالخادم الوسيط…';

  @override
  String get shareLineNoPosition => 'الجهاز لا يوفّر موقعًا.';

  @override
  String get shareLineLowBattery =>
      'البطارية منخفضة؛ يُرسَل الموقع على فترات أطول.';

  @override
  String get shareExplainTitle => 'تشغيل مشاركة الموقع';

  @override
  String get shareExplainWho =>
      'ما دامت مشغّلة، يرى كل من في قائمة رفاقك موقعك الحيّ على خريطته الخاصة.';

  @override
  String get shareExplainStop =>
      'عند الضغط على «إيقاف» تتوقف المشاركة في اللحظة نفسها، وتُزال علامتك من خرائطهم.';

  @override
  String get shareExplainClose =>
      'إغلاق التطبيق يوقف المشاركة أيضًا، ولا تعود إلى العمل من تلقاء نفسها أبدًا.';

  @override
  String get shareExplainForeground =>
      'على هذا الجهاز، يتوقف إرسال الموقع ما دام التطبيق ليس أمامك.';

  @override
  String get shareExplainBackground =>
      'ما دامت المشاركة مشغّلة، يظهر إشعار دائم حتى عندما تكون الشاشة مطفأة.';

  @override
  String get shareExplainConfirm => 'تشغيل';

  @override
  String get shareNoticeTitle => 'هم‌مسير: مشاركة الموقع مشغّلة';

  @override
  String get shareNoticeText =>
      'يُرسَل موقعك إلى رفاقك. للإيقاف، افتح التطبيق.';

  @override
  String get shareFailNoAccount =>
      'لم يُنشأ حساب على هذا الجهاز بعد. تحقّق من الاتصال بالخادم الوسيط.';

  @override
  String get relayConnecting => 'جارٍ الاتصال بالخادم الوسيط…';

  @override
  String get relayReconnecting =>
      'انقطع الاتصال بالخادم الوسيط؛ تجري إعادة المحاولة…';

  @override
  String get relayNoEndpoint => 'لم يُضبط عنوان الخادم الوسيط.';

  @override
  String get relayUpdateRequired =>
      'هذا الإصدار من التطبيق لم يعد يعمل مع الخادم الوسيط. حدّث التطبيق.';

  @override
  String get relayUpdateAction => 'تنزيل الإصدار الجديد';

  @override
  String get relayAuthFailed => 'الخادم الوسيط لا يعرف هذا الحساب.';

  @override
  String get relayAuthFailedAction => 'إنشاء حساب جديد';

  @override
  String get relayReplaced => 'هذا الحساب متصل في مكان آخر.';

  @override
  String get relayReplacedAction => 'استخدامه هنا';

  @override
  String get relayOnline => 'متصل';

  @override
  String get relayStopped => 'غير متصل';

  @override
  String get replaceAccountTitle => 'إنشاء حساب جديد؟';

  @override
  String get replaceAccountBody =>
      'يُنسى الحساب السابق وكل رفاقه على هذا الجهاز، وتحصل على معرّف جديد. لا يمكن التراجع عن ذلك.';

  @override
  String get peopleTitle => 'الرفاق';

  @override
  String get myIdLabel => 'معرّفي';

  @override
  String get myIdHint => 'أعطِ هذا المعرّف لمن تريد أن ترتبط به.';

  @override
  String get myIdMissing =>
      'ليس لديك معرّف بعد. يُنشأ بعد الاتصال بالخادم الوسيط.';

  @override
  String get copyId => 'نسخ المعرّف';

  @override
  String get idCopied => 'نُسخ المعرّف.';

  @override
  String get addByIdLabel => 'إضافة بالمعرّف';

  @override
  String get addByIdSend => 'إرسال الطلب';

  @override
  String get idProblemLength => 'المعرّف مكوّن من 9 رموز.';

  @override
  String get idProblemCharacter => 'أحد هذه الرموز لا يُستخدم في المعرّفات.';

  @override
  String get idProblemCheck => 'المعرّف مكتوب بشكل خاطئ؛ أحد الرموز غير صحيح.';

  @override
  String get errOffline => 'أنت غير متصل بالخادم الوسيط.';

  @override
  String get errTimeout => 'لم يردّ الخادم الوسيط. حاول مرة أخرى.';

  @override
  String get errBadId => 'هذا المعرّف غير صحيح.';

  @override
  String get errSelf => 'هذا معرّفك أنت.';

  @override
  String get errAlreadyMatched => 'أنت مرتبط بهذا الشخص من قبل.';

  @override
  String get errAlreadyAsked => 'أرسلت طلبًا إلى هذا المعرّف من قبل.';

  @override
  String get errBlockedByMe => 'لقد حظرت هذا المعرّف. ارفع الحظر أولًا.';

  @override
  String errMatchLimit(String max) {
    return 'قائمة رفاقك ممتلئة (الحد الأقصى $max).';
  }

  @override
  String get errRateLimited => 'أرسلت طلبات كثيرة. حاول مرة أخرى بعد قليل.';

  @override
  String get errNoRequest => 'هذا الطلب لم يعد موجودًا.';

  @override
  String get errUnknown => 'لم يتمّ ذلك. حاول مرة أخرى.';

  @override
  String get requestSent => 'أُرسل الطلب.';

  @override
  String get sectionIncoming => 'الطلبات الواردة';

  @override
  String get sectionPeople => 'الرفاق';

  @override
  String get sectionOutgoing => 'الطلبات المرسلة';

  @override
  String get sectionBlocked => 'المحظورون';

  @override
  String get emptyPeople =>
      'ليس لديك رفاق بعد. أدخل معرّف أحدهم أو أعطه معرّفك.';

  @override
  String get incomingExplain =>
      'إذا قبلت، يستطيع كلٌّ منكما رؤية موقع الآخر، لكن فقط ما دام الآخر قد شغّل المشاركة.';

  @override
  String get outgoingExplain =>
      'لا يستطيع التطبيق أن يعرف إن كان الطلب قد شوهد أو رُفض.';

  @override
  String get accept => 'قبول';

  @override
  String get reject => 'رفض';

  @override
  String get block => 'حظر';

  @override
  String get unblock => 'رفع الحظر';

  @override
  String get cancelRequest => 'إلغاء الطلب';

  @override
  String get remove => 'إزالة من الرفاق';

  @override
  String personActions(String name) {
    return 'إجراءات $name';
  }

  @override
  String get statusOffline => 'غير متصل';

  @override
  String get statusOnline => 'متصل؛ المشاركة متوقفة';

  @override
  String get statusSharing => 'يشارك موقعه';

  @override
  String get statusSharingStale => 'المشاركة مشغّلة، لكن لم يصل موقع حديث';

  @override
  String get statusUnknown => 'غير معروف (أنت غير متصل بالخادم الوسيط)';

  @override
  String statusLastSeen(String age) {
    return 'آخر موقع: $age';
  }

  @override
  String get personShowOnMap => 'عرض على الخريطة';

  @override
  String get personNoPosition => 'لا يوجد موقع لعرضه.';

  @override
  String get personRename => 'تغيير الاسم';

  @override
  String get renameTitle => 'اسم هذا الشخص';

  @override
  String get renameField => 'الاسم';

  @override
  String get renameHint =>
      'يبقى هذا الاسم على هذا الجهاز فقط ولا يُرسَل إلى أحد.';

  @override
  String get personSafetyCode => 'رمز الأمان';

  @override
  String get safetyCodeExplain =>
      'قارن هذا الرمز بالرمز الظاهر على جهازه (وجهًا لوجه أو بالهاتف). إن تطابقا، فلا أحد يقف بينكما.';

  @override
  String removeTitle(String name) {
    return 'إزالة $name؟';
  }

  @override
  String get removeBody => 'من هذه اللحظة لن يرى موقعك ولن ترى موقعه.';

  @override
  String blockTitle(String name) {
    return 'حظر $name؟';
  }

  @override
  String get blockBody => 'ينتهي الارتباط ولن يستطيع إرسال طلبات إليك بعد ذلك.';

  @override
  String get searchTitle => 'البحث';

  @override
  String get searchFieldHint => 'اسم المكان أو العنوان';

  @override
  String get searchClear => 'مسح';

  @override
  String get searchIdle => 'اكتب اسم مكان أو عنوانًا.';

  @override
  String searchTooShort(String min) {
    return 'اكتب نصًا أطول (الحد الأدنى $min من الأحرف)، أو اضغط زر البحث.';
  }

  @override
  String get searchLoading => 'جارٍ البحث…';

  @override
  String get searchEmpty => 'لم يُعثر على شيء.';

  @override
  String get searchFailOffline =>
      'خدمة البحث غير متاحة. تحقّق من الاتصال بالإنترنت.';

  @override
  String get searchFailTimeout => 'لم تردّ خدمة البحث في الوقت المناسب.';

  @override
  String get searchFailBusy => 'خدمة البحث مشغولة. حاول مرة أخرى بعد قليل.';

  @override
  String get searchFailRefused => 'رفضت خدمة البحث طلب هذا التطبيق.';

  @override
  String get searchFailUnknown => 'تعذّر فهم ردّ خدمة البحث.';

  @override
  String get searchExplainTitle => 'إلى أين يذهب نص البحث';

  @override
  String get searchExplainBody =>
      'يُرسَل ما تكتبه إلى خدمة Photon، وإلى Nominatim عند الحاجة، للعثور على الأماكن. إن كان موقعك معروفًا، تُرسَل منطقته التقريبية أيضًا لتظهر النتائج الأقرب أولًا.';

  @override
  String get searchExplainConfirm => 'فهمت';

  @override
  String routeTo(String name) {
    return 'المسار إلى $name';
  }

  @override
  String get modeCar => 'سيارة';

  @override
  String get modeMotorcycle => 'دراجة نارية';

  @override
  String get modeBicycle => 'دراجة هوائية';

  @override
  String get modeFoot => 'سيرًا على الأقدام';

  @override
  String get routeLoading => 'جارٍ البحث عن مسار…';

  @override
  String get routeStart => 'ابدأ';

  @override
  String get routeSteps => 'خطوات المسار';

  @override
  String get routeClose => 'إغلاق المسار';

  @override
  String get routeAllowLocation => 'السماح بالموقع';

  @override
  String get routeProblemNoPosition => 'موقعك غير معروف؛ لا توجد نقطة بداية.';

  @override
  String get routeProblemOffline =>
      'خادم التوجيه غير متاح. تحقّق من الاتصال بالإنترنت.';

  @override
  String get routeProblemTimeout => 'لم يردّ خادم التوجيه في الوقت المناسب.';

  @override
  String get routeProblemBusy => 'خادم التوجيه مشغول. حاول مرة أخرى بعد قليل.';

  @override
  String get routeProblemOutsideCoverage =>
      'هذه النقطة بعيدة عن الطرق أو خارج نطاق خادم التوجيه.';

  @override
  String get routeProblemNoRoute =>
      'لم يُعثر على مسار بين هاتين النقطتين لوسيلة التنقل هذه.';

  @override
  String get routeProblemNoEngine =>
      'لم يُضبط خادم التوجيه. أدخل عنوانه في الإعدادات.';

  @override
  String get routeProblemUnknown => 'تعذّر فهم ردّ خادم التوجيه.';

  @override
  String get openSettings => 'فتح الإعدادات';

  @override
  String navRemaining(String distance, String duration) {
    return 'المتبقي: $distance · $duration';
  }

  @override
  String get navWaiting => 'بانتظار الموقع…';

  @override
  String get navContinue => 'تابع المسار حتى الوجهة';

  @override
  String get navRerouting => 'جارٍ البحث عن مسار جديد…';

  @override
  String get navRerouteFailed => 'لم يُعثر على مسار جديد؛ يُعرض المسار السابق.';

  @override
  String get navArrived => 'وصلت إلى وجهتك.';

  @override
  String get navStop => 'إنهاء التوجيه';

  @override
  String get navRecenter => 'العودة إلى موقعي';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get sectionRelay => 'الخادم الوسيط';

  @override
  String relayStatusLabel(String status) {
    return 'الحالة: $status';
  }

  @override
  String get relayAddressLabel => 'عنوان الخادم الوسيط';

  @override
  String get relayAddressHelp =>
      'اتركه فارغًا لاستخدام العنوان المضمّن في هذا الإصدار.';

  @override
  String get relayAddressInvalid => 'يجب أن يبدأ العنوان بـ wss:// أو ws://.';

  @override
  String get saved => 'حُفظ.';

  @override
  String get relayTest => 'اختبار الاتصال';

  @override
  String relayTestOk(String ms) {
    return 'زمن الاستجابة: $ms ملّي ثانية';
  }

  @override
  String get relayTestFail => 'لم يصل أي ردّ.';

  @override
  String get sectionRouting => 'خادم التوجيه';

  @override
  String get routingAddressLabel => 'عنوان خادم التوجيه (Valhalla)';

  @override
  String get routingAddressHelp =>
      'الخوادم التجريبية العامة ليست مخصّصة لتطبيق منشور؛ أدخل عنوان خادمك.';

  @override
  String get routingAddressInvalid =>
      'يجب أن يبدأ العنوان بـ https:// أو http://.';

  @override
  String get sectionAbout => 'حول التطبيق';

  @override
  String aboutVersion(String version) {
    return 'الإصدار $version';
  }

  @override
  String get aboutData =>
      'بيانات الخريطة: © المساهمون في OpenStreetMap (رخصة ODbL). المربعات ونمط الخريطة: OpenFreeMap، مبنية على OpenMapTiles. البحث: Photon وNominatim.';

  @override
  String get aboutOsm => 'حقوق نشر OpenStreetMap';

  @override
  String get aboutLicenses => 'تراخيص الحزم البرمجية';

  @override
  String get sectionPrivacy => 'الخصوصية';

  @override
  String get privacyDevice =>
      'على هذا الجهاز: مفاتيحك الخاصة، والأسماء التي أعطيتها لرفاقك، والمعرّفات التي أرسلت إليها طلبات، والإعدادات.';

  @override
  String get privacyRelay =>
      'على الخادم الوسيط: مفاتيحك العامة ومعرّفك، وقائمة رفاقك، والطلبات وحالات الحظر. لا يُحفظ أي موقع هناك أبدًا.';

  @override
  String get privacyKeysBrowser =>
      'على هذا الجهاز تُحفظ المفاتيح في تخزين التطبيق أو المتصفح نفسه، وأمانها بقدر أمانه.';

  @override
  String get sectionDanger => 'حذف الحساب';

  @override
  String get deleteAccount => 'حذف الحساب';

  @override
  String get deleteAccountBody =>
      'يُمحى حسابك من الخادم الوسيط، ويفقدك رفاقك، وتُحذف المفاتيح والبيانات على هذا الجهاز. لا يمكن التراجع عن ذلك.';

  @override
  String get deleteAccountCheck => 'أعلم أنه لا يمكن التراجع عن ذلك';

  @override
  String get deleteAccountConfirm => 'حذف نهائي';

  @override
  String get deleteFailOffline =>
      'أنت غير متصل بالخادم الوسيط؛ لم يُحذف الحساب.';

  @override
  String get deleteFailTimeout => 'لم يردّ الخادم الوسيط؛ لم يُحذف الحساب.';

  @override
  String get deleteFailUnknown => 'تعذّر حذف الحساب.';
}
