// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Persian (`fa`).
class AppLocalizationsFa extends AppLocalizations {
  AppLocalizationsFa([String locale = 'fa']) : super(locale);

  @override
  String get statusDisconnected => 'قطع شده';

  @override
  String get statusConnecting => 'در حال اتصال';

  @override
  String get statusConnected => 'متصل';

  @override
  String get statusDisconnecting => 'در حال قطع اتصال';

  @override
  String get statusError => 'خطا';

  @override
  String get actionCancel => 'لغو';

  @override
  String get actionSave => 'ذخیره';

  @override
  String get actionApply => 'اعمال';

  @override
  String get actionRefresh => 'بازآوری';

  @override
  String get notificationStatusConnected => 'VPN روشن است';

  @override
  String get notificationStatusConnecting => 'در حال اتصال…';

  @override
  String get notificationStop => 'توقف';

  @override
  String get notificationSpeedUnit => 'Mbps';

  @override
  String get notificationByteUnits => 'B,KB,MB,GB';

  @override
  String get settingsQuickTileManualHint =>
      'تنظیمات سریع را باز کنید، روی ویرایش بزنید و کاشی Fetu را بکشید داخل';

  @override
  String get settingsQuickTileAdd => 'افزودن';

  @override
  String get notificationQualityDegraded => 'ناپایدار';

  @override
  String get settingsNotificationsSubtitle => 'کارت اعلان با سرعت و دکمه توقف';

  @override
  String get settingsQuickTileSubtitle => 'روشن کردن VPN از تنظیمات سریع';

  @override
  String get settingsNotificationsOn => 'روشن';

  @override
  String get settingsQuickTileAdded => 'کاشی اضافه شد';

  @override
  String get settingsQuickTileDone => 'اضافه شد';

  @override
  String get settingsQuickTileAlreadyAdded => 'کاشی از قبل در تنظیمات سریع است';

  @override
  String get settingsNotificationsEnable => 'روشن کردن';

  @override
  String get settingsQuickTileTitle => 'کاشی تنظیمات سریع';

  @override
  String get settingsNotificationsTitle => 'اعلان‌ها';

  @override
  String get settingsSectionNotificationsAndQuickAccess =>
      'اعلان‌ها و دسترسی سریع';

  @override
  String get settingsSectionBackground => 'کار پس‌زمینه';

  @override
  String get settingsBatteryProtectionTitle => 'ذخیره باتری';

  @override
  String get settingsBatteryProtectionOnSubtitle => 'کار پس‌زمینه بدون محدودیت';

  @override
  String get settingsBatteryProtectionOffSubtitle =>
      'جلوگیری از بستن VPN توسط سیستم';

  @override
  String get settingsBatteryProtectionOn => 'محافظت‌شده';

  @override
  String get settingsBatteryProtectionEnable => 'روشن کردن';

  @override
  String get settingsBatteryProtectionActiveInfo => 'محافظت باتری';

  @override
  String get settingsBatteryProtectionActiveValue => 'فعال';

  @override
  String get settingsBatteryProtectionOpenSystem => 'تنظیمات باتری';

  @override
  String get settingsAutostartTitle => 'شروع خودکار';

  @override
  String get settingsAutostartSubtitle => 'اجازه شروع در پس‌زمینه';

  @override
  String get settingsAutostartConfigure => 'پیکربندی';

  @override
  String get notificationPingUnit => 'ms';

  @override
  String get notificationQualityBad => 'بدون اتصال';

  @override
  String get homeTooltipSubscription => 'اشتراک';

  @override
  String get homeTooltipAnnouncement => 'اطلاعیه';

  @override
  String get homeTooltipSplitTunnel => 'اسپلیت تانلینگ';

  @override
  String get homeTooltipSettings => 'تنظیمات';

  @override
  String get homeTooltipToggleTheme => 'تغییر تم';

  @override
  String get homeAppName => 'Fetu';

  @override
  String get homeMenu => 'منو';

  @override
  String get homeStartTitle => 'راه‌اندازی اتصال';

  @override
  String get homeStartHint =>
      'برای دریافت فهرست سرورها، لینک ارائه‌دهنده خود را اضافه کنید.';

  @override
  String get homeNoServerSelected => 'سروری انتخاب نشده';

  @override
  String get homeUnknownLocation => 'موقعیت مشخص نشده';

  @override
  String get homeLoadingSubscription => 'در حال بارگذاری اشتراک…';

  @override
  String get homeUpdatingSubscription => 'در حال به‌روزرسانی اشتراک…';

  @override
  String get homeSubscriptionUpdated => 'اشتراک به‌روزرسانی شد';

  @override
  String get homeServersAfterImport =>
      'پس از افزودن اشتراک، سرورها ظاهر می‌شوند.';

  @override
  String get homeEmptyTitle => 'اولین اشتراک خود را اضافه کنید';

  @override
  String get homeStatusEmptyHint => 'هنوز سروری اضافه نشده';

  @override
  String get homeRenewHint =>
      'اشتراک خود را از ارائه‌دهنده تمدید کنید یا اشتراک جدیدی اضافه کنید.';

  @override
  String get homeRestoreFailed => 'اشتراک ذخیره‌شده خوانده نشد';

  @override
  String get homeRestoreHint =>
      'ذخیره‌سازی کلیدها باز نشد. روی «تلاش مجدد» بزنید.';

  @override
  String get homeRetry => 'تلاش مجدد';

  @override
  String get homeFix => 'رفع مشکل';

  @override
  String get homeFixProgressTitle => 'در حال رفع مشکل اتصال';

  @override
  String get homeFixProgressHint =>
      'پروتکل دیگر و DNS دیگر را یکی‌یکی امتحان می‌کنیم. هر زمان بخواهید می‌توانید لغو کنید.';

  @override
  String get homeFixCancel => 'لغو';

  @override
  String get homeFixCancelling => 'در حال لغو…';

  @override
  String get homeFixDone => 'انجام شد';

  @override
  String get homeFixStepRestriction =>
      'بررسی این‌که اپراتور دسترسی را محدود کرده یا نه';

  @override
  String get homeFixStepDoor => 'امتحان نقطه ورود دیگر';

  @override
  String get homeFixStepProtocol => 'امتحان پروتکل دیگر';

  @override
  String get homeFixStepDns => 'امتحان DNS دیگر';

  @override
  String get homeFixStepStatusPending => 'در انتظار';

  @override
  String get homeFixStepStatusRunning => 'در حال اجرا';

  @override
  String get homeFixStepStatusSucceeded => 'انجام شد';

  @override
  String get homeFixStepStatusFailed => 'کمکی نکرد';

  @override
  String get homeFixStepStatusSkipped => 'رد شد';

  @override
  String get homeFixOutcomeFixedDoor => 'رفع شد: نقطه ورود تغییر کرد.';

  @override
  String get homeFixOutcomeFixedProtocol =>
      'رفع شد: به پروتکل دیگری تغییر یافت.';

  @override
  String get homeFixOutcomeFixedDns =>
      'رفع شد: DNS تغییر کرد. می‌توانید DNS قبلی را از تنظیمات ← DNS بازگردانید.';

  @override
  String get homeFixOutcomeNoInternet =>
      'در حال حاضر اینترنت وجود ندارد. Wi‑Fi یا داده موبایل را بررسی و دوباره تلاش کنید.';

  @override
  String get homeFixOutcomeFailed =>
      'رفع نشد. سرور دیگری انتخاب کنید یا Wi‑Fi را امتحان کنید.';

  @override
  String get homeFixOutcomeCancelled => 'رفع مشکل لغو شد.';

  @override
  String get homeFixOutcomeTimedOut => 'زمان زیادی طول کشید. دوباره تلاش کنید.';

  @override
  String get appLockGroupTitle => 'محافظت برنامه';

  @override
  String get appLockPinTitle => 'پین ورود';

  @override
  String get appLockPinSubtitleOn => 'هنگام شروع و بازگشت پرسیده می‌شود';

  @override
  String get appLockPinSubtitleOff =>
      'صفحه Fetu را از نگاه گذرا دور نگه می‌دارد';

  @override
  String get appLockOn => 'روشن';

  @override
  String get appLockOff => 'خاموش';

  @override
  String get appLockHideRecentsTitle => 'پنهان در برنامه‌های اخیر';

  @override
  String get appLockHideRecentsSubtitle =>
      'از اسکرین‌شات و پیش‌نمایش پنجره جلوگیری می‌کند';

  @override
  String get appLockLockNow => 'همین حالا قفل کن';

  @override
  String get appLockSheetTitle => 'PIN';

  @override
  String get appLockSheetIntro =>
      'پین فقط صفحه برنامه را پنهان می‌کند. VPN، کاشی، ویجت و اعلان‌ها همچنان کار می‌کنند.';

  @override
  String get appLockSheetHonest =>
      'این در برابر نگاه گذرا محافظت می‌کند، نه تحلیل فنی گوشی.';

  @override
  String get appLockSetPin => 'تعیین پین';

  @override
  String get appLockChangePin => 'تغییر پین';

  @override
  String get appLockDisablePin => 'خاموش کردن پین';

  @override
  String get appLockAskCurrent => 'پین فعلی را وارد کنید';

  @override
  String get appLockAskNew => 'یک پین انتخاب کنید';

  @override
  String get appLockAskNewHint => '۴–۸ رقم';

  @override
  String get appLockAskConfirm => 'تکرار پین';

  @override
  String get appLockMismatch => 'پین‌ها مطابقت ندارند';

  @override
  String get appLockInvalidPin => 'پین باید ۴ تا ۸ رقم باشد';

  @override
  String get appLockWrongPin => 'پین نادرست';

  @override
  String appLockBlocked(int seconds) {
    return 'تلاش‌های زیاد. پس از $seconds ثانیه دوباره تلاش کنید.';
  }

  @override
  String get appLockContinue => 'بعدی';

  @override
  String get appLockSave => 'ذخیره';

  @override
  String get appLockCancel => 'لغو';

  @override
  String get appLockClose => 'بستن';

  @override
  String get appLockReturnTitle => 'پس از بازگشت پین بخواه';

  @override
  String get appLockReturnImmediate => 'بلافاصله';

  @override
  String get appLockReturn1m => 'پس از ۱ دقیقه';

  @override
  String get appLockReturn5m => 'پس از ۵ دقیقه';

  @override
  String get appLockReturn15m => 'پس از ۱۵ دقیقه';

  @override
  String get appLockForgotSettingsHint =>
      'پین را فراموش کرده‌اید؟ قابل بازیابی نیست — فقط با بازنشانی کامل در تنظیمات ← سیستم.';

  @override
  String get appLockTitle => 'Fetu با پین قفل است';

  @override
  String get appLockEnterPin => 'پین خود را وارد کنید';

  @override
  String get appLockUnlock => 'باز کردن قفل';

  @override
  String appLockPinDigits(int count, int max) {
    return '$count از $max رقم وارد شد';
  }

  @override
  String get appLockBackspace => 'حذف رقم';

  @override
  String get appLockForgotPin => 'پین را فراموش کردید؟';

  @override
  String get appLockForgotTitle => 'برنامه بازنشانی شود؟';

  @override
  String get appLockForgotBody =>
      'پین قابل بازیابی نیست. بازنشانی کامل اشتراک‌ها، تنظیمات و نشست VPN را حذف می‌کند — باید همه‌چیز را از نو راه‌اندازی کنید.';

  @override
  String get appLockForgotConfirm => 'بازنشانی همه‌چیز';

  @override
  String get appLockForgotCancel => 'بازنشانی نکن';

  @override
  String get appLockResetFailed => 'بازنشانی نشد. دوباره تلاش کنید.';

  @override
  String get appLockStorageError => 'پین ذخیره نشد. دوباره تلاش کنید.';

  @override
  String get appLockEntryTitle => 'قفل ورود';

  @override
  String get appLockEntrySubtitleOff => 'اثر انگشت، قفل گوشی یا پین اختصاصی';

  @override
  String get appLockEntrySubtitleDevice => 'اثر انگشت یا قفل گوشی';

  @override
  String get appLockEntrySubtitlePin => 'پین اختصاصی';

  @override
  String get appLockEntrySubtitlePinAndBio => 'پین و اثر انگشت';

  @override
  String get appLockModeDeviceTitle => 'اثر انگشت یا قفل گوشی';

  @override
  String get appLockModeDeviceSubtitle => 'ورود سریع بدون نیاز به پین جداگانه';

  @override
  String get appLockModePinTitle => 'پین اختصاصی Fetu';

  @override
  String get appLockModePinSubtitle => 'کد جداگانه فقط برای Fetu';

  @override
  String get appLockDeviceAuthActiveTitle => 'قفل گوشی فعال است';

  @override
  String get appLockDeviceAuthActiveBody =>
      'ورود با اثر انگشت یا قفل صفحه گوشی باز می‌شود.';

  @override
  String get appLockDeviceAuthDisable => 'خاموش کردن قفل';

  @override
  String get appLockSwitchToPin => 'تغییر به پین اختصاصی';

  @override
  String get appLockBiometricToggleTitle => 'ورود با اثر انگشت';

  @override
  String get appLockBiometricToggleSubtitle =>
      'باز کردن سریع Fetu به‌جای وارد کردن پین';

  @override
  String get appLockBiometricPromptTitle => 'باز کردن Fetu';

  @override
  String get appLockBiometricPromptSubtitle => 'برای ادامه تأیید کنید';

  @override
  String get appLockDevicePromptSubtitle =>
      'از اثر انگشت یا قفل گوشی استفاده کنید';

  @override
  String get appLockUsePinInstead => 'وارد کردن پین';

  @override
  String get appLockUseDeviceCode => 'قفل گوشی';

  @override
  String get appLockBiometricButton => 'ورود با اثر انگشت';

  @override
  String get appLockDeviceAuthTitle => 'Fetu قفل است';

  @override
  String get appLockDeviceAuthHint => 'با اثر انگشت یا قفل گوشی تأیید کنید';

  @override
  String get appLockUnlockWithDevice => 'باز کردن';

  @override
  String get appLockBiometricLockout =>
      'تلاش‌های زیادی انجام شد. کمی صبر کنید یا از روش جایگزین استفاده کنید.';

  @override
  String get appLockBiometricUnavailable =>
      'اثر انگشت اکنون در دسترس نیست. پین را وارد کنید یا تنظیمات گوشی را بررسی کنید.';

  @override
  String get appLockDeviceAuthUnavailable =>
      'قفل صفحه گوشی خاموش است. آن را در تنظیمات فعال کنید یا قفل Fetu را بردارید.';

  @override
  String get appLockDeviceAuthRemove => 'حذف قفل Fetu';

  @override
  String get appLockRetry => 'تلاش دوباره';

  @override
  String get appLockAuthCancelled => 'تأیید لغو شد.';

  @override
  String get appLockAuthFailed => 'تأیید انجام نشد. دوباره تلاش کنید.';

  @override
  String get appLockReturnDelayTitle => 'درخواست قفل پس از بازگشت';

  @override
  String get appLockSheetIntroModes =>
      'قفل فقط صفحه Fetu را می‌پوشاند. VPN، کاشی، ویجت و اعلان‌ها همچنان کار می‌کنند.';

  @override
  String get homeUseForSession => 'افزودن برای این نشست';

  @override
  String get subProtectedResetAction => 'بازنشانی فضای ذخیره‌سازی امن';

  @override
  String get subProtectedResetTitle => 'فضای ذخیره‌سازی امن بازنشانی شود؟';

  @override
  String get subProtectedResetBody =>
      'اشتراک‌ها و کلیدهای ذخیره‌شده حذف می‌شوند و باید دوباره اضافه شوند. تنظیمات، قوانین مسیریابی و حافظه شبکه حفظ می‌شوند.';

  @override
  String get subProtectedResetConfirm => 'بازنشانی ذخیره‌سازی';

  @override
  String get subProtectedResetDone =>
      'فضای ذخیره‌سازی امن پاک شد. اشتراک خود را دوباره اضافه کنید.';

  @override
  String get subProtectedResetFailed =>
      'فضای ذخیره‌سازی امن پاک نشد. دوباره تلاش کنید.';

  @override
  String get homeSessionOnly =>
      'این اشتراک پس از راه‌اندازی مجدد ذخیره نمی‌شود.';

  @override
  String get homeDisconnectToChooseServer =>
      'برای انتخاب سرور دیگر، اتصال را قطع کنید.';

  @override
  String get protocolSelectorLabel => 'کانال اتصال';

  @override
  String get protocolAuto => 'خودکار';

  @override
  String get protocolAutoHint => 'ابتدا کانال سریع، در صورت خطا جایگزین';

  @override
  String get protocolUdpHint => 'کانال سریع: تأخیر کمتر';

  @override
  String get protocolTcpHint =>
      'کانال پایدار: مقاوم‌تر در برابر محدودیت‌های شبکه';

  @override
  String get protocolMenuCurrent => 'فعال اکنون';

  @override
  String get homeProviderTelegram => 'تلگرام';

  @override
  String get homeProviderBot => 'ربات';

  @override
  String get homeProviderWebsite => 'وب‌سایت';

  @override
  String get homeProviderSupport => 'پشتیبانی';

  @override
  String get homeProviderLink => 'لینک';

  @override
  String get homeLinkFailed => 'لینک باز نشد';

  @override
  String get homeDownload => 'دانلود';

  @override
  String get serverCountryGermany => 'آلمان';

  @override
  String get serverCountryLatvia => 'لتونی';

  @override
  String get serverCountryNetherlands => 'هلند';

  @override
  String get serverCountryJapan => 'ژاپن';

