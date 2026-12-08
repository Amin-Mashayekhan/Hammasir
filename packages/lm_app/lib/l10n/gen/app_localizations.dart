import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fa.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('fa'),
  ];

  /// No description provided for @appName.
  ///
  /// In fa, this message translates to:
  /// **'هم‌مسیر'**
  String get appName;

  /// No description provided for @ok.
  ///
  /// In fa, this message translates to:
  /// **'باشه'**
  String get ok;

  /// No description provided for @cancel.
  ///
  /// In fa, this message translates to:
  /// **'انصراف'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In fa, this message translates to:
  /// **'بستن'**
  String get close;

  /// No description provided for @save.
  ///
  /// In fa, this message translates to:
  /// **'ذخیره'**
  String get save;

  /// No description provided for @retry.
  ///
  /// In fa, this message translates to:
  /// **'تلاش دوباره'**
  String get retry;

  /// No description provided for @languageLabel.
  ///
  /// In fa, this message translates to:
  /// **'زبان'**
  String get languageLabel;

  /// No description provided for @onboardingTitle.
  ///
  /// In fa, this message translates to:
  /// **'به هم‌مسیر خوش آمدید'**
  String get onboardingTitle;

  /// No description provided for @onboardingIntro.
  ///
  /// In fa, this message translates to:
  /// **'نقشه، مسیریابی و نمایش زندهٔ موقعیت، فقط میان کسانی که خودشان همدیگر را پذیرفته‌اند.'**
  String get onboardingIntro;

  /// No description provided for @onboardingNote.
  ///
  /// In fa, this message translates to:
  /// **'تا وقتی نپذیرفته‌اید، برنامه به هیچ‌جا وصل نمی‌شود.'**
  String get onboardingNote;

  /// No description provided for @onboardingAccept.
  ///
  /// In fa, this message translates to:
  /// **'می‌پذیرم و شروع می‌کنم'**
  String get onboardingAccept;

  /// No description provided for @disclosureTitle.
  ///
  /// In fa, this message translates to:
  /// **'این برنامه چه چیزی را به کجا می‌فرستد'**
  String get disclosureTitle;

  /// No description provided for @disclosureMap.
  ///
  /// In fa, this message translates to:
  /// **'نقشه: وقتی نقشه را می‌بینید، تکه‌های نقشهٔ همان محدوده از OpenFreeMap گرفته می‌شود.'**
  String get disclosureMap;

  /// No description provided for @disclosureSearch.
  ///
  /// In fa, this message translates to:
  /// **'جست‌وجو: فقط وقتی جست‌وجو می‌کنید، متن جست‌وجو به سرویس Photon و در صورت نیاز Nominatim فرستاده می‌شود.'**
  String get disclosureSearch;

  /// No description provided for @disclosureRoute.
  ///
  /// In fa, this message translates to:
  /// **'مسیریابی: فقط وقتی مسیر می‌خواهید، نقطهٔ شروع و مقصد به سرور مسیریابی فرستاده می‌شود.'**
  String get disclosureRoute;

  /// No description provided for @disclosureShare.
  ///
  /// In fa, this message translates to:
  /// **'موقعیت شما: فقط وقتی «اشتراک موقعیت» را روشن کرده‌اید، موقعیتتان رمزشده از راه سرور واسط فرستاده می‌شود و فقط کسانی که پذیرفته‌اید می‌توانند آن را بخوانند.'**
  String get disclosureShare;

  /// No description provided for @disclosureRelay.
  ///
  /// In fa, this message translates to:
  /// **'سرور واسط کلیدهای عمومی و شناسهٔ شما را می‌داند و می‌داند با چه کسانی همراه شده‌اید؛ اما موقعیت، نام شما یا نام‌هایی را که به دیگران می‌دهید هرگز نمی‌بیند.'**
  String get disclosureRelay;

  /// No description provided for @searchHint.
  ///
  /// In fa, this message translates to:
  /// **'جست‌وجوی مکان'**
  String get searchHint;

  /// No description provided for @peopleTooltip.
  ///
  /// In fa, this message translates to:
  /// **'همراهان'**
  String get peopleTooltip;

  /// No description provided for @settingsTooltip.
  ///
  /// In fa, this message translates to:
  /// **'تنظیمات'**
  String get settingsTooltip;

  /// No description provided for @myLocationTooltip.
  ///
  /// In fa, this message translates to:
  /// **'موقعیت من'**
  String get myLocationTooltip;

  /// No description provided for @incomingBadge.
  ///
  /// In fa, this message translates to:
  /// **'{count, plural, other{{count} درخواست تازه}}'**
  String incomingBadge(int count);

  /// No description provided for @attributionTooltip.
  ///
  /// In fa, this message translates to:
  /// **'منبع داده‌های نقشه'**
  String get attributionTooltip;

  /// No description provided for @selectedPoint.
  ///
  /// In fa, this message translates to:
  /// **'نقطهٔ انتخاب‌شده'**
  String get selectedPoint;

  /// No description provided for @mapDestination.
  ///
  /// In fa, this message translates to:
  /// **'مقصد'**
  String get mapDestination;

  /// No description provided for @locationDenied.
  ///
  /// In fa, this message translates to:
  /// **'اجازهٔ دسترسی به موقعیت داده نشد.'**
  String get locationDenied;

  /// No description provided for @locationDeniedForever.
  ///
  /// In fa, this message translates to:
  /// **'دسترسی این برنامه به موقعیت بسته است. آن را در تنظیمات دستگاه باز کنید.'**
  String get locationDeniedForever;

  /// No description provided for @openDeviceSettings.
  ///
  /// In fa, this message translates to:
  /// **'تنظیمات دستگاه'**
  String get openDeviceSettings;

  /// No description provided for @locationServiceOff.
  ///
  /// In fa, this message translates to:
  /// **'موقعیت‌یاب دستگاه خاموش است.'**
  String get locationServiceOff;

  /// No description provided for @locationUnsupported.
  ///
  /// In fa, this message translates to:
  /// **'این دستگاه یا مرورگر موقعیت نمی‌دهد.'**
  String get locationUnsupported;

  /// No description provided for @mapLoadFailed.
  ///
  /// In fa, this message translates to:
  /// **'نقشه بار نشد. اتصال اینترنت را بررسی کنید.'**
  String get mapLoadFailed;

  /// No description provided for @mapCannotDraw.
  ///
  /// In fa, this message translates to:
  /// **'نقشه روی این دستگاه نمایش داده نمی‌شود؛ شاید به‌روزرسانی درایور گرافیک کمک کند. اشتراک موقعیت شما و فهرست همراهان همچنان کار می‌کنند.'**
  String get mapCannotDraw;

  /// No description provided for @shareTitleOff.
  ///
  /// In fa, this message translates to:
  /// **'اشتراک موقعیت خاموش است'**
  String get shareTitleOff;

  /// No description provided for @shareSubtitleOff.
  ///
  /// In fa, this message translates to:
  /// **'هیچ‌کس موقعیت شما را نمی‌بیند.'**
  String get shareSubtitleOff;

  /// No description provided for @shareTurnOn.
  ///
  /// In fa, this message translates to:
  /// **'روشن کردن اشتراک موقعیت'**
  String get shareTurnOn;

  /// No description provided for @shareStop.
  ///
  /// In fa, this message translates to:
  /// **'توقف'**
  String get shareStop;

  /// No description provided for @shareStopSemantic.
  ///
  /// In fa, this message translates to:
  /// **'توقف اشتراک موقعیت'**
  String get shareStopSemantic;

  /// No description provided for @shareOnTitle.
  ///
  /// In fa, this message translates to:
  /// **'{count, plural, other{موقعیت شما با {count} نفر به اشتراک گذاشته می‌شود}}'**
  String shareOnTitle(int count);

  /// No description provided for @shareOnNobody.
  ///
  /// In fa, this message translates to:
  /// **'اشتراک روشن است، اما هنوز همراهی ندارید؛ کسی آن را نمی‌بیند.'**
  String get shareOnNobody;

  /// No description provided for @shareAddPeople.
  ///
  /// In fa, this message translates to:
  /// **'افزودن همراه'**
  String get shareAddPeople;

  /// No description provided for @shareLineRecipients.
  ///
  /// In fa, this message translates to:
  /// **'{count, plural, other{{count} نفر الان وصل‌اند و موقعیت شما را می‌گیرند.}}'**
  String shareLineRecipients(int count);

  /// No description provided for @shareLineNobodyOnline.
  ///
  /// In fa, this message translates to:
  /// **'الان هیچ‌کدام وصل نیستند؛ چیزی فرستاده نمی‌شود.'**
  String get shareLineNobodyOnline;

  /// No description provided for @shareLineWaitingRelay.
  ///
  /// In fa, this message translates to:
  /// **'در انتظار اتصال به سرور واسط…'**
  String get shareLineWaitingRelay;

  /// No description provided for @shareLineNoPosition.
  ///
  /// In fa, this message translates to:
  /// **'دستگاه موقعیتی نمی‌دهد.'**
  String get shareLineNoPosition;

  /// No description provided for @shareLineLowBattery.
  ///
  /// In fa, this message translates to:
  /// **'باتری کم است؛ موقعیت با فاصلهٔ بیشتری فرستاده می‌شود.'**
  String get shareLineLowBattery;

  /// No description provided for @shareExplainTitle.
  ///
  /// In fa, this message translates to:
  /// **'روشن کردن اشتراک موقعیت'**
  String get shareExplainTitle;

  /// No description provided for @shareExplainWho.
  ///
  /// In fa, this message translates to:
  /// **'تا وقتی روشن است، همهٔ کسانی که در فهرست همراهان شما هستند موقعیت زندهٔ شما را روی نقشهٔ خودشان می‌بینند.'**
  String get shareExplainWho;

  /// No description provided for @shareExplainStop.
  ///
  /// In fa, this message translates to:
  /// **'هر وقت «توقف» را بزنید همان لحظه قطع می‌شود و نشان شما از نقشهٔ آن‌ها برداشته می‌شود.'**
  String get shareExplainStop;

  /// No description provided for @shareExplainClose.
  ///
  /// In fa, this message translates to:
  /// **'با بستن برنامه هم اشتراک قطع می‌شود و هیچ‌وقت خودبه‌خود دوباره روشن نمی‌شود.'**
  String get shareExplainClose;

  /// No description provided for @shareExplainForeground.
  ///
  /// In fa, this message translates to:
  /// **'در این دستگاه، وقتی برنامه جلوی چشم شما نیست ارسال موقعیت متوقف می‌ماند.'**
  String get shareExplainForeground;

  /// No description provided for @shareExplainBackground.
  ///
  /// In fa, this message translates to:
  /// **'تا وقتی اشتراک روشن است، حتی با صفحهٔ خاموش، یک اعلان همیشگی نشان داده می‌شود.'**
  String get shareExplainBackground;

  /// No description provided for @shareExplainConfirm.
  ///
  /// In fa, this message translates to:
  /// **'روشن کن'**
  String get shareExplainConfirm;

  /// No description provided for @shareNoticeTitle.
  ///
  /// In fa, this message translates to:
  /// **'هم‌مسیر: اشتراک موقعیت روشن است'**
  String get shareNoticeTitle;

  /// No description provided for @shareNoticeText.
  ///
  /// In fa, this message translates to:
  /// **'موقعیت شما برای همراهانتان فرستاده می‌شود. برای توقف، برنامه را باز کنید.'**
  String get shareNoticeText;

  /// No description provided for @shareFailNoAccount.
  ///
  /// In fa, this message translates to:
  /// **'هنوز حسابی روی این دستگاه ساخته نشده است. اتصال به سرور واسط را بررسی کنید.'**
  String get shareFailNoAccount;

  /// No description provided for @relayConnecting.
  ///
  /// In fa, this message translates to:
  /// **'در حال اتصال به سرور واسط…'**
  String get relayConnecting;

  /// No description provided for @relayReconnecting.
  ///
  /// In fa, this message translates to:
  /// **'اتصال به سرور واسط قطع شد؛ دوباره تلاش می‌شود…'**
  String get relayReconnecting;

  /// No description provided for @relayNoEndpoint.
  ///
  /// In fa, this message translates to:
  /// **'نشانی سرور واسط تنظیم نشده است.'**
  String get relayNoEndpoint;

  /// No description provided for @relayUpdateRequired.
  ///
  /// In fa, this message translates to:
  /// **'این نسخه از برنامه دیگر با سرور واسط کار نمی‌کند. برنامه را به‌روز کنید.'**
  String get relayUpdateRequired;

  /// No description provided for @relayUpdateAction.
  ///
  /// In fa, this message translates to:
  /// **'دریافت نسخهٔ تازه'**
  String get relayUpdateAction;

  /// No description provided for @relayAuthFailed.
  ///
  /// In fa, this message translates to:
  /// **'سرور واسط این حساب را نمی‌شناسد.'**
  String get relayAuthFailed;

  /// No description provided for @relayAuthFailedAction.
  ///
  /// In fa, this message translates to:
  /// **'ساخت حساب تازه'**
  String get relayAuthFailedAction;

  /// No description provided for @relayReplaced.
  ///
  /// In fa, this message translates to:
  /// **'این حساب در جای دیگری وصل شده است.'**
  String get relayReplaced;

  /// No description provided for @relayReplacedAction.
  ///
  /// In fa, this message translates to:
  /// **'استفاده در اینجا'**
  String get relayReplacedAction;

  /// No description provided for @relayOnline.
  ///
  /// In fa, this message translates to:
  /// **'وصل است'**
  String get relayOnline;

  /// No description provided for @relayStopped.
  ///
  /// In fa, this message translates to:
  /// **'وصل نیست'**
  String get relayStopped;

  /// No description provided for @replaceAccountTitle.
  ///
  /// In fa, this message translates to:
  /// **'حساب تازه ساخته شود؟'**
  String get replaceAccountTitle;

  /// No description provided for @replaceAccountBody.
  ///
  /// In fa, this message translates to:
  /// **'حساب قبلی و همهٔ همراهان آن روی این دستگاه فراموش می‌شود و شناسهٔ تازه‌ای می‌گیرید. این کار برگشت‌پذیر نیست.'**
  String get replaceAccountBody;

  /// No description provided for @peopleTitle.
  ///
  /// In fa, this message translates to:
  /// **'همراهان'**
  String get peopleTitle;

  /// No description provided for @myIdLabel.
  ///
  /// In fa, this message translates to:
  /// **'شناسهٔ من'**
  String get myIdLabel;

  /// No description provided for @myIdHint.
  ///
  /// In fa, this message translates to:
  /// **'این شناسه را به کسی بدهید که می‌خواهید با او همراه شوید.'**
  String get myIdHint;

  /// No description provided for @myIdMissing.
  ///
  /// In fa, this message translates to:
  /// **'هنوز شناسه‌ای ندارید. پس از اتصال به سرور واسط ساخته می‌شود.'**
  String get myIdMissing;

  /// No description provided for @copyId.
  ///
  /// In fa, this message translates to:
  /// **'کپی شناسه'**
  String get copyId;

  /// No description provided for @idCopied.
  ///
  /// In fa, this message translates to:
  /// **'شناسه کپی شد.'**
  String get idCopied;

  /// No description provided for @addByIdLabel.
  ///
  /// In fa, this message translates to:
  /// **'افزودن با شناسه'**
  String get addByIdLabel;

  /// No description provided for @addByIdSend.
  ///
  /// In fa, this message translates to:
  /// **'ارسال درخواست'**
  String get addByIdSend;

  /// No description provided for @idProblemLength.
  ///
  /// In fa, this message translates to:
  /// **'شناسه ۹ نویسه دارد.'**
  String get idProblemLength;

  /// No description provided for @idProblemCharacter.
  ///
  /// In fa, this message translates to:
  /// **'یکی از این نویسه‌ها در شناسه‌ها به کار نمی‌رود.'**
  String get idProblemCharacter;

  /// No description provided for @idProblemCheck.
  ///
  /// In fa, this message translates to:
  /// **'شناسه درست نوشته نشده است؛ یک نویسه اشتباه است.'**
  String get idProblemCheck;

  /// No description provided for @errOffline.
  ///
  /// In fa, this message translates to:
  /// **'به سرور واسط وصل نیستید.'**
  String get errOffline;

  /// No description provided for @errTimeout.
  ///
  /// In fa, this message translates to:
  /// **'سرور واسط پاسخ نداد. دوباره تلاش کنید.'**
  String get errTimeout;

  /// No description provided for @errBadId.
  ///
  /// In fa, this message translates to:
  /// **'این شناسه درست نیست.'**
  String get errBadId;

  /// No description provided for @errSelf.
  ///
  /// In fa, this message translates to:
  /// **'این شناسهٔ خود شماست.'**
  String get errSelf;

  /// No description provided for @errAlreadyMatched.
  ///
  /// In fa, this message translates to:
  /// **'با این شخص از قبل همراه هستید.'**
  String get errAlreadyMatched;

  /// No description provided for @errAlreadyAsked.
  ///
  /// In fa, this message translates to:
  /// **'برای این شناسه قبلاً درخواست فرستاده‌اید.'**
  String get errAlreadyAsked;

  /// No description provided for @errBlockedByMe.
  ///
  /// In fa, this message translates to:
  /// **'این شناسه را مسدود کرده‌اید. اول مسدودی را بردارید.'**
  String get errBlockedByMe;

  /// No description provided for @errMatchLimit.
  ///
  /// In fa, this message translates to:
  /// **'فهرست همراهان پر است (حداکثر {max} نفر).'**
  String errMatchLimit(String max);

  /// No description provided for @errRateLimited.
  ///
  /// In fa, this message translates to:
  /// **'درخواست‌های زیادی فرستاده‌اید. کمی بعد دوباره تلاش کنید.'**
  String get errRateLimited;

  /// No description provided for @errNoRequest.
  ///
  /// In fa, this message translates to:
  /// **'این درخواست دیگر وجود ندارد.'**
  String get errNoRequest;

  /// No description provided for @errUnknown.
  ///
  /// In fa, this message translates to:
  /// **'انجام نشد. دوباره تلاش کنید.'**
  String get errUnknown;

  /// No description provided for @requestSent.
  ///
  /// In fa, this message translates to:
  /// **'درخواست فرستاده شد.'**
  String get requestSent;

  /// No description provided for @sectionIncoming.
  ///
  /// In fa, this message translates to:
  /// **'درخواست‌های رسیده'**
  String get sectionIncoming;

  /// No description provided for @sectionPeople.
  ///
  /// In fa, this message translates to:
  /// **'همراهان'**
  String get sectionPeople;

  /// No description provided for @sectionOutgoing.
  ///
  /// In fa, this message translates to:
  /// **'درخواست‌های فرستاده'**
  String get sectionOutgoing;

  /// No description provided for @sectionBlocked.
  ///
  /// In fa, this message translates to:
  /// **'مسدودشده‌ها'**
  String get sectionBlocked;

  /// No description provided for @emptyPeople.
  ///
  /// In fa, this message translates to:
  /// **'هنوز همراهی ندارید. شناسهٔ کسی را وارد کنید یا شناسهٔ خودتان را به او بدهید.'**
  String get emptyPeople;

  /// No description provided for @incomingExplain.
  ///
  /// In fa, this message translates to:
  /// **'اگر بپذیرید، هر کدام می‌تواند موقعیت دیگری را ببیند؛ فقط وقتی آن دیگری اشتراک را روشن کرده باشد.'**
  String get incomingExplain;

  /// No description provided for @outgoingExplain.
  ///
  /// In fa, this message translates to:
  /// **'برنامه نمی‌تواند بداند درخواست دیده شده یا رد شده است.'**
  String get outgoingExplain;

  /// No description provided for @accept.
  ///
  /// In fa, this message translates to:
  /// **'پذیرفتن'**
  String get accept;

  /// No description provided for @reject.
  ///
  /// In fa, this message translates to:
  /// **'رد کردن'**
  String get reject;

  /// No description provided for @block.
  ///
  /// In fa, this message translates to:
  /// **'مسدود کردن'**
  String get block;

  /// No description provided for @unblock.
  ///
  /// In fa, this message translates to:
  /// **'برداشتن مسدودی'**
  String get unblock;

  /// No description provided for @cancelRequest.
  ///
  /// In fa, this message translates to:
  /// **'لغو درخواست'**
  String get cancelRequest;

  /// No description provided for @remove.
  ///
  /// In fa, this message translates to:
  /// **'حذف از همراهان'**
  String get remove;

  /// No description provided for @personActions.
  ///
  /// In fa, this message translates to:
  /// **'کارهای مربوط به {name}'**
  String personActions(String name);

  /// No description provided for @statusOffline.
  ///
  /// In fa, this message translates to:
  /// **'وصل نیست'**
  String get statusOffline;

  /// No description provided for @statusOnline.
  ///
  /// In fa, this message translates to:
  /// **'وصل است؛ اشتراک خاموش'**
  String get statusOnline;

  /// No description provided for @statusSharing.
  ///
  /// In fa, this message translates to:
  /// **'در حال اشتراک موقعیت'**
  String get statusSharing;

  /// No description provided for @statusSharingStale.
  ///
  /// In fa, this message translates to:
  /// **'اشتراک روشن است، اما موقعیت تازه‌ای نرسیده'**
  String get statusSharingStale;

  /// No description provided for @statusUnknown.
  ///
  /// In fa, this message translates to:
  /// **'نامعلوم (به سرور واسط وصل نیستید)'**
  String get statusUnknown;

  /// No description provided for @statusLastSeen.
  ///
  /// In fa, this message translates to:
  /// **'آخرین موقعیت: {age}'**
  String statusLastSeen(String age);

  /// No description provided for @personShowOnMap.
  ///
  /// In fa, this message translates to:
  /// **'نمایش روی نقشه'**
  String get personShowOnMap;

  /// No description provided for @personNoPosition.
  ///
  /// In fa, this message translates to:
  /// **'موقعیتی برای نمایش نیست.'**
  String get personNoPosition;

  /// No description provided for @personRename.
  ///
  /// In fa, this message translates to:
  /// **'تغییر نام'**
  String get personRename;

  /// No description provided for @renameTitle.
  ///
  /// In fa, this message translates to:
  /// **'نام این شخص'**
  String get renameTitle;

  /// No description provided for @renameField.
  ///
  /// In fa, this message translates to:
  /// **'نام'**
  String get renameField;

  /// No description provided for @renameHint.
  ///
  /// In fa, this message translates to:
  /// **'این نام فقط روی همین دستگاه می‌ماند و برای هیچ‌کس فرستاده نمی‌شود.'**
  String get renameHint;

  /// No description provided for @personSafetyCode.
  ///
  /// In fa, this message translates to:
  /// **'کد امنیتی'**
  String get personSafetyCode;

  /// No description provided for @safetyCodeExplain.
  ///
  /// In fa, this message translates to:
  /// **'این کد را با کدی که روی دستگاه او دیده می‌شود مقایسه کنید (حضوری یا تلفنی). اگر یکی باشند، کسی میان شما قرار نگرفته است.'**
  String get safetyCodeExplain;

  /// No description provided for @removeTitle.
  ///
  /// In fa, this message translates to:
  /// **'{name} حذف شود؟'**
  String removeTitle(String name);

  /// No description provided for @removeBody.
  ///
  /// In fa, this message translates to:
  /// **'از همین لحظه دیگر موقعیت شما را نمی‌بیند و شما هم موقعیت او را نمی‌بینید.'**
  String get removeBody;

  /// No description provided for @blockTitle.
  ///
  /// In fa, this message translates to:
  /// **'{name} مسدود شود؟'**
  String blockTitle(String name);

  /// No description provided for @blockBody.
  ///
  /// In fa, this message translates to:
  /// **'همراهی قطع می‌شود و او دیگر نمی‌تواند برای شما درخواست بفرستد.'**
  String get blockBody;

  /// No description provided for @searchTitle.
  ///
  /// In fa, this message translates to:
  /// **'جست‌وجو'**
  String get searchTitle;

  /// No description provided for @searchFieldHint.
  ///
  /// In fa, this message translates to:
  /// **'نام مکان یا نشانی'**
  String get searchFieldHint;

  /// No description provided for @searchClear.
  ///
  /// In fa, this message translates to:
  /// **'پاک کردن'**
  String get searchClear;

  /// No description provided for @searchIdle.
  ///
  /// In fa, this message translates to:
  /// **'نام مکان یا نشانی را بنویسید.'**
  String get searchIdle;

  /// No description provided for @searchTooShort.
  ///
  /// In fa, this message translates to:
  /// **'دست‌کم {min} نویسه بنویسید یا دکمهٔ جست‌وجو را بزنید.'**
  String searchTooShort(String min);

  /// No description provided for @searchLoading.
  ///
  /// In fa, this message translates to:
  /// **'در حال جست‌وجو…'**
  String get searchLoading;

  /// No description provided for @searchEmpty.
  ///
  /// In fa, this message translates to:
  /// **'چیزی پیدا نشد.'**
  String get searchEmpty;

  /// No description provided for @searchFailOffline.
  ///
  /// In fa, this message translates to:
  /// **'سرویس جست‌وجو در دسترس نیست. اتصال اینترنت را بررسی کنید.'**
  String get searchFailOffline;

  /// No description provided for @searchFailTimeout.
  ///
  /// In fa, this message translates to:
  /// **'سرویس جست‌وجو به‌موقع پاسخ نداد.'**
  String get searchFailTimeout;

  /// No description provided for @searchFailBusy.
  ///
  /// In fa, this message translates to:
  /// **'سرویس جست‌وجو شلوغ است. کمی بعد دوباره تلاش کنید.'**
  String get searchFailBusy;

  /// No description provided for @searchFailRefused.
  ///
  /// In fa, this message translates to:
  /// **'سرویس جست‌وجو درخواست این برنامه را نپذیرفت.'**
  String get searchFailRefused;

  /// No description provided for @searchFailUnknown.
  ///
  /// In fa, this message translates to:
  /// **'پاسخ سرویس جست‌وجو فهمیده نشد.'**
  String get searchFailUnknown;

  /// No description provided for @searchExplainTitle.
  ///
  /// In fa, this message translates to:
  /// **'متن جست‌وجو به کجا می‌رود'**
  String get searchExplainTitle;

  /// No description provided for @searchExplainBody.
  ///
  /// In fa, this message translates to:
  /// **'آنچه می‌نویسید به سرویس Photon و در صورت نیاز Nominatim فرستاده می‌شود تا مکان‌ها پیدا شوند. اگر موقعیت شما معلوم باشد، محدودهٔ تقریبی آن هم فرستاده می‌شود تا نتیجه‌های نزدیک‌تر بالاتر بیایند.'**
  String get searchExplainBody;

  /// No description provided for @searchExplainConfirm.
  ///
  /// In fa, this message translates to:
  /// **'فهمیدم'**
  String get searchExplainConfirm;

  /// No description provided for @routeTo.
  ///
  /// In fa, this message translates to:
  /// **'مسیر تا {name}'**
  String routeTo(String name);

  /// No description provided for @modeCar.
  ///
  /// In fa, this message translates to:
  /// **'خودرو'**
  String get modeCar;

  /// No description provided for @modeMotorcycle.
  ///
  /// In fa, this message translates to:
  /// **'موتورسیکلت'**
  String get modeMotorcycle;

  /// No description provided for @modeBicycle.
  ///
  /// In fa, this message translates to:
  /// **'دوچرخه'**
  String get modeBicycle;

  /// No description provided for @modeFoot.
  ///
  /// In fa, this message translates to:
  /// **'پیاده'**
  String get modeFoot;

  /// No description provided for @routeLoading.
  ///
  /// In fa, this message translates to:
  /// **'در حال یافتن مسیر…'**
  String get routeLoading;

  /// No description provided for @routeStart.
  ///
  /// In fa, this message translates to:
  /// **'شروع'**
  String get routeStart;

  /// No description provided for @routeSteps.
  ///
  /// In fa, this message translates to:
  /// **'گام‌های مسیر'**
  String get routeSteps;

  /// No description provided for @routeClose.
  ///
  /// In fa, this message translates to:
  /// **'بستن مسیر'**
  String get routeClose;

  /// No description provided for @routeAllowLocation.
  ///
  /// In fa, this message translates to:
  /// **'اجازهٔ موقعیت'**
  String get routeAllowLocation;

  /// No description provided for @routeProblemNoPosition.
  ///
  /// In fa, this message translates to:
  /// **'موقعیت شما معلوم نیست؛ نقطهٔ شروعی نداریم.'**
  String get routeProblemNoPosition;

  /// No description provided for @routeProblemOffline.
  ///
  /// In fa, this message translates to:
  /// **'سرور مسیریابی در دسترس نیست. اتصال اینترنت را بررسی کنید.'**
  String get routeProblemOffline;

  /// No description provided for @routeProblemTimeout.
  ///
  /// In fa, this message translates to:
  /// **'سرور مسیریابی به‌موقع پاسخ نداد.'**
  String get routeProblemTimeout;

  /// No description provided for @routeProblemBusy.
  ///
  /// In fa, this message translates to:
  /// **'سرور مسیریابی شلوغ است. کمی بعد دوباره تلاش کنید.'**
  String get routeProblemBusy;

  /// No description provided for @routeProblemOutsideCoverage.
  ///
  /// In fa, this message translates to:
  /// **'این نقطه از جاده دور است یا بیرون از محدودهٔ سرور مسیریابی است.'**
  String get routeProblemOutsideCoverage;

  /// No description provided for @routeProblemNoRoute.
  ///
  /// In fa, this message translates to:
  /// **'برای این وسیله مسیری میان این دو نقطه پیدا نشد.'**
  String get routeProblemNoRoute;

  /// No description provided for @routeProblemNoEngine.
  ///
  /// In fa, this message translates to:
  /// **'سرور مسیریابی تنظیم نشده است. نشانی آن را در تنظیمات وارد کنید.'**
  String get routeProblemNoEngine;

  /// No description provided for @routeProblemUnknown.
  ///
  /// In fa, this message translates to:
  /// **'پاسخ سرور مسیریابی فهمیده نشد.'**
  String get routeProblemUnknown;

  /// No description provided for @openSettings.
  ///
  /// In fa, this message translates to:
  /// **'باز کردن تنظیمات'**
  String get openSettings;

  /// No description provided for @navRemaining.
  ///
  /// In fa, this message translates to:
  /// **'{distance} · {duration} مانده'**
  String navRemaining(String distance, String duration);

  /// No description provided for @navWaiting.
  ///
  /// In fa, this message translates to:
  /// **'در انتظار موقعیت…'**
  String get navWaiting;

  /// No description provided for @navContinue.
  ///
  /// In fa, this message translates to:
  /// **'مسیر را تا مقصد ادامه دهید'**
  String get navContinue;

  /// No description provided for @navRerouting.
  ///
  /// In fa, this message translates to:
  /// **'در حال یافتن مسیر تازه…'**
  String get navRerouting;

  /// No description provided for @navRerouteFailed.
  ///
  /// In fa, this message translates to:
  /// **'مسیر تازه پیدا نشد؛ مسیر قبلی نشان داده می‌شود.'**
  String get navRerouteFailed;

  /// No description provided for @navArrived.
  ///
  /// In fa, this message translates to:
  /// **'به مقصد رسیدید.'**
  String get navArrived;

  /// No description provided for @navStop.
  ///
  /// In fa, this message translates to:
  /// **'پایان مسیریابی'**
  String get navStop;

  /// No description provided for @navRecenter.
  ///
  /// In fa, this message translates to:
  /// **'بازگشت به موقعیت من'**
  String get navRecenter;

  /// No description provided for @settingsTitle.
  ///
  /// In fa, this message translates to:
  /// **'تنظیمات'**
  String get settingsTitle;

  /// No description provided for @sectionRelay.
  ///
  /// In fa, this message translates to:
  /// **'سرور واسط'**
  String get sectionRelay;

  /// No description provided for @relayStatusLabel.
  ///
  /// In fa, this message translates to:
  /// **'وضعیت: {status}'**
  String relayStatusLabel(String status);

  /// No description provided for @relayAddressLabel.
  ///
  /// In fa, this message translates to:
  /// **'نشانی سرور واسط'**
  String get relayAddressLabel;

  /// No description provided for @relayAddressHelp.
  ///
  /// In fa, this message translates to:
  /// **'خالی بگذارید تا نشانی خودِ این نسخه به کار رود.'**
  String get relayAddressHelp;

  /// No description provided for @relayAddressInvalid.
  ///
  /// In fa, this message translates to:
  /// **'نشانی باید با wss:// یا ws:// شروع شود.'**
  String get relayAddressInvalid;

  /// No description provided for @saved.
  ///
  /// In fa, this message translates to:
  /// **'ذخیره شد.'**
  String get saved;

  /// No description provided for @relayTest.
  ///
  /// In fa, this message translates to:
  /// **'آزمایش اتصال'**
  String get relayTest;

  /// No description provided for @relayTestOk.
  ///
  /// In fa, this message translates to:
  /// **'رفت و برگشت: {ms} میلی‌ثانیه'**
  String relayTestOk(String ms);

  /// No description provided for @relayTestFail.
  ///
  /// In fa, this message translates to:
  /// **'پاسخی نرسید.'**
  String get relayTestFail;

  /// No description provided for @sectionRouting.
  ///
  /// In fa, this message translates to:
  /// **'سرور مسیریابی'**
  String get sectionRouting;

  /// No description provided for @routingAddressLabel.
  ///
  /// In fa, this message translates to:
  /// **'نشانی سرور مسیریابی (Valhalla)'**
  String get routingAddressLabel;

  /// No description provided for @routingAddressHelp.
  ///
  /// In fa, this message translates to:
  /// **'سرورهای نمایشی عمومی برای برنامهٔ منتشرشده نیستند؛ نشانی سرور خودتان را وارد کنید.'**
  String get routingAddressHelp;

  /// No description provided for @routingAddressInvalid.
  ///
  /// In fa, this message translates to:
  /// **'نشانی باید با https:// یا http:// شروع شود.'**
  String get routingAddressInvalid;

  /// No description provided for @sectionAbout.
  ///
  /// In fa, this message translates to:
  /// **'درباره'**
  String get sectionAbout;

  /// No description provided for @aboutVersion.
  ///
  /// In fa, this message translates to:
  /// **'نسخهٔ {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutData.
  ///
  /// In fa, this message translates to:
  /// **'داده‌های نقشه: © مشارکت‌کنندگان OpenStreetMap (پروانهٔ ODbL). کاشی‌ها و سبک نقشه: OpenFreeMap، بر پایهٔ OpenMapTiles. جست‌وجو: Photon و Nominatim.'**
  String get aboutData;

  /// No description provided for @aboutOsm.
  ///
  /// In fa, this message translates to:
  /// **'حق نشر OpenStreetMap'**
  String get aboutOsm;

  /// No description provided for @aboutLicenses.
  ///
  /// In fa, this message translates to:
  /// **'پروانهٔ بسته‌های نرم‌افزاری'**
  String get aboutLicenses;

  /// No description provided for @sectionPrivacy.
  ///
  /// In fa, this message translates to:
  /// **'حریم خصوصی'**
  String get sectionPrivacy;

  /// No description provided for @privacyDevice.
  ///
  /// In fa, this message translates to:
  /// **'روی این دستگاه: کلیدهای خصوصی، نام‌هایی که به همراهان داده‌اید، شناسه‌هایی که برایشان درخواست فرستاده‌اید و تنظیمات.'**
  String get privacyDevice;

  /// No description provided for @privacyRelay.
  ///
  /// In fa, this message translates to:
  /// **'روی سرور واسط: کلیدهای عمومی و شناسهٔ شما، فهرست همراهان، درخواست‌ها و مسدودی‌ها. موقعیت هیچ‌وقت آنجا نگه داشته نمی‌شود.'**
  String get privacyRelay;

  /// No description provided for @privacyKeysBrowser.
  ///
  /// In fa, this message translates to:
  /// **'در این دستگاه کلیدها در حافظهٔ خود برنامه یا مرورگر نگه داشته می‌شوند و به اندازهٔ همان امن‌اند.'**
  String get privacyKeysBrowser;

  /// No description provided for @sectionDanger.
  ///
  /// In fa, this message translates to:
  /// **'حذف حساب'**
  String get sectionDanger;

  /// No description provided for @deleteAccount.
  ///
  /// In fa, this message translates to:
  /// **'حذف حساب'**
  String get deleteAccount;

  /// No description provided for @deleteAccountBody.
  ///
  /// In fa, this message translates to:
  /// **'حساب شما از سرور واسط پاک می‌شود، همراهانتان شما را از دست می‌دهند و کلیدها و داده‌های این دستگاه حذف می‌شوند. این کار برگشت‌پذیر نیست.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountCheck.
  ///
  /// In fa, this message translates to:
  /// **'می‌دانم که برگشت‌پذیر نیست'**
  String get deleteAccountCheck;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In fa, this message translates to:
  /// **'حذف برای همیشه'**
  String get deleteAccountConfirm;

  /// No description provided for @deleteFailOffline.
  ///
  /// In fa, this message translates to:
  /// **'به سرور واسط وصل نیستید؛ حساب حذف نشد.'**
  String get deleteFailOffline;

  /// No description provided for @deleteFailTimeout.
  ///
  /// In fa, this message translates to:
  /// **'سرور واسط پاسخ نداد؛ حساب حذف نشد.'**
  String get deleteFailTimeout;

  /// No description provided for @deleteFailUnknown.
  ///
  /// In fa, this message translates to:
  /// **'حذف حساب انجام نشد.'**
  String get deleteFailUnknown;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'fa'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'fa':
      return AppLocalizationsFa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
