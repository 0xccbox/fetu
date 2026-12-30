// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get statusDisconnected => 'غير متصل';

  @override
  String get statusConnecting => 'جارٍ الاتصال';

  @override
  String get statusConnected => 'متصل';

  @override
  String get statusDisconnecting => 'جارٍ قطع الاتصال';

  @override
  String get statusError => 'خطأ';

  @override
  String get actionCancel => 'إلغاء';

  @override
  String get actionSave => 'حفظ';

  @override
  String get actionApply => 'تطبيق';

  @override
  String get actionRefresh => 'تحديث';

  @override
  String get notificationStatusConnected => 'VPN قيد التشغيل';

  @override
  String get notificationStatusConnecting => 'جارٍ الاتصال…';

  @override
  String get notificationStop => 'إيقاف';

  @override
  String get notificationSpeedUnit => 'Mbps';

  @override
  String get notificationByteUnits => 'B,KB,MB,GB';

  @override
  String get settingsQuickTileManualHint =>
      'افتح الإعدادات السريعة، اضغط تعديل واسحب بلاطة Fetu إلى الداخل';

  @override
  String get settingsQuickTileAdd => 'إضافة';

  @override
  String get notificationQualityDegraded => 'غير مستقر';

  @override
  String get settingsNotificationsSubtitle => 'بطاقة إشعار مع السرعة وزر إيقاف';

  @override
  String get settingsQuickTileSubtitle => 'تشغيل VPN من الإعدادات السريعة';

  @override
  String get settingsNotificationsOn => 'تشغيل';

  @override
  String get settingsQuickTileAdded => 'تمت إضافة البلاطة';

  @override
  String get settingsQuickTileDone => 'تمت الإضافة';

  @override
  String get settingsQuickTileAlreadyAdded =>
      'البلاطة موجودة بالفعل في الإعدادات السريعة';

  @override
  String get settingsNotificationsEnable => 'تشغيل';

  @override
  String get settingsQuickTileTitle => 'بلاطة الإعدادات السريعة';

  @override
  String get settingsNotificationsTitle => 'الإشعارات';

  @override
  String get settingsSectionNotificationsAndQuickAccess =>
      'الإشعارات والوصول السريع';

  @override
  String get settingsSectionBackground => 'العمل في الخلفية';

  @override
  String get settingsBatteryProtectionTitle => 'موفر البطارية';

  @override
  String get settingsBatteryProtectionOnSubtitle => 'عمل غير مقيد في الخلفية';

  @override
  String get settingsBatteryProtectionOffSubtitle => 'منع النظام من إغلاق VPN';

  @override
  String get settingsBatteryProtectionOn => 'محمي';

  @override
  String get settingsBatteryProtectionEnable => 'تشغيل';

  @override
  String get settingsBatteryProtectionActiveInfo => 'حماية البطارية';

  @override
  String get settingsBatteryProtectionActiveValue => 'نشط';

  @override
  String get settingsBatteryProtectionOpenSystem => 'إعدادات البطارية';

  @override
  String get settingsAutostartTitle => 'التشغيل التلقائي';

  @override
  String get settingsAutostartSubtitle => 'السماح بالبدء في الخلفية';

  @override
  String get settingsAutostartConfigure => 'تهيئة';

  @override
  String get notificationPingUnit => 'ms';

  @override
  String get notificationQualityBad => 'لا يوجد اتصال';

  @override
  String get homeTooltipSubscription => 'الاشتراك';

  @override
  String get homeTooltipAnnouncement => 'إعلان';

  @override
  String get homeTooltipSplitTunnel => 'تقسيم النفق';

  @override
  String get homeTooltipSettings => 'الإعدادات';

  @override
  String get homeTooltipToggleTheme => 'تبديل السمة';

  @override
  String get homeAppName => 'Fetu';

  @override
  String get homeMenu => 'القائمة';

  @override
  String get homeStartTitle => 'إعداد الاتصال';

  @override
  String get homeStartHint => 'أضف رابطًا من مزوّدك للحصول على قائمة الخوادم.';

  @override
  String get homeNoServerSelected => 'لم يتم اختيار خادم';

  @override
  String get homeUnknownLocation => 'الموقع غير محدد';

  @override
  String get homeLoadingSubscription => 'جارٍ تحميل الاشتراك…';

  @override
  String get homeUpdatingSubscription => 'جارٍ تحديث الاشتراك…';

  @override
  String get homeSubscriptionUpdated => 'تم تحديث الاشتراك';

  @override
  String get homeServersAfterImport => 'ستظهر الخوادم بعد إضافة اشتراك.';

  @override
  String get homeEmptyTitle => 'أضف اشتراكك الأول';

  @override
  String get homeStatusEmptyHint => 'لم تتم إضافة خوادم بعد';

  @override
  String get homeRenewHint => 'جدّد اشتراكك لدى مزوّدك أو أضف اشتراكًا جديدًا.';

  @override
  String get homeRestoreFailed => 'تعذرت قراءة الاشتراك المحفوظ';

  @override
  String get homeRestoreHint =>
      'تعذّر فتح تخزين المفاتيح. اضغط «إعادة المحاولة».';

  @override
  String get homeRetry => 'إعادة المحاولة';

  @override
  String get homeFix => 'إصلاح';

  @override
  String get homeFixProgressTitle => 'جارٍ إصلاح الاتصال';

  @override
  String get homeFixProgressHint =>
      'سنجرّب بروتوكولًا آخر وDNS آخر واحدًا تلو الآخر. يمكنك الإلغاء في أي وقت.';

  @override
  String get homeFixCancel => 'إلغاء';

  @override
  String get homeFixCancelling => 'جارٍ الإلغاء…';

  @override
  String get homeFixDone => 'تم';

  @override
  String get homeFixStepRestriction =>
      'التحقق مما إذا كان المشغّل يقيّد الوصول';

  @override
  String get homeFixStepDoor => 'تجربة نقطة دخول أخرى';

  @override
  String get homeFixStepProtocol => 'تجربة بروتوكول آخر';

  @override
  String get homeFixStepDns => 'تجربة DNS آخر';

  @override
  String get homeFixStepStatusPending => 'بالانتظار';

  @override
  String get homeFixStepStatusRunning => 'قيد التنفيذ';

  @override
  String get homeFixStepStatusSucceeded => 'تم';

  @override
  String get homeFixStepStatusFailed => 'لم يفد';

  @override
  String get homeFixStepStatusSkipped => 'تم التخطي';

  @override
  String get homeFixOutcomeFixedDoor => 'تم الإصلاح: تغيّرت نقطة الدخول.';

  @override
  String get homeFixOutcomeFixedProtocol =>
      'تم الإصلاح: تم التبديل إلى بروتوكول آخر.';

  @override
  String get homeFixOutcomeFixedDns =>
      'تم الإصلاح: تم تغيير DNS. يمكنك استعادة السابق من الإعدادات ← DNS.';

  @override
  String get homeFixOutcomeNoInternet =>
      'لا يوجد إنترنت الآن. تحقق من Wi‑Fi أو بيانات الجوال وحاول مجددًا.';

  @override
  String get homeFixOutcomeFailed =>
      'تعذر الإصلاح. اختر خادمًا آخر أو جرّب Wi‑Fi.';

  @override
  String get homeFixOutcomeCancelled => 'تم إلغاء الإصلاح.';

  @override
  String get homeFixOutcomeTimedOut => 'استغرق وقتًا طويلًا. حاول مجددًا.';

  @override
  String get appLockGroupTitle => 'حماية التطبيق';

  @override
  String get appLockPinTitle => 'رمز PIN للدخول';

  @override
  String get appLockPinSubtitleOn => 'يُطلب عند البدء وعند العودة';

  @override
  String get appLockPinSubtitleOff => 'يحمي شاشة Fetu من النظرة العابرة';

  @override
  String get appLockOn => 'تشغيل';

  @override
  String get appLockOff => 'إيقاف';

  @override
  String get appLockHideRecentsTitle => 'إخفاء في التطبيقات الأخيرة';

  @override
  String get appLockHideRecentsSubtitle => 'يمنع لقطات الشاشة ومعاينة النافذة';

  @override
  String get appLockLockNow => 'اقفل الآن';

  @override
  String get appLockSheetTitle => 'PIN';

  @override
  String get appLockSheetIntro =>
      'يخفي PIN شاشة التطبيق فقط. يظل VPN والبلاطة والودجت والإشعارات تعمل.';

  @override
  String get appLockSheetHonest =>
      'هذا يحمي من النظرة العابرة، لا من التحليل الجنائي للهاتف.';

  @override
  String get appLockSetPin => 'تعيين PIN';

  @override
  String get appLockChangePin => 'تغيير PIN';

  @override
  String get appLockDisablePin => 'إيقاف PIN';

  @override
  String get appLockAskCurrent => 'أدخل PIN الحالي';

  @override
  String get appLockAskNew => 'اختر PIN';

  @override
  String get appLockAskNewHint => '٤–٨ أرقام';

  @override
  String get appLockAskConfirm => 'أعد إدخال PIN';

  @override
  String get appLockMismatch => 'رموز PIN غير متطابقة';

  @override
  String get appLockInvalidPin => 'يجب أن يكون PIN من ٤ إلى ٨ أرقام';

  @override
  String get appLockWrongPin => 'PIN خاطئ';

  @override
  String appLockBlocked(int seconds) {
    return 'محاولات كثيرة جدًا. حاول مجددًا بعد $seconds ث.';
  }

  @override
  String get appLockContinue => 'التالي';

  @override
  String get appLockSave => 'حفظ';

  @override
  String get appLockCancel => 'إلغاء';

  @override
  String get appLockClose => 'إغلاق';

  @override
  String get appLockReturnTitle => 'اطلب PIN عند العودة';

  @override
  String get appLockReturnImmediate => 'فورًا';

  @override
  String get appLockReturn1m => 'بعد دقيقة';

  @override
  String get appLockReturn5m => 'بعد 5 دقائق';

  @override
  String get appLockReturn15m => 'بعد 15 دقيقة';

  @override
  String get appLockForgotSettingsHint =>
      'نسيت PIN؟ لا يمكن استعادته — فقط إعادة تعيين كاملة من الإعدادات ← النظام.';

  @override
  String get appLockTitle => 'Fetu مقفل برمز PIN';

  @override
  String get appLockEnterPin => 'أدخل رمز PIN';

  @override
  String get appLockUnlock => 'فتح القفل';

  @override
  String appLockPinDigits(int count, int max) {
    return 'تم إدخال $count من $max أرقام';
  }

  @override
  String get appLockBackspace => 'حذف رقم';

  @override
  String get appLockForgotPin => 'نسيت PIN؟';

  @override
  String get appLockForgotTitle => 'إعادة تعيين التطبيق؟';

  @override
  String get appLockForgotBody =>
      'لا يمكن استعادة PIN. الإعادة الكاملة تحذف الاشتراكات والإعدادات وجلسة VPN — ستحتاج إلى إعداد كل شيء من جديد.';

  @override
  String get appLockForgotConfirm => 'إعادة تعيين كل شيء';

  @override
  String get appLockForgotCancel => 'عدم الإعادة';

  @override
  String get appLockResetFailed => 'تعذرت إعادة التعيين. حاول مجددًا.';

  @override
  String get appLockStorageError => 'تعذر حفظ PIN. حاول مجددًا.';

  @override
  String get appLockEntryTitle => 'قفل الدخول';

  @override
  String get appLockEntrySubtitleOff => 'بصمة أو قفل الهاتف أو رمز PIN خاص';

  @override
  String get appLockEntrySubtitleDevice => 'البصمة أو قفل الهاتف';

  @override
  String get appLockEntrySubtitlePin => 'رمز PIN خاص';

  @override
  String get appLockEntrySubtitlePinAndBio => 'رمز PIN والبصمة';

  @override
  String get appLockModeDeviceTitle => 'البصمة أو قفل الهاتف';

  @override
  String get appLockModeDeviceSubtitle => 'دخول سريع بدون رمز PIN منفصل';

  @override
  String get appLockModePinTitle => 'رمز PIN خاص بـ Fetu';

  @override
  String get appLockModePinSubtitle => 'رمز منفصل لتطبيق Fetu فقط';

  @override
  String get appLockDeviceAuthActiveTitle => 'حماية الهاتف مفعّلة';

  @override
  String get appLockDeviceAuthActiveBody =>
      'يُفتح التطبيق بالبصمة أو بقفل شاشة الهاتف.';

  @override
  String get appLockDeviceAuthDisable => 'إيقاف القفل';

  @override
  String get appLockSwitchToPin => 'التبديل إلى رمز PIN خاص';

  @override
  String get appLockBiometricToggleTitle => 'الدخول بالبصمة';

  @override
  String get appLockBiometricToggleSubtitle =>
      'افتح Fetu بسرعة بدلًا من إدخال رمز PIN';

  @override
  String get appLockBiometricPromptTitle => 'فتح Fetu';

  @override
  String get appLockBiometricPromptSubtitle => 'أكّد هويتك للمتابعة';

  @override
  String get appLockDevicePromptSubtitle => 'استخدم البصمة أو قفل الهاتف';

  @override
  String get appLockUsePinInstead => 'إدخال PIN';

  @override
  String get appLockUseDeviceCode => 'قفل الهاتف';

  @override
  String get appLockBiometricButton => 'الدخول بالبصمة';

  @override
  String get appLockDeviceAuthTitle => 'تطبيق Fetu مقفل';

  @override
  String get appLockDeviceAuthHint => 'أكّد بالبصمة أو بقفل الهاتف';

  @override
  String get appLockUnlockWithDevice => 'فتح القفل';

  @override
  String get appLockBiometricLockout =>
      'محاولات كثيرة جدًا. انتظر قليلًا أو استخدم الطريقة البديلة.';

  @override
  String get appLockBiometricUnavailable =>
      'البصمة غير متاحة حاليًا. أدخل رمز PIN أو تحقق من إعدادات الهاتف.';

  @override
  String get appLockDeviceAuthUnavailable =>
      'قفل شاشة الهاتف معطّل. فعّله في الإعدادات أو أزل قفل Fetu.';

  @override
  String get appLockDeviceAuthRemove => 'إزالة قفل Fetu';

  @override
  String get appLockRetry => 'إعادة المحاولة';

  @override
  String get appLockAuthCancelled => 'تم إلغاء التحقق.';

  @override
  String get appLockAuthFailed => 'فشل التحقق. حاول مجددًا.';

  @override
  String get appLockReturnDelayTitle => 'طلب القفل بعد العودة';

  @override
  String get appLockSheetIntroModes =>
      'يغطي القفل شاشة Fetu فقط. يستمر VPN والمربع والأداة والإشعارات في العمل.';

  @override
  String get homeUseForSession => 'إضافة لهذه الجلسة';

  @override
  String get subProtectedResetAction => 'إعادة تعيين التخزين الآمن';

  @override
  String get subProtectedResetTitle => 'إعادة تعيين التخزين الآمن؟';

  @override
  String get subProtectedResetBody =>
      'سيتم حذف الاشتراكات والمفاتيح المحفوظة ويجب إضافتها مجددًا. ستبقى الإعدادات وقواعد التوجيه وذاكرة الشبكة.';

  @override
  String get subProtectedResetConfirm => 'إعادة تعيين التخزين';

  @override
  String get subProtectedResetDone =>
      'تم مسح التخزين الآمن. أضف اشتراكك مجددًا.';

  @override
  String get subProtectedResetFailed => 'تعذر مسح التخزين الآمن. حاول مجددًا.';

  @override
  String get homeSessionOnly => 'لن يُحفظ هذا الاشتراك بعد إعادة التشغيل.';

  @override
  String get homeDisconnectToChooseServer => 'اقطع الاتصال لاختيار خادم آخر.';

  @override
  String get protocolSelectorLabel => 'قناة الاتصال';

  @override
  String get protocolAuto => 'تلقائي';

  @override
  String get protocolAutoHint => 'القناة السريعة أولًا، وبديل عند الفشل';

  @override
  String get protocolUdpHint => 'قناة سريعة: زمن استجابة أقل';

  @override
  String get protocolTcpHint => 'قناة موثوقة: أكثر مقاومة لقيود الشبكة';

  @override
  String get protocolMenuCurrent => 'نشط الآن';

  @override
  String get homeProviderTelegram => 'تيليجرام';

  @override
  String get homeProviderBot => 'بوت';

  @override
  String get homeProviderWebsite => 'الموقع';

  @override
  String get homeProviderSupport => 'الدعم';

  @override
  String get homeProviderLink => 'رابط';

  @override
  String get homeLinkFailed => 'تعذر فتح الرابط';

  @override
  String get homeDownload => 'تنزيل';

  @override
  String get serverCountryGermany => 'ألمانيا';

  @override
  String get serverCountryLatvia => 'لاتفيا';

  @override
  String get serverCountryNetherlands => 'هولندا';

  @override
  String get serverCountryJapan => 'اليابان';

  @override
  String get serverCountryUS => 'الولايات المتحدة';

  @override
  String get serverCountryRussia => 'روسيا';

  @override
  String get serverCountryFrance => 'فرنسا';

  @override
  String get serverCountryFinland => 'فنلندا';

  @override
  String get serverCountryUK => 'المملكة المتحدة';

  @override
  String get serverCountryKazakhstan => 'كازاخستان';

  @override
  String get serverCountrySingapore => 'سنغافورة';

  @override
  String homeProtectionMode(String mode) {
    return 'وضع الحماية: $mode';
  }

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsSectionInterface => 'الواجهة';

  @override
  String get settingsSectionAppearance => 'المظهر';

  @override
  String get settingsSectionInterfaceAndTheme => 'المظهر والواجهة';

  @override
  String get settingsThemeLabel => 'السمة';

  @override
  String get settingsLanguageLabel => 'اللغة';

  @override
  String get languageSystem => 'النظام';

  @override
  String get languageRussian => 'الروسية';

  @override
  String get languageEnglish => 'الإنجليزية';

  @override
  String get languageUrdu => 'الأردية';

  @override
  String get languageTurkish => 'التركية';

  @override
  String get languagePersian => 'الفارسية';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageKazakh => 'الكازاخستانية';

  @override
  String get settingsThemeSubtitle => 'فاتح أو داكن أو حسب النظام';

  @override
  String get settingsLanguageSubtitle => 'لغة واجهة التطبيق';

  @override
  String get themeModeLight => 'فاتح';

  @override
  String get themeModeDark => 'داكن';

  @override
  String get themeModeSystem => 'النظام';

  @override
  String get settingsSectionNetwork => 'الشبكة والقواعد';

  @override
  String get settingsSplitSubtitle => 'ما يمر عبر VPN وما يبقى مباشرًا';

  @override
  String get settingsSectionHelp => 'المساعدة والتشخيص';

  @override
  String get settingsAdvancedDisclosure => 'متقدم';

  @override
  String get settingsAdvancedDisclosureSubtitle =>
      'IPv6، حماية أندرويد، فحص العنوان';

  @override
  String get settingsDiagnosticsSubtitle => 'فحص الاتصال والحالة والتقرير';

  @override
  String get settingsFactsTitle => 'ما تراه Fetu';

  @override
  String get settingsFactsSubtitle => 'حقائق حول الخصوصية والتطبيق';

  @override
  String get settingsFactsTelemetryTitle => 'القياس عن بُعد';

  @override
  String get settingsFactsTelemetryValue =>
      'لا شيء. لا ترسل Fetu أي إحصاءات استخدام ولا تستخدم أي SDK للإعلانات أو التحليلات.';

  @override
  String get settingsFactsServersTitle => 'خوادم مدمجة';

  @override
  String get settingsFactsServersValue =>
      'لا شيء. تأتي عناوين الخوادم من اشتراكك فقط.';

  @override
  String get settingsFactsStoredTitle => 'ما يُخزَّن على الجهاز';

  @override
  String get settingsFactsStoredValue =>
      'الإعدادات والقواعد محلية. اشتراكك وبيانات الاعتماد ومعرّف التثبيت العشوائي في التخزين الآمن. يُخزَّن PIN كتجزئة مملّحة فقط.';

  @override
  String get settingsFactsVersionTitle => 'الإصدار';

  @override
  String get settingsFactsSignatureTitle => 'بصمة توقيع APK';

  @override
  String settingsFactsSignatureValue(String value) {
    return 'SHA-256: $value';
  }

  @override
  String get settingsFactsSignatureHint =>
      'قارنها بالبصمة المنشورة في الإصدار.';

  @override
  String get settingsFactsSignatureLoading => 'جارٍ قراءة البصمة…';

  @override
  String get settingsFactsSignatureUnavailable => 'البصمة غير متاحة.';

  @override
  String get settingsFactsNetworkNote =>
      'تتصل فحوصات التحديث بـ GitHub وjsDelivr فقط عند الضغط؛ وتأتي الاشتراكات والقواعد من خوادم مزوّدك.';

  @override
  String get settingsActionOpen => 'فتح';

  @override
  String get settingsSectionAbout => 'حول';

  @override
  String get settingsGroupAppearance => 'المظهر';

  @override
  String get settingsGroupConnection => 'الشبكة والاتصال';

  @override
  String get settingsGroupConnectionHint => 'الاتصال التلقائي، DNS، الاشتراكات';

  @override
  String get settingsGroupProtection => 'الحماية والخصوصية';

  @override
  String get settingsGroupProtectionHint =>
      'الحماية من التسريب والحماية الكاملة';

  @override
  String get settingsGroupRouting => 'المسارات';

  @override
  String get settingsGroupSystem => 'النظام';

  @override
  String get settingsGroupSystemHint => 'الإشعارات، البلاطة، موفر البطارية';

  @override
  String get settingsGroupSystemDesktopHint => 'التشغيل عند تسجيل الدخول';

  @override
  String get settingsGroupSystemResetHint => 'إعادة تعيين بيانات التطبيق';

  @override
  String settingsVersion(String version) {
    return 'الإصدار $version';
  }

  @override
  String get settingsResetTitle => 'إعادة تعيين التطبيق بالكامل';

  @override
  String get settingsResetSubtitle =>
      'حذف الاشتراكات والإعدادات وذاكرة القواعد والبدء من جديد';

  @override
  String get settingsResetButton => 'إعادة تعيين';

  @override
  String get settingsResetConfirmTitle => 'إعادة تعيين Fetu كتثبيت جديد؟';

  @override
  String get settingsResetConfirmBody =>
      'سيتم إيقاف VPN والتشغيل التلقائي، وستُحذف نهائيًا جميع الاشتراكات وقواعد التوجيه والذاكرة المؤقتة والإعدادات.';

  @override
  String get settingsResetConfirmAction => 'حذف كل شيء';

  @override
  String get settingsResetFailedMessage =>
      'تعذرت إعادة تعيين كل البيانات. حاول مجددًا.';

  @override
  String get uxTermSmartAccess => 'وصول ذكي';

  @override
  String get uxTermMaxStealth => 'أقصى تمويه';

  @override
  String get uxTermClassicProtection => 'حماية كلاسيكية';

  @override
  String get uxTermCascade => 'حماية بمسار مزدوج';

  @override
  String get failoverTitle => 'تبديل البروتوكول';

  @override
  String get failoverReasonTimeout =>
      'توقفت القناة عن الاستجابة — تم التبديل إلى قناة احتياطية';

  @override
  String get failoverReasonPacketLoss =>
      'أصبح الاتصال غير مستقر — تم التبديل إلى قناة احتياطية';

  @override
  String get failoverReasonBlocked => 'تم حظر القناة — تم التبديل إلى التمويه';

  @override
  String get failoverReasonHandshake => 'تعذر إنشاء القناة — تجربة أخرى';

  @override
  String get failoverReasonManual => 'تبديل يدوي';

  @override
  String get failoverReasonNetworkChange =>
      'تغيّرت الشبكة — تم تكييف الاتصال مع المشغّل';

  @override
  String failoverSwitchedTo(String protocol) {
    return 'جارٍ التبديل إلى $protocol…';
  }

  @override
  String get connectionErrorNodeMissing =>
      'لم يتم اختيار خادم. اختر واحدًا من القائمة.';

  @override
  String get connectionErrorConnectFailed =>
      'تعذر الاتصال. تحقق من الإنترنت أو اختر خادمًا آخر.';

  @override
  String get connectionErrorSwitchFailed =>
      'تعذر تبديل الخادم أو القناة. النفق السابق ما زال نشطًا — جرّب خادمًا آخر.';

  @override
  String get connectionErrorCoreUnavailable =>
      'هذا الإصدار من Fetu لا يمكنه تشغيل VPN. ثبّت Fetu من مصدر رسمي.';

  @override
  String get connectionErrorCoreIntegrityFailed =>
      'تعذر على Fetu التحقق من ملفات محرك الشبكة. أعد تثبيت Fetu من مصدر رسمي.';

  @override
  String get connectionErrorElevationRequired =>
      'شغّل Fetu كمسؤول: مطلوب لمحوّل الشبكة';

  @override
  String get connectionErrorDnsUnsupported =>
      'محرك الشبكة لا يدعم DNS المختار. افتح الإعدادات ← DNS واستخدم عنوان https:// أو tls:// أو h3://';

  @override
  String get connectionErrorRulesUnsupported =>
      'هذا الإصدار من Fetu لا يدعم قواعد التوجيه الحالية. بسّط القواعد أو اختر إصدارًا آخر من الإعدادات.';

  @override
  String get homeDisconnect => 'قطع الاتصال';

  @override
  String get homeStatusOff => 'غير محمي';

  @override
  String get homeStatusOffHint => 'اضغط على خادم للاتصال';

  @override
  String get homeStatusProtected => 'محمي';

  @override
  String get homeStatusSwitching => 'جارٍ تبديل الخادم';

  @override
  String get connectionStagePreparing => 'جارٍ تحضير الاتصال';

  @override
  String get connectionStageSecuring => 'جارٍ الاتصال…';

  @override
  String get connectionStageHint =>
      'يستغرق عادةً بضع ثوانٍ. يمكنك اختيار خادم آخر فورًا.';

  @override
  String get connectionStageDisconnectingHint =>
      'يرجى الانتظار، جارٍ قطع الاتصال.';

  @override
  String get connectionStageSwitchingHint =>
      'تبقى الحماية مفعّلة أثناء فحص الخادم الجديد.';

  @override
  String homeSwitchedTo(String name) {
    return 'تم التبديل إلى $name';
  }

  @override
  String get homeUndo => 'تراجع';

  @override
  String homeServerActive(int ms) {
    return 'متصل · $ms ms';
  }

  @override
  String get homeServerActiveNoPing => 'متصل';

  @override
  String get homeSubscriptionMenu => 'إجراءات الاشتراك';

  @override
  String get homeSelectServer => 'اختر خادمًا';

  @override
  String get homeChooseServerHint => 'اختر خادمًا من القائمة أدناه';

  @override
  String get homeSelectedServer => 'محدد';

  @override
  String get smartSelectionTitle => 'اختيار الخادم الذكي';

  @override
  String get smartSelectionSubtitle => 'اختيار أفضل خادم تلقائيًا';

  @override
  String get smartSelectionFinding => 'جارٍ البحث عن أفضل خادم…';

  @override
  String get smartSelectionUnavailable =>
      'تعذر اقتراح خادم. حاول مجددًا أو اختر يدويًا.';

  @override
  String get connectionErrorDisconnectFailed =>
      'تعذر قطع الاتصال. حاول مجددًا.';

  @override
  String get metricTime => 'الوقت';

  @override
  String get metricPing => 'البينغ';

  @override
  String get metricTraffic => 'المرور';

  @override
  String serverHealthScoreValue(int score) {
    return 'النتيجة $score';
  }

  @override
  String get splitTitle => 'تقسيم النفق';

  @override
  String get splitTooltipAddRule => 'إضافة قاعدة';

  @override
  String get splitSectionPresets => 'مجموعات جاهزة';

  @override
  String get splitSectionMyRules => 'قواعدي';

  @override
  String get splitEmptyRules =>
      'لا توجد قواعد بعد.\nطبّق مجموعة جاهزة أو أضف قاعدة بزر «+».';

  @override
  String get splitNewRule => 'قاعدة جديدة';

  @override
  String get splitEditRule => 'تعديل القاعدة';

  @override
  String get splitFieldPattern => 'النمط';

  @override
  String get splitFieldType => 'نوع القاعدة';

  @override
  String get splitFieldAction => 'الإجراء';

  @override
  String get splitPatternRequired => 'أدخل نمطًا';

  @override
  String get ruleTypeDomain => 'نطاق دقيق';

  @override
  String get ruleTypeDomainSuffix => 'النطاق والنطاقات الفرعية';

  @override
  String get ruleTypeKeyword => 'كلمة مفتاحية';

  @override
  String get ruleTypeRegex => 'Regex';

  @override
  String get ruleTypeCidr => 'IP / CIDR';

  @override
  String get ruleTypeGeoip => 'عناوين IP خاصة (GeoIP)';

  @override
  String get ruleGeoipCountriesUnsupported =>
      'يتم تجاهل رموز الدول. استخدم مجموعة قواعد .srs.';

  @override
  String get ruleTypeApp => 'تطبيق (أندرويد)';

  @override
  String get ruleTypeDomainHint => 'مثال vk.com';

  @override
  String get ruleTypeDomainSuffixHint => 'مثال google.com';

  @override
  String get ruleTypeKeywordHint => 'مثال youtube';

  @override
  String get ruleTypeRegexHint => 'مثال ^ads\\d*\\.';

  @override
  String get ruleTypeCidrHint => 'مثال 192.168.1.0/24';

  @override
  String get ruleTypeGeoipHint => 'private';

  @override
  String get ruleTypeAppHint => 'مثال com.example.app';

  @override
  String get ruleTypeProcess => 'تطبيق سطح المكتب';

  @override
  String get ruleTypeProcessHint => 'مثال steam.exe';

  @override
  String get ruleActionProxy => 'عبر VPN';

  @override
  String get ruleActionDirect => 'مباشر';

  @override
  String get ruleActionBlock => 'حظر';

  @override
  String get ruleActionServer => 'عبر الخادم';

  @override
  String get ruleSourcePreset => 'إعداد مسبق';

  @override
  String ruleEnabledSemantic(String pattern) {
    return 'القاعدة $pattern نشطة';
  }

  @override
  String ruleDisabledSemantic(String pattern) {
    return 'القاعدة $pattern معطّلة';
  }

  @override
  String get splitTooltipDeleteRule => 'حذف القاعدة';

  @override
  String get splitTooltipApplyPreset => 'تطبيق المجموعة';

  @override
  String get splitTooltipRemovePreset => 'إزالة المجموعة';

  @override
  String presetDomainsSuffix(int count) {
    return '$count نطاقًا';
  }

  @override
  String get presetRuDirectTitle => 'مواقع روسية';

  @override
  String get presetRuDirectDescription =>
      'الموارد الروسية تمر مباشرة خارج النفق';

  @override
  String get presetBlockedProxyTitle => 'موارد محظورة';

  @override
  String get presetBlockedProxyDescription =>
      'دائمًا عبر النفق بغض النظر عن الدولة';

  @override
  String get presetAdsBlockTitle => 'الإعلانات والمتتبعات';

  @override
  String get presetAdsBlockDescription => 'يحظر نطاقات الإعلانات';

  @override
  String get presetSocialProxyTitle => 'الشبكات الاجتماعية';

  @override
  String get presetSocialProxyDescription =>
      'الشبكات الاجتماعية دائمًا عبر النفق';

  @override
  String get splitErrorLoadFailed => 'تعذر تحميل القواعد';

  @override
  String get splitErrorSaveFailed => 'تعذر حفظ القواعد';

  @override
  String get splitErrorRuleNotFound => 'القاعدة غير موجودة';

  @override
  String get splitErrorPresetUnknown => 'مجموعة قواعد غير معروفة';

  @override
  String get splitErrorNoProviderRules =>
      'لا يحتوي الاشتراك على قواعد قابلة للتطبيق';

  @override
  String splitErrorLimitReached(int limit) {
    return 'تم الوصول إلى حد القواعد ($limit)';
  }

  @override
  String splitErrorPatternTooShort(int min) {
    return 'النمط قصير جدًا (الحد الأدنى $min حرفًا)';
  }

  @override
  String splitErrorPatternTooLong(int max) {
    return 'النمط طويل جدًا (الحد الأقصى $max حرفًا)';
  }

  @override
  String get splitErrorPatternEmpty => 'النمط فارغ بعد التطبيع';

  @override
  String get splitErrorDuplicate => 'هذه القاعدة موجودة بالفعل';

  @override
  String get splitErrorInvalidRegex => 'تعبير نمطي غير صالح';

  @override
  String get splitErrorInvalidDomain => 'يُتوقع نطاق، مثل vk.com';

  @override
  String get splitErrorInvalidKeyword =>
      'كلمة مفتاحية: حروف وأرقام ونقاط وشرطات';

  @override
  String get splitErrorInvalidGeoip =>
      'أدخل private. للدول، استخدم مجموعة قواعد .srs.';

  @override
  String get splitErrorInvalidPackage => 'يُتوقع اسم حزمة، مثل com.example.app';

  @override
  String get splitErrorInvalidProcess => 'يُتوقع اسم عملية، مثل steam.exe';

  @override
  String get splitErrorInvalidPathPattern => 'نمط مجلد التطبيق غير صالح';

  @override
  String get splitErrorInvalidCidr => 'IP/CIDR غير صالح (مثال: 192.168.1.0/24)';

  @override
  String get splitErrorReloadFailed =>
      'تم حفظ القواعد لكن تعذر تطبيقها على الاتصال النشط';

  @override
  String get splitErrorRulesAfterReconnect =>
      'تم حفظ القواعد. ستُطبَّق بعد إعادة الاتصال: الاتصال الحالي لا يستطيع تطبيقها';

  @override
  String get splitErrorRulesUnsupportedByCore =>
      'تم حفظ القواعد لكن VPN لن يتصل بها: المحرك المختار لا يستطيع تطبيقها. اختر محركًا آخر من الإعدادات أو احذف هذه القواعد';

  @override
  String get subTooltipRefresh => 'تحديث الاشتراك';

  @override
  String get subTooltipAdd => 'إضافة اشتراك';

  @override
  String get subTooltipRemove => 'إزالة الاشتراك';

  @override
  String get subRemoveTitle => 'إزالة الاشتراك؟';

  @override
  String get subRemoveBody =>
      'ستختفي خوادم الاشتراك من القائمة. إذا كان VPN متصلًا فسيتم قطعه.';

  @override
  String get subRemoveConfirm => 'إزالة';

  @override
  String get subRemoved => 'تمت إزالة الاشتراك';

  @override
  String get subSectionServers => 'الخوادم';

  @override
  String get subEmptyTitle => 'لم تتم إضافة اشتراك';

  @override
  String get subEmptyHint => 'احصل على رابط من مزوّدك وأضفه هنا';

  @override
  String get subAddButton => 'إضافة اشتراك';

  @override
  String get subDefaultTitle => 'اشتراك';

  @override
  String subCopied(String value) {
    return 'تم النسخ: $value';
  }

  @override
  String subConnectingTo(String node) {
    return 'جارٍ الاتصال بـ «$node»…';
  }

  @override
  String subConnectFailed(String node) {
    return 'تعذر الاتصال بـ «$node»';
  }

  @override
  String subProviderRulesApplied(int count) {
    return 'تم تطبيق قواعد المزوّد ($count)';
  }

  @override
  String get subDialogAddTitle => 'إضافة اشتراك';

  @override
  String get subDialogHint => 'الصق الرابط من مزوّدك أو امسح رمز QR.';

  @override
  String get subDialogFieldLabel => 'رابط الاشتراك';

  @override
  String get subDialogFieldHint => 'https://provider.example/sub';

  @override
  String get subDialogLoad => 'تحميل';

  @override
  String get subPasteAndLoad => 'لصق وتحميل';

  @override
  String get subPasteTooltip => 'لصق من الحافظة';

  @override
  String get subScanQrButton => 'مسح رمز QR';

  @override
  String get subFileButton => 'فتح ملف';

  @override
  String get subFileInvalid => 'لم يُعثر على رابط اشتراك في الملف.';

  @override
  String get subTvShareButton => 'استلام من الهاتف عبر QR';

  @override
  String get subQrScannerTitle => 'ماسح رمز QR';

  @override
  String get subQrScannerHint =>
      'وجّه الكاميرا نحو رمز QR للاشتراك أو شاشة التلفزيون';

  @override
  String get subQrInvalid => 'رمز QR هذا لا يحتوي على رابط اشتراك';

  @override
  String get subQrCameraDenied =>
      'مطلوب الوصول إلى الكاميرا. يرجى تمكينه من الإعدادات.';

  @override
  String get subTvReceiveTitle => 'استلام من الهاتف عبر QR';

  @override
  String get subTvReceiveHint => 'افتح Fetu على هاتفك وامسح هذا الرمز.';

  @override
  String get subTvReceiveWaiting => 'بانتظار الاشتراك من الهاتف…';

  @override
  String get subTvReceiveNoNetwork =>
      'وصّل هذا الجهاز بشبكة Wi-Fi المنزلية أو الشبكة السلكية';

  @override
  String get subTvSendTitle => 'إرسال إلى التلفزيون';

  @override
  String get subTvSendHint =>
      'اختر اشتراكًا لتلفزيونك أو الصق مفتاحًا منفصلًا.';

  @override
  String subTvTargetAddress(String address) {
    return 'عنوان التلفزيون: $address';
  }

  @override
  String get subTvTargetPublicWarning =>
      'هذا العنوان ليس في شبكة منزلك. أرسل فقط إذا كنت متأكدًا أنه تلفزيونك.';

  @override
  String get subImportLinkLookalikeWarning =>
      'تحذير: يحتوي العنوان على أحرف غير معتادة وقد ينتحل موقعًا آخر. أضفه فقط إذا كنت تثق بالمصدر.';

  @override
  String get subTvSendOtherUrl => 'إرسال رابط آخر';

  @override
  String get subTvSendOneDeviceNote =>
      'إذا كان مزوّدك يحدد المفاتيح بجهاز واحد، فالصق مفتاحًا منفصلًا لتلفزيونك.';

  @override
  String get subTvIssueNewTitle => 'إصدار مفتاح منفصل لهذا الجهاز';

  @override
  String get subTvIssueNewHint =>
      'يستخدم مقعدًا فارغًا في خطتك. له إعداداته وإحصاءات مروره الخاصة، ويعمل على جهاز واحد فقط.';

  @override
  String get subTvDeviceNameLabel => 'اسم الجهاز';

  @override
  String get subTvDeviceNameHint => 'مثال: تلفزيون غرفة الجلوس';

  @override
  String get subTvNoFreeSlot =>
      'جميع مقاعد الخطة مشغولة. اختر جهازًا لاستبداله.';

  @override
  String get subTvPickReplace => 'اختر الجهاز المراد استبداله';

  @override
  String get subTvIssueNotAllowed =>
      'هذا المفتاح لا يمكنه إضافة أجهزة. افتح التطبيق بمفتاح صاحب الخطة.';

  @override
  String get subTvIssueUnavailable =>
      'تعذر الحصول على مفتاح للجهاز الجديد. تحقق من الاتصال وحاول مجددًا.';

  @override
  String get subTvSendButton => 'إرسال إلى التلفزيون';

  @override
  String get subTvSendSuccess => 'تم إرسال الاشتراك إلى التلفزيون';

  @override
  String get subImportLinkTitle => 'إضافة الاشتراك؟';

  @override
  String subImportLinkBody(String host) {
    return 'جاء هذا الرابط من خارج Fetu. عنوان الاشتراك: $host';
  }

  @override
  String get subImportLinkConfirm => 'إضافة';

  @override
  String get subImportLinkAdded => 'تمت إضافة الاشتراك';

  @override
  String get subTvSendUnreachable =>
      'التلفزيون غير قابل للوصول. تأكد من أن الهاتف والتلفزيون على شبكة Wi-Fi نفسها.';

  @override
  String get subTvSendRejected =>
      'رفض التلفزيون الرابط. تحقق من الرابط وحاول مجددًا.';

  @override
  String get subClipboardEmpty => 'لا يوجد رابط اشتراك في الحافظة';

  @override
  String get subCopiedSafely => 'تم النسخ';

  @override
  String get subLinkCopiedSafely =>
      'تم نسخ الرابط. احتفظ به سريًا كمفتاح وصول.';

  @override
  String get subTooltipRefreshShort => 'تحديث';

  @override
  String get subTooltipRemoveShort => 'إزالة';

  @override
  String get subTooltipMoreActions => 'إجراءات أخرى';

  @override
  String get subActionRemove => 'إزالة الاشتراك';

  @override
  String get subTooltipAddShort => 'إضافة';

  @override
  String get subUrlEmpty => 'أدخل رابط الاشتراك';

  @override
  String get subUrlScheme => 'تُدعم روابط https:// فقط';

  @override
  String get accountPlanNotSpecified => 'الخطة غير محددة';

  @override
  String get accountExpiredLabel => 'منتهي';

  @override
  String accountDevices(int used, int max) {
    return 'الأجهزة: $used من $max';
  }

  @override
  String accountBalance(String value) {
    return 'الرصيد: $value';
  }

  @override
  String accountValidUntil(String date) {
    return 'صالح حتى $date';
  }

  @override
  String get trafficUnlimited => 'غير محدود';

  @override
  String get trafficOutOf => 'من';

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
    return 'قواعد المزوّد: $count';
  }

  @override
  String get providerRulesSubtitle => 'تقسيم النفق من الاشتراك';

  @override
  String get nodeConnect => 'اتصال';

  @override
  String get subTooltipHideAnnouncement => 'إخفاء الإعلان';

  @override
  String get subTooltipCopy => 'نسخ';

  @override
  String get subErrorEnterUrl => 'أدخل رابط الاشتراك';

  @override
  String get subErrorNoUpdateUrl => 'رابط التحديث غير محدد';

  @override
  String get subErrorNetwork => 'الشبكة غير متاحة أو خادم الاشتراك لم يستجب';

  @override
  String get subErrorServerError =>
      'خادم الاشتراك غير متاح مؤقتًا — حاول لاحقًا';

  @override
  String get subErrorAccessDenied =>
      'تم رفض الوصول إلى الاشتراك (تحقق من حد الأجهزة أو حالة المفتاح)';

  @override
  String get subErrorNotFound => 'الاشتراك غير موجود أو انتهت صلاحية الرابط';

  @override
  String get subErrorLoadFailed => 'تعذر تحميل الاشتراك';

  @override
  String get subErrorBroken => 'الاشتراك المحفوظ تالف';

  @override
  String get subErrorSaveFailed => 'تعذر حفظ الاشتراك';

  @override
  String get subErrorInvalidKey =>
      'مفتاح اشتراك غير صالح (تحقق من Base64 والطول)';

  @override
  String get subErrorExpired => 'انتهت صلاحية الاشتراك';

  @override
  String get subErrorOutdatedVersion => 'إصدار تنسيق الاشتراك قديم';

  @override
  String get subErrorNoNodes => 'لا توجد خوادم متاحة';

  @override
  String get subErrorInvalid => 'اشتراك غير صالح';

  @override
  String get subErrorSignature => 'توقيع الاشتراك غير صالح';

  @override
  String get subErrorSignatureRequired =>
      'وصل التحديث بدون توقيع. أعد استيراد الاشتراك عبر رابط جديد من مزوّدك.';

  @override
  String get subBundleUnsupportedParameters =>
      'يستخدم ملف الاشتراك هذا معاملات تشفير غير مدعومة.';

  @override
  String get realDelaySectionTitle => 'فحص الاتصال';

  @override
  String get realDelayReady => 'قياس زمن الاستجابة عبر VPN النشط';

  @override
  String get realDelayProbing => 'جارٍ فحص الاتصال…';

  @override
  String get realDelayMeasure => 'فحص';

  @override
  String get realDelayRecheck => 'فحص مجددًا';

  @override
  String realDelayValue(int ms) {
    return '$ms ms';
  }

  @override
  String get realDelayFailed => 'الخادم لم يستجب';

  @override
  String get realDelayNoTunnel => 'اتصل بخادم للفحص';

  @override
  String get telemetrySection => 'حالة النفق';

  @override
  String get telemetryTunnelMode => 'المحرك';

  @override
  String get telemetryPlatform => 'المنصة';

  @override
  String get telemetryNetwork => 'الشبكة';

  @override
  String telemetryNetworkCaptive(String network) {
    return '$network (يلزم تسجيل الدخول)';
  }

  @override
  String get telemetryRoutingMode => 'التوجيه';

  @override
  String get telemetryLastError => 'آخر خطأ';

  @override
  String get telemetryLatency => 'زمن الاستجابة (البينغ)';

  @override
  String telemetryLatencyValue(int ms) {
    return '$ms ms';
  }

  @override
  String get telemetryDownload => 'تنزيل';

  @override
  String get telemetryUpload => 'رفع';

  @override
  String get telemetryDuration => 'مدة الجلسة';

  @override
  String get telemetrySplitRules => 'القواعد';

  @override
  String telemetrySplitRulesValue(int active, int total) {
    return '$active نشطة من $total';
  }

  @override
  String get telemetrySubscription => 'الاشتراك';

  @override
  String telemetrySubscriptionValue(String provider, int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes خوادم',
      one: '$nodes خادم',
    );
    return '$provider · $_temp0';
  }

  @override
  String telemetrySubscriptionNodesOnly(int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes خوادم',
      one: '$nodes خادم',
    );
    return '$_temp0';
  }

  @override
  String get telemetryNoValue => '—';

  @override
  String get reportSection => 'تقرير التشخيص';

  @override
  String get reportCopy => 'نسخ';

  @override
  String get reportShare => 'مشاركة';

  @override
  String get reportCopied => 'تم نسخ التقرير';

  @override
  String get reportNote =>
      'لا يحتوي التقرير على عناوين الخوادم أو أي معلومات خاصة أخرى';

  @override
  String get tunnelModeMock => 'mock';

  @override
  String reportLineGenerated(String date) {
    return 'تقرير $date';
  }

  @override
  String reportLineApp(String version) {
    return 'التطبيق: Fetu $version';
  }

  @override
  String reportLinePlatform(String platform) {
    return 'المنصة: $platform';
  }

  @override
  String reportLineTunnel(String state, String protocol) {
    return 'النفق: $state، البروتوكول: $protocol';
  }

  @override
  String reportLineTunnelNoProtocol(String state) {
    return 'النفق: $state';
  }

  @override
  String reportLineError(String error) {
    return 'خطأ: $error';
  }

  @override
  String reportLineMetrics(String down, String up, String ping) {
    return 'المقاييس: ↓ $down / ↑ $up، البينغ $ping ms';
  }

  @override
  String reportLineRealDelay(int value) {
    return 'التأخير (HTTP 204): $value ms';
  }

  @override
  String get reportLineRealDelayMissing => 'التأخير (HTTP 204): لم يُقس';

  @override
  String reportLineNetwork(String network) {
    return 'الشبكة: $network';
  }

  @override
  String reportLineRoutingMode(String mode, int active, int total) {
    return 'التوجيه: $mode ($active قاعدة نشطة من $total)';
  }

  @override
  String reportLineRules(int active, int total) {
    return 'التوجيه: $active قاعدة نشطة من $total';
  }

  @override
  String reportLineSubscription(String provider, int nodes) {
    return 'الاشتراك: $provider، الخوادم: $nodes';
  }

  @override
  String reportLineSubscriptionNodesOnly(int nodes) {
    return 'الاشتراك: الخوادم: $nodes';
  }

  @override
  String reportLineSubscriptionExpires(String date) {
    return 'الاشتراك صالح حتى: $date';
  }

  @override
  String get reportLineNoSubscription => 'الاشتراك: غير مضاف';

  @override
  String reportLineCore(String mode) {
    return 'المحرك: $mode';
  }

  @override
  String reportLineCoreChoices(String entries) {
    return 'خيارات المحرك: $entries';
  }

  @override
  String coreJournalEntry(String core, String reason, int count) {
    return '$core ($reason): $count';
  }

  @override
  String get routingSectionMode => 'ما الذي يمر عبر VPN؟';

  @override
  String get routingTabApps => 'التطبيقات';

  @override
  String get routingTabSites => 'المواقع';

  @override
  String get routingTabLists => 'القوائم';

  @override
  String get routingAppsHintExcept =>
      'حدّد استثناءات لتطبيقات معينة — تتجاوز وضعك وقوائمك.';

  @override
  String get routingAppsHintOnly =>
      'اختر التطبيقات التي تمر عبر VPN. باقي التطبيقات تتصل مباشرة.';

  @override
  String get routingSitesHintExcept =>
      'حدّد موقعًا أو أضف قاعدة مخصصة تتجاوز وضعك العام.';

  @override
  String get routingSitesHintOnly =>
      'أضف المواقع التي يجب أن تمر عبر VPN. الباقي يمر مباشرة.';

  @override
  String routingSummaryExceptions(int count) {
    return 'الاستثناءات: $count';
  }

  @override
  String get routingStrictNote =>
      'الحماية الكاملة مفعّلة: كل الإنترنت يمر عبر VPN في أي وضع.';

  @override
  String get routingModeGlobalTitle => 'كل شيء عبر VPN';

  @override
  String get routingModeGlobalDesc => 'كل إنترنتك محمي';

  @override
  String get routingModeSmartTitle => 'الكل عدا المحلي';

  @override
  String get routingModeSmartDesc => 'البنوك والمواقع المحلية تمر مباشرة';

  @override
  String get routingModeSelectiveTitle => 'المحدد فقط';

  @override
  String get routingModeSelectiveDesc => 'فقط ما تختاره يمر عبر VPN';

  @override
  String get routingModeGlobalShort => 'الكل';

  @override
  String get routingModeSmartShort => 'عدا المحلي';

  @override
  String get routingModeSelectiveShort => 'المحدد';

  @override
  String routingModeEnabledNotice(String mode) {
    return 'تم التبديل إلى «$mode»';
  }

  @override
  String get routingModeRefreshHint =>
      'حدّث الصفحات والتطبيقات المفتوحة لرؤية التغيير.';

  @override
  String get providersRefreshDone => 'تم تحديث الاشتراكات';

  @override
  String providersRefreshPartial(int updated, int total) {
    return 'تم تحديث $updated من $total';
  }

  @override
  String get providersRefreshFailed => 'تعذر تحديث الاشتراكات';

  @override
  String get providersRefreshFailedHint => 'تحقق من اتصالك وحاول مجددًا.';

  @override
  String get providersRefreshEmpty => 'لا شيء لتحديثه';

  @override
  String get providersRefreshEmptyHint =>
      'لا توجد روابط تحديث لهذه الاشتراكات.';

  @override
  String providersRefreshWithHealth(int reachable, int total) {
    return 'تم التحديث · $reachable من $total';
  }

  @override
  String get serverHealthCheckAction => 'فحص الخوادم';

  @override
  String get serverHealthCheckingShort => 'جارٍ فحص الخوادم…';

  @override
  String serverHealthCheckingCount(int count) {
    return 'جارٍ الفحص: $count';
  }

  @override
  String serverHealthChecking(int done, int total) {
    return 'جارٍ فحص الخوادم… $done من $total';
  }

  @override
  String serverHealthReachable(int count) {
    return 'تستجيب: $count';
  }

  @override
  String serverHealthUnreachable(int count) {
    return 'لا تستجيب: $count';
  }

  @override
  String serverHealthUnsupported(int count) {
    return 'غير مفحوصة: $count';
  }

  @override
  String get serverHealthNoticeTitle => 'فحص الخوادم';

  @override
  String serverHealthNoticeSummary(
      int reachable, int total, int unreachable, int unsupported) {
    return 'تستجيب: $reachable من $total. لا تستجيب: $unreachable. غير مفحوصة: $unsupported.';
  }

  @override
  String get serverHealthLegendHint =>
      'النقطة الخضراء تعني أن الخادم يستجيب، والحمراء تعني أنه لا يستجيب.';

  @override
  String get serverHealthNodeReachable => 'الخادم يستجيب';

  @override
  String get serverHealthNodeUnreachable => 'الخادم لا يستجيب';

  @override
  String get serverHealthNodeUnsupported => 'لا يمكن فحصه دون الاتصال';

  @override
  String get serverHealthNodeChecking => 'جارٍ فحص الخادم';

  @override
  String get routingSectionPacks => 'حزم جاهزة';

  @override
  String get routingSectionProviderPacks => 'من مزوّدك';

  @override
  String get routingSectionSmartOptions => 'خيارات ذكية';

  @override
  String get routingSectionQuickAdd => 'فحص أو إضافة موقع';

  @override
  String get routingSectionExceptions => 'استثناءاتي';

  @override
  String get routingSectionAdvanced => 'قواعد متقدمة';

  @override
  String get routingRegionLabel => 'بلدك';

  @override
  String get routingRegionGlobal => 'العالم';

  @override
  String get routingRegionRu => 'روسيا';

  @override
  String get routingRegionTr => 'تركيا';

  @override
  String get routingRegionIr => 'إيران';

  @override
  String get routingRegionCn => 'الصين';

  @override
  String get routingRegionKz => 'كازاخستان';

  @override
  String get routingRegionBy => 'بيلاروسيا';

  @override
  String get routingRegionAe => 'الإمارات';

  @override
  String get routingBypassLanTitle => 'الشبكة المحلية مباشرة';

  @override
  String get routingBypassLanDesc => 'الراوتر والطابعات والمنزل الذكي';

  @override
  String get routingSplitDnsTitle => 'DNS ذكي';

  @override
  String get routingSplitDnsDesc =>
      'يسرّع المواقع المحلية والبنوك مع إبقاء الاستعلامات المحمية مشفرة';

  @override
  String routingRegionalDirectTitle(String region) {
    return '$region — افتح مباشرة';
  }

  @override
  String get routingRegionalDirectDesc =>
      'المواقع والخدمات المحلية تعمل بدون VPN. وكل شيء آخر يمر عبر VPN.';

  @override
  String get routingRegionalDirectDescApps =>
      'المواقع والتطبيقات تعمل بدون VPN. وكل شيء آخر يمر عبر VPN.';

  @override
  String get routingRegionalDirectReady => 'تم تنزيل القوائم الكاملة';

  @override
  String get routingRegionalDirectPending =>
      'تُنزَّل القوائم تلقائيًا بعد اتصال VPN';

  @override
  String get routingRegionalDirectDownloading => 'جارٍ تنزيل القوائم…';

  @override
  String get routingRegionalDirectFailed =>
      'ستُنزَّل القوائم عند اتصال VPN التالي';

  @override
  String get routingRegionalDirectOff => 'إيقاف: كل المرور يمر عبر VPN';

  @override
  String routingRegionalDirectAppsCount(int count) {
    return 'التطبيقات التي تمر مباشرة: $count';
  }

  @override
  String get routingRegionalDirectVpnVisible =>
      'قد لا تزال بعض التطبيقات ترى أن VPN قيد التشغيل.';

  @override
  String get routingPackFilesTitle => 'الملفات:';

  @override
  String routingPackRegionTitle(String region) {
    return 'المواقع والبنوك المحلية ($region) — مباشرة';
  }

  @override
  String get routingPackRegionDesc =>
      'GitHub · RoscomVPN وSagerNet (البنوك والخدمات المحلية)';

  @override
  String get routingPackAdsTitle => 'حاظر الإعلانات والمتتبعات';

  @override
  String get routingPackAdsDesc => 'يحظر الإعلانات المزعجة ونطاقات التتبع';

  @override
  String get routingPackAiTitle => 'خدمات الذكاء الاصطناعي — عبر VPN';

  @override
  String get routingPackAiDesc => 'GitHub · SagerNet (ChatGPT، Claude، Gemini)';

  @override
  String get routingPackStreamingTitle =>
      'الفيديو والتواصل الاجتماعي — عبر VPN';

  @override
  String get routingPackStreamingDesc =>
      'GitHub · SagerNet (YouTube، Instagram، Discord)';

  @override
  String get routingPackProviderInlineTitle => 'قواعد المزوّد';

  @override
  String get routingPackProviderInlineDesc => 'قائمة التوجيه من اشتراكك';

  @override
  String get routingPackProviderDefaultDesc =>
      'حزمة قواعد تُحدَّث تلقائيًا من مزوّدك';

  @override
  String get routingPackStatusReady => '.srs جاهز';

  @override
  String get routingPackStatusPending => 'تتزامن عند الاتصال';

  @override
  String get routingPackStatusLkg => 'مخزنة (LKG)';

  @override
  String get routingPackStatusFailed => 'فشلت المزامنة';

  @override
  String get routingPackStatusInline => 'مدمجة';

  @override
  String get routingQuickInputHint => 'ابحث عن موقع أو أضفه (sber.ru، youtube)';

  @override
  String routingCheckResultProxy(String domain) {
    return '$domain يمر الآن عبر VPN';
  }

  @override
  String routingCheckResultDirect(String domain) {
    return '$domain يمر الآن مباشرة';
  }

  @override
  String routingCheckResultBlock(String domain) {
    return '$domain محظور الآن';
  }

  @override
  String get routingCheckSourceUser => 'بحسب قاعدتك';

  @override
  String routingCheckSourcePack(String pack) {
    return 'بحسب حزمة «$pack»';
  }

  @override
  String get routingCheckSourceMode => 'بحسب وضع التوجيه النشط';

  @override
  String get routingQuickActionProxy => 'عبر VPN';

  @override
  String get routingQuickActionDirect => 'مباشر';

  @override
  String get routingQuickActionBlock => 'حظر';

  @override
  String routingServiceGroupHint(String service, int count) {
    return 'تم اكتشاف $service — ستُضاف كل النطاقات $count وشبكات CDN';
  }

  @override
  String routingQuickAdded(String target) {
    return 'تمت الإضافة: $target';
  }

  @override
  String get routingProviderSuggestionTitle =>
      'يقترح مزودك إعدادات مختلفة للنفق المنفصل. هل تطبقها؟';

  @override
  String get routingProviderSuggestionApply => 'تطبيق إعدادات المزود';

  @override
  String get routingProviderSuggestionKeep => 'الإبقاء على إعداداتي';

  @override
  String routingRulesSkippedOnLoad(int count) {
    return 'تعذرت قراءة بعض القواعد المحفوظة: تم تخطي أو تصحيح $count إدخال. يرجى مراجعة قائمة القواعد.';
  }

  @override
  String routingInlineLimitOverflow(int dropped, int limit) {
    return 'لم تتسع بعض القواعد للحد: تم تخطي $dropped إدخالًا (الحد $limit). اختصر القائمة أو أوقف بعض القواعد.';
  }

  @override
  String get routingEmptyExceptions =>
      'لا يوجد شيء هنا بعد. أضف موقعًا من الأعلى.';

  @override
  String get networkRoamingTitle => 'الشبكات والتجوال';

  @override
  String get networkRoamingSubtitle => 'تبديل الشبكات الذكي';

  @override
  String get networkRoamingAutoNote =>
      'تختار Fetu الشبكة والقناة وMTU من تلقاء نفسها';

  @override
  String get networkKindShortWifi => 'Wi-Fi';

  @override
  String get networkKindShortCellular => 'جوال';

  @override
  String get networkKindShortEthernet => 'إيثرنت';

  @override
  String get networkKindShortOther => 'شبكة';

  @override
  String get networkKindShortNone => 'غير متصل';

  @override
  String get settingsBackgroundProtectionTitle => 'العمل في الخلفية';

  @override
  String get settingsBackgroundProtectionSubtitle =>
      'استثناء موفر البطارية والتشغيل التلقائي';

  @override
  String get settingsBackgroundProtectionValue => 'فتح';

  @override
  String get networkRoamingCurrentTitle => 'الشبكة الحالية';

  @override
  String get networkRoamingSmartTitle => 'التسليم الذكي للشبكة';

  @override
  String get networkRoamingSmartDesc => 'تبديل سلس بين Wi-Fi وبيانات الجوال';

  @override
  String get networkRoamingCellularStealthTitle => 'حماية شبكة الجوال';

  @override
  String get networkRoamingCellularStealthDesc => 'قناة موثوقة عند حظر UDP';

  @override
  String get networkRoamingTrustedTitle => 'اعتمد الشبكة الحالية';

  @override
  String get networkRoamingTrustedDesc => 'ضع علامة على هذه الشبكة كموثوقة';

  @override
  String get networkRoamingMakeTrusted => 'وضع علامة موثوقة';

  @override
  String get networkRoamingIsTrusted => 'شبكة موثوقة (نشطة)';

  @override
  String networkRoamingMtuLabel(int mtu) {
    return 'MTU: $mtu';
  }

  @override
  String get networkRoamingMtuAuto => 'تلقائي';

  @override
  String get networkRoamingCaptiveDetected =>
      'تحذير: تم اكتشاف بوابة تسجيل دخول Wi-Fi';

  @override
  String get networkRoamingHistoryTitle => 'سجل الشبكات وذاكرتها';

  @override
  String get networkRoamingHistoryEmpty => 'لم يُسجَّل أي سجل شبكات بعد';

  @override
  String get networkRoamingClearHistory => 'مسح ذاكرة الشبكات';

  @override
  String get networkRoamingHistoryCleared => 'تم مسح ذاكرة الشبكات';

  @override
  String get networkRoamingStatusActive => 'تشغيل';

  @override
  String get networkRoamingStatusOff => 'إيقاف';

  @override
  String get appNameFull => 'Fetu';

  @override
  String get settingsAboutCoreTitle => 'محرك الشبكة';

  @override
  String get settingsAboutProtocolsTitle => 'البروتوكولات';

  @override
  String get aboutTermsTitle => 'شروط الاستخدام';

  @override
  String get aboutPrivacyTitle => 'سياسة الخصوصية';

  @override
  String get legalLinkUnavailable => 'تعذر فتح المستند في المتصفح.';

  @override
  String get subscriptionDisclosureTitle => 'بيانات الاشتراك';

  @override
  String get subscriptionDisclosureBody =>
      'عند التحميل أو التحديث، ترسل Fetu للمزوّد رابط الاشتراك ومعرّف تثبيت عشوائيًا وإصدار النظام.';

  @override
  String get subscriptionDisclosureConfirm => 'السماح';

  @override
  String get vpnDisclosureTitle => 'كيف يعمل VPN';

  @override
  String get vpnDisclosureBody =>
      'يوجّه VPN أندرويد المرور عبر الخادم الذي اخترته. يرى المزوّد عنوان IP؛ ولا ترسل Fetu السجل للمطوّر.';

  @override
  String get vpnDisclosureConfirm => 'متابعة';

  @override
  String get aboutLicensesTitle => 'تراخيص المصادر المفتوحة';

  @override
  String get networkKindWifi => 'شبكة Wi-Fi';

  @override
  String networkKindWifiNamed(String ssid) {
    return 'Wi-Fi ($ssid)';
  }

  @override
  String get networkKindCellular => 'بيانات الجوال';

  @override
  String get networkKindEthernet => 'شبكة سلكية';

  @override
  String get networkKindOther => 'شبكة أخرى';

  @override
  String get networkKindNone => 'لا يوجد اتصال';

  @override
  String networkRoamingHistoryBest(String protocol, int count) {
    return 'الأفضل: $protocol · $count عينة';
  }

  @override
  String get homeConnectHint =>
      'اضغط على خادم لتشغيل VPN. اضغط عليه مجددًا لإيقافه.';

  @override
  String get homeConnectHintGotIt => 'فهمت';

  @override
  String get homeStatPing => 'البينغ';

  @override
  String get popoverMoreRules => 'القواعد والمواقع';

  @override
  String get popoverMoreNetworks => 'الشبكة الحالية والسجل';

  @override
  String get settingsSplitTitle => 'تقسيم النفق';

  @override
  String get routingSectionLists => 'قوائم جاهزة';

  @override
  String get routingSectionMySites => 'مواقعي';

  @override
  String routingSectionProviderNamed(String name) {
    return 'قوائم $name';
  }

  @override
  String get routingListsHintGlobal =>
      'كل المرور يمر عبر VPN. يمكنك تشغيل حظر الإعلانات هنا.';

  @override
  String get routingListsHintSmart =>
      'القوائم المفعّلة تمر مباشرة أو تُحظر، وكل شيء آخر يستخدم VPN.';

  @override
  String get routingListsHintSelective =>
      'القوائم المفعّلة ومواقعك فقط تمر عبر VPN. وكل شيء آخر مباشر.';

  @override
  String get routingPackInactive => 'غير مستخدمة في هذا الوضع';

  @override
  String get routingNoProviderLists =>
      'هذا المزوّد لا يوفر قوائم خاصة به — تُستخدم قوائم Fetu المدمجة.';

  @override
  String get settingsSubAutoUpdateTitle => 'تحديثات الاشتراك';

  @override
  String get settingsSubAutoUpdateSubtitle => 'يحدّث الخوادم بنفسه';

  @override
  String get subAutoUpdateAutoShort => 'المزوّد';

  @override
  String get subAutoUpdateAutoTitle => 'افتراضي المزوّد (تلقائي)';

  @override
  String get subAutoUpdateAutoHint =>
      'يستخدم فاصل المزوّد (احتياطي ساعة واحدة)';

  @override
  String get subAutoUpdateOffShort => 'إيقاف';

  @override
  String get subAutoUpdateOffTitle => 'إيقاف';

  @override
  String get subAutoUpdateOffHint => 'تحديث يدوي فقط';

  @override
  String get subAutoUpdate30mShort => '30m';

  @override
  String get subAutoUpdate30mTitle => 'كل ٣٠ دقيقة';

  @override
  String get subAutoUpdate1hShort => '1h';

  @override
  String get subAutoUpdate1hTitle => 'كل ساعة';

  @override
  String get subAutoUpdate90mShort => '1.5h';

  @override
  String get subAutoUpdate90mTitle => 'كل ١.٥ ساعة';

  @override
  String get subAutoUpdate2hShort => '2h';

  @override
  String get subAutoUpdate2hTitle => 'كل ساعتين';

  @override
  String get subAutoUpdate6hShort => '6h';

  @override
  String get subAutoUpdate6hTitle => 'كل ٦ ساعات';

  @override
  String get subAutoUpdate12hShort => '12h';

  @override
  String get subAutoUpdate12hTitle => 'كل ١٢ ساعة';

  @override
  String get subAutoUpdate24hShort => '24h';

  @override
  String get subAutoUpdate24hTitle => 'كل ٢٤ ساعة';

  @override
  String subAutoUpdateLastUpdated(String time) {
    return 'آخر تحديث: $time';
  }

  @override
  String get subUpdatedJustNow => 'حُدِّث الآن';

  @override
  String get subUpdatedOneMinuteAgo => 'حُدِّث قبل دقيقة';

  @override
  String subUpdatedMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'حُدِّث قبل $minutes دقيقة',
      one: 'حُدِّث قبل $minutes دقيقة',
    );
    return '$_temp0';
  }

  @override
  String get subUpdatedOneHourAgo => 'حُدِّث قبل ساعة';

  @override
  String subUpdatedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'حُدِّث قبل $hours ساعة',
      one: 'حُدِّث قبل $hours ساعة',
    );
    return '$_temp0';
  }

  @override
  String get subUpdatedYesterday => 'حُدِّث أمس';

  @override
  String subUpdatedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'حُدِّث قبل $days يوم',
      one: 'حُدِّث قبل $days يوم',
    );
    return '$_temp0';
  }

  @override
  String subUpdatedMinutesAgoShort(int minutes) {
    return 'حُدِّث قبل $minutes دقيقة';
  }

  @override
  String subUpdatedHoursAgoShort(int hours) {
    return 'حُدِّث قبل $hours ساعة';
  }

  @override
  String subUpdatedDaysAgoShort(int days) {
    return 'حُدِّث قبل $days يوم';
  }

  @override
  String get connectionErrorKillSwitchActive =>
      'انقطع VPN — أُوقف الإنترنت لحماية عنوان IP.';

  @override
  String get connectionErrorKillSwitchUnavailable =>
      'تعذر تشغيل حظر الشبكة. أعد الاتصال أو تحقق من إعدادات VPN في النظام.';

  @override
  String get connectionErrorOperatorRestricted =>
      'شبكتك تسمح الآن بمرور جزء فقط من الإنترنت. هذا ليس خطأ Fetu: جرّب Wi‑Fi أو نقطة دخول أخرى إن كان مزوّدك يوفرها.';

  @override
  String get connectionErrorChannelsExhausted =>
      'توقفت جميع قنوات هذا الخادم عن الاستجابة. أعد الاتصال أو اختر خادمًا آخر.';

  @override
  String get killSwitchBannerTitle => 'توقف الإنترنت لسلامتك';

  @override
  String get killSwitchBannerSubtitle =>
      'سقط VPN بشكل غير متوقع، لذا الإنترنت متوقف — لن يتسرب عنوان IP الحقيقي. أعد الاتصال أو أوقف الحماية.';

  @override
  String get killSwitchBannerUnlockAction => 'قطع الاتصال وفتح الشبكة';

  @override
  String get settingsKillSwitchTitle => 'الحماية من التسريب';

  @override
  String get settingsKillSwitchSubtitle => 'يوقف الإنترنت إذا انقطع VPN';

  @override
  String get settingsKillSwitchNeedsService =>
      'يتطلب تثبيت «لجميع المستخدمين» — شغّل مثبّت Fetu مرة أخرى';

  @override
  String get settingsKillSwitchServiceUnavailable =>
      'خدمة Fetu لا تستجيب. أعد تشغيل التطبيق أو الكمبيوتر';

  @override
  String get settingsKillSwitchUnsupportedPlatform =>
      'غير مدعوم على هذه المنصة';

  @override
  String get settingsKillSwitchForcedHint => 'مفعّلة بواسطة وضع القصوى';

  @override
  String get settingsKillSwitchToggleTitle => 'حظر الشبكة بدون VPN';

  @override
  String get settingsKillSwitchChangePending => 'جارٍ تطبيق الإعداد…';

  @override
  String get settingsKillSwitchChangeFailed =>
      'تعذر تغيير حظر الشبكة. حاول مجددًا.';

  @override
  String get settingsKillSwitchSystemTitle => 'إذا أغلق الهاتف Fetu';

  @override
  String get settingsKillSwitchSystemShortLocked => 'تشغيل';

  @override
  String get settingsKillSwitchSystemShortPartial => 'جزئي';

  @override
  String get settingsKillSwitchSystemShortOff => 'إيقاف';

  @override
  String get settingsKillSwitchSystemHintLocked =>
      'تشغيل · تبقى الحماية حتى عند إغلاق Fetu';

  @override
  String get settingsKillSwitchSystemHintAlwaysOn =>
      'جزئي · فعّل حظر الاتصالات بدون VPN في أندرويد';

  @override
  String get settingsKillSwitchSystemHintOff =>
      'إيقاف · يحمي فقط أثناء تشغيل Fetu';

  @override
  String get settingsKillSwitchSystemAppBypassTitle => 'التطبيقات المباشرة';

  @override
  String get settingsKillSwitchSystemAppBypassValue => 'ستتوقف عن العمل';

  @override
  String get networkRoamingCaptiveAutoPauseTitle =>
      'إيقاف مؤقت تلقائي عند تسجيل دخول Wi-Fi';

  @override
  String get networkRoamingCaptiveAutoPauseDesc =>
      'يتوقف VPN مؤقتًا في صفحات تسجيل دخول Wi-Fi ويستأنف تلقائيًا';

  @override
  String get captiveBannerTitle => 'يلزم تسجيل دخول Wi-Fi';

  @override
  String captiveBannerNamedTitle(String ssid) {
    return 'شبكة Wi-Fi \"$ssid\" تتطلب تسجيل الدخول';
  }

  @override
  String get captiveBannerSubtitleNeedPause =>
      'لا يمكن تحميل صفحات تسجيل الدخول أثناء تشغيل VPN. أوقف الحماية مؤقتًا لإكمال تسجيل الدخول.';

  @override
  String get captiveBannerSubtitleKillSwitch =>
      'Kill Switch مفعّل. اضغط أدناه لإيقاف الحماية مؤقتًا حتى تتمكن من تسجيل الدخول إلى Wi-Fi.';

  @override
  String get captiveBannerActionPause => 'إيقاف VPN مؤقتًا وتسجيل الدخول';

  @override
  String get captiveBannerSubtitleSystemLockdown =>
      'يحظر أندرويد تسجيل الدخول إلى Wi-Fi خارج VPN. افتح إعدادات VPN في النظام لإدارة الحظر.';

  @override
  String get captiveBannerActionVpnSettings => 'إعدادات VPN';

  @override
  String get captiveBannerSubtitlePaused =>
      'تم إيقاف VPN مؤقتًا لتسجيل الدخول إلى Wi-Fi — ستستأنف الحماية تلقائيًا بعد فتح الوصول.';

  @override
  String get captiveBannerActionResume => 'استئناف VPN';

  @override
  String get captiveBannerDismiss => 'إغلاق';

  @override
  String get settingsDnsTitle => 'DNS والتصفية';

  @override
  String get settingsDnsSubtitle => 'فلتر الإعلانات والتتبع';

  @override
  String get dnsSheetTitle => 'خوادم DNS والحماية';

  @override
  String get dnsSheetSubtitle =>
      'يخفي المواقع التي تزورها عن مزوّدك وعن شبكات Wi-Fi الخارجية';

  @override
  String get dnsActiveCardLabel => 'نشط الآن';

  @override
  String dnsFallbackSummary(String name) {
    return 'احتياطي: $name';
  }

  @override
  String get dnsSourceSubscription => 'يُستخدم DNS الاشتراك';

  @override
  String get dnsSourceUser => 'اختيارك';

  @override
  String get dnsSourceCustom => 'عنوانك';

  @override
  String get dnsSourceBadgeSubscription => 'من الاشتراك';

  @override
  String get dnsFallbackAutoTag => 'تلقائي';

  @override
  String get dnsJurisdictionUs => 'الولايات المتحدة';

  @override
  String get dnsJurisdictionCh => 'سويسرا';

  @override
  String get dnsJurisdictionCy => 'قبرص';

  @override
  String get dnsJurisdictionCa => 'كندا';

  @override
  String get dnsJurisdictionEu => 'الاتحاد الأوروبي';

  @override
  String get dnsJurisdictionGr => 'اليونان';

  @override
  String get dnsJurisdictionRu => 'روسيا';

  @override
  String get dnsJurisdictionAt => 'النمسا';

  @override
  String get dnsJurisdictionDk => 'الدنمارك';

  @override
  String get dnsJurisdictionDe => 'ألمانيا';

  @override
  String get dnsJurisdictionRuEu => 'روسيا / الاتحاد الأوروبي';

  @override
  String get dnsJurisdictionOwn => 'خاصتك';

  @override
  String dnsSubscriptionPresentOverridden(String name) {
    return 'لدى الاشتراك DNS خاص به ($name)، لكن يُستخدم اختيارك الآن.';
  }

  @override
  String dnsSubscriptionPresentActive(String name) {
    return 'يُستخدم DNS الاشتراك ($name). بدّل الوضع أعلاه لاستخدام DNS الخاص بك.';
  }

  @override
  String get dnsConflictTitle => 'أي DNS يفوز';

  @override
  String get dnsConflictAlwaysUser => 'اختياري';

  @override
  String get dnsConflictAlwaysUserHint => 'استخدم دائمًا الخادم المحدد أدناه';

  @override
  String get dnsConflictSubscriptionFirst => 'من الاشتراك';

  @override
  String get dnsConflictSubscriptionFirstHint =>
      'استخدم DNS الاشتراك إن وُجد، وإلا فالمحدد أدناه';

  @override
  String get dnsCategoryAll => 'الكل';

  @override
  String get dnsCategoryGeneral => 'سريع';

  @override
  String get dnsCategoryAdblock => 'حظر الإعلانات';

  @override
  String get dnsCategorySecurity => 'الأمان';

  @override
  String get dnsCategoryFamily => 'العائلة';

  @override
  String get dnsCategoryRegional => 'مستقل';

  @override
  String get dnsCategoryCustom => 'مخصص / NextDNS';

  @override
  String get dnsBadgeNoLogs => 'بلا سجلات';

  @override
  String get dnsBadgeAdBlock => 'حظر الإعلانات';

  @override
  String get dnsBadgeSecurity => 'حماية البرمجيات الخبيثة';

  @override
  String get dnsBadgeFamilySafe => 'آمن للعائلة';

  @override
  String get dnsBadgeFast => 'سريع';

  @override
  String get dnsBadgeDnssec => 'ضد الانتحال';

  @override
  String get dnsBadgeCensorFree => 'بلا تصفية';

  @override
  String get dnsNextDnsIdLabel => 'معرّف ملف NextDNS';

  @override
  String get dnsNextDnsIdHint => 'مثال: a1b2c3 (من لوحة my.nextdns.io)';

  @override
  String get dnsNextDnsInvalidId =>
      'أدخل معرّف ملف NextDNS صالحًا (٤–٢٤ حرفًا/رقمًا)';

  @override
  String get dnsCustomAddressLabel => 'عنوان DNS (DoH / DoT / DoQ / IP)';

  @override
  String get dnsCustomAddressHint =>
      'https://dns.example.com/dns-query أو tls://... أو IP';

  @override
  String get dnsCustomInvalidAddress =>
      'أدخل URI صالحًا https:// أو tls:// أو quic:// أو h3:// أو عنوان IPv4/IPv6';

  @override
  String get dnsCustomApply => 'تطبيق';

  @override
  String get dnsProviderFromSubscription => 'DNS الاشتراك';

  @override
  String get dnsVariantStandard => 'قياسي';

  @override
  String get dnsVariantDefault => 'افتراضي';

  @override
  String get dnsVariantUnfiltered => 'بلا تصفية';

  @override
  String get dnsVariantAdblock => 'حاظر الإعلانات';

  @override
  String get dnsVariantSecurity => 'الأمان';

  @override
  String get dnsVariantFamily => 'العائلة';

  @override
  String get dnsVariantAdult => 'فلتر البالغين';

  @override
  String get dnsVariantSecured => 'مؤمَّن';

  @override
  String get dnsVariantEcs => 'سريع قريب منك';

  @override
  String get dnsVariantHome => 'المنزل';

  @override
  String get dnsVariantBasic => 'أساسي';

  @override
  String get dnsVariantSafe => 'آمن';

  @override
  String get dnsVariantProtective => 'وقائي (EU)';

  @override
  String get dnsVariantProfile => 'ملف مخصص';

  @override
  String get dnsVariantCustom => 'رابط مخصص';

  @override
  String get dnsDescCloudflareStandard => 'سريع جدًا، بلا تصفية، بلا سجلات.';

  @override
  String get dnsDescAdguardUnfiltered => 'من AdGuard: سريع وآمن، بلا تصفية.';

  @override
  String get dnsDescGoogleDns => 'DNS سريع من Google مع حماية ضد الانتحال.';

  @override
  String get dnsDescQuad9Unsecured => 'غير ربحي سويسري. بلا حظر، بلا سجلات.';

  @override
  String get dnsDescControlDP0 => 'DNS مجاني من Control D. بلا فلاتر أو سجلات.';

  @override
  String get dnsDescDns4EuUnfiltered => 'DNS أوروبي مستقل. بلا تصفية أو سجلات.';

  @override
  String get dnsDescAdguardDefault => 'يحظر الإعلانات والتتبع في كل التطبيقات.';

  @override
  String get dnsDescControlDP2 =>
      'يحظر الإعلانات والتتبع والمواقع الخبيثة. بلا تسجيل.';

  @override
  String get dnsDescLibreDnsNoads =>
      'DNS أوروبي مستقل ومفتوح المصدر. يحظر الإعلانات والتتبع.';

  @override
  String get dnsDescDns4EuNoads =>
      'DNS أوروبي: يحظر الإعلانات والمواقع الخطرة.';

  @override
  String get dnsDescRethinkDns =>
      'DNS خاص مفتوح المصدر. يحظر الإعلانات والمتتبعات.';

  @override
  String get dnsDescQuad9Secured =>
      'غير ربحي سويسري. يحظر البرمجيات الخبيثة والتصيد.';

  @override
  String get dnsDescQuad9Ecs => 'مثل Quad9 Secured لكنه يختار خوادم أقرب إليك.';

  @override
  String get dnsDescCloudflareSecurity =>
      'DNS سريع جدًا. يحظر البرمجيات الخبيثة والتصيد.';

  @override
  String get dnsDescControlDP1 =>
      'Control D مجاني. يحظر المواقع الخطرة والمصابة.';

  @override
  String get dnsDescOpenDnsHome =>
      'DNS من Cisco، مجرّب منذ سنوات. يحظر التصيد.';

  @override
  String get dnsDescCleanBrowsingSecurity =>
      'DNS أمني: يحظر البرمجيات الخبيثة والمعدّنات والتصيد.';

  @override
  String get dnsDescDns4EuProtective =>
      'DNS أوروبي بحماية من التهديدات السيبرانية.';

  @override
  String get dnsDescYandexSafe =>
      'سريع في روسيا ورابطة الدول المستقلة. يحظر التصيد والمواقع المزيفة.';

  @override
  String get dnsDescAdguardFamily =>
      'يحظر الإعلانات ومواقع +18 ويفعّل البحث الآمن للأطفال.';

  @override
  String get dnsDescCloudflareFamily =>
      'يحظر المواقع الخبيثة والمحتوى للبالغين.';

  @override
  String get dnsDescCleanBrowsingFamily =>
      'فلتر صارم: +18 والوكلاء والبحث الآمن.';

  @override
  String get dnsDescCleanBrowsingAdult =>
      'يحظر محتوى البالغين والمواقع الخبيثة.';

  @override
  String get dnsDescControlDFamily =>
      'يحظر الإعلانات والبرمجيات الخبيثة ومواقع +18.';

  @override
  String get dnsDescOpenDnsFamily =>
      'DNS عائلي من Cisco: يحظر مواقع +18 والتصيد.';

  @override
  String get dnsDescYandexFamily =>
      'يحظر الإعلانات ومواقع +18 ويفعّل البحث الآمن.';

  @override
  String get dnsDescDigitaleGesellschaft =>
      'غير ربحي سويسري. بلا سجلات وبلا حظر.';

  @override
  String get dnsDescAppliedPrivacy =>
      'DNS نمساوي مستقل. بلا تصفية أو جمع بيانات.';

  @override
  String get dnsDescUncensoredDns => 'DNS دنماركي مستقل. بلا تصفية أو سجلات.';

  @override
  String get dnsDescDnsSb => 'مستقل: بلا سجلات، بلا تصفية.';

  @override
  String get dnsDescLibreDnsStandard =>
      'DNS مجتمعي أوروبي. بلا تصفية، بلا سجلات.';

  @override
  String get dnsDescYandexBasic =>
      'DNS سريع لروسيا ورابطة الدول المستقلة. بلا تصفية.';

  @override
  String get dnsDescComssOne => 'DNS إقليمي: يحظر الإعلانات والتهديدات.';

  @override
  String get dnsDescNextDns => 'ملفك: الصق المعرّف من my.nextdns.io.';

  @override
  String get dnsDescCustom => 'عنوانك: DoH أو DoT أو DoQ أو IP.';

  @override
  String get commonClose => 'إغلاق';

  @override
  String get trayShowWindow => 'فتح Fetu';

  @override
  String get trayQuit => 'خروج';

  @override
  String get settingsSectionDesktop => 'النظام وبدء التشغيل';

  @override
  String get settingsDesktopAutostartTitle => 'التشغيل التلقائي';

  @override
  String get settingsDesktopAutostartSubtitle =>
      'يبدأ عند تسجيل الدخول؛ والإغلاق يذهب إلى علبة النظام';

  @override
  String get settingsDesktopAutostartFailed =>
      'تعذر تحديث التشغيل عند تسجيل الدخول';

  @override
  String get actionClear => 'مسح';

  @override
  String get subQrToggleTorch => 'تشغيل/إيقاف المصباح';

  @override
  String get startupRecoveryTitle => 'تعذر تحميل تخزين التطبيق';

  @override
  String get startupRecoverySubtitle =>
      'ملف الإعدادات المحلي تالف أو مقفل بواسطة عملية أخرى.';

  @override
  String get startupRecoveryErrorLabel => 'الرمز الفني';

  @override
  String get startupRecoveryRetry => 'إعادة محاولة التشغيل';

  @override
  String get startupRecoveryReset => 'إعادة تعيين ذاكرة الإعدادات';

  @override
  String get startupRecoveryResetNote =>
      'ستبقى الاشتراكات والمفاتيح في التخزين الآمن.';

  @override
  String get diagnosticsCoreLogSection => 'سجل الأحداث';

  @override
  String get diagnosticsCoreLogSubtitle => 'بلا عناوين IP أو نطاقات أو مفاتيح';

  @override
  String get diagnosticsStartupWarningsTitle => 'تحذيرات بدء التشغيل';

  @override
  String get diagnosticsCoreLogEmpty => 'لا توجد أحداث محرك أو تحذيرات بعد';

  @override
  String get diagnosticsCoreLogRefresh => 'تحديث السجل';

  @override
  String get diagnosticsCoreLogCopy => 'نسخ السجل';

  @override
  String get diagnosticsCoreLogCopied => 'تم نسخ السجل المنقّح';

  @override
  String reportLineStartupWarnings(String warnings) {
    return 'تحذيرات بدء التشغيل: $warnings';
  }

  @override
  String get reportSectionCoreLogs => 'سجل المحرك (منقّح):';

  @override
  String get settingsUpdateCheckButton => 'التحقق من التحديثات';

  @override
  String get settingsUpdateOpenPlay => 'التحديثات في Google Play';

  @override
  String get settingsUpdateChecking => 'جارٍ التحقق من الإصدار…';

  @override
  String get settingsUpdateUpToDate => 'لديك أحدث إصدار';

  @override
  String settingsUpdateAvailable(String version) {
    return 'الإصدار $version متاح';
  }

  @override
  String get settingsUpdateDownload => 'تنزيل التحديث';

  @override
  String get settingsUpdateError => 'تعذر التحقق من التحديثات';

  @override
  String get settingsUpdateOpenReleases => 'افتح صفحة الإصدارات';

  @override
  String get subTooltipCabinet => 'الحساب والخطة';

  @override
  String get subCabinetFallbackSummary => 'ملخص الاشتراك';

  @override
  String subCabinetNodesCount(int count) {
    return 'الخوادم في الاشتراك: $count';
  }

  @override
  String subTrafficResetAt(String date) {
    return 'تُعاد تهيئة المرور في $date';
  }

  @override
  String get subManageDevicesAction => 'الأجهزة';

  @override
  String get subRenewAction => 'تجديد';

  @override
  String get subOpenLinkFailed => 'تعذر فتح الرابط';

  @override
  String get settingsLanBypassTitle => 'الشبكة المحلية';

  @override
  String get settingsLanBypassSubtitle => 'الراوتر والطابعة — مباشرة، بلا VPN';

  @override
  String get settingsIpv6Title => 'عناوين حديثة (IPv6)';

  @override
  String get settingsIpv6Subtitle =>
      'تسرّبات IPv6 محظورة بالفعل. فعّلها فقط إذا لم يُفتح موقع';

  @override
  String get settingsIpv6LockedStrict => 'معطّل بواسطة وضع القصوى';

  @override
  String get settingsAutoConnectTitle => 'الاتصال التلقائي';

  @override
  String get settingsAutoConnectSubtitle => 'الاتصال بـ VPN عند البدء';

  @override
  String get settingsAutoConnectOff => 'يدوي';

  @override
  String get settingsAutoConnectOnLaunchLabel => 'عند البدء';

  @override
  String get settingsAutoConnectUntrustedLabel => 'Wi-Fi غير موثوق';

  @override
  String get settingsAutoConnectBothLabel => 'البدء وWi-Fi';

  @override
  String get settingsAutoConnectLaunchTitle => 'عند فتح التطبيق';

  @override
  String get settingsAutoConnectLaunchHint => 'اتصل بآخر خادم فورًا';

  @override
  String get settingsAutoConnectUntrustedTitle =>
      'على شبكات Wi-Fi غير الموثوقة';

  @override
  String get settingsAutoConnectUntrustedHint =>
      'يُشغَّل VPN في أي شبكة Wi-Fi غير مألوفة';

  @override
  String networkRoamingTrustedHint(String name) {
    return 'تخطَّ الاتصال التلقائي على هذه الشبكة ($name)';
  }

  @override
  String get networkRoamingNoNetwork => 'لا توجد شبكة نشطة';

  @override
  String get networkRoamingMtuTitle => 'MTU مخصص';

  @override
  String networkRoamingMtuValue(int mtu) {
    return '$mtu بايت';
  }

  @override
  String get networkRoamingMtuHint =>
      'اخفضه إذا تعطلت الصفحات على شبكات الجوال';

  @override
  String get settingsAppsSplitTitle => 'التوجيه لكل تطبيق';

  @override
  String get settingsAppsSplitSubtitle => 'اختر التطبيقات التي تستخدم VPN';

  @override
  String settingsAppsSplitCount(int count) {
    return '$count قاعدة';
  }

  @override
  String get appsPickerTitle => 'التطبيقات (أندرويد)';

  @override
  String get appsPickerSearchHint => 'ابحث في التطبيقات…';

  @override
  String get appsPickerShowSystem => 'النظام';

  @override
  String get appsPickerLoading => 'جارٍ تحميل التطبيقات المثبتة…';

  @override
  String get appsPickerEmpty => 'لم يُعثر على تطبيقات مطابقة';

  @override
  String get appsPickerStateDefault => 'اتباع الوضع';

  @override
  String get appsPickerActionProxy => 'عبر VPN';

  @override
  String get appsPickerActionDirect => 'مباشر';

  @override
  String get appsPickerActionBlock => 'حظر';

  @override
  String get appsPickerActionServer => 'عبر الخادم';

  @override
  String get appsPickerActionServerTitle => 'عبر الخادم…';

  @override
  String get appsPickerActionServerHint =>
      'دائمًا عبر الخادم المحدد، بشكل منفصل عن بقية VPN';

  @override
  String get appsPickerServerPickTitle => 'أي خادم؟';

  @override
  String get appsPickerServerEmpty =>
      'لا توجد خوادم يمكن تثبيتها. أضف أو حدّث الاشتراك.';

  @override
  String get appsPickerServerUnavailable => 'الخادم غير متاح';

  @override
  String get appsPickerServerUnavailableHint =>
      'اختفت العقدة من الاشتراك أو أنها غير مدعومة. سينتظر التطبيق ولن يتصل بالإنترنت حتى تختار خادمًا آخر.';

  @override
  String get appsPickerServerStrictHint =>
      'اختيار خادم مخصص لا يعمل في وضع الحماية الكاملة';

  @override
  String get appsPickerActionDefault => 'إعادة تعيين';

  @override
  String get appsPickerGooglePlayNote =>
      'يعرض التطبيقات المثبتة التي تصل إلى الشبكة (متوافق مع Google Play).';

  @override
  String get strictIsolationTooltip => 'الحماية والخصوصية';

  @override
  String get settingsStrictIsolationTitle => 'الحماية الكاملة';

  @override
  String get settingsStrictIsolationSubtitle =>
      'كل الإنترنت عبر VPN فقط. يفعّل الحمايات الثلاث معًا';

  @override
  String get strictIsolationStatusActive => 'نشط';

  @override
  String get strictIsolationStatusOff => 'إيقاف';

  @override
  String get strictIsolationToggleTitle => 'الحماية الكاملة';

  @override
  String get strictIsolationToggleHint =>
      'كل الإنترنت يمر عبر VPN، بلا استثناءات';

  @override
  String get strictIsolationNoticePendingHint => 'تبدأ الحماية عند اتصال VPN.';

  @override
  String get strictIsolationNoticeOffHint => 'عادت قواعد التوجيه إلى العمل.';

  @override
  String get strictIsolationBlockLanTitle => 'الإخفاء عن أجهزة Wi-Fi';

  @override
  String get strictIsolationBlockLanHint =>
      'تختفي الطابعات والتلفاز؛ ويبقى إنترنت المنزل يعمل';

  @override
  String get strictIsolationPinIpTitle => 'راقب عنوانك';

  @override
  String get strictIsolationPinIpHint =>
      'يوقف الإنترنت إذا تغيّر العنوان أو البلد';

  @override
  String get strictIsolationStatusOffTitle => 'حماية قياسية';

  @override
  String get strictIsolationStatusOffHint =>
      'شبكتك المنزلية وقواعدك تعمل كالمعتاد';

  @override
  String get protectionStatusKillSwitchTitle => 'حظر الشبكة مفعّل';

  @override
  String get protectionStatusKillSwitchHint =>
      'إذا سقط VPN يتوقف الإنترنت فورًا';

  @override
  String get protectionStatusKillSwitchHoldTitle => 'توقف الإنترنت لسلامتك';

  @override
  String get protectionStatusKillSwitchHoldHint =>
      'سقط VPN. أعد الاتصال بخادم أو أوقف الحماية أدناه';

  @override
  String get protectionSummaryNormal => 'قياسي';

  @override
  String get protectionSummaryStrict => 'الحماية الكاملة';

  @override
  String get protectionSummaryIpv6Off => 'IPv6 متوقف';

  @override
  String get protectionSummaryIpv6On => 'IPv6 مفعّل';

  @override
  String get protectionEnvExitTitle => 'فحص العنوان والبيئة';

  @override
  String get protectionEnvDisconnectedHint =>
      'اتصل بـ VPN لفحص IP الخروج والبيئة';

  @override
  String get protectionEnvConnectedHint =>
      'نوع IP والمنطقة الزمنية ولغة الجهاز — اضغط للفحص';

  @override
  String get protectionEnvExitCheck => 'فحص';

  @override
  String get protectionEnvIpPinned => 'تم تثبيت IP';

  @override
  String get protectionEnvIpResidential => 'IP سكني';

  @override
  String get protectionEnvIpIsp => 'IP مزوّد الخدمة';

  @override
  String get protectionEnvIpDatacenter => 'مركز بيانات';

  @override
  String get protectionEnvIpUnknown => 'نوع IP غير معروف';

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
    return 'اللغة $lang ✓';
  }

  @override
  String protectionEnvLangMismatch(String lang, String country) {
    return 'اللغة $lang ≠ $country';
  }

  @override
  String get routingBypassLanStrictHint => 'يُتحكَّم به في «الحماية والخصوصية»';

  @override
  String get strictIsolationStatusWaitingTitle => 'الحماية الكاملة جاهزة';

  @override
  String get strictIsolationStatusWaitingHint =>
      'اتصل بـ VPN — تبدأ الحماية تلقائيًا';

  @override
  String get strictIsolationStatusCheckingTitle => 'جارٍ فحص الحماية…';

  @override
  String get strictIsolationStatusCheckingHint => 'يستغرق ذلك بضع ثوانٍ';

  @override
  String get strictIsolationStatusOkTitle => 'الحماية الكاملة مفعّلة';

  @override
  String strictIsolationStatusOkHint(String exit) {
    return 'كل المرور عبر VPN · $exit';
  }

  @override
  String get strictIsolationStatusWarnTitle => 'الحماية تعمل';

  @override
  String get strictIsolationStatusWarnDeviceHint =>
      'تختلف المنطقة الزمنية أو لغة الهاتف عن بلد الخادم — ليس تسرّبًا';

  @override
  String get strictIsolationStatusWarnDatacenterHint =>
      'خادم في مركز بيانات — قد تطلب بعض المواقع تحققًا إضافيًا';

  @override
  String get strictIsolationStatusUnverifiedTitle => 'الحماية الكاملة مفعّلة';

  @override
  String get strictIsolationStatusUnverifiedHint =>
      'اضغط لفحص عنوانك على الإنترنت';

  @override
  String get strictIsolationStatusMismatchTitle => 'تغيّر العنوان';

  @override
  String get strictIsolationStatusMismatchHint =>
      'الإنترنت متوقف — أكّد العنوان الجديد';

  @override
  String get strictIsolationStatusMismatchDisconnectedHint =>
      'توقف النفق — أكّد العنوان الجديد';

  @override
  String get strictIsolationVerifyNow => 'فحص مجددًا';

  @override
  String get strictIsolationMismatchTitle => 'تغيّر عنوان الإنترنت الخاص بك';

  @override
  String get strictIsolationDismissBanner => 'إغلاق الإشعار';

  @override
  String strictIsolationMismatchSubtitle(String prev, String next) {
    return 'سابقًا: $prev، الآن: $next. الإنترنت متوقف مؤقتًا حتى تؤكد العنوان الجديد.';
  }

  @override
  String strictIsolationMismatchDisconnectedSubtitle(String prev, String next) {
    return 'سابقًا: $prev، الآن: $next. تغيّر العنوان، لذا توقف VPN — أكّد العنوان الجديد.';
  }

  @override
  String get strictIsolationConfirmNewExit => 'تأكيد الخروج الجديد';

  @override
  String get cabinetStatusActive => 'نشط';

  @override
  String get cabinetStatusExpired => 'منتهي';

  @override
  String get cabinetStatusTrial => 'تجريبي';

  @override
  String get cabinetStatusLimited => 'محدود';

  @override
  String get cabinetStatusDisabled => 'معطّل';

  @override
  String get cabinetMetricTraffic => 'المرور';

  @override
  String get cabinetMetricDevices => 'الأجهزة';

  @override
  String get cabinetMetricExpires => 'صالح حتى';

  @override
  String get cabinetGroupCabinet => 'الحساب والبوت';

  @override
  String get cabinetGroupSupport => 'الدعم';

  @override
  String get cabinetGroupSocial => 'الشبكات الاجتماعية';

  @override
  String get cabinetGroupDocs => 'المستندات';

  @override
  String get cabinetGroupOther => 'الروابط';

  @override
  String get cabinetLinkConfirmTitle => 'فتح الموقع في المتصفح؟';

  @override
  String cabinetLinkConfirmBody(String host) {
    return 'سيُفتح $host خارج Fetu. لا تُدخل كلمات المرور أو بيانات البطاقة ما لم تثق بالموقع.';
  }

  @override
  String get cabinetLinkConfirmIdn =>
      'تحذير: يحتوي العنوان على أحرف غير معتادة — قد ينتحل الموقع موقعًا آخر.';

  @override
  String get cabinetLinkOpen => 'فتح';

  @override
  String get cabinetDevicesTitle => 'الأجهزة';

  @override
  String get cabinetDevicesEmpty => 'لا توجد أجهزة بعد';

  @override
  String get cabinetDevicesManage => 'إدارة الأجهزة';

  @override
  String get cabinetDeviceCurrent => 'هذا الجهاز';

  @override
  String cabinetDeviceLastSeen(String date) {
    return 'آخر ظهور: $date';
  }

  @override
  String get cabinetDeviceRename => 'إعادة تسمية';

  @override
  String get cabinetDeviceRenameTitle => 'اسم الجهاز';

  @override
  String get cabinetDeviceRemove => 'إزالة';

  @override
  String get cabinetDeviceRemoveTitle => 'إزالة الجهاز؟';

  @override
  String cabinetDeviceRemoveBody(String name) {
    return 'سيفقد «$name» الوصول إلى VPN وسيتحرر مقعد الخطة.';
  }

  @override
  String get cabinetDeviceAdd => 'إضافة جهاز';

  @override
  String get cabinetDeviceAddHint =>
      'ينشئ مفتاحًا منفصلًا لتلفزيون أو جهاز آخر.';

  @override
  String get cabinetDeviceIssued => 'تم إنشاء المفتاح';

  @override
  String get cabinetDeviceIssuedHint =>
      'افتح رابط الاشتراك هذا على الجهاز الجديد ولا تشاركه.';

  @override
  String get cabinetDeviceCopyLink => 'نسخ الرابط';

  @override
  String get cabinetErrUnavailable =>
      'الخدمة غير متاحة. تحقق من اتصالك وأعد المحاولة.';

  @override
  String get cabinetErrNotAllowed => 'لم يسمح المزوّد بهذا الإجراء.';

  @override
  String get cabinetErrNotFound => 'الجهاز غير موجود — حدّث القائمة.';

  @override
  String get cabinetErrRateLimited => 'طلبات كثيرة جدًا. انتظر دقيقة.';

  @override
  String get cabinetErrNoSlot =>
      'جميع مقاعد الخطة مشغولة. أزل جهازًا غير مستخدم.';

  @override
  String get cabinetErrInvalid => 'أعاد المزوّد استجابة غير متوقعة.';

  @override
  String get cabinetDevicePickReplace =>
      'جميع مقاعد الخطة مشغولة. اختر الجهاز الذي سيحل الجهاز الجديد محله';

  @override
  String get cabinetDeviceReplace => 'استبدال';

  @override
  String cabinetTrafficLeft(String amount) {
    return 'المتبقي $amount';
  }

  @override
  String get cabinetQuotaExhausted => 'تم الوصول إلى الحد';

  @override
  String cabinetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'متبقٍ $days يوم',
      one: 'متبقٍ $days يوم',
    );
    return '$_temp0';
  }

  @override
  String get cabinetExpiresToday => 'ينتهي اليوم';

  @override
  String get cabinetExpiredNote => 'منتهي';

  @override
  String get routingStrictActiveTitle => 'الحماية الصارمة نشطة';

  @override
  String get routingStrictActiveBody =>
      'كل المرور يمر عبر VPN فقط. قواعد التجاوز المحلية موقوفة — يبقى حظر الإعلانات نشطًا فقط.';

  @override
  String get routingSectionProviders => 'قواعد الخدمة';

  @override
  String get routingProviderAutoTitle => 'تلقائي (VPN النشط)';

  @override
  String routingProviderAutoDescActive(String name) {
    return 'القواعد النشطة: $name';
  }

  @override
  String get routingProviderAutoDescEmpty =>
      'يستخدم قواعد خدمة VPN التي تتصل بها';

  @override
  String get routingProviderBadgeActive => 'نشط';

  @override
  String get routingProviderBadgePinned => 'مثبّت';

  @override
  String get routingProviderPinAction => 'استخدام';

  @override
  String routingProviderDetailsLabel(int count) {
    return 'مضمّن ($count)';
  }

  @override
  String get routingProviderNoRulesDesc =>
      'هذه الخدمة ليس لديها قوائم مخصصة — قواعد Fetu الجغرافية نشطة';

  @override
  String get routingPackDownloadAction => 'تنزيل';

  @override
  String get routingPackRefreshAction => 'تحديث';

  @override
  String get routingPackDeleteAction => 'حذف';

  @override
  String get routingPackActionsTooltip => 'إجراءات';

  @override
  String get routingProviderSummaryReady => 'القائمة جاهزة ونشطة';

  @override
  String get routingProviderSummaryInline => 'قواعد الخدمة نشطة';

  @override
  String get routingProviderSummaryPending => 'تُحمَّل عند اتصال VPN';

  @override
  String get routingProviderSummaryLkg => 'تُستخدم القائمة المحفوظة';

  @override
  String get routingProviderSummaryFailed => 'تُحمَّل عند اتصال VPN';

  @override
  String get routingProviderSummaryDisabled => 'قائمة الخدمة معطّلة';

  @override
  String get routingProviderRemoveTooltip => 'إزالة القائمة';

  @override
  String get routingSectionGeoBases => 'قوائم جاهزة · GitHub';

  @override
  String get routingGeoNeedVpnNote => 'اتصل بـ VPN لتنزيل هذه القائمة';

  @override
  String routingGeoSummaryReady(int ready, int total) {
    return 'نُزِّلت من GitHub: $ready من $total';
  }

  @override
  String get routingGeoSummaryNeedDownload => 'تُنزَّل تلقائيًا بعد اتصال VPN';

  @override
  String get routingGeoSummaryFailed => 'اتصل بـ VPN لتنزيل هذه القوائم';

  @override
  String get routingGeoStatusReady => 'منزّلة';

  @override
  String get routingGeoStatusLkg => 'من الذاكرة';

  @override
  String get routingRegionSelectHint =>
      'اختر بلدك كي تمر المواقع والبنوك المحلية مباشرة';

  @override
  String get routingPackRknTitle => 'موارد غير متاحة مباشرة — عبر VPN';

  @override
  String get routingPackRknDesc =>
      'GitHub · RunetFreedom (النطاقات وعناوين IP المحظورة)';

  @override
  String get routingSectionBaseProtection => 'الحماية الأساسية والشبكة';

  @override
  String get routingSectionCustomLists => 'قوائم مخصصة (.srs)';

  @override
  String get routingCustomAddBtn => 'إضافة رابط .srs';

  @override
  String get routingCustomSheetTitle => 'قائمة قواعد مخصصة (.srs)';

  @override
  String get routingCustomSheetHint =>
      'الصق رابط HTTPS لقائمة .srs (مثلًا من GitHub أو من المزوّد).';

  @override
  String get routingCustomUrlLabel => 'رابط https://.../*.srs';

  @override
  String get routingCustomNameLabel => 'الاسم (اختياري)';

  @override
  String get routingCustomNameHint => 'مثال: ألعاب أو أخبار';

  @override
  String get routingCustomActionLabel => 'كيف تُوجَّه المواقع في هذه القائمة؟';

  @override
  String get routingCustomActionHint =>
      'ملف .srs يحتوي عناوين فقط، لذا اختر طريقة التعامل معها:';

  @override
  String get routingCustomActionProxyDesc =>
      'للمواقع المحظورة وتطبيقات التواصل والخدمات';

  @override
  String get routingCustomActionDirectDesc =>
      'للبنوك والمواقع المحلية والوصول المباشر السريع';

  @override
  String get routingCustomActionBlockDesc =>
      'لقوائم حظر الإعلانات واللافتات والمتتبعات';

  @override
  String get routingCustomStatusPending => 'تُحمَّل عبر VPN';

  @override
  String get routingCustomSubmitBtn => 'تنزيل وإضافة';

  @override
  String get routingCustomPasteBtn => 'لصق وإضافة';

  @override
  String get routingCustomErrEmpty => 'أدخل رابط HTTPS لملف .srs';

  @override
  String get routingCustomErrHttps => 'يُسمح فقط بروابط https:// الآمنة';

  @override
  String get routingCustomErrDuplicate => 'هذا الرابط مضاف بالفعل';

  @override
  String get routingCustomErrLimit => 'تم الوصول إلى حد القوائم المخصصة';

  @override
  String routingCustomSizeKb(int kb) {
    return '$kb KB';
  }

  @override
  String get routingCustomRefreshTooltip => 'تحديث الملف';

  @override
  String get routingCustomDeleteTooltip => 'إزالة القائمة';

  @override
  String get routingRuleAlreadyViaVpn => 'بالفعل عبر VPN';

  @override
  String get routingRuleAlreadyDirect => 'بالفعل مباشر';

  @override
  String get routingAppsConfiguredSection => 'المُهيَّأة';

  @override
  String get routingAppsCatalogSection => 'كل التطبيقات';

  @override
  String get routingAppsSystemSection => 'مكونات النظام';

  @override
  String get routingAppsSystemEmpty => 'لم تُعثر على تطبيقات شبكة نظام مخفية';

  @override
  String get routingAppActionDefaultHint => 'يتبع الوضع المحدد';

  @override
  String get routingAppActionDirectHint => 'دائمًا مباشر، بلا VPN';

  @override
  String get routingAppActionProxyHint => 'دائمًا عبر VPN (حتى المحلي)';

  @override
  String get routingAppActionBlockHint => 'حظر الوصول إلى الإنترنت';

  @override
  String get routingAppActionServerHint =>
      'دائمًا عبر الخادم المحدد، بشكل منفصل عن VPN الرئيسي';

  @override
  String get routingRuleUnavailableExit => 'الخادم غير متاح';

  @override
  String get desktopAppsHintExcept =>
      'اختر تطبيقًا — خدماته وكل عملية في مجلده تتبع هذه القاعدة.';

  @override
  String get desktopAppsHintOnly =>
      'ضع علامة على التطبيقات التي يجب أن تمر عبر VPN. الباقي يبقى مباشرًا.';

  @override
  String get desktopAppsSearchHint => 'ابحث في التطبيقات…';

  @override
  String get desktopAppsShowRunning => 'قيد التشغيل';

  @override
  String get desktopAppsLoading => 'جارٍ البحث عن التطبيقات…';

  @override
  String get desktopAppsEmpty => 'لم يُعثر على شيء';

  @override
  String get desktopAppsEmptyRunning =>
      'لا توجد تطبيقات قيد التشغيل تصل إلى الشبكة الآن';

  @override
  String get desktopAppsCatalogSection => 'البرامج';

  @override
  String get desktopAppsRunningSection => 'قيد التشغيل الآن';

  @override
  String desktopAppsProcessCount(int count) {
    return 'العمليات: $count';
  }

  @override
  String desktopAppsMoreProcesses(int count) {
    return '+$count أخرى';
  }

  @override
  String get desktopAppsRuleCovers => 'مضمّنة في القاعدة';

  @override
  String get desktopAppsIncludeFolder => 'كل العمليات في مجلد التطبيق';

  @override
  String get desktopAppsIncludeFolderHint =>
      'الخدمات والتحديثات والألعاب من مجلد التطبيق';

  @override
  String get desktopAppsRunningSubtitle => 'قيد التشغيل الآن';

  @override
  String get steamDirectPresetTitle => 'Steam والألعاب مباشرة';

  @override
  String get steamDirectPresetSubtitleApplyGames =>
      'سيمرّ Steam وتنزيل التحديثات والألعاب في مجلدات Steam دون المرور عبر VPN.';

  @override
  String get steamDirectPresetSubtitleApplyClientOnly =>
      'سيمرّ Steam وخدماته دون VPN. لم يتم العثور على مجلد الألعاب — يمكنك إضافته في قاعدة Steam أدناه.';

  @override
  String get steamDirectPresetSubtitleActiveGames =>
      'يمرّ Steam والتحديثات والألعاب في مجلدات Steam دون المرور عبر VPN.';

  @override
  String get steamDirectPresetSubtitleActiveClientOnly =>
      'يمرّ Steam دون VPN. مجلدات الألعاب غير مشمولة بالقاعدة.';

  @override
  String get routingSitesCatalogSection => 'مواقع شائعة';

  @override
  String get routingSitesCustomSection => 'موقع جديد';

  @override
  String routingSitesCatalogFooter(int count) {
    return 'أكثر من $count موقعًا في البحث — اكتب اسمًا أو نطاقًا أو لقبًا';
  }

  @override
  String routingSiteGroupSub(String domain, int count) {
    return '$domain · $count نطاقًا';
  }

  @override
  String get routingSiteActionDefaultHint => 'اتبع قواعد الوضع (إزالة القاعدة)';

  @override
  String get routingSiteNoCatalogMatch =>
      'غير موجود في الكتالوج — اكتب النطاق الكامل (مثل site.org)';

  @override
  String get realDelaySuccess => 'الاتصال يعمل';

  @override
  String get telemetryDetailsShow => 'كل المعلمات';

  @override
  String get telemetryDetailsHide => 'طي';

  @override
  String get diagnosticsReportShow => 'عرض نص التقرير';

  @override
  String get diagnosticsReportHide => 'إخفاء نص التقرير';

  @override
  String diagnosticsLogShowAll(int count) {
    return 'عرض الكل ($count)';
  }

  @override
  String get diagnosticsLogCollapse => 'طي السجل';

  @override
  String get diagnosticsLevelInfo => 'معلومة';

  @override
  String get diagnosticsLevelWarn => 'تحذير';

  @override
  String get diagnosticsLevelError => 'خطأ';

  @override
  String get diagnosticsLevelFatal => 'حرج';

  @override
  String get diagnosticsSourceStartup => 'بدء التشغيل';

  @override
  String get diagnosticsSourceCore => 'المحرك';

  @override
  String get diagnosticsSourceTunnel => 'النفق';

  @override
  String get diagnosticsSourceFailover => 'القنوات الاحتياطية';

  @override
  String get diagnosticsSourceFlutter => 'الواجهة';

  @override
  String get diagnosticsSourcePlatform => 'المنصة';

  @override
  String get diagnosticsSourceZone => 'أخطاء التطبيق';

  @override
  String get diagnosticsSourceStrictIsolation => 'الحماية الكاملة';

  @override
  String get diagnosticsSourceAutoConnect => 'الاتصال التلقائي';

  @override
  String get diagnosticsEventInitFailed => 'تعذر بدء أحد المكونات';

  @override
  String get diagnosticsEventBootstrapFailed => 'تعذر بدء التطبيق';

  @override
  String get diagnosticsEventTunnelConnected => 'تم توصيل النفق';

  @override
  String get diagnosticsEventTunnelDisconnected => 'تم فصل النفق';

  @override
  String get diagnosticsEventTunnelError => 'خطأ في النفق';

  @override
  String get diagnosticsEventTunnel => 'حدث في النفق';

  @override
  String get diagnosticsEventChannelsExhausted => 'كل القنوات غير متاحة';

  @override
  String get diagnosticsEventChannelSwitched => 'تم التبديل إلى قناة احتياطية';

  @override
  String get diagnosticsEventExitPinned => 'تم تثبيت عنوان الخروج';

  @override
  String get diagnosticsEventExitConfirmed => 'تم تأكيد عنوان الخروج';

  @override
  String get diagnosticsEventExitChanged => 'تغير عنوان الخروج';

  @override
  String get diagnosticsEventAutoConnectStarted => 'بدأ الاتصال التلقائي';

  @override
  String get diagnosticsEventAutoConnectSkipped => 'تم تخطي الاتصال التلقائي';

  @override
  String get diagnosticsEventCoreEvent => 'حدث في المحرك';

  @override
  String get diagnosticsEventCoreWarning => 'تحذير من المحرك';

  @override
  String get diagnosticsEventCoreError => 'خطأ في المحرك';

  @override
  String get diagnosticsEventCoreFatal => 'خطأ حرج في المحرك';

  @override
  String get diagnosticsEventFrameworkError => 'خطأ في الواجهة';

  @override
  String get diagnosticsEventPlatformError => 'خطأ في المنصة';

  @override
  String get diagnosticsEventUnhandledError => 'خطأ غير معالج';

  @override
  String get aboutTechnicalTitle => 'تفاصيل تقنية';

  @override
  String get aboutTechnicalSubtitle => 'المحرك والبروتوكولات المدعومة';

  @override
  String get insecureTlsBannerTitle => 'تم إضعاف التحقق من شهادة TLS';

  @override
  String get insecureTlsBannerSubtitle =>
      'تم تعطيل التحقق من الشهادة للخادم المحدد. قد يتم اعتراض المرور.';

  @override
  String get serverInsecureTlsTooltip => 'التحقق من شهادة TLS معطل';

  @override
  String get sensitiveContentUnavailable =>
      'حماية الشاشة غير متاحة. تم إخفاء المحتوى للحفاظ على الخصوصية.';

  @override
  String get sensitiveContentRetry => 'إعادة المحاولة';

  @override
  String get sensitiveContentCopyFailed =>
      'تعذر النسخ بأمان — لم تتم إضافة أي محتوى إلى الحافظة.';

  @override
  String get statusRestricted => 'مقيّد';

  @override
  String get homeErrorMore => 'المزيد';

  @override
  String get homeErrorSheetTitle => 'ما يمكنك تجربته';

  @override
  String get homeErrorActionFixTitle => 'إصلاح تلقائي';

  @override
  String get homeErrorActionFixSubtitle =>
      'يفحص الشبكة ويجرّب بروتوكولًا وDNS آخرين';

  @override
  String get homeErrorActionRetryTitle => 'إعادة المحاولة';

  @override
  String get homeErrorActionRetrySubtitle => 'الاتصال بنفس الخادم مرة أخرى';

  @override
  String get homeErrorActionCheckServersTitle => 'فحص جميع الخوادم';

  @override
  String get homeErrorActionCheckServersSubtitle =>
      'يضع نقطة خضراء على الخوادم المتاحة';

  @override
  String get homeErrorActionDismissTitle => 'حسنًا، إغلاق';

  @override
  String get homeErrorActionDismissSubtitle => 'إخفاء هذه الرسالة';

  @override
  String get homeErrorActionUnlockKillSwitch => 'فتح الشبكة';

  @override
  String get subStillLoading =>
      'لا يزال التطبيق يحمّل البيانات المحفوظة. حاول مرة أخرى بعد لحظة.';

  @override
  String get settingsCheckServersOnRefreshTitle => 'فحص الخوادم';

  @override
  String get settingsCheckServersOnRefreshSubtitle =>
      'إظهار الخوادم العاملة بعد التحديث';

  @override
  String get homeTourStepServer =>
      'اضغط على أي خادم لتشغيل VPN. اضغط عليه مجددًا لإيقافه.';

  @override
  String get homeTourStepProtocol =>
      'يمكنك اختيار بروتوكول آخر يدويًا هنا عندما يوفّر الخادم أكثر من بروتوكول.';

  @override
  String get homeTourStepRefreshTouch =>
      'اسحب القائمة للأسفل لتحديث الاشتراك وفحص الخوادم المتاحة فورًا.';

  @override
  String get homeTourStepRefreshDesktop =>
      'اضغط F5 (أو Ctrl+R) لتحديث القائمة وفحص الخوادم المتاحة فورًا.';

  @override
  String get homeTourNext => 'التالي';

  @override
  String get homeTourDone => 'حسنًا';

  @override
  String homeTourStepCounter(int current, int total) {
    return '$current من $total';
  }

  @override
  String get actionClose => 'إغلاق';

  @override
  String get actionDone => 'تم';

  @override
  String get subShareAction => 'مشاركة';

  @override
  String get subShareSheetTitle => 'مشاركة الاشتراكات';

  @override
  String get subShareSheetHint => 'حدد المزوّدين واختر طريقة الإرسال.';

  @override
  String get subShareSelectAll => 'الكل';

  @override
  String get subShareClearSelection => 'مسح';

  @override
  String get subSharePickAtLeastOne => 'اختر مزوّداً واحداً على الأقل.';

  @override
  String get subShareDeviceTv => 'تلفاز';

  @override
  String get subShareDeviceDesktop => 'حاسوب';

  @override
  String get subShareDeviceTablet => 'جهاز لوحي';

  @override
  String get subShareDevicePhone => 'هاتف';

  @override
  String get subShareSendTitleDesktop => 'إرسال إلى الكمبيوتر';

  @override
  String get subShareSendTitleTablet => 'إرسال إلى الجهاز اللوحي';

  @override
  String get subShareSendTitlePhone => 'إرسال إلى الهاتف';

  @override
  String get subShareManualLink => 'لصق رابط يدويًا';

  @override
  String get subShareBackToList => 'الاختيار من القائمة';

  @override
  String subShareFromDevice(String device) {
    return 'من «$device»';
  }

  @override
  String subShareConnectedTo(String device) {
    return 'متصل: $device';
  }

  @override
  String subShareFreeSlots(int count) {
    return 'الأماكن المتاحة: $count';
  }

  @override
  String get subShareLimitHint => 'بعض الاشتراكات لن تتسع (الحد 9 مزوّدين).';

  @override
  String get subShareWillUpdateBadge => 'سيتم تحديثه';

  @override
  String get subShareNewKeyBadge => 'مفتاح منفصل';

  @override
  String get subShareSharedLinkBadge => 'رابط مشترك';

  @override
  String subShareNearbyFound(String device) {
    return 'بالقرب: $device';
  }

  @override
  String get subShareNearbySendAction => 'اضغط لإرسال الاشتراكات';

  @override
  String get subShareNearbyReceiveAction => 'اضغط لاستلام الاشتراكات';

  @override
  String get subShareScanReceiverButton => 'مسح رمز QR للجهاز';

  @override
  String get subShareShowQrButton => 'عرض رمز QR للمشاركة';

  @override
  String get subShareNotReceiverQr =>
      'هذا ليس رمز استلام. افتح «استلام من الهاتف» على الجهاز الآخر.';

  @override
  String get subSharePullTitle => 'مشاركة الاشتراكات';

  @override
  String subSharePullCount(int count) {
    return 'المحدد: $count';
  }

  @override
  String get subSharePullHint => 'امسح هذا الرمز بجهاز آخر.';

  @override
  String get subShareVisibleNearby =>
      'ظاهر أيضاً بالقرب على شبكة Wi-Fi المنزلية';

  @override
  String get subShareWindowsFirewallHint =>
      'إذا تعذر الاتصال، اسمح لـ Fetu في جدار حماية Windows.';

  @override
  String get subShareSwitchToReceive => 'لا توجد كاميرا؟ اعرض QR';

  @override
  String get subShareSwitchToScan => 'المسح بالكاميرا';

  @override
  String get subSharePickOnSenderHint =>
      'اختر المزوّدين على الجهاز الآخر واضغط «إرسال».';

  @override
  String get subShareSendingTitle => 'جارٍ إرسال الاشتراكات…';

  @override
  String get subShareReceivingTitle => 'جارٍ استلام الاشتراكات…';

  @override
  String get subShareDoneTitle => 'تم';

  @override
  String get subShareStatusWaiting => 'بالانتظار';

  @override
  String get subShareStatusLoading => 'جارٍ التحميل…';

  @override
  String get subShareStatusAdded => 'تمت الإضافة';

  @override
  String get subShareStatusUpdated => 'تم التحديث';

  @override
  String get subShareStatusLimit => 'لا مساحة';

  @override
  String get subShareStatusFailed => 'فشل';

  @override
  String get subShareSasTitle => 'تحقق من الرمز';

  @override
  String get subShareSasHintSender =>
      'أكد إذا ظهرت نفس الأرقام الأربعة على الشاشة الأخرى.';

  @override
  String subShareSasHintReceiver(String device) {
    return 'يريد «$device» الاتصال. تحقق من الرمز.';
  }

  @override
  String get subShareSasConfirm => 'الرمز متطابق';

  @override
  String get subShareSasApprove => 'سماح';

  @override
  String get subShareSasDeclined => 'رُفض الاتصال على الجهاز الآخر.';

  @override
  String get subShareDiagOffline =>
      'لا يوجد Wi-Fi أو إيثرنت. اتصل بالشبكة المنزلية.';

  @override
  String get subShareDiagCellular =>
      'الهاتف على بيانات الجوال. فعّل Wi-Fi للإرسال.';

  @override
  String get subShareDiagIsolated =>
      'تمنع الشبكة التواصل بين الأجهزة. تحقق من نفس Wi-Fi أو جدار الحماية أو أرسل ملف .fetu.';

  @override
  String get subBundleExportTitle => 'ملف .fetu مشفر';

  @override
  String subBundleExportHint(int count) {
    return 'يُشفّر $count اشتراكاً. أرسل الملف والرمز بشكل منفصل.';
  }

  @override
  String get subBundleCodeLabel => 'رمز الحماية';

  @override
  String get subBundleRegenerateCode => 'رمز جديد';

  @override
  String get subBundleCodeCopied => 'تم نسخ الرمز';

  @override
  String get subBundleCodeTip => 'لا يمكن فتح الملف بدون هذا الرمز.';

  @override
  String get subBundleCodeTooShort => '8 أحرف على الأقل.';

  @override
  String get subBundleSaveButton => 'حفظ كملف .fetu';

  @override
  String get subBundleSaved => 'ملف .fetu جاهز';

  @override
  String get subBundleCreateFailed => 'تعذر إنشاء ملف .fetu.';

  @override
  String get subBundleUnlockTitle => 'ملف .fetu محمي';

  @override
  String get subBundleUnlockHint => 'أدخل رمز الحماية لفتح الاشتراكات.';

  @override
  String get subBundleUnlockButton => 'فتح';

  @override
  String get subBundleWrongCode => 'رمز خاطئ أو ملف تالف.';

  @override
  String subMultiFoundTitle(int count) {
    return 'تم العثور على $count اشتراك';
  }

  @override
  String subMultiImportButton(int count) {
    return 'إضافة ($count)';
  }

  @override
  String get subErrorLimitReached =>
      'تم بلوغ الحد (9 مزوّدين). احذف واحداً أولاً.';

  @override
  String get subShareDiagVpn =>
      'الـ VPN مفعّل وقد يعيق النقل عبر Wi-Fi المحلي. أوقفه مؤقتاً أو أرسل ملف .fetu.';

  @override
  String get subShareInterrupted =>
      'انقطع الاتصال. أعد المحاولة أو أرسل ملف .fetu.';

  @override
  String get subShareSasTimeout => 'انتهت مهلة التحقق أو انقطع الاتصال.';

  @override
  String get subShareStatusCancelled => 'أُلغي';

  @override
  String get subShareExpiredBadge => 'منتهية';

  @override
  String get subShareSendToDeviceButton => 'إرسال';

  @override
  String get subShareRetry => 'إعادة المحاولة';

  @override
  String get subShareReceiveMore => 'استلام المزيد';

  @override
  String get subShareConfirmBatchTitle => 'إضافة الاشتراكات؟';

  @override
  String subShareConfirmBatchBody(String device, int count) {
    return 'تم استلام $count اشتراك من \"$device\".';
  }

  @override
  String subShareConfirmPublicHost(String address) {
    return 'العنوان خارج شبكتك المنزلية: $address. هل تريد المتابعة؟';
  }

  @override
  String get subShareLookalikeShort => 'نطاق مشابه مشبوه';

  @override
  String get subBundleSavedUnconfirmed =>
      'أُرسل إلى المشاركة. أرسل الرمز بشكل منفصل.';

  @override
  String subBundleCodeReminder(String code) {
    return 'رمز الملف: $code';
  }

  @override
  String get subBundleCustomPassHint =>
      'احتفظ بهذا الرمز أو أدخل كلمة مرور خاصة (8+ أحرف).';

  @override
  String get subBundleShowCode => 'إظهار الرمز';

  @override
  String get subBundleHideCode => 'إخفاء الرمز';

  @override
  String get subBundleFileTooLarge => 'الملف كبير جداً (الحد 256 كيلوبايت).';

  @override
  String subMultiImportSummary(int added, int failed) {
    return 'أُضيف: $added، أخطاء: $failed';
  }

  @override
  String get subBundleUseCustomMode => 'كلمة مرور مخصصة (حساسة لحالة الأحرف)';

  @override
  String get templateGroupSemantics => 'نمط الحماية';

  @override
  String get templateSmartShort => 'المحلي مباشر';

  @override
  String get templateMaxShort => 'القصوى';

  @override
  String get templateListShort => 'قائمتي';

  @override
  String get templateSmartTitle => 'المحلي مباشر';

  @override
  String get templateSmartDescActive =>
      'البنوك والمواقع المحلية تتصل مباشرة، والباقي عبر VPN.';

  @override
  String get templateSmartDescPending =>
      'سيُطبّق عند الاتصال: البنوك والمواقع المحلية مباشرة والباقي عبر VPN.';

  @override
  String get templateMaxTitle => 'حماية كاملة';

  @override
  String get templateMaxDescActive =>
      'كل حركة الإنترنت تمر عبر VPN فقط دون استثناءات أو تسريب.';

  @override
  String get templateMaxDescPending =>
      'سيُطبّق عند الاتصال: كل حركة الإنترنت عبر VPN فقط دون استثناءات.';

  @override
  String get templateListTitle => 'قائمتي';

  @override
  String get templateListDescActive =>
      'المواقع والتطبيقات التي اخترتها فقط تمر عبر VPN.';

  @override
  String get templateListDescPending =>
      'سيُطبّق عند الاتصال: المواقع والتطبيقات المختارة فقط تمر عبر VPN.';

  @override
  String get templateListEmptyHint =>
      'القائمة فارغة حاليًا — أضف مواقع أو تطبيقات من إعدادات التوجيه وإلا فلن يمر شيء عبر VPN.';

  @override
  String get templatePartialHint =>
      'تعذر تغيير بعض الإعدادات. تحقّق من الحماية والتوجيه.';

  @override
  String get statusPaused => 'متوقف مؤقتًا';

  @override
  String get templateSmartNoticeActive => 'البنوك والمحلي خارج VPN';

  @override
  String get templateSmartNoticePending => 'المواقع المحلية ستتصل مباشرة';

  @override
  String get templateMaxNoticeActive => 'كل الترافيك عبر VPN';

  @override
  String get templateMaxNoticePending => 'سيمر كل شيء عبر VPN';

  @override
  String get templateListNoticeActive => 'القائمة فقط عبر VPN';

  @override
  String get templateListNoticePending => 'ستمر قائمتك فقط عبر VPN';

  @override
  String get pauseActionContinue => 'متابعة';

  @override
  String get pauseActionOpenNetwork => 'فتح الشبكة';

  @override
  String get pauseActionDismiss => 'إخفاء';

  @override
  String get pauseActionReconnect => 'إعادة الاتصال';

  @override
  String get pauseMismatchActive => 'تغيّر العنوان — الإنترنت متوقف.';

  @override
  String get pauseMismatchDisconnected =>
      'تغيّر العنوان — أكّد العنوان الجديد.';

  @override
  String get protectionShieldKillSwitchMaxHint => 'مفعّلة بواسطة وضع القصوى';

  @override
  String get protectionPrivacyDetailsTitle => 'تفاصيل الفحص';

  @override
  String protectionShieldModeSubtitle(String mode) {
    return 'الوضع: $mode';
  }

  @override
  String get protectionSummaryCustom => 'حماية إضافية مفعّلة';

  @override
  String get subActionRefreshHint => 'تنزيل أحدث قائمة للخوادم';

  @override
  String get serverHealthCheckHint => 'إظهار الخوادم التي تستجيب الآن';

  @override
  String get subShareActionHint => 'إرسال الاشتراك إلى جهاز آخر';

  @override
  String get subTooltipCabinetHint => 'الخطة وحركة البيانات والأجهزة';

  @override
  String get subActionRemoveHint => 'إزالة هذا المزوّد من الجهاز';

  @override
  String get settingsUpdateActionCheck => 'تحقق';

  @override
  String get settingsUpdateActionRetry => 'إعادة';

  @override
  String get settingsUpdateDownloadShort => 'تنزيل';

  @override
  String get settingsUpdateTapToDownload => 'اضغط للتنزيل';

  @override
  String updateBannerTitle(String version) {
    return 'الإصدار $version متاح';
  }

  @override
  String get updateBannerSubtitle => 'يتوفر تحديث جديد للتطبيق';

  @override
  String get updateBannerSubtitleVerified => 'التوقيع موثّق · يمكنك التحديث';

  @override
  String get updateBannerAction => 'تحديث';

  @override
  String get updateBannerDismiss => 'إخفاء إشعار التحديث';

  @override
  String get updateSheetTitle => 'يتوفر تحديث';

  @override
  String get updateSheetBody =>
      'ستُفتح صفحة الإصدار الرسمية — ستبقى إعداداتك واشتراكاتك محفوظة.';

  @override
  String get updateSheetVerifiedBadge => 'تم التحقق من توقيع بيانات الإصدار';

  @override
  String get updateSheetFallbackNote =>
      'نزّل الملف المناسب لجهازك من صفحة الإصدار على GitHub.';

  @override
  String get updateSheetLater => 'لاحقاً';

  @override
  String get settingsSignatureCopyTooltip => 'نسخ البصمة';

  @override
  String get settingsSignatureCopied => 'تم نسخ البصمة';

  @override
  String get cabinetSettingsTitle => 'إعدادات الجهاز';

  @override
  String get cabinetSettingsManagedNote =>
      'تُضبط حماية DNS والقوائم لهذا المفتاح من قبل المسؤول.';

  @override
  String get cabinetSettingsUnavailableNote =>
      'لم يُحمّل الخادم دليل الفلاتر بعد — إدارة الفلاتر غير متاحة.';

  @override
  String get cabinetSettingsProtectionSection => 'حماية DNS والإعلانات';

  @override
  String get cabinetSettingsListsTitle => 'قوائم التصفية';

  @override
  String get cabinetSettingsAllowTitle => 'عدم الحظر (استثناءات)';

  @override
  String get cabinetSettingsBlockTitle => 'حظر إضافي';

  @override
  String get cabinetSettingsSaved =>
      'تم الحفظ. تُطبّق التغييرات خلال ثوانٍ دون إعادة اتصال VPN.';

  @override
  String get cabinetSettingsTrafficTitle => 'وضع التوجيه';

  @override
  String get cabinetSettingsTrafficSmart => 'ذكي';

  @override
  String get cabinetSettingsTrafficFull => 'كامل';

  @override
  String get cabinetSettingsStrictDnsTitle => 'DNS صارم';

  @override
  String get cabinetSettingsStrictDnsHint => 'كل حركة DNS تمر عبر VPN فقط';

  @override
  String get cabinetSettingsDomainHint => 'example.com';

  @override
  String get cabinetSettingsAddDomain => 'إضافة نطاق';

  @override
  String get cabinetSettingsDomainInvalid => 'أدخل اسم نطاق، مثل example.com';

  @override
  String get cabinetSettingsDomainLimit => 'تم بلوغ حد نطاقات الاستثناء';

  @override
  String get cabinetErrManaged => 'يدير المسؤول إعدادات الحماية لهذا المفتاح.';

  @override
  String get cabinetErrListNotAllowed =>
      'هذه القائمة غير مسموحة وفق قواعد المزود.';

  @override
  String get cabinetDeviceSettings => 'إعدادات الجهاز';
}