  @override
  String get serverCountryUS => 'آمریکا';

  @override
  String get serverCountryRussia => 'روسیه';

  @override
  String get serverCountryFrance => 'فرانسه';

  @override
  String get serverCountryFinland => 'فنلاند';

  @override
  String get serverCountryUK => 'بریتانیا';

  @override
  String get serverCountryKazakhstan => 'قزاقستان';

  @override
  String get serverCountrySingapore => 'سنگاپور';

  @override
  String homeProtectionMode(String mode) {
    return 'حالت محافظت: $mode';
  }

  @override
  String get settingsTitle => 'تنظیمات';

  @override
  String get settingsSectionInterface => 'رابط کاربری';

  @override
  String get settingsSectionAppearance => 'ظاهر';

  @override
  String get settingsSectionInterfaceAndTheme => 'ظاهر و رابط کاربری';

  @override
  String get settingsThemeLabel => 'تم';

  @override
  String get settingsLanguageLabel => 'زبان';

  @override
  String get languageSystem => 'سیستم';

  @override
  String get languageRussian => 'روسی';

  @override
  String get languageEnglish => 'انگلیسی';

  @override
  String get languageUrdu => 'اردو';

  @override
  String get languageTurkish => 'ترکی';

  @override
  String get languagePersian => 'فارسی';

  @override
  String get languageArabic => 'عربی';

  @override
  String get languageKazakh => 'قزاقی';

  @override
  String get settingsThemeSubtitle => 'روشن، تیره یا هماهنگ با سیستم';

  @override
  String get settingsLanguageSubtitle => 'زبان رابط برنامه';

  @override
  String get themeModeLight => 'روشن';

  @override
  String get themeModeDark => 'تیره';

  @override
  String get themeModeSystem => 'سیستم';

  @override
  String get settingsSectionNetwork => 'شبکه و قوانین';

  @override
  String get settingsSplitSubtitle =>
      'چه چیزی از VPN برود و چه چیزی مستقیم بماند';

  @override
  String get settingsSectionHelp => 'راهنما و عیب‌یابی';

  @override
  String get settingsAdvancedDisclosure => 'پیشرفته';

  @override
  String get settingsAdvancedDisclosureSubtitle =>
      'IPv6، محافظت اندروید، بررسی نشانی';

  @override
  String get settingsDiagnosticsSubtitle => 'بررسی اتصال، وضعیت و گزارش';

  @override
  String get settingsFactsTitle => 'Fetu چه می‌بیند';

  @override
  String get settingsFactsSubtitle => 'حقایقی درباره حریم خصوصی و برنامه';

  @override
  String get settingsFactsTelemetryTitle => 'تله‌متری';

  @override
  String get settingsFactsTelemetryValue =>
      'هیچ. Fetu هیچ آمار استفاده‌ای نمی‌فرستد و از هیچ SDK تبلیغاتی یا تحلیلی استفاده نمی‌کند.';

  @override
  String get settingsFactsServersTitle => 'سرورهای داخلی';

  @override
  String get settingsFactsServersValue =>
      'هیچ. آدرس سرورها فقط از اشتراک شما می‌آید.';

  @override
  String get settingsFactsStoredTitle => 'چه چیزی روی دستگاه ذخیره می‌شود';

  @override
  String get settingsFactsStoredValue =>
      'تنظیمات و قوانین محلی هستند. اشتراک، اعتبارنامه‌ها و شناسه تصادفی نصب در فضای ذخیره‌سازی امن قرار دارند. پین فقط به‌صورت هش نمک‌دار ذخیره می‌شود.';

  @override
  String get settingsFactsVersionTitle => 'نسخه';

  @override
  String get settingsFactsSignatureTitle => 'اثر انگشت امضای APK';

  @override
  String settingsFactsSignatureValue(String value) {
    return 'SHA-256: $value';
  }

  @override
  String get settingsFactsSignatureHint =>
      'با اثر انگشت منتشرشده در نسخه مقایسه کنید.';

  @override
  String get settingsFactsSignatureLoading => 'در حال خواندن اثر انگشت…';

  @override
  String get settingsFactsSignatureUnavailable => 'اثر انگشت در دسترس نیست.';

  @override
  String get settingsFactsNetworkNote =>
      'بررسی به‌روزرسانی فقط وقتی شما لمس کنید با GitHub و jsDelivr تماس می‌گیرد؛ اشتراک‌ها و قوانین از سرورهای ارائه‌دهنده شما می‌آیند.';

  @override
  String get settingsActionOpen => 'باز کردن';

  @override
  String get settingsSectionAbout => 'درباره';

  @override
  String get settingsGroupAppearance => 'ظاهر';

  @override
  String get settingsGroupConnection => 'شبکه و اتصال';

  @override
  String get settingsGroupConnectionHint => 'اتصال خودکار، DNS، اشتراک‌ها';

  @override
  String get settingsGroupProtection => 'محافظت و حریم خصوصی';

  @override
  String get settingsGroupProtectionHint => 'محافظت از نشت و محافظت کامل';

  @override
  String get settingsGroupRouting => 'مسیرها';

  @override
  String get settingsGroupSystem => 'سیستم';

  @override
  String get settingsGroupSystemHint => 'اعلان‌ها، کاشی، ذخیره باتری';

  @override
  String get settingsGroupSystemDesktopHint => 'اجرا هنگام ورود';

  @override
  String get settingsGroupSystemResetHint => 'بازنشانی داده‌های برنامه';

  @override
  String settingsVersion(String version) {
    return 'نسخه $version';
  }

  @override
  String get settingsResetTitle => 'بازنشانی کامل برنامه';

  @override
  String get settingsResetSubtitle =>
      'حذف اشتراک‌ها، تنظیمات و حافظه قوانین و شروع از نو';

  @override
  String get settingsResetButton => 'بازنشانی';

  @override
  String get settingsResetConfirmTitle => 'Fetu مانند نصب جدید بازنشانی شود؟';

  @override
  String get settingsResetConfirmBody =>
      'VPN و شروع خودکار خاموش می‌شوند و همه اشتراک‌ها، قوانین مسیریابی، حافظه‌ها و تنظیمات برای همیشه پاک می‌شوند.';

  @override
  String get settingsResetConfirmAction => 'پاک کردن همه‌چیز';

  @override
  String get settingsResetFailedMessage =>
      'بازنشانی همه داده‌ها انجام نشد. دوباره تلاش کنید.';

  @override
  String get uxTermSmartAccess => 'دسترسی هوشمند';

  @override
  String get uxTermMaxStealth => 'حداکثر پنهان‌کاری';

  @override
  String get uxTermClassicProtection => 'محافظت کلاسیک';

  @override
  String get uxTermCascade => 'محافظت با مسیر دوگانه';

  @override
  String get failoverTitle => 'تغییر پروتکل';

  @override
  String get failoverReasonTimeout =>
      'کانال پاسخ نداد — به کانال پشتیبان تغییر یافت';

  @override
  String get failoverReasonPacketLoss =>
      'اتصال ناپایدار شد — به کانال پشتیبان تغییر یافت';

  @override
  String get failoverReasonBlocked =>
      'کانال مسدود شد — به حالت پنهان تغییر یافت';

  @override
  String get failoverReasonHandshake => 'کانال برقرار نشد — امتحان گزینه دیگر';

  @override
  String get failoverReasonManual => 'تغییر دستی';

  @override
  String get failoverReasonNetworkChange =>
      'شبکه تغییر کرد — اتصال با اپراتور سازگار شد';

  @override
  String failoverSwitchedTo(String protocol) {
    return 'در حال تغییر به $protocol…';
  }

  @override
  String get connectionErrorNodeMissing =>
      'سروری انتخاب نشده. یکی از فهرست انتخاب کنید.';

  @override
  String get connectionErrorConnectFailed =>
      'اتصال برقرار نشد. اینترنت خود را بررسی کنید یا سرور دیگری انتخاب کنید.';

  @override
  String get connectionErrorSwitchFailed =>
      'تغییر سرور یا کانال انجام نشد. تونل قبلی هنوز فعال است — سرور دیگری را امتحان کنید.';

  @override
  String get connectionErrorCoreUnavailable =>
      'این نسخه Fetu نمی‌تواند VPN را روشن کند. Fetu را از منبع رسمی نصب کنید.';

  @override
  String get connectionErrorCoreIntegrityFailed =>
      'Fetu نتوانست فایل‌های موتور شبکه را تأیید کند. Fetu را از منبع رسمی دوباره نصب کنید.';

  @override
  String get connectionErrorElevationRequired =>
      'Fetu را به‌عنوان مدیر اجرا کنید: برای آداپتور شبکه لازم است';

  @override
  String get connectionErrorDnsUnsupported =>
      'موتور شبکه از DNS انتخاب‌شده پشتیبانی نمی‌کند. تنظیمات ← DNS را باز کنید و از آدرس https://، tls:// یا h3:// استفاده کنید';

  @override
  String get connectionErrorRulesUnsupported =>
      'این نسخه Fetu از قوانین مسیریابی فعلی پشتیبانی نمی‌کند. قوانین را ساده کنید یا از تنظیمات نسخه دیگری انتخاب کنید.';

  @override
  String get homeDisconnect => 'قطع اتصال';

  @override
  String get homeStatusOff => 'بدون محافظت';

  @override
  String get homeStatusOffHint => 'برای اتصال روی یک سرور بزنید';

  @override
  String get homeStatusProtected => 'محافظت‌شده';

  @override
  String get homeStatusSwitching => 'در حال تغییر سرور';

  @override
  String get connectionStagePreparing => 'در حال آماده‌سازی اتصال';

  @override
  String get connectionStageSecuring => 'در حال اتصال…';

  @override
  String get connectionStageHint =>
      'معمولاً چند ثانیه طول می‌کشد. می‌توانید فوراً سرور دیگری انتخاب کنید.';

  @override
  String get connectionStageDisconnectingHint =>
      'لطفاً صبر کنید، در حال قطع اتصال است.';

  @override
  String get connectionStageSwitchingHint =>
      'تا بررسی سرور جدید، محافظت قطع نمی‌شود.';

  @override
  String homeSwitchedTo(String name) {
    return 'به $name تغییر یافت';
  }

  @override
  String get homeUndo => 'بازگرداندن';

  @override
  String homeServerActive(int ms) {
    return 'متصل · $ms ms';
  }

  @override
  String get homeServerActiveNoPing => 'متصل';

  @override
  String get homeSubscriptionMenu => 'عملیات اشتراک';

  @override
  String get homeSelectServer => 'انتخاب سرور';

  @override
  String get homeChooseServerHint => 'سروری از فهرست زیر انتخاب کنید';

  @override
  String get homeSelectedServer => 'انتخاب‌شده';

  @override
  String get smartSelectionTitle => 'انتخاب هوشمند سرور';

  @override
  String get smartSelectionSubtitle => 'انتخاب خودکار بهترین سرور';

  @override
  String get smartSelectionFinding => 'در حال یافتن بهترین سرور…';

  @override
  String get smartSelectionUnavailable =>
      'سروری پیشنهاد نشد. دوباره تلاش کنید یا دستی انتخاب کنید.';

  @override
  String get connectionErrorDisconnectFailed =>
      'قطع اتصال انجام نشد. دوباره تلاش کنید.';

  @override
  String get metricTime => 'زمان';

  @override
  String get metricPing => 'پینگ';

  @override
  String get metricTraffic => 'ترافیک';

  @override
  String serverHealthScoreValue(int score) {
    return 'امتیاز $score';
  }

  @override
  String get splitTitle => 'اسپلیت تانلینگ';

  @override
  String get splitTooltipAddRule => 'افزودن قانون';

  @override
  String get splitSectionPresets => 'مجموعه‌های آماده';

  @override
  String get splitSectionMyRules => 'قوانین من';

  @override
  String get splitEmptyRules =>
      'هنوز قانونی نیست.\nیک مجموعه آماده اعمال کنید یا با دکمه «+» قانون اضافه کنید.';

  @override
  String get splitNewRule => 'قانون جدید';

  @override
  String get splitEditRule => 'ویرایش قانون';

  @override
  String get splitFieldPattern => 'الگو';

  @override
  String get splitFieldType => 'نوع قانون';

  @override
  String get splitFieldAction => 'عملکرد';

  @override
  String get splitPatternRequired => 'الگو را وارد کنید';

  @override
  String get ruleTypeDomain => 'دامنه دقیق';

  @override
  String get ruleTypeDomainSuffix => 'دامنه و زیردامنه‌ها';

  @override
  String get ruleTypeKeyword => 'کلیدواژه';

  @override
  String get ruleTypeRegex => 'Regex';

  @override
  String get ruleTypeCidr => 'IP / CIDR';

  @override
  String get ruleTypeGeoip => 'IPهای خصوصی (GeoIP)';

  @override
  String get ruleGeoipCountriesUnsupported =>
      'کدهای کشور نادیده گرفته می‌شوند. از مجموعه قوانین .srs استفاده کنید.';

  @override
  String get ruleTypeApp => 'برنامه (اندروید)';

  @override
  String get ruleTypeDomainHint => 'مثلاً vk.com';

  @override
  String get ruleTypeDomainSuffixHint => 'مثلاً google.com';

  @override
  String get ruleTypeKeywordHint => 'مثلاً youtube';

  @override
  String get ruleTypeRegexHint => 'مثلاً ^ads\\d*\\.';

  @override
  String get ruleTypeCidrHint => 'مثلاً 192.168.1.0/24';

  @override
  String get ruleTypeGeoipHint => 'private';

  @override
  String get ruleTypeAppHint => 'مثلاً com.example.app';

  @override
  String get ruleTypeProcess => 'برنامه دسکتاپ';

  @override
  String get ruleTypeProcessHint => 'مثلاً steam.exe';

  @override
  String get ruleActionProxy => 'از VPN';

  @override
  String get ruleActionDirect => 'مستقیم';

  @override
  String get ruleActionBlock => 'مسدود';

  @override
  String get ruleActionServer => 'از طریق سرور';

  @override
  String get ruleSourcePreset => 'پیش‌تنظیم';

  @override
  String ruleEnabledSemantic(String pattern) {
    return 'قانون $pattern فعال است';
  }

  @override
  String ruleDisabledSemantic(String pattern) {
    return 'قانون $pattern غیرفعال است';
  }

  @override
  String get splitTooltipDeleteRule => 'حذف قانون';

  @override
  String get splitTooltipApplyPreset => 'اعمال مجموعه';

  @override
  String get splitTooltipRemovePreset => 'حذف مجموعه';

  @override
  String presetDomainsSuffix(int count) {
    return '$count دامنه';
  }

  @override
  String get presetRuDirectTitle => 'وب‌سایت‌های روسی';

  @override
  String get presetRuDirectDescription =>
      'منابع RU مستقیم و خارج از تونل می‌روند';

  @override
  String get presetBlockedProxyTitle => 'منابع مسدودشده';

  @override
  String get presetBlockedProxyDescription =>
      'همیشه از تونل، بدون توجه به کشور';

  @override
  String get presetAdsBlockTitle => 'تبلیغات و ردیاب‌ها';

  @override
  String get presetAdsBlockDescription => 'دامنه‌های تبلیغاتی را مسدود می‌کند';

  @override
  String get presetSocialProxyTitle => 'شبکه‌های اجتماعی';

  @override
  String get presetSocialProxyDescription => 'شبکه‌های اجتماعی همیشه از تونل';

  @override
  String get splitErrorLoadFailed => 'بارگذاری قوانین انجام نشد';

  @override
  String get splitErrorSaveFailed => 'ذخیره قوانین انجام نشد';

  @override
  String get splitErrorRuleNotFound => 'قانون یافت نشد';

  @override
  String get splitErrorPresetUnknown => 'مجموعه قوانین ناشناخته';

  @override
  String get splitErrorNoProviderRules => 'اشتراک هیچ قانون قابل‌اعمالی ندارد';

  @override
  String splitErrorLimitReached(int limit) {
    return 'به سقف قوانین رسیدید ($limit)';
  }

  @override
  String splitErrorPatternTooShort(int min) {
    return 'الگو خیلی کوتاه است (حداقل $min نویسه)';
  }

  @override
  String splitErrorPatternTooLong(int max) {
    return 'الگو خیلی بلند است (حداکثر $max نویسه)';
  }

  @override
  String get splitErrorPatternEmpty => 'الگو پس از نرمال‌سازی خالی است';

  @override
  String get splitErrorDuplicate => 'این قانون از قبل وجود دارد';

  @override
  String get splitErrorInvalidRegex => 'عبارت منظم نامعتبر';

  @override
  String get splitErrorInvalidDomain => 'یک دامنه انتظار می‌رود، مثلاً vk.com';

  @override
  String get splitErrorInvalidKeyword =>
      'کلیدواژه: حروف، ارقام، نقطه و خط تیره';

  @override
  String get splitErrorInvalidGeoip =>
      'private وارد کنید. برای کشورها از مجموعه قوانین .srs استفاده کنید.';

  @override
  String get splitErrorInvalidPackage =>
      'نام بسته انتظار می‌رود، مثلاً com.example.app';

  @override
  String get splitErrorInvalidProcess =>
      'نام پردازش انتظار می‌رود، مثلاً steam.exe';

  @override
  String get splitErrorInvalidPathPattern => 'الگوی پوشه برنامه نامعتبر';

  @override
  String get splitErrorInvalidCidr => 'IP/CIDR نامعتبر (مثال: 192.168.1.0/24)';

  @override
  String get splitErrorReloadFailed =>
      'قوانین ذخیره شدند اما روی اتصال فعال اعمال نشدند';

