// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get appName => 'هم‌مسیر';

  @override
  String get ok => 'باشه';

  @override
  String get cancel => 'انصراف';

  @override
  String get close => 'بستن';

  @override
  String get save => 'ذخیره';

  @override
  String get retry => 'تلاش دوباره';

  @override
  String get languageLabel => 'زبان';

  @override
  String get onboardingTitle => 'به هم‌مسیر خوش آمدید';

  @override
  String get onboardingIntro =>
      'نقشه، مسیریابی و نمایش زندهٔ موقعیت، فقط میان کسانی که خودشان همدیگر را پذیرفته‌اند.';

  @override
  String get onboardingNote =>
      'تا وقتی نپذیرفته‌اید، برنامه به هیچ‌جا وصل نمی‌شود.';

  @override
  String get onboardingAccept => 'می‌پذیرم و شروع می‌کنم';

  @override
  String get disclosureTitle => 'این برنامه چه چیزی را به کجا می‌فرستد';

  @override
  String get disclosureMap =>
      'نقشه: وقتی نقشه را می‌بینید، تکه‌های نقشهٔ همان محدوده از OpenFreeMap گرفته می‌شود.';

  @override
  String get disclosureSearch =>
      'جست‌وجو: فقط وقتی جست‌وجو می‌کنید، متن جست‌وجو به سرویس Photon و در صورت نیاز Nominatim فرستاده می‌شود.';

  @override
  String get disclosureRoute =>
      'مسیریابی: فقط وقتی مسیر می‌خواهید، نقطهٔ شروع و مقصد به سرور مسیریابی فرستاده می‌شود.';

  @override
  String get disclosureShare =>
      'موقعیت شما: فقط وقتی «اشتراک موقعیت» را روشن کرده‌اید، موقعیتتان رمزشده از راه سرور واسط فرستاده می‌شود و فقط کسانی که پذیرفته‌اید می‌توانند آن را بخوانند.';

  @override
  String get disclosureRelay =>
      'سرور واسط کلیدهای عمومی و شناسهٔ شما را می‌داند و می‌داند با چه کسانی همراه شده‌اید؛ اما موقعیت، نام شما یا نام‌هایی را که به دیگران می‌دهید هرگز نمی‌بیند.';

  @override
  String get searchHint => 'جست‌وجوی مکان';

  @override
  String get peopleTooltip => 'همراهان';

  @override
  String get settingsTooltip => 'تنظیمات';

  @override
  String get myLocationTooltip => 'موقعیت من';

  @override
  String incomingBadge(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString درخواست تازه',
    );
    return '$_temp0';
  }

  @override
  String get attributionTooltip => 'منبع داده‌های نقشه';

  @override
  String get selectedPoint => 'نقطهٔ انتخاب‌شده';

  @override
  String get mapDestination => 'مقصد';

  @override
  String get locationDenied => 'اجازهٔ دسترسی به موقعیت داده نشد.';

  @override
  String get locationDeniedForever =>
      'دسترسی این برنامه به موقعیت بسته است. آن را در تنظیمات دستگاه باز کنید.';

  @override
  String get openDeviceSettings => 'تنظیمات دستگاه';

  @override
  String get locationServiceOff => 'موقعیت‌یاب دستگاه خاموش است.';

  @override
  String get locationUnsupported => 'این دستگاه یا مرورگر موقعیت نمی‌دهد.';

  @override
  String get mapLoadFailed => 'نقشه بار نشد. اتصال اینترنت را بررسی کنید.';

  @override
  String get mapCannotDraw =>
      'نقشه روی این دستگاه نمایش داده نمی‌شود؛ شاید به‌روزرسانی درایور گرافیک کمک کند. اشتراک موقعیت شما و فهرست همراهان همچنان کار می‌کنند.';

  @override
  String get shareTitleOff => 'اشتراک موقعیت خاموش است';

  @override
  String get shareSubtitleOff => 'هیچ‌کس موقعیت شما را نمی‌بیند.';

  @override
  String get shareTurnOn => 'روشن کردن اشتراک موقعیت';

  @override
  String get shareStop => 'توقف';

  @override
  String get shareStopSemantic => 'توقف اشتراک موقعیت';

  @override
  String shareOnTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'موقعیت شما با $countString نفر به اشتراک گذاشته می‌شود',
    );
    return '$_temp0';
  }

  @override
  String get shareOnNobody =>
      'اشتراک روشن است، اما هنوز همراهی ندارید؛ کسی آن را نمی‌بیند.';

  @override
  String get shareAddPeople => 'افزودن همراه';

  @override
  String shareLineRecipients(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString نفر الان وصل‌اند و موقعیت شما را می‌گیرند.',
    );
    return '$_temp0';
  }

  @override
  String get shareLineNobodyOnline =>
      'الان هیچ‌کدام وصل نیستند؛ چیزی فرستاده نمی‌شود.';

  @override
  String get shareLineWaitingRelay => 'در انتظار اتصال به سرور واسط…';

  @override
  String get shareLineNoPosition => 'دستگاه موقعیتی نمی‌دهد.';

  @override
  String get shareLineLowBattery =>
      'باتری کم است؛ موقعیت با فاصلهٔ بیشتری فرستاده می‌شود.';

  @override
  String get shareExplainTitle => 'روشن کردن اشتراک موقعیت';

  @override
  String get shareExplainWho =>
      'تا وقتی روشن است، همهٔ کسانی که در فهرست همراهان شما هستند موقعیت زندهٔ شما را روی نقشهٔ خودشان می‌بینند.';

  @override
  String get shareExplainStop =>
      'هر وقت «توقف» را بزنید همان لحظه قطع می‌شود و نشان شما از نقشهٔ آن‌ها برداشته می‌شود.';

  @override
  String get shareExplainClose =>
      'با بستن برنامه هم اشتراک قطع می‌شود و هیچ‌وقت خودبه‌خود دوباره روشن نمی‌شود.';

  @override
  String get shareExplainForeground =>
      'در این دستگاه، وقتی برنامه جلوی چشم شما نیست ارسال موقعیت متوقف می‌ماند.';

  @override
  String get shareExplainBackground =>
      'تا وقتی اشتراک روشن است، حتی با صفحهٔ خاموش، یک اعلان همیشگی نشان داده می‌شود.';

  @override
  String get shareExplainConfirm => 'روشن کن';

  @override
  String get shareNoticeTitle => 'هم‌مسیر: اشتراک موقعیت روشن است';

  @override
  String get shareNoticeText =>
      'موقعیت شما برای همراهانتان فرستاده می‌شود. برای توقف، برنامه را باز کنید.';

  @override
  String get shareFailNoAccount =>
      'هنوز حسابی روی این دستگاه ساخته نشده است. اتصال به سرور واسط را بررسی کنید.';

  @override
  String get relayConnecting => 'در حال اتصال به سرور واسط…';

  @override
  String get relayReconnecting =>
      'اتصال به سرور واسط قطع شد؛ دوباره تلاش می‌شود…';

  @override
  String get relayNoEndpoint => 'نشانی سرور واسط تنظیم نشده است.';

  @override
  String get relayUpdateRequired =>
      'این نسخه از برنامه دیگر با سرور واسط کار نمی‌کند. برنامه را به‌روز کنید.';

  @override
  String get relayUpdateAction => 'دریافت نسخهٔ تازه';

  @override
  String get relayAuthFailed => 'سرور واسط این حساب را نمی‌شناسد.';

  @override
  String get relayAuthFailedAction => 'ساخت حساب تازه';

  @override
  String get relayReplaced => 'این حساب در جای دیگری وصل شده است.';

  @override
  String get relayReplacedAction => 'استفاده در اینجا';

  @override
  String get relayOnline => 'وصل است';

  @override
  String get relayStopped => 'وصل نیست';

  @override
  String get replaceAccountTitle => 'حساب تازه ساخته شود؟';

  @override
  String get replaceAccountBody =>
      'حساب قبلی و همهٔ همراهان آن روی این دستگاه فراموش می‌شود و شناسهٔ تازه‌ای می‌گیرید. این کار برگشت‌پذیر نیست.';

  @override
  String get peopleTitle => 'همراهان';

  @override
  String get myIdLabel => 'شناسهٔ من';

  @override
  String get myIdHint =>
      'این شناسه را به کسی بدهید که می‌خواهید با او همراه شوید.';

  @override
  String get myIdMissing =>
      'هنوز شناسه‌ای ندارید. پس از اتصال به سرور واسط ساخته می‌شود.';

  @override
  String get copyId => 'کپی شناسه';

  @override
  String get idCopied => 'شناسه کپی شد.';

  @override
  String get addByIdLabel => 'افزودن با شناسه';

  @override
  String get addByIdSend => 'ارسال درخواست';

  @override
  String get idProblemLength => 'شناسه ۹ نویسه دارد.';

  @override
  String get idProblemCharacter =>
      'یکی از این نویسه‌ها در شناسه‌ها به کار نمی‌رود.';

  @override
  String get idProblemCheck =>
      'شناسه درست نوشته نشده است؛ یک نویسه اشتباه است.';

  @override
  String get errOffline => 'به سرور واسط وصل نیستید.';

  @override
  String get errTimeout => 'سرور واسط پاسخ نداد. دوباره تلاش کنید.';

  @override
  String get errBadId => 'این شناسه درست نیست.';

  @override
  String get errSelf => 'این شناسهٔ خود شماست.';

  @override
  String get errAlreadyMatched => 'با این شخص از قبل همراه هستید.';

  @override
  String get errAlreadyAsked => 'برای این شناسه قبلاً درخواست فرستاده‌اید.';

  @override
  String get errBlockedByMe =>
      'این شناسه را مسدود کرده‌اید. اول مسدودی را بردارید.';

  @override
  String errMatchLimit(String max) {
    return 'فهرست همراهان پر است (حداکثر $max نفر).';
  }

  @override
  String get errRateLimited =>
      'درخواست‌های زیادی فرستاده‌اید. کمی بعد دوباره تلاش کنید.';

  @override
  String get errNoRequest => 'این درخواست دیگر وجود ندارد.';

  @override
  String get errUnknown => 'انجام نشد. دوباره تلاش کنید.';

  @override
  String get requestSent => 'درخواست فرستاده شد.';

  @override
  String get sectionIncoming => 'درخواست‌های رسیده';

  @override
  String get sectionPeople => 'همراهان';

  @override
  String get sectionOutgoing => 'درخواست‌های فرستاده';

  @override
  String get sectionBlocked => 'مسدودشده‌ها';

  @override
  String get emptyPeople =>
      'هنوز همراهی ندارید. شناسهٔ کسی را وارد کنید یا شناسهٔ خودتان را به او بدهید.';

  @override
  String get incomingExplain =>
      'اگر بپذیرید، هر کدام می‌تواند موقعیت دیگری را ببیند؛ فقط وقتی آن دیگری اشتراک را روشن کرده باشد.';

  @override
  String get outgoingExplain =>
      'برنامه نمی‌تواند بداند درخواست دیده شده یا رد شده است.';

  @override
  String get accept => 'پذیرفتن';

  @override
  String get reject => 'رد کردن';

  @override
  String get block => 'مسدود کردن';

  @override
  String get unblock => 'برداشتن مسدودی';

  @override
  String get cancelRequest => 'لغو درخواست';

  @override
  String get remove => 'حذف از همراهان';

  @override
  String personActions(String name) {
    return 'کارهای مربوط به $name';
  }

  @override
  String get statusOffline => 'وصل نیست';

  @override
  String get statusOnline => 'وصل است؛ اشتراک خاموش';

  @override
  String get statusSharing => 'در حال اشتراک موقعیت';

  @override
  String get statusSharingStale => 'اشتراک روشن است، اما موقعیت تازه‌ای نرسیده';

  @override
  String get statusUnknown => 'نامعلوم (به سرور واسط وصل نیستید)';

  @override
  String statusLastSeen(String age) {
    return 'آخرین موقعیت: $age';
  }

  @override
  String get personShowOnMap => 'نمایش روی نقشه';

  @override
  String get personNoPosition => 'موقعیتی برای نمایش نیست.';

  @override
  String get personRename => 'تغییر نام';

  @override
  String get renameTitle => 'نام این شخص';

  @override
  String get renameField => 'نام';

  @override
  String get renameHint =>
      'این نام فقط روی همین دستگاه می‌ماند و برای هیچ‌کس فرستاده نمی‌شود.';

  @override
  String get personSafetyCode => 'کد امنیتی';

  @override
  String get safetyCodeExplain =>
      'این کد را با کدی که روی دستگاه او دیده می‌شود مقایسه کنید (حضوری یا تلفنی). اگر یکی باشند، کسی میان شما قرار نگرفته است.';

  @override
  String removeTitle(String name) {
    return '$name حذف شود؟';
  }

  @override
  String get removeBody =>
      'از همین لحظه دیگر موقعیت شما را نمی‌بیند و شما هم موقعیت او را نمی‌بینید.';

  @override
  String blockTitle(String name) {
    return '$name مسدود شود؟';
  }

  @override
  String get blockBody =>
      'همراهی قطع می‌شود و او دیگر نمی‌تواند برای شما درخواست بفرستد.';

  @override
  String get searchTitle => 'جست‌وجو';

  @override
  String get searchFieldHint => 'نام مکان یا نشانی';

  @override
  String get searchClear => 'پاک کردن';

  @override
  String get searchIdle => 'نام مکان یا نشانی را بنویسید.';

  @override
  String searchTooShort(String min) {
    return 'دست‌کم $min نویسه بنویسید یا دکمهٔ جست‌وجو را بزنید.';
  }

  @override
  String get searchLoading => 'در حال جست‌وجو…';

  @override
  String get searchEmpty => 'چیزی پیدا نشد.';

  @override
  String get searchFailOffline =>
      'سرویس جست‌وجو در دسترس نیست. اتصال اینترنت را بررسی کنید.';

  @override
  String get searchFailTimeout => 'سرویس جست‌وجو به‌موقع پاسخ نداد.';

  @override
  String get searchFailBusy =>
      'سرویس جست‌وجو شلوغ است. کمی بعد دوباره تلاش کنید.';

  @override
  String get searchFailRefused =>
      'سرویس جست‌وجو درخواست این برنامه را نپذیرفت.';

  @override
  String get searchFailUnknown => 'پاسخ سرویس جست‌وجو فهمیده نشد.';

  @override
  String get searchExplainTitle => 'متن جست‌وجو به کجا می‌رود';

  @override
  String get searchExplainBody =>
      'آنچه می‌نویسید به سرویس Photon و در صورت نیاز Nominatim فرستاده می‌شود تا مکان‌ها پیدا شوند. اگر موقعیت شما معلوم باشد، محدودهٔ تقریبی آن هم فرستاده می‌شود تا نتیجه‌های نزدیک‌تر بالاتر بیایند.';

  @override
  String get searchExplainConfirm => 'فهمیدم';

  @override
  String routeTo(String name) {
    return 'مسیر تا $name';
  }

  @override
  String get modeCar => 'خودرو';

  @override
  String get modeMotorcycle => 'موتورسیکلت';

  @override
  String get modeBicycle => 'دوچرخه';

  @override
  String get modeFoot => 'پیاده';

  @override
  String get routeLoading => 'در حال یافتن مسیر…';

  @override
  String get routeStart => 'شروع';

  @override
  String get routeSteps => 'گام‌های مسیر';

  @override
  String get routeClose => 'بستن مسیر';

  @override
  String get routeAllowLocation => 'اجازهٔ موقعیت';

  @override
  String get routeProblemNoPosition =>
      'موقعیت شما معلوم نیست؛ نقطهٔ شروعی نداریم.';

  @override
  String get routeProblemOffline =>
      'سرور مسیریابی در دسترس نیست. اتصال اینترنت را بررسی کنید.';

  @override
  String get routeProblemTimeout => 'سرور مسیریابی به‌موقع پاسخ نداد.';

  @override
  String get routeProblemBusy =>
      'سرور مسیریابی شلوغ است. کمی بعد دوباره تلاش کنید.';

  @override
  String get routeProblemOutsideCoverage =>
      'این نقطه از جاده دور است یا بیرون از محدودهٔ سرور مسیریابی است.';

  @override
  String get routeProblemNoRoute =>
      'برای این وسیله مسیری میان این دو نقطه پیدا نشد.';

  @override
  String get routeProblemNoEngine =>
      'سرور مسیریابی تنظیم نشده است. نشانی آن را در تنظیمات وارد کنید.';

  @override
  String get routeProblemUnknown => 'پاسخ سرور مسیریابی فهمیده نشد.';

  @override
  String get openSettings => 'باز کردن تنظیمات';

  @override
  String navRemaining(String distance, String duration) {
    return '$distance · $duration مانده';
  }

  @override
  String get navWaiting => 'در انتظار موقعیت…';

  @override
  String get navContinue => 'مسیر را تا مقصد ادامه دهید';

  @override
  String get navRerouting => 'در حال یافتن مسیر تازه…';

  @override
  String get navRerouteFailed =>
      'مسیر تازه پیدا نشد؛ مسیر قبلی نشان داده می‌شود.';

  @override
  String get navArrived => 'به مقصد رسیدید.';

  @override
  String get navStop => 'پایان مسیریابی';

  @override
  String get navRecenter => 'بازگشت به موقعیت من';

  @override
  String get settingsTitle => 'تنظیمات';

  @override
  String get sectionRelay => 'سرور واسط';

  @override
  String relayStatusLabel(String status) {
    return 'وضعیت: $status';
  }

  @override
  String get relayAddressLabel => 'نشانی سرور واسط';

  @override
  String get relayAddressHelp =>
      'خالی بگذارید تا نشانی خودِ این نسخه به کار رود.';

  @override
  String get relayAddressInvalid => 'نشانی باید با wss:// یا ws:// شروع شود.';

  @override
  String get saved => 'ذخیره شد.';

  @override
  String get relayTest => 'آزمایش اتصال';

  @override
  String relayTestOk(String ms) {
    return 'رفت و برگشت: $ms میلی‌ثانیه';
  }

  @override
  String get relayTestFail => 'پاسخی نرسید.';

  @override
  String get sectionRouting => 'سرور مسیریابی';

  @override
  String get routingAddressLabel => 'نشانی سرور مسیریابی (Valhalla)';

  @override
  String get routingAddressHelp =>
      'سرورهای نمایشی عمومی برای برنامهٔ منتشرشده نیستند؛ نشانی سرور خودتان را وارد کنید.';

  @override
  String get routingAddressInvalid =>
      'نشانی باید با https:// یا http:// شروع شود.';

  @override
  String get sectionAbout => 'درباره';

  @override
  String aboutVersion(String version) {
    return 'نسخهٔ $version';
  }

  @override
  String get aboutData =>
      'داده‌های نقشه: © مشارکت‌کنندگان OpenStreetMap (پروانهٔ ODbL). کاشی‌ها و سبک نقشه: OpenFreeMap، بر پایهٔ OpenMapTiles. جست‌وجو: Photon و Nominatim.';

  @override
  String get aboutOsm => 'حق نشر OpenStreetMap';

  @override
  String get aboutLicenses => 'پروانهٔ بسته‌های نرم‌افزاری';

  @override
  String get sectionPrivacy => 'حریم خصوصی';

  @override
  String get privacyDevice =>
      'روی این دستگاه: کلیدهای خصوصی، نام‌هایی که به همراهان داده‌اید، شناسه‌هایی که برایشان درخواست فرستاده‌اید و تنظیمات.';

  @override
  String get privacyRelay =>
      'روی سرور واسط: کلیدهای عمومی و شناسهٔ شما، فهرست همراهان، درخواست‌ها و مسدودی‌ها. موقعیت هیچ‌وقت آنجا نگه داشته نمی‌شود.';

  @override
  String get privacyKeysBrowser =>
      'در این دستگاه کلیدها در حافظهٔ خود برنامه یا مرورگر نگه داشته می‌شوند و به اندازهٔ همان امن‌اند.';

  @override
  String get sectionDanger => 'حذف حساب';

  @override
  String get deleteAccount => 'حذف حساب';

  @override
  String get deleteAccountBody =>
      'حساب شما از سرور واسط پاک می‌شود، همراهانتان شما را از دست می‌دهند و کلیدها و داده‌های این دستگاه حذف می‌شوند. این کار برگشت‌پذیر نیست.';

  @override
  String get deleteAccountCheck => 'می‌دانم که برگشت‌پذیر نیست';

  @override
  String get deleteAccountConfirm => 'حذف برای همیشه';

  @override
  String get deleteFailOffline => 'به سرور واسط وصل نیستید؛ حساب حذف نشد.';

  @override
  String get deleteFailTimeout => 'سرور واسط پاسخ نداد؛ حساب حذف نشد.';

  @override
  String get deleteFailUnknown => 'حذف حساب انجام نشد.';
}