  @override
  String get splitErrorRulesAfterReconnect =>
      'قوانین ذخیره شدند. پس از اتصال مجدد اعمال می‌شوند: اتصال فعلی نمی‌تواند آن‌ها را اعمال کند';

  @override
  String get splitErrorRulesUnsupportedByCore =>
      'قوانین ذخیره شدند اما VPN با آن‌ها متصل نمی‌شود: موتور انتخاب‌شده نمی‌تواند آن‌ها را اعمال کند. موتور دیگری از تنظیمات انتخاب کنید یا این قوانین را حذف کنید';

  @override
  String get subTooltipRefresh => 'به‌روزرسانی اشتراک';

  @override
  String get subTooltipAdd => 'افزودن اشتراک';

  @override
  String get subTooltipRemove => 'حذف اشتراک';

  @override
  String get subRemoveTitle => 'اشتراک حذف شود؟';

  @override
  String get subRemoveBody =>
      'سرورهای اشتراک از فهرست حذف می‌شوند. اگر VPN متصل باشد، قطع می‌شود.';

  @override
  String get subRemoveConfirm => 'حذف';

  @override
  String get subRemoved => 'اشتراک حذف شد';

  @override
  String get subSectionServers => 'سرورها';

  @override
  String get subEmptyTitle => 'اشتراکی اضافه نشده';

  @override
  String get subEmptyHint =>
      'از ارائه‌دهنده خود لینک بگیرید و اینجا اضافه کنید';

  @override
  String get subAddButton => 'افزودن اشتراک';

  @override
  String get subDefaultTitle => 'اشتراک';

  @override
  String subCopied(String value) {
    return 'کپی شد: $value';
  }

  @override
  String subConnectingTo(String node) {
    return 'در حال اتصال به «$node»…';
  }

  @override
  String subConnectFailed(String node) {
    return 'اتصال به «$node» برقرار نشد';
  }

  @override
  String subProviderRulesApplied(int count) {
    return 'قوانین ارائه‌دهنده اعمال شد ($count)';
  }

  @override
  String get subDialogAddTitle => 'افزودن اشتراک';

  @override
  String get subDialogHint =>
      'لینک ارائه‌دهنده خود را جای‌گذاری کنید یا کد QR را اسکن کنید.';

  @override
  String get subDialogFieldLabel => 'URL اشتراک';

  @override
  String get subDialogFieldHint => 'https://provider.example/sub';

  @override
  String get subDialogLoad => 'بارگذاری';

  @override
  String get subPasteAndLoad => 'جای‌گذاری و بارگذاری';

  @override
  String get subPasteTooltip => 'جای‌گذاری از کلیپ‌بورد';

  @override
  String get subScanQrButton => 'اسکن کد QR';

  @override
  String get subFileButton => 'باز کردن فایل';

  @override
  String get subFileInvalid => 'هیچ لینک اشتراکی در فایل یافت نشد.';

  @override
  String get subTvShareButton => 'دریافت از گوشی با QR';

  @override
  String get subQrScannerTitle => 'اسکنر کد QR';

  @override
  String get subQrScannerHint =>
      'دوربین را به سمت کد QR اشتراک یا صفحه تلویزیون بگیرید';

  @override
  String get subQrInvalid => 'این کد QR شامل لینک اشتراک نیست';

  @override
  String get subQrCameraDenied =>
      'دسترسی به دوربین لازم است. لطفاً از تنظیمات فعال کنید.';

  @override
  String get subTvReceiveTitle => 'دریافت از گوشی با QR';

  @override
  String get subTvReceiveHint =>
      'Fetu را در گوشی باز کنید و این کد را اسکن کنید.';

  @override
  String get subTvReceiveWaiting => 'در انتظار اشتراک از گوشی…';

  @override
  String get subTvReceiveNoNetwork =>
      'این دستگاه را به Wi-Fi خانه یا شبکه سیمی وصل کنید';

  @override
  String get subTvSendTitle => 'ارسال به تلویزیون';

  @override
  String get subTvSendHint =>
      'برای تلویزیون اشتراکی انتخاب کنید یا کلید جداگانه جای‌گذاری کنید.';

  @override
  String subTvTargetAddress(String address) {
    return 'آدرس تلویزیون: $address';
  }

  @override
  String get subTvTargetPublicWarning =>
      'این آدرس در شبکه خانه شما نیست. فقط اگر مطمئنید تلویزیون شماست ارسال کنید.';

  @override
  String get subImportLinkLookalikeWarning =>
      'هشدار: آدرس دارای نویسه‌های غیرمعمول است و ممکن است شبیه سایت دیگری باشد. فقط اگر به منبع اعتماد دارید اضافه کنید.';

  @override
  String get subTvSendOtherUrl => 'ارسال لینک دیگر';

  @override
  String get subTvSendOneDeviceNote =>
      'اگر ارائه‌دهنده شما کلیدها را به ۱ دستگاه محدود می‌کند، برای تلویزیون کلید جداگانه جای‌گذاری کنید.';

  @override
  String get subTvIssueNewTitle => 'صدور کلید جداگانه برای این دستگاه';

  @override
  String get subTvIssueNewHint =>
      'از جای خالی طرح شما استفاده می‌کند. تنظیمات و آمار ترافیک مخصوص خود را دارد و فقط روی یک دستگاه کار می‌کند.';

  @override
  String get subTvDeviceNameLabel => 'نام دستگاه';

  @override
  String get subTvDeviceNameHint => 'مثلاً: تلویزیون اتاق پذیرایی';

  @override
  String get subTvNoFreeSlot =>
      'همه جای‌های طرح پر شده‌اند. برای جایگزینی یک دستگاه انتخاب کنید.';

  @override
  String get subTvPickReplace => 'دستگاه جایگزین را انتخاب کنید';

  @override
  String get subTvIssueNotAllowed =>
      'این کلید نمی‌تواند دستگاه اضافه کند. برنامه را با کلید مالک طرح باز کنید.';

  @override
  String get subTvIssueUnavailable =>
      'کلیدی برای دستگاه جدید گرفته نشد. اتصال را بررسی و دوباره تلاش کنید.';

  @override
  String get subTvSendButton => 'ارسال به تلویزیون';

  @override
  String get subTvSendSuccess => 'اشتراک به تلویزیون ارسال شد';

  @override
  String get subImportLinkTitle => 'اشتراک اضافه شود؟';

  @override
  String subImportLinkBody(String host) {
    return 'این لینک از خارج Fetu آمده است. آدرس اشتراک: $host';
  }

  @override
  String get subImportLinkConfirm => 'افزودن';

  @override
  String get subImportLinkAdded => 'اشتراک اضافه شد';

  @override
  String get subTvSendUnreachable =>
      'تلویزیون در دسترس نیست. مطمئن شوید گوشی و تلویزیون روی یک شبکه Wi-Fi هستند.';

  @override
  String get subTvSendRejected =>
      'تلویزیون لینک را رد کرد. URL را بررسی و دوباره تلاش کنید.';

  @override
  String get subClipboardEmpty => 'در کلیپ‌بورد لینک اشتراکی نیست';

  @override
  String get subCopiedSafely => 'کپی شد';

  @override
  String get subLinkCopiedSafely =>
      'لینک کپی شد. آن را مانند کلید دسترسی محرمانه نگه دارید.';

  @override
  String get subTooltipRefreshShort => 'به‌روزرسانی';

  @override
  String get subTooltipRemoveShort => 'حذف';

  @override
  String get subTooltipMoreActions => 'عملیات بیشتر';

  @override
  String get subActionRemove => 'حذف اشتراک';

  @override
  String get subTooltipAddShort => 'افزودن';

  @override
  String get subUrlEmpty => 'URL اشتراک را وارد کنید';

  @override
  String get subUrlScheme => 'فقط لینک‌های https:// پشتیبانی می‌شوند';

  @override
  String get accountPlanNotSpecified => 'طرح مشخص نشده';

  @override
  String get accountExpiredLabel => 'منقضی';

  @override
  String accountDevices(int used, int max) {
    return 'دستگاه‌ها: $used از $max';
  }

  @override
  String accountBalance(String value) {
    return 'موجودی: $value';
  }

  @override
  String accountValidUntil(String date) {
    return 'معتبر تا $date';
  }

  @override
  String get trafficUnlimited => 'نامحدود';

  @override
  String get trafficOutOf => 'از';

  @override
  String get unitBytes => 'B';

  @override
  String get unitKilobytes => 'KB';

  @override
  String get unitMegabytes => 'MB';

  @override
  String get unitGigabytes => 'GB';

  @override
  String providerRulesTitle(int count) {
    return 'قوانین ارائه‌دهنده: $count';
  }

  @override
  String get providerRulesSubtitle => 'اسپلیت تانلینگ از اشتراک';

  @override
  String get nodeConnect => 'اتصال';

  @override
  String get subTooltipHideAnnouncement => 'پنهان کردن اطلاعیه';

  @override
  String get subTooltipCopy => 'کپی';

  @override
  String get subErrorEnterUrl => 'URL اشتراک را وارد کنید';

  @override
  String get subErrorNoUpdateUrl => 'URL به‌روزرسانی تنظیم نشده';

  @override
  String get subErrorNetwork => 'شبکه در دسترس نیست یا سرور اشتراک پاسخ نداد';

  @override
  String get subErrorServerError =>
      'سرور اشتراک موقتاً در دسترس نیست — بعداً تلاش کنید';

  @override
  String get subErrorAccessDenied =>
      'دسترسی به اشتراک رد شد (محدودیت دستگاه یا وضعیت کلید را بررسی کنید)';

  @override
  String get subErrorNotFound => 'اشتراک یافت نشد یا لینک منقضی شده';

  @override
  String get subErrorLoadFailed => 'بارگذاری اشتراک انجام نشد';

  @override
  String get subErrorBroken => 'اشتراک ذخیره‌شده خراب است';

  @override
  String get subErrorSaveFailed => 'ذخیره اشتراک انجام نشد';

  @override
  String get subErrorInvalidKey =>
      'کلید اشتراک نامعتبر (Base64 و طول را بررسی کنید)';

  @override
  String get subErrorExpired => 'اشتراک منقضی شده';

  @override
  String get subErrorOutdatedVersion => 'نسخه قالب اشتراک قدیمی است';

  @override
  String get subErrorNoNodes => 'سرور در دسترس نیست';

  @override
  String get subErrorInvalid => 'اشتراک نامعتبر';

  @override
  String get subErrorSignature => 'امضای اشتراک نامعتبر است';

  @override
  String get subErrorSignatureRequired =>
      'به‌روزرسانی بدون امضا رسید. اشتراک را با پیوند تازه از ارائه‌دهنده دوباره وارد کنید.';

  @override
  String get subBundleUnsupportedParameters =>
      'این فایل اشتراک از پارامترهای رمزنگاری پشتیبانی‌نشده استفاده می‌کند.';

  @override
  String get realDelaySectionTitle => 'بررسی اتصال';

  @override
  String get realDelayReady => 'اندازه‌گیری زمان پاسخ از طریق VPN فعال';

  @override
  String get realDelayProbing => 'در حال بررسی اتصال…';

  @override
  String get realDelayMeasure => 'بررسی';

  @override
  String get realDelayRecheck => 'بررسی مجدد';

  @override
  String realDelayValue(int ms) {
    return '$ms ms';
  }

  @override
  String get realDelayFailed => 'سرور پاسخ نداد';

  @override
  String get realDelayNoTunnel => 'برای بررسی، به یک سرور متصل شوید';

  @override
  String get telemetrySection => 'وضعیت تونل';

  @override
  String get telemetryTunnelMode => 'هسته';

  @override
  String get telemetryPlatform => 'پلتفرم';

  @override
  String get telemetryNetwork => 'شبکه';

  @override
  String telemetryNetworkCaptive(String network) {
    return '$network (نیاز به ورود)';
  }

  @override
  String get telemetryRoutingMode => 'مسیریابی';

  @override
  String get telemetryLastError => 'آخرین خطا';

  @override
  String get telemetryLatency => 'تأخیر (پینگ)';

  @override
  String telemetryLatencyValue(int ms) {
    return '$ms ms';
  }

  @override
  String get telemetryDownload => 'دانلود';

  @override
  String get telemetryUpload => 'آپلود';

  @override
  String get telemetryDuration => 'زمان نشست';

  @override
  String get telemetrySplitRules => 'قوانین';

  @override
  String telemetrySplitRulesValue(int active, int total) {
    return '$active فعال از $total';
  }

  @override
  String get telemetrySubscription => 'اشتراک';

  @override
  String telemetrySubscriptionValue(String provider, int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes سرور',
      one: '$nodes سرور',
    );
    return '$provider · $_temp0';
  }

  @override
  String telemetrySubscriptionNodesOnly(int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes سرور',
      one: '$nodes سرور',
    );
    return '$_temp0';
  }

  @override
  String get telemetryNoValue => '—';

  @override
  String get reportSection => 'گزارش عیب‌یابی';

  @override
  String get reportCopy => 'کپی';

  @override
  String get reportShare => 'اشتراک‌گذاری';

  @override
  String get reportCopied => 'گزارش کپی شد';

  @override
  String get reportNote => 'گزارش شامل آدرس سرورها یا اطلاعات خصوصی دیگر نیست';

  @override
  String get tunnelModeMock => 'mock';

  @override
  String reportLineGenerated(String date) {
    return 'گزارش $date';
  }

  @override
  String reportLineApp(String version) {
    return 'برنامه: Fetu $version';
  }

  @override
  String reportLinePlatform(String platform) {
    return 'پلتفرم: $platform';
  }

  @override
  String reportLineTunnel(String state, String protocol) {
    return 'تونل: $state، پروتکل: $protocol';
  }

  @override
  String reportLineTunnelNoProtocol(String state) {
    return 'تونل: $state';
  }

  @override
  String reportLineError(String error) {
    return 'خطا: $error';
  }

  @override
  String reportLineMetrics(String down, String up, String ping) {
    return 'معیارها: ↓ $down / ↑ $up، پینگ $ping ms';
  }

  @override
  String reportLineRealDelay(int value) {
    return 'تأخیر (HTTP 204): $value ms';
  }

  @override
  String get reportLineRealDelayMissing => 'تأخیر (HTTP 204): اندازه‌گیری نشده';

  @override
  String reportLineNetwork(String network) {
    return 'شبکه: $network';
  }

  @override
  String reportLineRoutingMode(String mode, int active, int total) {
    return 'مسیریابی: $mode ($active قانون فعال از $total)';
  }

  @override
  String reportLineRules(int active, int total) {
    return 'مسیریابی: $active قانون فعال از $total';
  }

  @override
  String reportLineSubscription(String provider, int nodes) {
    return 'اشتراک: $provider، سرورها: $nodes';
  }

  @override
  String reportLineSubscriptionNodesOnly(int nodes) {
    return 'اشتراک: سرورها: $nodes';
  }

  @override
  String reportLineSubscriptionExpires(String date) {
    return 'اشتراک معتبر تا: $date';
  }

  @override
  String get reportLineNoSubscription => 'اشتراک: اضافه نشده';

  @override
  String reportLineCore(String mode) {
    return 'هسته: $mode';
  }

  @override
  String reportLineCoreChoices(String entries) {
    return 'گزینه‌های هسته: $entries';
  }

  @override
  String coreJournalEntry(String core, String reason, int count) {
    return '$core ($reason): $count';
  }

  @override
  String get routingSectionMode => 'چه چیزی از VPN عبور کند؟';

  @override
  String get routingTabApps => 'برنامه‌ها';

  @override
  String get routingTabSites => 'سایت‌ها';

  @override
  String get routingTabLists => 'فهرست‌ها';

  @override
  String get routingAppsHintExcept =>
      'برای برنامه‌های خاص استثنا تعیین کنید — حالت و فهرست‌های شما را بازنویسی می‌کند.';

  @override
  String get routingAppsHintOnly =>
      'برنامه‌هایی که از VPN بروند را انتخاب کنید. بقیه برنامه‌ها مستقیم متصل می‌شوند.';

  @override
  String get routingSitesHintExcept =>
      'یک سایت را علامت بزنید یا قانون سفارشی اضافه کنید که حالت کلی شما را بازنویسی کند.';

  @override
  String get routingSitesHintOnly =>
      'سایت‌هایی که باید از VPN بروند را اضافه کنید. بقیه مستقیم می‌روند.';

  @override
  String routingSummaryExceptions(int count) {
    return 'استثناها: $count';
  }

  @override
  String get routingStrictNote =>
      'محافظت کامل روشن است: در هر حالتی همه اینترنت از VPN می‌رود.';

  @override
  String get routingModeGlobalTitle => 'همه‌چیز از VPN';

  @override
  String get routingModeGlobalDesc => 'همه اینترنت شما محافظت می‌شود';

  @override
  String get routingModeSmartTitle => 'همه به‌جز محلی';

  @override
  String get routingModeSmartDesc => 'بانک‌ها و سایت‌های محلی مستقیم می‌روند';

  @override
  String get routingModeSelectiveTitle => 'فقط انتخاب‌شده‌ها';

  @override
  String get routingModeSelectiveDesc =>
      'فقط چیزهایی که انتخاب کنید از VPN می‌روند';

  @override
  String get routingModeGlobalShort => 'همه';

  @override
  String get routingModeSmartShort => 'به‌جز محلی';

  @override
  String get routingModeSelectiveShort => 'انتخاب‌شده';

  @override
  String routingModeEnabledNotice(String mode) {
    return 'به «$mode» تغییر یافت';
  }

  @override
  String get routingModeRefreshHint =>
      'برای دیدن تغییر، صفحات و برنامه‌های باز را تازه کنید.';

  @override
  String get providersRefreshDone => 'اشتراک‌ها به‌روزرسانی شدند';

  @override
  String providersRefreshPartial(int updated, int total) {
    return '$updated از $total به‌روزرسانی شد';
  }

  @override
  String get providersRefreshFailed => 'به‌روزرسانی اشتراک‌ها انجام نشد';

  @override
  String get providersRefreshFailedHint => 'اتصال را بررسی و دوباره تلاش کنید.';

  @override
  String get providersRefreshEmpty => 'چیزی برای به‌روزرسانی نیست';

  @override
  String get providersRefreshEmptyHint =>
      'برای این اشتراک‌ها لینک به‌روزرسانی وجود ندارد.';

  @override
  String providersRefreshWithHealth(int reachable, int total) {
    return 'به‌روز شد · $reachable از $total';
  }

  @override
  String get serverHealthCheckAction => 'بررسی سرورها';

  @override
  String get serverHealthCheckingShort => 'در حال بررسی سرورها…';

  @override
  String serverHealthCheckingCount(int count) {
    return 'در حال بررسی: $count';
  }

  @override
  String serverHealthChecking(int done, int total) {
    return 'در حال بررسی سرورها… $done از $total';
  }

  @override
  String serverHealthReachable(int count) {
    return 'پاسخ می‌دهند: $count';
  }

  @override
  String serverHealthUnreachable(int count) {
    return 'پاسخ نمی‌دهند: $count';
  }

  @override
  String serverHealthUnsupported(int count) {
    return 'بررسی‌نشده: $count';
  }

  @override
  String get serverHealthNoticeTitle => 'بررسی سرورها';

  @override
  String serverHealthNoticeSummary(
      int reachable, int total, int unreachable, int unsupported) {
    return 'پاسخ می‌دهند: $reachable از $total. پاسخ نمی‌دهند: $unreachable. بررسی‌نشده: $unsupported.';
  }

  @override
  String get serverHealthLegendHint =>
      'نقطهٔ سبز یعنی سرور پاسخ می‌دهد؛ نقطهٔ قرمز یعنی پاسخ نمی‌دهد.';

  @override
  String get serverHealthNodeReachable => 'سرور پاسخ می‌دهد';

  @override
  String get serverHealthNodeUnreachable => 'سرور پاسخ نمی‌دهد';

  @override
  String get serverHealthNodeUnsupported => 'بدون اتصال قابل بررسی نیست';

  @override
  String get serverHealthNodeChecking => 'در حال بررسی سرور';

  @override
  String get routingSectionPacks => 'بسته‌های آماده';

  @override
  String get routingSectionProviderPacks => 'از ارائه‌دهنده شما';

  @override
  String get routingSectionSmartOptions => 'گزینه‌های هوشمند';

  @override
  String get routingSectionQuickAdd => 'بررسی یا افزودن وب‌سایت';

  @override
  String get routingSectionExceptions => 'استثناهای من';

  @override
  String get routingSectionAdvanced => 'قوانین پیشرفته';

  @override
  String get routingRegionLabel => 'کشور شما';

  @override
  String get routingRegionGlobal => 'جهانی';

  @override
  String get routingRegionRu => 'روسیه';

  @override
  String get routingRegionTr => 'ترکیه';

  @override
  String get routingRegionIr => 'ایران';

  @override
  String get routingRegionCn => 'چین';

  @override
  String get routingRegionKz => 'قزاقستان';

  @override
  String get routingRegionBy => 'بلاروس';

  @override
  String get routingRegionAe => 'امارات';

  @override
  String get routingBypassLanTitle => 'شبکه محلی مستقیم';

  @override
  String get routingBypassLanDesc => 'روتر، چاپگرها و خانه هوشمند';

  @override
  String get routingSplitDnsTitle => 'DNS هوشمند';

  @override
  String get routingSplitDnsDesc =>
      'سایت‌ها و بانک‌های محلی را سریع‌تر می‌کند و پرس‌وجوهای محافظت‌شده را رمزنگاری‌شده نگه می‌دارد';

  @override
  String routingRegionalDirectTitle(String region) {
    return '$region — باز کردن مستقیم';
  }

  @override
  String get routingRegionalDirectDesc =>
      'سایت‌ها و سرویس‌های محلی بدون VPN کار می‌کنند. بقیه از VPN می‌روند.';

  @override
  String get routingRegionalDirectDescApps =>
      'سایت‌ها و برنامه‌ها بدون VPN کار می‌کنند. بقیه از VPN می‌روند.';

  @override
  String get routingRegionalDirectReady => 'فهرست‌های کامل دانلود شدند';

  @override
  String get routingRegionalDirectPending =>
      'فهرست‌ها پس از اتصال VPN خودکار دانلود می‌شوند';

  @override
  String get routingRegionalDirectDownloading => 'در حال دانلود فهرست‌ها…';

  @override
  String get routingRegionalDirectFailed =>
      'فهرست‌ها در اتصال بعدی VPN دانلود می‌شوند';

  @override
  String get routingRegionalDirectOff => 'خاموش: همه ترافیک از VPN می‌رود';

  @override
  String routingRegionalDirectAppsCount(int count) {
    return 'برنامه‌های مستقیم: $count';
  }

  @override
  String get routingRegionalDirectVpnVisible =>
      'ممکن است برخی برنامه‌ها هنوز متوجه VPN شوند.';

  @override
  String get routingPackFilesTitle => 'فایل‌ها:';

  @override
  String routingPackRegionTitle(String region) {
    return 'سایت‌ها و بانک‌های محلی ($region) — مستقیم';
  }

  @override
  String get routingPackRegionDesc =>
      'GitHub · RoscomVPN و SagerNet (بانک‌ها و سرویس‌های محلی)';

  @override
  String get routingPackAdsTitle => 'مسدودکننده تبلیغات و ردیاب‌ها';

  @override
  String get routingPackAdsDesc =>
      'تبلیغات مزاحم و دامنه‌های ردیابی را مسدود می‌کند';

  @override
  String get routingPackAiTitle => 'سرویس‌های هوش مصنوعی — از VPN';

  @override
  String get routingPackAiDesc => 'GitHub · SagerNet (ChatGPT، Claude، Gemini)';

  @override
  String get routingPackStreamingTitle => 'ویدیو و شبکه‌های اجتماعی — از VPN';

  @override
  String get routingPackStreamingDesc =>
      'GitHub · SagerNet (YouTube، Instagram، Discord)';

  @override
  String get routingPackProviderInlineTitle => 'قوانین ارائه‌دهنده';

  @override
  String get routingPackProviderInlineDesc => 'فهرست مسیریابی از اشتراک شما';

  @override
  String get routingPackProviderDefaultDesc =>
      'بسته قوانین به‌روزرسانی خودکار از ارائه‌دهنده';

  @override
  String get routingPackStatusReady => '.srs آماده';

  @override
  String get routingPackStatusPending => 'در اتصال همگام می‌شود';

  @override
  String get routingPackStatusLkg => 'ذخیره‌شده (LKG)';

  @override
  String get routingPackStatusFailed => 'همگام‌سازی ناموفق';

  @override
  String get routingPackStatusInline => 'داخلی';

  @override
  String get routingQuickInputHint => 'یافتن یا افزودن سایت (sber.ru، youtube)';

  @override
  String routingCheckResultProxy(String domain) {
    return '$domain اکنون از VPN می‌رود';
  }

  @override
  String routingCheckResultDirect(String domain) {
    return '$domain اکنون مستقیم می‌رود';
  }

  @override
  String routingCheckResultBlock(String domain) {
    return '$domain اکنون مسدود است';
  }

  @override
  String get routingCheckSourceUser => 'طبق قانون شما';

  @override
  String routingCheckSourcePack(String pack) {
    return 'طبق بسته «$pack»';
  }

  @override
  String get routingCheckSourceMode => 'طبق حالت مسیریابی فعال';

  @override
  String get routingQuickActionProxy => 'از VPN';

  @override
  String get routingQuickActionDirect => 'مستقیم';

  @override
  String get routingQuickActionBlock => 'مسدود';

  @override
  String routingServiceGroupHint(String service, int count) {
    return '$service شناسایی شد — همه $count دامنه و CDNها اضافه می‌شوند';
  }

  @override
  String routingQuickAdded(String target) {
    return 'اضافه شد: $target';
  }

  @override
  String get routingProviderSuggestionTitle =>
      'ارائه‌دهنده شما تنظیمات متفاوتی برای تونل‌زنی پیشنهاد می‌کند. اعمال شود؟';

  @override
  String get routingProviderSuggestionApply => 'اعمال تنظیمات ارائه‌دهنده';

  @override
  String get routingProviderSuggestionKeep => 'تنظیمات من بماند';

  @override
  String routingRulesSkippedOnLoad(int count) {
    return 'برخی قواعد ذخیره‌شده خوانده نشدند: $count مورد نادیده گرفته یا اصلاح شد. لطفاً فهرست قواعد را دوباره بررسی کنید.';
  }

  @override
  String routingInlineLimitOverflow(int dropped, int limit) {
    return 'برخی قواعد در محدوده جا نشدند: $dropped مورد نادیده گرفته شد (محدودیت $limit). فهرست را کوتاه کنید یا چند قاعده را خاموش کنید.';
  }

  @override
  String get routingEmptyExceptions =>
      'اینجا هنوز چیزی نیست. یک سایت در بالا اضافه کنید.';

  @override
  String get networkRoamingTitle => 'شبکه‌ها و رومینگ';

  @override
  String get networkRoamingSubtitle => 'جابه‌جایی هوشمند شبکه';

  @override
  String get networkRoamingAutoNote =>
      'Fetu شبکه، کانال و MTU را خودش انتخاب می‌کند';

  @override
  String get networkKindShortWifi => 'Wi-Fi';

  @override
  String get networkKindShortCellular => 'موبایل';

  @override
  String get networkKindShortEthernet => 'اترنت';

  @override
  String get networkKindShortOther => 'شبکه';

  @override
  String get networkKindShortNone => 'آفلاین';

  @override
  String get settingsBackgroundProtectionTitle => 'کار پس‌زمینه';

  @override
  String get settingsBackgroundProtectionSubtitle =>
      'استثنا ذخیره باتری و شروع خودکار';

  @override
  String get settingsBackgroundProtectionValue => 'باز کردن';

  @override
  String get networkRoamingCurrentTitle => 'شبکه فعلی';

  @override
  String get networkRoamingSmartTitle => 'انتقال هوشمند شبکه';

  @override
  String get networkRoamingSmartDesc =>
      'جابه‌جایی روان بین Wi-Fi و داده موبایل';

  @override
  String get networkRoamingCellularStealthTitle => 'محافظت شبکه موبایل';

  @override
  String get networkRoamingCellularStealthDesc =>
      'کانال پایدار وقتی UDP مسدود است';

  @override
  String get networkRoamingTrustedTitle => 'شبکه فعلی مورد اعتماد شود';

  @override
  String get networkRoamingTrustedDesc => 'این شبکه را مورد اعتماد علامت بزنید';

  @override
  String get networkRoamingMakeTrusted => 'علامت‌گذاری به‌عنوان مورد اعتماد';

  @override
  String get networkRoamingIsTrusted => 'شبکه مورد اعتماد (فعال)';

  @override
  String networkRoamingMtuLabel(int mtu) {
    return 'MTU: $mtu';
  }

  @override
  String get networkRoamingMtuAuto => 'خودکار';

  @override
  String get networkRoamingCaptiveDetected =>
      'هشدار: پورتال ورود Wi-Fi شناسایی شد';

  @override
  String get networkRoamingHistoryTitle => 'تاریخچه و حافظه شبکه';

  @override
  String get networkRoamingHistoryEmpty => 'هنوز تاریخچه شبکه ثبت نشده';

  @override
  String get networkRoamingClearHistory => 'پاک کردن حافظه شبکه';

  @override
  String get networkRoamingHistoryCleared => 'حافظه شبکه پاک شد';

  @override
  String get networkRoamingStatusActive => 'روشن';

  @override
  String get networkRoamingStatusOff => 'خاموش';

  @override
  String get appNameFull => 'Fetu';

  @override
  String get settingsAboutCoreTitle => 'هسته شبکه';

  @override
  String get settingsAboutProtocolsTitle => 'پروتکل‌ها';

  @override
  String get aboutTermsTitle => 'شرایط استفاده';

  @override
  String get aboutPrivacyTitle => 'سیاست حریم خصوصی';

  @override
  String get legalLinkUnavailable => 'سند در مرورگر باز نشد.';

  @override
  String get subscriptionDisclosureTitle => 'داده‌های اشتراک';

  @override
  String get subscriptionDisclosureBody =>
      'هنگام بارگذاری یا به‌روزرسانی، Fetu لینک اشتراک، شناسه تصادفی نصب و نسخه سیستم‌عامل را برای ارائه‌دهنده می‌فرستد.';

  @override
  String get subscriptionDisclosureConfirm => 'اجازه';

  @override
  String get vpnDisclosureTitle => 'VPN چگونه کار می‌کند';

  @override
  String get vpnDisclosureBody =>
      'VPN اندروید ترافیک را از سرور انتخابی می‌گذراند. ارائه‌دهنده IP را می‌بیند؛ Fetu تاریخچه را به توسعه‌دهنده نمی‌فرستد.';

  @override
  String get vpnDisclosureConfirm => 'ادامه';

  @override
  String get aboutLicensesTitle => 'مجوزهای متن‌باز';

  @override
  String get networkKindWifi => 'شبکه Wi-Fi';

  @override
  String networkKindWifiNamed(String ssid) {
    return 'Wi-Fi ($ssid)';
  }

  @override
  String get networkKindCellular => 'داده موبایل';

  @override
  String get networkKindEthernet => 'شبکه سیمی';

  @override
  String get networkKindOther => 'شبکه دیگر';

  @override
  String get networkKindNone => 'بدون اتصال';

  @override
  String networkRoamingHistoryBest(String protocol, int count) {
    return 'بهترین: $protocol · $count نمونه';
  }

  @override
  String get homeConnectHint =>
      'برای روشن کردن VPN روی سرور بزنید. برای خاموش کردن دوباره بزنید.';

  @override
  String get homeConnectHintGotIt => 'متوجه شدم';

  @override
  String get homeStatPing => 'پینگ';

  @override
  String get popoverMoreRules => 'قوانین و سایت‌ها';

  @override
  String get popoverMoreNetworks => 'شبکه فعلی و تاریخچه';

  @override
  String get settingsSplitTitle => 'اسپلیت تانلینگ';

  @override
  String get routingSectionLists => 'فهرست‌های آماده';

  @override
  String get routingSectionMySites => 'سایت‌های من';

  @override
  String routingSectionProviderNamed(String name) {
    return 'فهرست‌های $name';
  }

  @override
  String get routingListsHintGlobal =>
      'همه ترافیک از VPN می‌رود. می‌توانید مسدودسازی تبلیغات را اینجا روشن کنید.';

  @override
  String get routingListsHintSmart =>
      'فهرست‌های فعال مستقیم یا مسدود می‌شوند و بقیه از VPN استفاده می‌کنند.';

  @override
  String get routingListsHintSelective =>
      'فقط فهرست‌های فعال و سایت‌های شما از VPN می‌روند. بقیه مستقیم است.';

  @override
  String get routingPackInactive => 'در این حالت استفاده نمی‌شود';

  @override
  String get routingNoProviderLists =>
      'این ارائه‌دهنده فهرست اختصاصی ندارد — از فهرست‌های داخلی Fetu استفاده می‌شود.';

  @override
  String get settingsSubAutoUpdateTitle => 'به‌روزرسانی اشتراک‌ها';

  @override
  String get settingsSubAutoUpdateSubtitle =>
      'سرورها را خودش به‌روزرسانی می‌کند';

  @override
  String get subAutoUpdateAutoShort => 'ارائه‌دهنده';

  @override
  String get subAutoUpdateAutoTitle => 'پیش‌فرض ارائه‌دهنده (خودکار)';

  @override
  String get subAutoUpdateAutoHint =>
      'از فاصله ارائه‌دهنده استفاده می‌کند (پشتیبان ۱ ساعت)';

  @override
  String get subAutoUpdateOffShort => 'خاموش';

  @override
  String get subAutoUpdateOffTitle => 'خاموش';

  @override
  String get subAutoUpdateOffHint => 'فقط بازآوری دستی';

  @override
  String get subAutoUpdate30mShort => '30m';

  @override
  String get subAutoUpdate30mTitle => 'هر ۳۰ دقیقه';

  @override
  String get subAutoUpdate1hShort => '1h';

  @override
  String get subAutoUpdate1hTitle => 'هر ساعت';

  @override
  String get subAutoUpdate90mShort => '1.5h';

  @override
  String get subAutoUpdate90mTitle => 'هر ۱.۵ ساعت';

  @override
  String get subAutoUpdate2hShort => '2h';

  @override
  String get subAutoUpdate2hTitle => 'هر ۲ ساعت';

  @override
  String get subAutoUpdate6hShort => '6h';

  @override
  String get subAutoUpdate6hTitle => 'هر ۶ ساعت';

  @override
  String get subAutoUpdate12hShort => '12h';

  @override
  String get subAutoUpdate12hTitle => 'هر ۱۲ ساعت';

  @override
  String get subAutoUpdate24hShort => '24h';

  @override
  String get subAutoUpdate24hTitle => 'هر ۲۴ ساعت';

  @override
  String subAutoUpdateLastUpdated(String time) {
    return 'به‌روزرسانی: $time';
  }

  @override
  String get subUpdatedJustNow => 'همین حالا به‌روزرسانی شد';

  @override
  String get subUpdatedOneMinuteAgo => '۱ دقیقه پیش به‌روزرسانی شد';

  @override
  String subUpdatedMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes دقیقه پیش به‌روزرسانی شد',
      one: '$minutes دقیقه پیش به‌روزرسانی شد',
    );
    return '$_temp0';
  }

  @override
  String get subUpdatedOneHourAgo => '۱ ساعت پیش به‌روزرسانی شد';

  @override
  String subUpdatedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours ساعت پیش به‌روزرسانی شد',
      one: '$hours ساعت پیش به‌روزرسانی شد',
    );
    return '$_temp0';
  }

  @override
  String get subUpdatedYesterday => 'دیروز به‌روزرسانی شد';

  @override
  String subUpdatedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days روز پیش به‌روزرسانی شد',
      one: '$days روز پیش به‌روزرسانی شد',
    );
    return '$_temp0';
  }

  @override
  String subUpdatedMinutesAgoShort(int minutes) {
    return '$minutes دقیقه پیش به‌روزرسانی';
  }

  @override
  String subUpdatedHoursAgoShort(int hours) {
    return '$hours ساعت پیش به‌روزرسانی';
  }

  @override
  String subUpdatedDaysAgoShort(int days) {
    return '$days روز پیش به‌روزرسانی';
  }

  @override
  String get connectionErrorKillSwitchActive =>
      'VPN قطع شد — اینترنت برای حفظ IP متوقف شد.';

  @override
  String get connectionErrorKillSwitchUnavailable =>
      'مسدودسازی شبکه روشن نشد. دوباره متصل شوید یا تنظیمات VPN سیستم را بررسی کنید.';

  @override
  String get connectionErrorOperatorRestricted =>
      'شبکه شما اکنون فقط بخشی از اینترنت را عبور می‌دهد. این تقصیر Fetu نیست: Wi‑Fi یا نقطه ورود دیگری را امتحان کنید اگر ارائه‌دهنده شما دارد.';

  @override
  String get connectionErrorChannelsExhausted =>
      'همه کانال‌های این سرور پاسخ ندادند. دوباره متصل شوید یا سرور دیگری انتخاب کنید.';

  @override
  String get killSwitchBannerTitle => 'اینترنت برای ایمنی شما متوقف شد';

  @override
  String get killSwitchBannerSubtitle =>
      'VPN به‌طور غیرمنتظره قطع شد، بنابراین اینترنت خاموش است — IP واقعی شما نشت نمی‌کند. دوباره متصل شوید یا محافظت را خاموش کنید.';

  @override
  String get killSwitchBannerUnlockAction => 'قطع اتصال و باز کردن شبکه';

  @override
  String get settingsKillSwitchTitle => 'محافظت از نشت';

  @override
  String get settingsKillSwitchSubtitle =>
      'اگر VPN قطع شود اینترنت را متوقف می‌کند';

  @override
  String get settingsKillSwitchNeedsService =>
      'نیاز به نصب «برای همه کاربران» — نصب‌کننده Fetu را دوباره اجرا کنید';

  @override
  String get settingsKillSwitchServiceUnavailable =>
      'سرویس Fetu پاسخ نمی‌دهد. برنامه یا رایانه را دوباره راه‌اندازی کنید';

  @override
  String get settingsKillSwitchUnsupportedPlatform =>
      'در این پلتفرم پشتیبانی نمی‌شود';

  @override
  String get settingsKillSwitchForcedHint => 'با حالت «حداکثر» فعال است';

  @override
  String get settingsKillSwitchToggleTitle => 'مسدود کردن شبکه بدون VPN';

  @override
  String get settingsKillSwitchChangePending => 'در حال اعمال تنظیم…';

  @override
  String get settingsKillSwitchChangeFailed =>
      'تغییر مسدودسازی شبکه انجام نشد. دوباره تلاش کنید.';

  @override
  String get settingsKillSwitchSystemTitle => 'اگر گوشی Fetu را ببندد';

  @override
  String get settingsKillSwitchSystemShortLocked => 'روشن';

  @override
  String get settingsKillSwitchSystemShortPartial => 'جزئی';

  @override
  String get settingsKillSwitchSystemShortOff => 'خاموش';

  @override
  String get settingsKillSwitchSystemHintLocked =>
      'روشن · حتی با بسته شدن Fetu محافظت فعال است';

  @override
  String get settingsKillSwitchSystemHintAlwaysOn =>
      'ناقص · مسدودسازی بدون VPN را در اندروید روشن کنید';

  @override
  String get settingsKillSwitchSystemHintOff =>
      'خاموش · فقط هنگام باز بودن Fetu محافظت می‌کند';

  @override
  String get settingsKillSwitchSystemAppBypassTitle => 'برنامه‌های مستقیم';

  @override
  String get settingsKillSwitchSystemAppBypassValue => 'از کار می‌افتند';

  @override
  String get networkRoamingCaptiveAutoPauseTitle => 'توقف خودکار در ورود Wi-Fi';

  @override
  String get networkRoamingCaptiveAutoPauseDesc =>
      'VPN در صفحات ورود Wi-Fi متوقف و خودکار از سر گرفته می‌شود';

  @override
  String get captiveBannerTitle => 'نیاز به ورود Wi-Fi';

  @override
  String captiveBannerNamedTitle(String ssid) {
    return 'Wi-Fi \"$ssid\" نیاز به ورود دارد';
  }

  @override
  String get captiveBannerSubtitleNeedPause =>
      'صفحات ورود هنگام فعال بودن VPN بارگذاری نمی‌شوند. برای تکمیل ورود، محافظت را کوتاه‌مدت متوقف کنید.';

  @override
  String get captiveBannerSubtitleKillSwitch =>
      'Kill Switch فعال است. برای توقف موقت محافظت و ورود به Wi-Fi، پایین را لمس کنید.';

  @override
  String get captiveBannerActionPause => 'توقف VPN و ورود';

  @override
  String get captiveBannerSubtitleSystemLockdown =>
      'اندروید ورود به Wi-Fi خارج از VPN را مسدود می‌کند. برای مدیریت مسدودسازی، تنظیمات VPN سیستم را باز کنید.';

  @override
  String get captiveBannerActionVpnSettings => 'تنظیمات VPN';

  @override
  String get captiveBannerSubtitlePaused =>
      'VPN برای ورود به Wi-Fi متوقف شد — با باز شدن دسترسی، محافظت خودکار ادامه می‌یابد.';

  @override
  String get captiveBannerActionResume => 'ادامه VPN';

  @override
  String get captiveBannerDismiss => 'بستن';

  @override
  String get settingsDnsTitle => 'DNS و فیلتر';

  @override
  String get settingsDnsSubtitle => 'فیلتر تبلیغات و ردیابی';

  @override
  String get dnsSheetTitle => 'سرورهای DNS و محافظت';

  @override
  String get dnsSheetSubtitle =>
      'سایت‌های بازدیدشده شما را از ارائه‌دهنده و Wi-Fi خارجی پنهان می‌کند';

  @override
  String get dnsActiveCardLabel => 'فعال اکنون';

  @override
  String dnsFallbackSummary(String name) {
    return 'پشتیبان: $name';
  }

  @override
  String get dnsSourceSubscription => 'در حال استفاده از DNS اشتراک';

  @override
  String get dnsSourceUser => 'انتخاب شما';

  @override
  String get dnsSourceCustom => 'آدرس شما';

  @override
  String get dnsSourceBadgeSubscription => 'از اشتراک';

  @override
  String get dnsFallbackAutoTag => 'خودکار';

  @override
  String get dnsJurisdictionUs => 'آمریکا';

  @override
  String get dnsJurisdictionCh => 'سوئیس';

  @override
  String get dnsJurisdictionCy => 'قبرس';

  @override
  String get dnsJurisdictionCa => 'کانادا';

  @override
  String get dnsJurisdictionEu => 'اتحادیه اروپا';

  @override
  String get dnsJurisdictionGr => 'یونان';

  @override
  String get dnsJurisdictionRu => 'روسیه';

  @override
  String get dnsJurisdictionAt => 'اتریش';

  @override
  String get dnsJurisdictionDk => 'دانمارک';

  @override
  String get dnsJurisdictionDe => 'آلمان';

  @override
  String get dnsJurisdictionRuEu => 'روسیه / اتحادیه اروپا';

  @override
  String get dnsJurisdictionOwn => 'شما';

  @override
  String dnsSubscriptionPresentOverridden(String name) {
    return 'اشتراک DNS خودش ($name) را دارد، اما اکنون انتخاب شما استفاده می‌شود.';
  }

  @override
  String dnsSubscriptionPresentActive(String name) {
    return 'از DNS اشتراک ($name) استفاده می‌شود. برای استفاده از DNS خودتان، حالت بالا را تغییر دهید.';
  }

  @override
  String get dnsConflictTitle => 'کدام DNS اولویت دارد';

  @override
  String get dnsConflictAlwaysUser => 'انتخاب من';

  @override
  String get dnsConflictAlwaysUserHint =>
      'همیشه از سرور انتخاب‌شده در پایین استفاده کن';

  @override
  String get dnsConflictSubscriptionFirst => 'از اشتراک';

  @override
  String get dnsConflictSubscriptionFirstHint =>
      'اگر اشتراک DNS دارد از آن، در غیر این صورت از انتخاب پایین استفاده کن';

  @override
  String get dnsCategoryAll => 'همه';

  @override
  String get dnsCategoryGeneral => 'سریع';

  @override
  String get dnsCategoryAdblock => 'مسدودسازی تبلیغات';

  @override
  String get dnsCategorySecurity => 'امنیت';

  @override
  String get dnsCategoryFamily => 'خانواده';

  @override
  String get dnsCategoryRegional => 'مستقل';

  @override
  String get dnsCategoryCustom => 'سفارشی / NextDNS';

  @override
  String get dnsBadgeNoLogs => 'بدون لاگ';

  @override
  String get dnsBadgeAdBlock => 'مسدودسازی تبلیغات';

  @override
  String get dnsBadgeSecurity => 'محافظ بدافزار';

  @override
  String get dnsBadgeFamilySafe => 'مناسب خانواده';

  @override
  String get dnsBadgeFast => 'سریع';

  @override
  String get dnsBadgeDnssec => 'ضد جعل';

  @override
  String get dnsBadgeCensorFree => 'بدون فیلتر';

  @override
  String get dnsNextDnsIdLabel => 'شناسه پروفایل NextDNS';

  @override
  String get dnsNextDnsIdHint => 'مثلاً: a1b2c3 (از داشبورد my.nextdns.io)';

  @override
  String get dnsNextDnsInvalidId =>
      'شناسه پروفایل NextDNS معتبر وارد کنید (۴ تا ۲۴ حرف/رقم)';

  @override
  String get dnsCustomAddressLabel => 'آدرس DNS (DoH / DoT / DoQ / IP)';

  @override
  String get dnsCustomAddressHint =>
      'https://dns.example.com/dns-query یا tls://... یا IP';

  @override
  String get dnsCustomInvalidAddress =>
      'یک URI معتبر https://، tls://، quic://، h3:// یا آدرس IPv4/IPv6 وارد کنید';

  @override
  String get dnsCustomApply => 'اعمال';

  @override
  String get dnsProviderFromSubscription => 'DNS اشتراک';

  @override
  String get dnsVariantStandard => 'استاندارد';

  @override
  String get dnsVariantDefault => 'پیش‌فرض';

  @override
  String get dnsVariantUnfiltered => 'بدون فیلتر';

  @override
  String get dnsVariantAdblock => 'مسدودکننده تبلیغات';

  @override
  String get dnsVariantSecurity => 'امنیت';

  @override
  String get dnsVariantFamily => 'خانواده';

  @override
  String get dnsVariantAdult => 'فیلتر بزرگسالان';

  @override
  String get dnsVariantSecured => 'ایمن';

  @override
  String get dnsVariantEcs => 'سریع نزدیک شما';

  @override
  String get dnsVariantHome => 'خانه';

  @override
  String get dnsVariantBasic => 'پایه';

  @override
  String get dnsVariantSafe => 'ایمن';

  @override
  String get dnsVariantProtective => 'محافظتی (EU)';

  @override
  String get dnsVariantProfile => 'پروفایل سفارشی';

  @override
  String get dnsVariantCustom => 'URL سفارشی';

  @override
  String get dnsDescCloudflareStandard => 'بسیار سریع، بدون فیلتر، بدون لاگ.';

  @override
  String get dnsDescAdguardUnfiltered => 'از AdGuard: سریع و امن، بدون فیلتر.';

  @override
  String get dnsDescGoogleDns => 'DNS سریع گوگل با محافظت ضد جعل.';

  @override
  String get dnsDescQuad9Unsecured =>
      'غیرانتفاعی سوئیسی. بدون مسدودسازی، بدون لاگ.';

  @override
  String get dnsDescControlDP0 => 'DNS رایگان Control D. بدون فیلتر یا لاگ.';

  @override
  String get dnsDescDns4EuUnfiltered => 'DNS مستقل اروپایی. بدون فیلتر یا لاگ.';

  @override
  String get dnsDescAdguardDefault =>
      'تبلیغات و ردیابی را در همه برنامه‌ها مسدود می‌کند.';

  @override
  String get dnsDescControlDP2 =>
      'تبلیغات، ردیابی و سایت‌های مخرب را مسدود می‌کند. بدون ثبت‌نام.';

  @override
  String get dnsDescLibreDnsNoads =>
      'DNS مستقل و متن‌باز اروپایی. تبلیغات و ردیابی را مسدود می‌کند.';

  @override
  String get dnsDescDns4EuNoads =>
      'DNS اروپایی: تبلیغات و سایت‌های خطرناک را مسدود می‌کند.';

  @override
  String get dnsDescRethinkDns =>
      'DNS خصوصی متن‌باز. تبلیغات و ردیاب‌ها را مسدود می‌کند.';

  @override
  String get dnsDescQuad9Secured =>
      'غیرانتفاعی سوئیسی. بدافزار و فیشینگ را مسدود می‌کند.';

  @override
  String get dnsDescQuad9Ecs =>
      'مانند Quad9 Secured اما سرورهای نزدیک‌تر به شما را انتخاب می‌کند.';

  @override
  String get dnsDescCloudflareSecurity =>
      'DNS بسیار سریع. بدافزار و فیشینگ را مسدود می‌کند.';

  @override
  String get dnsDescControlDP1 =>
      'Control D رایگان. سایت‌های خطرناک و آلوده را مسدود می‌کند.';

  @override
  String get dnsDescOpenDnsHome =>
      'DNS سیسکو، سال‌ها آزموده‌شده. فیشینگ را مسدود می‌کند.';

  @override
  String get dnsDescCleanBrowsingSecurity =>
      'DNS امنیتی: بدافزار، ماینر و فیشینگ را مسدود می‌کند.';

  @override
  String get dnsDescDns4EuProtective =>
      'DNS اروپایی با محافظت در برابر تهدیدات سایبری.';

  @override
  String get dnsDescYandexSafe =>
      'سریع در روسیه و CIS. فیشینگ و سایت‌های جعلی را مسدود می‌کند.';

  @override
  String get dnsDescAdguardFamily =>
      'تبلیغات و سایت‌های ۱۸+ را مسدود می‌کند و جستجوی ایمن کودکان را فعال می‌کند.';

  @override
  String get dnsDescCloudflareFamily =>
      'سایت‌های مخرب و محتوای بزرگسالان را مسدود می‌کند.';

  @override
  String get dnsDescCleanBrowsingFamily =>
      'فیلتر سخت: ۱۸+، پروکسی‌ها و جستجوی ایمن.';

  @override
  String get dnsDescCleanBrowsingAdult =>
      'محتوای بزرگسالان و سایت‌های مخرب را مسدود می‌کند.';

  @override
  String get dnsDescControlDFamily =>
      'تبلیغات، بدافزار و سایت‌های ۱۸+ را مسدود می‌کند.';

  @override
  String get dnsDescOpenDnsFamily =>
      'DNS خانواده سیسکو: سایت‌های ۱۸+ و فیشینگ را مسدود می‌کند.';

  @override
  String get dnsDescYandexFamily =>
      'تبلیغات و سایت‌های ۱۸+ را مسدود می‌کند و جستجوی ایمن را فعال می‌کند.';

  @override
  String get dnsDescDigitaleGesellschaft =>
      'غیرانتفاعی سوئیسی. بدون لاگ و بدون مسدودسازی.';

  @override
  String get dnsDescAppliedPrivacy =>
      'DNS مستقل اتریشی. بدون فیلتر یا جمع‌آوری داده.';

  @override
  String get dnsDescUncensoredDns => 'DNS مستقل دانمارکی. بدون فیلتر یا لاگ.';

  @override
  String get dnsDescDnsSb => 'مستقل: بدون لاگ، بدون فیلتر.';

  @override
  String get dnsDescLibreDnsStandard =>
      'DNS اجتماعی اروپایی. بدون فیلتر، بدون لاگ.';

  @override
  String get dnsDescYandexBasic => 'DNS سریع برای روسیه و CIS. بدون فیلتر.';

  @override
  String get dnsDescComssOne =>
      'DNS منطقه‌ای: تبلیغات و تهدیدها را مسدود می‌کند.';

  @override
  String get dnsDescNextDns =>
      'پروفایل شما: شناسه را از my.nextdns.io جای‌گذاری کنید.';

  @override
  String get dnsDescCustom => 'آدرس شما: DoH، DoT، DoQ یا IP.';

  @override
  String get commonClose => 'بستن';

  @override
  String get trayShowWindow => 'باز کردن Fetu';

  @override
  String get trayQuit => 'خروج';

  @override
  String get settingsSectionDesktop => 'سیستم و راه‌اندازی';

  @override
  String get settingsDesktopAutostartTitle => 'شروع خودکار';

  @override
  String get settingsDesktopAutostartSubtitle =>
      'هنگام ورود شروع می‌شود؛ بستن به سینی سیستم می‌رود';

  @override
  String get settingsDesktopAutostartFailed =>
      'به‌روزرسانی اجرای هنگام ورود انجام نشد';

  @override
  String get actionClear => 'پاک کردن';

  @override
  String get subQrToggleTorch => 'روشن/خاموش کردن چراغ';

  @override
  String get startupRecoveryTitle => 'بارگذاری ذخیره‌سازی برنامه انجام نشد';

  @override
  String get startupRecoverySubtitle =>
      'فایل تنظیمات محلی خراب است یا توسط پردازش دیگری قفل شده.';

  @override
  String get startupRecoveryErrorLabel => 'کد فنی';

  @override
  String get startupRecoveryRetry => 'تلاش مجدد برای شروع';

  @override
  String get startupRecoveryReset => 'بازنشانی حافظه تنظیمات';

  @override
  String get startupRecoveryResetNote =>
      'اشتراک‌ها و کلیدهای فضای ذخیره‌سازی امن حفظ می‌شوند.';

  @override
  String get diagnosticsCoreLogSection => 'گزارش رویدادها';

  @override
  String get diagnosticsCoreLogSubtitle => 'بدون IP، دامنه یا کلید';

  @override
  String get diagnosticsStartupWarningsTitle => 'هشدارهای شروع';

  @override
  String get diagnosticsCoreLogEmpty => 'هنوز رویداد یا هشدار هسته‌ای نیست';

  @override
  String get diagnosticsCoreLogRefresh => 'بازآوری گزارش';

  @override
  String get diagnosticsCoreLogCopy => 'کپی گزارش';

  @override
  String get diagnosticsCoreLogCopied => 'گزارش پاک‌سازی‌شده کپی شد';

  @override
  String reportLineStartupWarnings(String warnings) {
    return 'هشدارهای شروع: $warnings';
  }

  @override
  String get reportSectionCoreLogs => 'گزارش هسته (پاک‌سازی‌شده):';

  @override
  String get settingsUpdateCheckButton => 'بررسی به‌روزرسانی‌ها';

  @override
  String get settingsUpdateOpenPlay => 'به‌روزرسانی‌ها در Google Play';

  @override
  String get settingsUpdateChecking => 'در حال بررسی نسخه…';

  @override
  String get settingsUpdateUpToDate => 'شما آخرین نسخه را دارید';

  @override
  String settingsUpdateAvailable(String version) {
    return 'نسخه $version در دسترس است';
  }

  @override
  String get settingsUpdateDownload => 'دانلود به‌روزرسانی';

  @override
  String get settingsUpdateError => 'بررسی به‌روزرسانی انجام نشد';

  @override
  String get settingsUpdateOpenReleases => 'باز کردن صفحه انتشار';

  @override
  String get subTooltipCabinet => 'حساب و طرح';

  @override
  String get subCabinetFallbackSummary => 'خلاصه اشتراک';

  @override
  String subCabinetNodesCount(int count) {
    return 'سرورها در اشتراک: $count';
  }

  @override
  String subTrafficResetAt(String date) {
    return 'ترافیک در $date بازنشانی می‌شود';
  }

  @override
  String get subManageDevicesAction => 'دستگاه‌ها';

  @override
  String get subRenewAction => 'تمدید';

  @override
  String get subOpenLinkFailed => 'لینک باز نشد';

  @override
  String get settingsLanBypassTitle => 'شبکه محلی';

  @override
  String get settingsLanBypassSubtitle => 'روتر و چاپگر — مستقیم، بدون VPN';

  @override
  String get settingsIpv6Title => 'آدرس‌های مدرن (IPv6)';

  @override
  String get settingsIpv6Subtitle =>
      'نشت IPv6 از قبل مسدود است. فقط اگر سایتی باز نمی‌شود روشن کنید';

  @override
  String get settingsIpv6LockedStrict => 'با حالت «حداکثر» خاموش است';

  @override
  String get settingsAutoConnectTitle => 'اتصال خودکار';

  @override
  String get settingsAutoConnectSubtitle => 'اتصال VPN هنگام اجرا';

  @override
  String get settingsAutoConnectOff => 'دستی';

  @override
  String get settingsAutoConnectOnLaunchLabel => 'هنگام اجرا';

  @override
  String get settingsAutoConnectUntrustedLabel => 'Wi-Fi نامعتبر';

  @override
  String get settingsAutoConnectBothLabel => 'اجرا و Wi-Fi';

  @override
  String get settingsAutoConnectLaunchTitle => 'هنگام باز شدن برنامه';

  @override
  String get settingsAutoConnectLaunchHint => 'بلافاصله به آخرین سرور متصل شو';

  @override
  String get settingsAutoConnectUntrustedTitle => 'در شبکه‌های Wi-Fi نامعتبر';

  @override
  String get settingsAutoConnectUntrustedHint =>
      'VPN در هر Wi-Fi ناآشنا روشن می‌شود';

  @override
  String networkRoamingTrustedHint(String name) {
    return 'رد کردن اتصال خودکار در این شبکه ($name)';
  }

  @override
  String get networkRoamingNoNetwork => 'شبکه فعالی نیست';

  @override
  String get networkRoamingMtuTitle => 'MTU سفارشی';

  @override
  String networkRoamingMtuValue(int mtu) {
    return '$mtu بایت';
  }

  @override
  String get networkRoamingMtuHint =>
      'اگر صفحات در شبکه موبایل متوقف شدند، کمتر کنید';

  @override
  String get settingsAppsSplitTitle => 'مسیریابی هر برنامه';

  @override
  String get settingsAppsSplitSubtitle =>
      'انتخاب کنید کدام برنامه‌ها از VPN استفاده کنند';

  @override
  String settingsAppsSplitCount(int count) {
    return '$count قانون';
  }

  @override
  String get appsPickerTitle => 'برنامه‌ها (اندروید)';

  @override
  String get appsPickerSearchHint => 'جستجوی برنامه‌ها…';

  @override
  String get appsPickerShowSystem => 'سیستم';

  @override
  String get appsPickerLoading => 'در حال بارگذاری برنامه‌های نصب‌شده…';

  @override
  String get appsPickerEmpty => 'برنامه‌ای یافت نشد';

  @override
  String get appsPickerStateDefault => 'پیروی از حالت';

  @override
  String get appsPickerActionProxy => 'از VPN';

  @override
  String get appsPickerActionDirect => 'مستقیم';

  @override
  String get appsPickerActionBlock => 'مسدود';

  @override
  String get appsPickerActionServer => 'از طریق سرور';

  @override
  String get appsPickerActionServerTitle => 'از طریق سرور…';

  @override
  String get appsPickerActionServerHint =>
      'همیشه از طریق سرور انتخاب‌شده، جدا از بقیه VPN';

  @override
  String get appsPickerServerPickTitle => 'کدام سرور؟';

  @override
  String get appsPickerServerEmpty =>
      'سروری برای سنجاق کردن نیست. اشتراک را اضافه یا به‌روز کنید.';

  @override
  String get appsPickerServerUnavailable => 'سرور در دسترس نیست';

  @override
  String get appsPickerServerUnavailableHint =>
      'گره از اشتراک حذف شده یا پشتیبانی نمی‌شود. برنامه صبر می‌کند و تا انتخاب سرور دیگر به اینترنت وصل نمی‌شود.';

  @override
  String get appsPickerServerStrictHint =>
      'انتخاب سرور سفارشی در حالت حفاظت کامل کار نمی‌کند';

  @override
  String get appsPickerActionDefault => 'بازنشانی';

  @override
  String get appsPickerGooglePlayNote =>
      'برنامه‌های نصب‌شده با دسترسی شبکه را نشان می‌دهد (سازگار با Google Play).';

  @override
  String get strictIsolationTooltip => 'محافظت و حریم خصوصی';

  @override
  String get settingsStrictIsolationTitle => 'محافظت کامل';

  @override
  String get settingsStrictIsolationSubtitle =>
      'کل اینترنت فقط از طریق VPN. هر سه محافظت را فعال می‌کند';

  @override
  String get strictIsolationStatusActive => 'فعال';

  @override
  String get strictIsolationStatusOff => 'خاموش';

  @override
  String get strictIsolationToggleTitle => 'محافظت کامل';

  @override
  String get strictIsolationToggleHint =>
      'همه اینترنت از VPN می‌رود، بدون استثنا';

  @override
  String get strictIsolationNoticePendingHint =>
      'با اتصال VPN محافظت شروع می‌شود.';

  @override
  String get strictIsolationNoticeOffHint =>
      'قوانین مسیریابی شما دوباره فعال شدند.';

  @override
  String get strictIsolationBlockLanTitle => 'پنهان از دستگاه‌های Wi-Fi';

  @override
  String get strictIsolationBlockLanHint =>
      'چاپگر و تلویزیون دیده نمی‌شوند؛ اینترنت خانه کار می‌کند';

  @override
  String get strictIsolationPinIpTitle => 'مراقب آدرس شما';

  @override
  String get strictIsolationPinIpHint =>
      'اگر نشانی یا کشور تغییر کند اینترنت را متوقف می‌کند';

  @override
  String get strictIsolationStatusOffTitle => 'محافظت استاندارد';

  @override
  String get strictIsolationStatusOffHint =>
      'شبکه خانه و قوانین شما طبق معمول کار می‌کنند';

  @override
  String get protectionStatusKillSwitchTitle => 'مسدودسازی شبکه روشن است';

  @override
  String get protectionStatusKillSwitchHint =>
      'اگر VPN قطع شود اینترنت فوراً متوقف می‌شود';

  @override
  String get protectionStatusKillSwitchHoldTitle =>
      'اینترنت برای ایمنی شما متوقف شد';

  @override
  String get protectionStatusKillSwitchHoldHint =>
      'VPN قطع شد. دوباره به یک سرور متصل شوید یا محافظت را از پایین خاموش کنید';

  @override
  String get protectionSummaryNormal => 'استاندارد';

  @override
  String get protectionSummaryStrict => 'محافظت کامل';

  @override
  String get protectionSummaryIpv6Off => 'IPv6 خاموش';

  @override
  String get protectionSummaryIpv6On => 'IPv6 روشن';

  @override
  String get protectionEnvExitTitle => 'بررسی نشانی و محیط';

  @override
  String get protectionEnvDisconnectedHint =>
      'برای بررسی IP خروجی و محیط، به VPN متصل شوید';

  @override
  String get protectionEnvConnectedHint =>
      'نوع IP، منطقه زمانی و زبان دستگاه — برای بررسی لمس کنید';

  @override
  String get protectionEnvExitCheck => 'بررسی';

  @override
  String get protectionEnvIpPinned => 'IP تثبیت شد';

  @override
  String get protectionEnvIpResidential => 'IP خانگی';

  @override
  String get protectionEnvIpIsp => 'IP ارائه‌دهنده اینترنت';

  @override
  String get protectionEnvIpDatacenter => 'مرکز داده';

  @override
  String get protectionEnvIpUnknown => 'نوع IP نامشخص';

  @override
  String protectionEnvTzMatch(String offset) {
    return 'TZ $offset ✓';
  }

  @override
  String protectionEnvTzMismatch(String offset, String country) {
    return 'TZ $offset ≠ $country';
  }

  @override
  String protectionEnvLangMatch(String lang) {
    return 'زبان $lang ✓';
  }

  @override
  String protectionEnvLangMismatch(String lang, String country) {
    return 'زبان $lang ≠ $country';
  }

  @override
  String get routingBypassLanStrictHint =>
      'در «محافظت و حریم خصوصی» کنترل می‌شود';

  @override
  String get strictIsolationStatusWaitingTitle => 'محافظت کامل آماده است';

  @override
  String get strictIsolationStatusWaitingHint =>
      'به VPN متصل شوید — محافظت خودکار شروع می‌شود';

  @override
  String get strictIsolationStatusCheckingTitle => 'در حال بررسی محافظت…';

  @override
  String get strictIsolationStatusCheckingHint => 'چند ثانیه طول می‌کشد';

  @override
  String get strictIsolationStatusOkTitle => 'محافظت کامل روشن است';

  @override
  String strictIsolationStatusOkHint(String exit) {
    return 'همه ترافیک از VPN · $exit';
  }

  @override
  String get strictIsolationStatusWarnTitle => 'محافظت فعال است';

  @override
  String get strictIsolationStatusWarnDeviceHint =>
      'منطقه زمانی یا زبان گوشی با کشور سرور فرق دارد — نشتی نیست';

  @override
  String get strictIsolationStatusWarnDatacenterHint =>
      'سرور دیتاسنتر — ممکن است برخی سایت‌ها تأیید اضافی بخواهند';

  @override
  String get strictIsolationStatusUnverifiedTitle => 'محافظت کامل روشن است';

  @override
  String get strictIsolationStatusUnverifiedHint =>
      'برای بررسی آدرس خود در اینترنت لمس کنید';

  @override
  String get strictIsolationStatusMismatchTitle => 'آدرس تغییر کرد';

  @override
  String get strictIsolationStatusMismatchHint =>
      'اینترنت متوقف شد — آدرس جدید را تأیید کنید';

  @override
  String get strictIsolationStatusMismatchDisconnectedHint =>
      'تونل متوقف شد — آدرس جدید را تأیید کنید';

  @override
  String get strictIsolationVerifyNow => 'بررسی مجدد';

  @override
  String get strictIsolationMismatchTitle => 'آدرس اینترنت شما تغییر کرد';

  @override
  String get strictIsolationDismissBanner => 'بستن اطلاع';

  @override
  String strictIsolationMismatchSubtitle(String prev, String next) {
    return 'قبلاً: $prev، اکنون: $next. تا تأیید نشانی جدید، اینترنت متوقف است.';
  }

  @override
  String strictIsolationMismatchDisconnectedSubtitle(String prev, String next) {
    return 'قبلاً: $prev، اکنون: $next. آدرس تغییر کرد، بنابراین VPN متوقف شد — آدرس جدید را تأیید کنید.';
  }

  @override
  String get strictIsolationConfirmNewExit => 'تأیید خروجی جدید';

  @override
  String get cabinetStatusActive => 'فعال';

  @override
  String get cabinetStatusExpired => 'منقضی';

  @override
  String get cabinetStatusTrial => 'آزمایشی';

  @override
  String get cabinetStatusLimited => 'محدود';

  @override
  String get cabinetStatusDisabled => 'غیرفعال';

  @override
  String get cabinetMetricTraffic => 'ترافیک';

  @override
  String get cabinetMetricDevices => 'دستگاه‌ها';

  @override
  String get cabinetMetricExpires => 'معتبر تا';

  @override
  String get cabinetGroupCabinet => 'حساب و ربات';

  @override
  String get cabinetGroupSupport => 'پشتیبانی';

  @override
  String get cabinetGroupSocial => 'شبکه‌های اجتماعی';

  @override
  String get cabinetGroupDocs => 'اسناد';

  @override
  String get cabinetGroupOther => 'لینک‌ها';

  @override
  String get cabinetLinkConfirmTitle => 'سایت در مرورگر باز شود؟';

  @override
  String cabinetLinkConfirmBody(String host) {
    return '$host بیرون از Fetu باز می‌شود. اگر به آن اعتماد ندارید رمز یا اطلاعات کارت وارد نکنید.';
  }

  @override
  String get cabinetLinkConfirmIdn =>
      'هشدار: آدرس نویسه‌های غیرمعمول دارد — ممکن است سایت دیگری را تقلید کند.';

  @override
  String get cabinetLinkOpen => 'باز کردن';

  @override
  String get cabinetDevicesTitle => 'دستگاه‌ها';

  @override
  String get cabinetDevicesEmpty => 'هنوز دستگاهی نیست';

  @override
  String get cabinetDevicesManage => 'مدیریت دستگاه‌ها';

  @override
  String get cabinetDeviceCurrent => 'این دستگاه';

  @override
  String cabinetDeviceLastSeen(String date) {
    return 'آخرین بازدید: $date';
  }

  @override
  String get cabinetDeviceRename => 'تغییر نام';

  @override
  String get cabinetDeviceRenameTitle => 'نام دستگاه';

  @override
  String get cabinetDeviceRemove => 'حذف';

  @override
  String get cabinetDeviceRemoveTitle => 'دستگاه حذف شود؟';

  @override
  String cabinetDeviceRemoveBody(String name) {
    return '«$name» دسترسی VPN را از دست می‌دهد و جای طرح آزاد می‌شود.';
  }

  @override
  String get cabinetDeviceAdd => 'افزودن دستگاه';

  @override
  String get cabinetDeviceAddHint =>
      'برای تلویزیون یا دستگاه دیگر کلید جداگانه می‌سازد.';

  @override
  String get cabinetDeviceIssued => 'کلید ساخته شد';

  @override
  String get cabinetDeviceIssuedHint =>
      'این لینک اشتراک را روی دستگاه جدید باز کنید و به اشتراک نگذارید.';

  @override
  String get cabinetDeviceCopyLink => 'کپی لینک';

  @override
  String get cabinetErrUnavailable =>
      'سرویس در دسترس نیست. اتصال را بررسی و دوباره تلاش کنید.';

  @override
  String get cabinetErrNotAllowed => 'ارائه‌دهنده این عمل را مجاز نکرد.';

  @override
  String get cabinetErrNotFound => 'دستگاه یافت نشد — فهرست را بازآوری کنید.';

  @override
  String get cabinetErrRateLimited => 'درخواست‌های زیاد. یک دقیقه صبر کنید.';

  @override
  String get cabinetErrNoSlot =>
      'همه جای‌های طرح پر شده‌اند. یک دستگاه بی‌استفاده را حذف کنید.';

  @override
  String get cabinetErrInvalid => 'ارائه‌دهنده پاسخ غیرمنتظره‌ای داد.';

  @override
  String get cabinetDevicePickReplace =>
      'همه جای‌های طرح پر شده‌اند. دستگاهی را که جای آن گرفته می‌شود انتخاب کنید';

  @override
  String get cabinetDeviceReplace => 'جایگزینی';

  @override
  String cabinetTrafficLeft(String amount) {
    return '$amount باقی‌مانده';
  }

  @override
  String get cabinetQuotaExhausted => 'به سقف رسید';

  @override
  String cabinetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days روز باقی',
      one: '$days روز باقی',
    );
    return '$_temp0';
  }

  @override
  String get cabinetExpiresToday => 'امروز منقضی می‌شود';

  @override
  String get cabinetExpiredNote => 'منقضی';

  @override
  String get routingStrictActiveTitle => 'محافظت سخت‌گیرانه فعال است';

  @override
  String get routingStrictActiveBody =>
      'همه ترافیک فقط از VPN می‌رود. قوانین عبور مستقیم محلی متوقف شده‌اند — فقط مسدودسازی تبلیغات فعال است.';

  @override
  String get routingSectionProviders => 'قوانین سرویس';

  @override
  String get routingProviderAutoTitle => 'خودکار (VPN فعال)';

  @override
  String routingProviderAutoDescActive(String name) {
    return 'قوانین فعال: $name';
  }

  @override
  String get routingProviderAutoDescEmpty =>
      'از قوانین سرویس VPN متصل شما استفاده می‌کند';

  @override
  String get routingProviderBadgeActive => 'فعال';

  @override
  String get routingProviderBadgePinned => 'تثبیت‌شده';

  @override
  String get routingProviderPinAction => 'استفاده';

  @override
  String routingProviderDetailsLabel(int count) {
    return 'شامل ($count)';
  }

  @override
  String get routingProviderNoRulesDesc =>
      'این سرویس فهرست اختصاصی ندارد — پایگاه‌های جغرافیایی Fetu فعال هستند';

  @override
  String get routingPackDownloadAction => 'دانلود';

  @override
  String get routingPackRefreshAction => 'بازآوری';

  @override
  String get routingPackDeleteAction => 'حذف';

  @override
  String get routingPackActionsTooltip => 'عملیات';

  @override
  String get routingProviderSummaryReady => 'فهرست آماده و فعال است';

  @override
  String get routingProviderSummaryInline => 'قوانین سرویس فعال است';

  @override
  String get routingProviderSummaryPending => 'هنگام اتصال VPN بارگذاری می‌شود';

  @override
  String get routingProviderSummaryLkg => 'فهرست ذخیره‌شده استفاده می‌شود';

  @override
  String get routingProviderSummaryFailed => 'هنگام اتصال VPN بارگذاری می‌شود';

  @override
  String get routingProviderSummaryDisabled => 'فهرست سرویس غیرفعال است';

  @override
  String get routingProviderRemoveTooltip => 'حذف فهرست';

  @override
  String get routingSectionGeoBases => 'فهرست‌های آماده · GitHub';

  @override
  String get routingGeoNeedVpnNote => 'برای دانلود این فهرست به VPN متصل شوید';

  @override
  String routingGeoSummaryReady(int ready, int total) {
    return 'دانلود از GitHub: $ready از $total';
  }

  @override
  String get routingGeoSummaryNeedDownload =>
      'پس از اتصال VPN خودکار دانلود می‌شود';

  @override
  String get routingGeoSummaryFailed =>
      'برای دانلود این فهرست‌ها به VPN متصل شوید';

  @override
  String get routingGeoStatusReady => 'دانلودشده';

  @override
  String get routingGeoStatusLkg => 'از حافظه';

  @override
  String get routingRegionSelectHint =>
      'کشور خود را انتخاب کنید تا سایت‌ها و بانک‌های محلی مستقیم بروند';

  @override
  String get routingPackRknTitle => 'منابع غیرقابل‌دسترسی مستقیم — از VPN';

  @override
  String get routingPackRknDesc =>
      'GitHub · RunetFreedom (دامنه‌ها و IPهای مسدود)';

  @override
  String get routingSectionBaseProtection => 'محافظت پایه و شبکه';

  @override
  String get routingSectionCustomLists => 'فهرست‌های سفارشی (.srs)';

  @override
  String get routingCustomAddBtn => 'افزودن لینک .srs';

  @override
  String get routingCustomSheetTitle => 'فهرست قوانین سفارشی (.srs)';

  @override
  String get routingCustomSheetHint =>
      'یک لینک HTTPS به فهرست .srs جای‌گذاری کنید (مثلاً از GitHub یا ارائه‌دهنده).';

  @override
  String get routingCustomUrlLabel => 'لینک https://.../*.srs';

  @override
  String get routingCustomNameLabel => 'نام (اختیاری)';

  @override
  String get routingCustomNameHint => 'مثلاً: بازی‌ها یا اخبار';

  @override
  String get routingCustomActionLabel =>
      'سایت‌های این فهرست چگونه مسیریابی شوند؟';

  @override
  String get routingCustomActionHint =>
      'فایل .srs فقط آدرس دارد، پس نحوه برخورد را انتخاب کنید:';

  @override
  String get routingCustomActionProxyDesc =>
      'برای سایت‌های مسدود، برنامه‌های اجتماعی و سرویس‌ها';

  @override
  String get routingCustomActionDirectDesc =>
      'برای بانک‌ها، وب‌سایت‌های محلی و دسترسی مستقیم سریع';

  @override
  String get routingCustomActionBlockDesc =>
      'برای فهرست‌های مسدودسازی تبلیغات، بنر و ردیاب';

  @override
  String get routingCustomStatusPending => 'در VPN بارگذاری می‌شود';

  @override
  String get routingCustomSubmitBtn => 'دانلود و افزودن';

  @override
  String get routingCustomPasteBtn => 'جای‌گذاری و افزودن';

  @override
  String get routingCustomErrEmpty => 'یک لینک HTTPS به فایل .srs وارد کنید';

  @override
  String get routingCustomErrHttps => 'فقط لینک‌های امن https:// مجاز هستند';

  @override
  String get routingCustomErrDuplicate => 'این لینک از قبل اضافه شده';

  @override
  String get routingCustomErrLimit => 'به سقف فهرست‌های سفارشی رسیدید';

  @override
  String routingCustomSizeKb(int kb) {
    return '$kb KB';
  }

  @override
  String get routingCustomRefreshTooltip => 'بازآوری فایل';

  @override
  String get routingCustomDeleteTooltip => 'حذف فهرست';

  @override
  String get routingRuleAlreadyViaVpn => 'از قبل از VPN';

  @override
  String get routingRuleAlreadyDirect => 'از قبل مستقیم';

  @override
  String get routingAppsConfiguredSection => 'پیکربندی‌شده';

  @override
  String get routingAppsCatalogSection => 'همه برنامه‌ها';

  @override
  String get routingAppsSystemSection => 'اجزای سیستم';

  @override
  String get routingAppsSystemEmpty => 'هیچ برنامه شبکه پنهان سیستمی یافت نشد';

  @override
  String get routingAppActionDefaultHint => 'از حالت انتخاب‌شده پیروی می‌کند';

  @override
  String get routingAppActionDirectHint => 'همیشه مستقیم، بدون VPN';

  @override
  String get routingAppActionProxyHint => 'همیشه از VPN (حتی محلی)';

  @override
  String get routingAppActionBlockHint => 'مسدود کردن دسترسی به اینترنت';

  @override
  String get routingAppActionServerHint =>
      'همیشه از طریق سرور انتخاب‌شده، جدا از VPN اصلی';

  @override
  String get routingRuleUnavailableExit => 'سرور در دسترس نیست';

  @override
  String get desktopAppsHintExcept =>
      'یک برنامه انتخاب کنید — سرویس‌ها و هر پردازش پوشه آن از این قانون پیروی می‌کنند.';

  @override
  String get desktopAppsHintOnly =>
      'برنامه‌هایی که باید از VPN بروند را علامت بزنید. بقیه مستقیم می‌مانند.';

  @override
  String get desktopAppsSearchHint => 'جستجوی برنامه‌ها…';

  @override
  String get desktopAppsShowRunning => 'در حال اجرا';

  @override
  String get desktopAppsLoading => 'در حال جستجوی برنامه‌ها…';

  @override
  String get desktopAppsEmpty => 'چیزی یافت نشد';

  @override
  String get desktopAppsEmptyRunning =>
      'اکنون برنامه در حال اجرایی با دسترسی شبکه نیست';

  @override
  String get desktopAppsCatalogSection => 'برنامه‌ها';

  @override
  String get desktopAppsRunningSection => 'در حال اجرا';

  @override
  String desktopAppsProcessCount(int count) {
    return 'پردازش‌ها: $count';
  }

  @override
  String desktopAppsMoreProcesses(int count) {
    return '+$count بیشتر';
  }

  @override
  String get desktopAppsRuleCovers => 'شامل قانون';

  @override
  String get desktopAppsIncludeFolder => 'همه پردازش‌های پوشه برنامه';

  @override
  String get desktopAppsIncludeFolderHint =>
      'سرویس‌ها، به‌روزرسانی‌ها و بازی‌های پوشه برنامه';

  @override
  String get desktopAppsRunningSubtitle => 'در حال اجرا';

  @override
  String get steamDirectPresetTitle => 'Steam و بازی‌ها به‌صورت مستقیم';

  @override
  String get steamDirectPresetSubtitleApplyGames =>
      'کلاینت Steam، دانلود به‌روزرسانی‌ها و بازی‌های پوشه‌های Steam بدون VPN می‌روند.';

  @override
  String get steamDirectPresetSubtitleApplyClientOnly =>
      'Steam و سرویس‌هایش بدون VPN می‌روند. پوشه بازی‌ها پیدا نشد — می‌توانید آن را در قانون Steam پایین‌تر اضافه کنید.';

  @override
  String get steamDirectPresetSubtitleActiveGames =>
      'کلاینت Steam، به‌روزرسانی‌ها و بازی‌های پوشه‌های Steam بدون VPN هستند.';

  @override
  String get steamDirectPresetSubtitleActiveClientOnly =>
      'کلاینت Steam بدون VPN است. پوشه‌های بازی در این قانون نیستند.';

  @override
  String get routingSitesCatalogSection => 'سایت‌های محبوب';

  @override
  String get routingSitesCustomSection => 'سایت جدید';

  @override
  String routingSitesCatalogFooter(int count) {
    return 'بیش از $count سایت دیگر در جستجو — نام، دامنه یا نام مستعار را تایپ کنید';
  }

  @override
  String routingSiteGroupSub(String domain, int count) {
    return '$domain · $count دامنه';
  }

  @override
  String get routingSiteActionDefaultHint => 'پیروی از قوانین حالت (حذف قانون)';

  @override
  String get routingSiteNoCatalogMatch =>
      'در کاتالوگ یافت نشد — دامنه کامل را تایپ کنید (مثلاً site.org)';

  @override
  String get realDelaySuccess => 'اتصال برقرار است';

  @override
  String get telemetryDetailsShow => 'همهٔ پارامترها';

  @override
  String get telemetryDetailsHide => 'بستن';

  @override
  String get diagnosticsReportShow => 'نمایش متن گزارش';

  @override
  String get diagnosticsReportHide => 'پنهان کردن متن گزارش';

  @override
  String diagnosticsLogShowAll(int count) {
    return 'نمایش همه ($count)';
  }

  @override
  String get diagnosticsLogCollapse => 'بستن گزارش رویدادها';

  @override
  String get diagnosticsLevelInfo => 'اطلاع';

  @override
  String get diagnosticsLevelWarn => 'هشدار';

  @override
  String get diagnosticsLevelError => 'خطا';

  @override
  String get diagnosticsLevelFatal => 'بحرانی';

  @override
  String get diagnosticsSourceStartup => 'راه‌اندازی';

  @override
  String get diagnosticsSourceCore => 'هسته';

  @override
  String get diagnosticsSourceTunnel => 'تونل';

  @override
  String get diagnosticsSourceFailover => 'کانال‌های پشتیبان';

  @override
  String get diagnosticsSourceFlutter => 'رابط کاربری';

  @override
  String get diagnosticsSourcePlatform => 'پلتفرم';

  @override
  String get diagnosticsSourceZone => 'خطاهای برنامه';

  @override
  String get diagnosticsSourceStrictIsolation => 'محافظت کامل';

  @override
  String get diagnosticsSourceAutoConnect => 'اتصال خودکار';

  @override
  String get diagnosticsEventInitFailed => 'یک مؤلفه راه‌اندازی نشد';

  @override
  String get diagnosticsEventBootstrapFailed => 'برنامه راه‌اندازی نشد';

  @override
  String get diagnosticsEventTunnelConnected => 'تونل متصل شد';

  @override
  String get diagnosticsEventTunnelDisconnected => 'تونل قطع شد';

  @override
  String get diagnosticsEventTunnelError => 'خطای تونل';

  @override
  String get diagnosticsEventTunnel => 'رویداد تونل';

  @override
  String get diagnosticsEventChannelsExhausted =>
      'همهٔ کانال‌ها در دسترس نیستند';

  @override
  String get diagnosticsEventChannelSwitched => 'به کانال پشتیبان منتقل شد';

  @override
  String get diagnosticsEventExitPinned => 'نشانی خروج ثابت شد';

  @override
  String get diagnosticsEventExitConfirmed => 'نشانی خروج تأیید شد';

  @override
  String get diagnosticsEventExitChanged => 'نشانی خروج تغییر کرد';

  @override
  String get diagnosticsEventAutoConnectStarted => 'اتصال خودکار آغاز شد';

  @override
  String get diagnosticsEventAutoConnectSkipped => 'اتصال خودکار رد شد';

  @override
  String get diagnosticsEventCoreEvent => 'رویداد هسته';

  @override
  String get diagnosticsEventCoreWarning => 'هشدار هسته';

  @override
  String get diagnosticsEventCoreError => 'خطای هسته';

  @override
  String get diagnosticsEventCoreFatal => 'خطای بحرانی هسته';

  @override
  String get diagnosticsEventFrameworkError => 'خطای رابط کاربری';

  @override
  String get diagnosticsEventPlatformError => 'خطای پلتفرم';

  @override
  String get diagnosticsEventUnhandledError => 'خطای رسیدگی‌نشده';

  @override
  String get aboutTechnicalTitle => 'جزئیات فنی';

  @override
  String get aboutTechnicalSubtitle => 'هسته و پروتکل‌های پشتیبانی‌شده';

  @override
  String get insecureTlsBannerTitle => 'اعتبارسنجی گواهی TLS تضعیف شده است';

  @override
  String get insecureTlsBannerSubtitle =>
      'برای سرور انتخاب‌شده بررسی گواهی غیرفعال است. ترافیک ممکن است شنود شود.';

  @override
  String get serverInsecureTlsTooltip => 'بررسی گواهی TLS غیرفعال است';

  @override
  String get sensitiveContentUnavailable =>
      'محافظت از صفحه در دسترس نیست. محتوا برای حفظ حریم خصوصی پنهان شده است.';

  @override
  String get sensitiveContentRetry => 'تلاش مجدد';

  @override
  String get sensitiveContentCopyFailed =>
      'کپی امن انجام نشد — چیزی به کلیپ‌بورد اضافه نشد.';

  @override
  String get statusRestricted => 'محدودشده';

  @override
  String get homeErrorMore => 'بیشتر';

  @override
  String get homeErrorSheetTitle => 'کارهایی که می‌توانید انجام دهید';

  @override
  String get homeErrorActionFixTitle => 'رفع خودکار مشکل';

  @override
  String get homeErrorActionFixSubtitle =>
      'شبکه را بررسی می‌کند و پروتکل و DNS دیگری را می‌آزماید';

  @override
  String get homeErrorActionRetryTitle => 'تلاش دوباره';

  @override
  String get homeErrorActionRetrySubtitle => 'دوباره به همان سرور متصل شود';

  @override
  String get homeErrorActionCheckServersTitle => 'بررسی همه سرورها';

  @override
  String get homeErrorActionCheckServersSubtitle =>
      'سرورهای در دسترس را با نقطه سبز مشخص می‌کند';

  @override
  String get homeErrorActionDismissTitle => 'متوجه شدم، بستن';

  @override
  String get homeErrorActionDismissSubtitle => 'پنهان کردن این پیام';

  @override
  String get homeErrorActionUnlockKillSwitch => 'باز کردن شبکه';

  @override
  String get subStillLoading =>
      'برنامه هنوز در حال بارگذاری اطلاعات ذخیره شده است. لحظه‌ای بعد دوباره امتحان کنید.';

  @override
  String get settingsCheckServersOnRefreshTitle => 'بررسی سرورها';

  @override
  String get settingsCheckServersOnRefreshSubtitle =>
      'نمایش سرورهای فعال پس از به‌روزرسانی';

  @override
  String get homeTourStepServer =>
      'برای روشن کردن VPN روی هر سروری بزنید. برای خاموش کردن دوباره روی آن بزنید.';

  @override
  String get homeTourStepProtocol =>
      'اگر سروری چند پروتکل داشته باشد، از اینجا می‌توانید دستی انتخاب کنید.';

  @override
  String get homeTourStepRefreshTouch =>
      'فهرست را پایین بکشید تا اشتراک تازه شود و فوراً بررسی کنیم کدام سرورها در دسترس‌اند.';

  @override
  String get homeTourStepRefreshDesktop =>
      'کلید F5 (یا Ctrl+R) را بزنید تا فهرست تازه شود و فوراً بررسی کنیم کدام سرورها در دسترس‌اند.';

  @override
  String get homeTourNext => 'بعدی';

  @override
  String get homeTourDone => 'متوجه شدم';

  @override
  String homeTourStepCounter(int current, int total) {
    return '$current از $total';
  }

  @override
  String get actionClose => 'بستن';

  @override
  String get actionDone => 'انجام شد';

  @override
  String get subShareAction => 'اشتراک‌گذاری';

  @override
  String get subShareSheetTitle => 'اشتراک‌گذاری اشتراک‌ها';

  @override
  String get subShareSheetHint =>
      'سرویس‌ها را انتخاب کنید و روش ارسال را برگزینید.';

  @override
  String get subShareSelectAll => 'همه';

  @override
  String get subShareClearSelection => 'پاک کردن';

  @override
  String get subSharePickAtLeastOne => 'حداقل یک سرویس را انتخاب کنید.';

  @override
  String get subShareDeviceTv => 'تلویزیون';

  @override
  String get subShareDeviceDesktop => 'رایانه';

  @override
  String get subShareDeviceTablet => 'تبلت';

  @override
  String get subShareDevicePhone => 'گوشی';

  @override
  String get subShareSendTitleDesktop => 'ارسال به رایانه';

  @override
  String get subShareSendTitleTablet => 'ارسال به تبلت';

  @override
  String get subShareSendTitlePhone => 'ارسال به گوشی';

  @override
  String get subShareManualLink => 'چسباندن دستی لینک';

  @override
  String get subShareBackToList => 'انتخاب از فهرست';

  @override
  String subShareFromDevice(String device) {
    return 'از «$device»';
  }

  @override
  String subShareConnectedTo(String device) {
    return 'متصل: $device';
  }

  @override
  String subShareFreeSlots(int count) {
    return 'جای خالی: $count';
  }

  @override
  String get subShareLimitHint => 'برخی اشتراک‌ها جا نمی‌شوند (سقف ۹ سرویس).';

  @override
  String get subShareWillUpdateBadge => 'به‌روزرسانی می‌شود';

  @override
  String get subShareNewKeyBadge => 'کلید جداگانه';

  @override
  String get subShareSharedLinkBadge => 'لینک مشترک';

  @override
  String subShareNearbyFound(String device) {
    return 'نزدیک: $device';
  }

  @override
  String get subShareNearbySendAction => 'برای ارسال اشتراک‌ها ضربه بزنید';

  @override
  String get subShareNearbyReceiveAction => 'برای دریافت اشتراک‌ها ضربه بزنید';

  @override
  String get subShareScanReceiverButton => 'اسکن QR گیرنده';

  @override
  String get subShareShowQrButton => 'نمایش QR اشتراک‌گذاری';

  @override
  String get subShareNotReceiverQr =>
      'این کد QR دریافت نیست. روی دستگاه دیگر «دریافت از گوشی» را باز کنید.';

  @override
  String get subSharePullTitle => 'اشتراک‌گذاری اشتراک‌ها';

  @override
  String subSharePullCount(int count) {
    return 'انتخاب‌شده: $count';
  }

  @override
  String get subSharePullHint => 'این کد را با دستگاه دیگری اسکن کنید.';

  @override
  String get subShareVisibleNearby => 'در شبکه Wi-Fi خانه نیز قابل مشاهده است';

  @override
  String get subShareWindowsFirewallHint =>
      'اگر متصل نشد، به Fetu در فایروال ویندوز اجازه دهید.';

  @override
  String get subShareSwitchToReceive => 'دوربین ندارید؟ نمایش QR';

  @override
  String get subShareSwitchToScan => 'اسکن با دوربین';

  @override
  String get subSharePickOnSenderHint =>
      'سرویس‌ها را روی دستگاه دیگر انتخاب و ارسال کنید.';

  @override
  String get subShareSendingTitle => 'در حال ارسال اشتراک‌ها…';

  @override
  String get subShareReceivingTitle => 'در حال دریافت اشتراک‌ها…';

  @override
  String get subShareDoneTitle => 'انجام شد';

  @override
  String get subShareStatusWaiting => 'در انتظار';

  @override
  String get subShareStatusLoading => 'در حال بارگذاری…';

  @override
  String get subShareStatusAdded => 'اضافه شد';

  @override
  String get subShareStatusUpdated => 'به‌روز شد';

  @override
  String get subShareStatusLimit => 'جا نیست';

  @override
  String get subShareStatusFailed => 'خطا';

  @override
  String get subShareSasTitle => 'تأیید کد';

  @override
  String get subShareSasHintSender =>
      'اگر همان ۴ رقم روی صفحه دیگر است، تأیید کنید.';

  @override
  String subShareSasHintReceiver(String device) {
    return '«$device» می‌خواهد متصل شود. کد را بررسی کنید.';
  }

  @override
  String get subShareSasConfirm => 'کد یکسان است';

  @override
  String get subShareSasApprove => 'اجازه دادن';

  @override
  String get subShareSasDeclined => 'اتصال در دستگاه دیگر رد شد.';

  @override
  String get subShareDiagOffline =>
      'اتصال Wi-Fi یا کابل برقرار نیست. به شبکه خانگی متصل شوید.';

  @override
  String get subShareDiagCellular =>
      'گوشی روی اینترنت همراه است. برای ارسال، Wi-Fi را روشن کنید.';

  @override
  String get subShareDiagIsolated =>
      'شبکه ارتباط بین دستگاه‌ها را می‌بندد. یکسان بودن Wi-Fi و فایروال را بررسی کنید یا فایل .fetu بفرستید.';

  @override
  String get subBundleExportTitle => 'فایل رمزگذاری‌شده .fetu';

  @override
  String subBundleExportHint(int count) {
    return '$count اشتراک رمزگذاری می‌شود. فایل و کد را جدا بفرستید.';
  }

  @override
  String get subBundleCodeLabel => 'کد محافظت';

  @override
  String get subBundleRegenerateCode => 'کد جدید';

  @override
  String get subBundleCodeCopied => 'کد کپی شد';

  @override
  String get subBundleCodeTip => 'بدون این کد فایل باز نمی‌شود.';

  @override
  String get subBundleCodeTooShort => 'حداقل ۸ نویسه.';

  @override
  String get subBundleSaveButton => 'ذخیره به‌صورت فایل .fetu';

  @override
  String get subBundleSaved => 'فایل .fetu آماده است';

  @override
  String get subBundleCreateFailed => 'ایجاد فایل .fetu ناموفق بود.';

  @override
  String get subBundleUnlockTitle => 'فایل محافظت‌شده .fetu';

  @override
  String get subBundleUnlockHint =>
      'برای باز کردن اشتراک‌ها کد محافظت را وارد کنید.';

  @override
  String get subBundleUnlockButton => 'باز کردن';

  @override
  String get subBundleWrongCode => 'کد نادرست یا فایل خراب است.';

  @override
  String subMultiFoundTitle(int count) {
    return 'اشتراک یافت‌شده: $count';
  }

  @override
  String subMultiImportButton(int count) {
    return 'افزودن ($count)';
  }

  @override
  String get subErrorLimitReached =>
      'سقف پر شده است (9 ارائه‌دهنده). یکی را حذف کنید.';

  @override
  String get subShareDiagVpn =>
      'VPN روشن است و ممکن است انتقال Wi-Fi محلی را مسدود کند. آن را موقتاً خاموش کنید یا فایل .fetu بفرستید.';

  @override
  String get subShareInterrupted =>
      'اتصال قطع شد. دوباره تلاش کنید یا فایل .fetu بفرستید.';

  @override
  String get subShareSasTimeout => 'زمان تأیید تمام شد یا اتصال قطع شد.';

  @override
  String get subShareStatusCancelled => 'لغو شد';

  @override
  String get subShareExpiredBadge => 'منقضی';

  @override
  String get subShareSendToDeviceButton => 'ارسال';

  @override
  String get subShareRetry => 'تلاش مجدد';

  @override
  String get subShareReceiveMore => 'دریافت بیشتر';

  @override
  String get subShareConfirmBatchTitle => 'افزودن اشتراک‌ها؟';

  @override
  String subShareConfirmBatchBody(String device, int count) {
    return '$count اشتراک از «$device» دریافت شد.';
  }

  @override
  String subShareConfirmPublicHost(String address) {
    return 'نشانی خارج از شبکه خانگی است: $address. ادامه می‌دهید؟';
  }

  @override
  String get subShareLookalikeShort => 'دامنه مشابه مشکوک';

  @override
  String get subBundleSavedUnconfirmed =>
      'به اشتراک‌گذاری فرستاده شد. کد را جدا بفرستید.';

  @override
  String subBundleCodeReminder(String code) {
    return 'کد فایل: $code';
  }

  @override
  String get subBundleCustomPassHint =>
      'همین کد را نگه دارید یا گذرواژه خودتان را وارد کنید (8+ کاراکتر).';

  @override
  String get subBundleShowCode => 'نمایش کد';

  @override
  String get subBundleHideCode => 'پنهان کردن کد';

  @override
  String get subBundleFileTooLarge =>
      'فایل بیش از حد بزرگ است (حداکثر 256 کیلوبایت).';

  @override
  String subMultiImportSummary(int added, int failed) {
    return 'افزوده‌شده: $added، خطا: $failed';
  }

  @override
  String get subBundleUseCustomMode => 'گذرواژه دلخواه (حساس به حروف)';

  @override
  String get templateGroupSemantics => 'الگوی محافظت';

  @override
  String get templateSmartShort => 'محلی مستقیم';

  @override
  String get templateMaxShort => 'حداکثر';

  @override
  String get templateListShort => 'فهرست من';

  @override
  String get templateSmartTitle => 'محلی مستقیم';

  @override
  String get templateSmartDescActive =>
      'بانک‌ها و سایت‌های محلی مستقیم، بقیه از طریق VPN.';

  @override
  String get templateSmartDescPending =>
      'هنگام اتصال اعمال می‌شود: بانک‌ها و سایت‌های محلی مستقیم و بقیه از طریق VPN.';

  @override
  String get templateMaxTitle => 'محافظت کامل';

  @override
  String get templateMaxDescActive =>
      'همه ترافیک فقط از طریق VPN عبور می‌کند، بدون استثنا و نشت.';

  @override
  String get templateMaxDescPending =>
      'هنگام اتصال اعمال می‌شود: همه ترافیک فقط از طریق VPN، بدون استثنا.';

  @override
  String get templateListTitle => 'فهرست من';

  @override
  String get templateListDescActive =>
      'فقط سایت‌ها و برنامه‌های انتخاب‌شده شما از طریق VPN می‌روند.';

  @override
  String get templateListDescPending =>
      'هنگام اتصال اعمال می‌شود: فقط سایت‌ها و برنامه‌های انتخاب‌شده از طریق VPN می‌روند.';

  @override
  String get templateListEmptyHint =>
      'فهرست هنوز خالی است — از تنظیمات مسیریابی سایت یا برنامه اضافه کنید، وگرنه چیزی از VPN عبور نمی‌کند.';

  @override
  String get templatePartialHint =>
      'تغییر برخی تنظیمات انجام نشد. محافظت و مسیریابی را بررسی کنید.';

  @override
  String get statusPaused => 'متوقف موقت';

  @override
  String get templateSmartNoticeActive => 'بانک و سایت محلی بدون VPN';

  @override
  String get templateSmartNoticePending => 'سایت‌های محلی مستقیم می‌روند';

  @override
  String get templateMaxNoticeActive => 'همه ترافیک از VPN';

  @override
  String get templateMaxNoticePending => 'همه‌چیز از VPN عبور می‌کند';

  @override
  String get templateListNoticeActive => 'فقط فهرست از VPN';

  @override
  String get templateListNoticePending => 'فقط فهرست شما از VPN می‌رود';

  @override
  String get pauseActionContinue => 'ادامه';

  @override
  String get pauseActionOpenNetwork => 'باز کردن شبکه';

  @override
  String get pauseActionDismiss => 'بستن';

  @override
  String get pauseActionReconnect => 'اتصال مجدد';

  @override
  String get pauseMismatchActive => 'نشانی تغییر کرد — اینترنت متوقف است.';

  @override
  String get pauseMismatchDisconnected =>
      'نشانی تغییر کرد — نشانی جدید را تأیید کنید.';

  @override
  String get protectionShieldKillSwitchMaxHint => 'با حالت «حداکثر» فعال است';

  @override
  String get protectionPrivacyDetailsTitle => 'جزئیات بررسی';

  @override
  String protectionShieldModeSubtitle(String mode) {
    return 'حالت: $mode';
  }

  @override
  String get protectionSummaryCustom => 'محافظت بیشتر فعال';

  @override
  String get subActionRefreshHint => 'دریافت فهرست تازه سرورها';

  @override
  String get serverHealthCheckHint => 'نمایش سرورهایی که پاسخ می‌دهند';

  @override
  String get subShareActionHint => 'ارسال اشتراک به دستگاه دیگر';

  @override
  String get subTooltipCabinetHint => 'طرح، ترافیک و دستگاه‌ها';

  @override
  String get subActionRemoveHint => 'حذف این سرویس‌دهنده از دستگاه';

  @override
  String get settingsUpdateActionCheck => 'بررسی';

  @override
  String get settingsUpdateActionRetry => 'تلاش مجدد';

  @override
  String get settingsUpdateDownloadShort => 'دانلود';

  @override
  String get settingsUpdateTapToDownload => 'برای دانلود ضربه بزنید';

  @override
  String updateBannerTitle(String version) {
    return 'نسخه $version منتشر شد';
  }

  @override
  String get updateBannerSubtitle => 'به‌روزرسانی جدید برنامه موجود است';

  @override
  String get updateBannerSubtitleVerified =>
      'امضا تأیید شد · آماده به‌روزرسانی';

  @override
  String get updateBannerAction => 'به‌روزرسانی';

  @override
  String get updateBannerDismiss => 'بستن اعلان به‌روزرسانی';

  @override
  String get updateSheetTitle => 'به‌روزرسانی موجود است';

  @override
  String get updateSheetBody =>
      'صفحه رسمی انتشار باز می‌شود — تنظیمات و اشتراک‌های شما حفظ می‌شوند.';

  @override
  String get updateSheetVerifiedBadge => 'امضای فراداده انتشار تأیید شد';

  @override
  String get updateSheetFallbackNote =>
      'فایل مناسب دستگاه خود را از صفحه انتشار GitHub دانلود کنید.';

  @override
  String get updateSheetLater => 'بعداً';

  @override
  String get settingsSignatureCopyTooltip => 'کپی اثر انگشت';

  @override
  String get settingsSignatureCopied => 'اثر انگشت کپی شد';

  @override
  String get cabinetSettingsTitle => 'تنظیمات دستگاه';

  @override
  String get cabinetSettingsManagedNote =>
      'حفاظت DNS و فهرست‌های این کلید را مدیر تعیین می‌کند.';

  @override
  String get cabinetSettingsUnavailableNote =>
      'سرور هنوز فهرست فیلترها را بارگیری نکرده است — مدیریت فیلترها در دسترس نیست.';

  @override
  String get cabinetSettingsProtectionSection => 'حفاظت DNS و تبلیغات';

  @override
  String get cabinetSettingsListsTitle => 'فهرست‌های فیلتر';

  @override
  String get cabinetSettingsAllowTitle => 'مسدود نکن (استثناها)';

  @override
  String get cabinetSettingsBlockTitle => 'مسدودسازی اضافی';

  @override
  String get cabinetSettingsSaved =>
      'ذخیره شد. تغییرات بدون اتصال مجدد VPN در چند ثانیه اعمال می‌شوند.';

  @override
  String get cabinetSettingsTrafficTitle => 'حالت مسیریابی';

  @override
  String get cabinetSettingsTrafficSmart => 'هوشمند';

  @override
  String get cabinetSettingsTrafficFull => 'کامل';

  @override
  String get cabinetSettingsStrictDnsTitle => 'DNS سخت‌گیرانه';

  @override
  String get cabinetSettingsStrictDnsHint =>
      'تمام ترافیک DNS فقط از VPN عبور می‌کند';

  @override
  String get cabinetSettingsDomainHint => 'example.com';

  @override
  String get cabinetSettingsAddDomain => 'افزودن دامنه';

  @override
  String get cabinetSettingsDomainInvalid =>
      'نام دامنه را وارد کنید، مثلاً example.com';

  @override
  String get cabinetSettingsDomainLimit => 'به حد دامنه‌های استثنا رسیدید';

  @override
  String get cabinetErrManaged =>
      'تنظیمات حفاظت این کلید را مدیر کنترل می‌کند.';

  @override
  String get cabinetErrListNotAllowed =>
      'این فهرست طبق قواعد ارائه‌دهنده مجاز نیست.';

  @override
  String get cabinetDeviceSettings => 'تنظیمات دستگاه';
}
