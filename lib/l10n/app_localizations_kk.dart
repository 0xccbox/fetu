// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kazakh (`kk`).
class AppLocalizationsKk extends AppLocalizations {
  AppLocalizationsKk([String locale = 'kk']) : super(locale);

  @override
  String get statusDisconnected => 'Ажыратылды';

  @override
  String get statusConnecting => 'Қосылуда';

  @override
  String get statusConnected => 'Қосылды';

  @override
  String get statusDisconnecting => 'Ажыратылуда';

  @override
  String get statusError => 'Қате';

  @override
  String get actionCancel => 'Бас тарту';

  @override
  String get actionSave => 'Сақтау';

  @override
  String get actionApply => 'Қолдану';

  @override
  String get actionRefresh => 'Жаңарту';

  @override
  String get notificationStatusConnected => 'VPN қосулы';

  @override
  String get notificationStatusConnecting => 'Қосылуда…';

  @override
  String get notificationStop => 'Тоқтату';

  @override
  String get notificationSpeedUnit => 'Mbps';

  @override
  String get notificationByteUnits => 'B,KB,MB,GB';

  @override
  String get settingsQuickTileManualHint =>
      'Жылдам параметрлерді ашып, Өңдеу түймесін басып, Fetu тақташасын ішіне сүйреңіз';

  @override
  String get settingsQuickTileAdd => 'Қосу';

  @override
  String get notificationQualityDegraded => 'Тұрақсыз';

  @override
  String get settingsNotificationsSubtitle =>
      'Жылдамдық пен Тоқтату түймесі бар хабарландыру карточкасы';

  @override
  String get settingsQuickTileSubtitle => 'Жылдам параметрлерден VPN қосу';

  @override
  String get settingsNotificationsOn => 'Қосулы';

  @override
  String get settingsQuickTileAdded => 'Тақташа қосылды';

  @override
  String get settingsQuickTileDone => 'Қосылды';

  @override
  String get settingsQuickTileAlreadyAdded =>
      'Тақташа жылдам параметрлерде бар';

  @override
  String get settingsNotificationsEnable => 'Қосу';

  @override
  String get settingsQuickTileTitle => 'Жылдам параметрлер тақташасы';

  @override
  String get settingsNotificationsTitle => 'Хабарландырулар';

  @override
  String get settingsSectionNotificationsAndQuickAccess =>
      'Хабарландырулар және жылдам қатынау';

  @override
  String get settingsSectionBackground => 'Фондық жұмыс';

  @override
  String get settingsBatteryProtectionTitle => 'Батарея үнемдегіш';

  @override
  String get settingsBatteryProtectionOnSubtitle => 'Фондық жұмыс шектеусіз';

  @override
  String get settingsBatteryProtectionOffSubtitle =>
      'Жүйенің VPN-ді жабуына жол бермеу';

  @override
  String get settingsBatteryProtectionOn => 'Қорғалған';

  @override
  String get settingsBatteryProtectionEnable => 'Қосу';

  @override
  String get settingsBatteryProtectionActiveInfo => 'Батарея қорғауы';

  @override
  String get settingsBatteryProtectionActiveValue => 'Белсенді';

  @override
  String get settingsBatteryProtectionOpenSystem => 'Батарея параметрлері';

  @override
  String get settingsAutostartTitle => 'Автозапуск';

  @override
  String get settingsAutostartSubtitle => 'Фонда іске қосуға рұқсат беру';

  @override
  String get settingsAutostartConfigure => 'Баптау';

  @override
  String get notificationPingUnit => 'ms';

  @override
  String get notificationQualityBad => 'Байланыс жоқ';

  @override
  String get homeTooltipSubscription => 'Жазылым';

  @override
  String get homeTooltipAnnouncement => 'Хабарлама';

  @override
  String get homeTooltipSplitTunnel => 'Бөлінген туннель';

  @override
  String get homeTooltipSettings => 'Параметрлер';

  @override
  String get homeTooltipToggleTheme => 'Тақырыпты ауыстыру';

  @override
  String get homeAppName => 'Fetu';

  @override
  String get homeMenu => 'Мәзір';

  @override
  String get homeStartTitle => 'Байланысты баптау';

  @override
  String get homeStartHint =>
      'Серверлер тізімін алу үшін провайдеріңізден сілтеме қосыңыз.';

  @override
  String get homeNoServerSelected => 'Сервер таңдалмаған';

  @override
  String get homeUnknownLocation => 'Орналасу көрсетілмеген';

  @override
  String get homeLoadingSubscription => 'Жазылым жүктелуде…';

  @override
  String get homeUpdatingSubscription => 'Жазылым жаңартылуда…';

  @override
  String get homeSubscriptionUpdated => 'Жазылым жаңартылды';

  @override
  String get homeServersAfterImport =>
      'Жазылым қосылғаннан кейін серверлер пайда болады.';

  @override
  String get homeEmptyTitle => 'Алғашқы жазылымыңызды қосыңыз';

  @override
  String get homeStatusEmptyHint => 'Әзірге сервер қосылмаған';

  @override
  String get homeRenewHint =>
      'Жазылымыңызды провайдеріңізден жаңартыңыз немесе жаңасын қосыңыз.';

  @override
  String get homeRestoreFailed => 'Сақталған жазылымды оқу мүмкін болмады';

  @override
  String get homeRestoreHint =>
      'Кілттер қоймасы ашылмады. «Қайталау» батырмасын басыңыз.';

  @override
  String get homeRetry => 'Қайталау';

  @override
  String get homeFix => 'Түзету';

  @override
  String get homeFixProgressTitle => 'Байланыс түзетілуде';

  @override
  String get homeFixProgressHint =>
      'Басқа протокол мен басқа DNS-ті біртіндеп сынаймыз. Кез келген уақытта бас тартуға болады.';

  @override
  String get homeFixCancel => 'Бас тарту';

  @override
  String get homeFixCancelling => 'Бас тартылуда…';

  @override
  String get homeFixDone => 'Дайын';

  @override
  String get homeFixStepRestriction =>
      'Оператор қатынауды шектеп жатқанын тексеру';

  @override
  String get homeFixStepDoor => 'Басқа кіру нүктесін сынау';

  @override
  String get homeFixStepProtocol => 'Басқа протоколды сынау';

  @override
  String get homeFixStepDns => 'Басқа DNS-ті сынау';

  @override
  String get homeFixStepStatusPending => 'күтуде';

  @override
  String get homeFixStepStatusRunning => 'орындалуда';

  @override
  String get homeFixStepStatusSucceeded => 'дайын';

  @override
  String get homeFixStepStatusFailed => 'көмектеспеді';

  @override
  String get homeFixStepStatusSkipped => 'өткізілді';

  @override
  String get homeFixOutcomeFixedDoor => 'Түзетілді: кіру нүктесі ауыстырылды.';

  @override
  String get homeFixOutcomeFixedProtocol =>
      'Түзетілді: басқа протоколға ауыстырылды.';

  @override
  String get homeFixOutcomeFixedDns =>
      'Түзетілді: DNS өзгертілді. Алдыңғысын Параметрлер → DNS ішінен қалпына келтіруге болады.';

  @override
  String get homeFixOutcomeNoInternet =>
      'Қазір интернет жоқ. Wi‑Fi немесе мобильді деректерді тексеріп, қайталаңыз.';

  @override
  String get homeFixOutcomeFailed =>
      'Түзету мүмкін болмады. Басқа сервер таңдаңыз немесе Wi‑Fi сынап көріңіз.';

  @override
  String get homeFixOutcomeCancelled => 'Түзетуден бас тартылды.';

  @override
  String get homeFixOutcomeTimedOut => 'Тым ұзақ уақыт алды. Қайталаңыз.';

  @override
  String get appLockGroupTitle => 'Қолданба қорғауы';

  @override
  String get appLockPinTitle => 'Кіру PIN коды';

  @override
  String get appLockPinSubtitleOn => 'Іске қосылғанда және оралғанда сұралады';

  @override
  String get appLockPinSubtitleOff =>
      'Fetu экранын кездейсоқ көзқарастан қорғайды';

  @override
  String get appLockOn => 'Қосулы';

  @override
  String get appLockOff => 'Өшірулі';

  @override
  String get appLockHideRecentsTitle => 'Соңғы қолданбаларда жасыру';

  @override
  String get appLockHideRecentsSubtitle =>
      'Скриншот пен терезе алдын ала қарауын блоктайды';

  @override
  String get appLockLockNow => 'Қазір құлыптау';

  @override
  String get appLockSheetTitle => 'PIN';

  @override
  String get appLockSheetIntro =>
      'PIN тек қолданба экранын жасырады. VPN, тақташа, виджет және хабарландырулар жұмысын жалғастырады.';

  @override
  String get appLockSheetHonest =>
      'Бұл кездейсоқ көзқарастан қорғайды, телефон криминалистикалық тексеруінен емес.';

  @override
  String get appLockSetPin => 'PIN орнату';

  @override
  String get appLockChangePin => 'PIN-ді өзгерту';

  @override
  String get appLockDisablePin => 'PIN-ді өшіру';

  @override
  String get appLockAskCurrent => 'Ағымдағы PIN-ді енгізіңіз';

  @override
  String get appLockAskNew => 'PIN таңдаңыз';

  @override
  String get appLockAskNewHint => '4–8 сан';

  @override
  String get appLockAskConfirm => 'PIN-ді қайталаңыз';

  @override
  String get appLockMismatch => 'PIN кодтар сәйкес келмейді';

  @override
  String get appLockInvalidPin => 'PIN 4–8 саннан тұруы керек';

  @override
  String get appLockWrongPin => 'Қате PIN';

  @override
  String appLockBlocked(int seconds) {
    return 'Тым көп әрекет. $seconds с кейін қайталаңыз.';
  }

  @override
  String get appLockContinue => 'Келесі';

  @override
  String get appLockSave => 'Сақтау';

  @override
  String get appLockCancel => 'Бас тарту';

  @override
  String get appLockClose => 'Жабу';

  @override
  String get appLockReturnTitle => 'Оралғанда PIN сұрау';

  @override
  String get appLockReturnImmediate => 'Бірден';

  @override
  String get appLockReturn1m => '1 минуттан кейін';

  @override
  String get appLockReturn5m => '5 минуттан кейін';

  @override
  String get appLockReturn15m => '15 минуттан кейін';

  @override
  String get appLockForgotSettingsHint =>
      'PIN-ді ұмыттыңыз ба? Оны қалпына келтіру мүмкін емес — тек Параметрлер → Жүйе арқылы толық қалпына келтіру.';

  @override
  String get appLockTitle => 'Fetu PIN кодымен құлыпталған';

  @override
  String get appLockEnterPin => 'PIN-іңізді енгізіңіз';

  @override
  String get appLockUnlock => 'Құлыптан шығару';

  @override
  String appLockPinDigits(int count, int max) {
    return '$max санның $count енгізілді';
  }

  @override
  String get appLockBackspace => 'Санды жою';

  @override
  String get appLockForgotPin => 'PIN-ді ұмыттыңыз ба?';

  @override
  String get appLockForgotTitle => 'Қолданбаны қалпына келтіру керек пе?';

  @override
  String get appLockForgotBody =>
      'PIN-ді қалпына келтіру мүмкін емес. Толық қалпына келтіру жазылымдарды, параметрлерді және VPN сессиясын жояды — бәрін қайта баптауға тура келеді.';

  @override
  String get appLockForgotConfirm => 'Барлығын қалпына келтіру';

  @override
  String get appLockForgotCancel => 'Қалпына келтірмеу';

  @override
  String get appLockResetFailed =>
      'Қалпына келтіру мүмкін болмады. Қайталаңыз.';

  @override
  String get appLockStorageError => 'PIN сақталмады. Қайталаңыз.';

  @override
  String get appLockEntryTitle => 'Кіруді құлыптау';

  @override
  String get appLockEntrySubtitleOff =>
      'Саусақ ізі, телефон коды немесе өз PIN';

  @override
  String get appLockEntrySubtitleDevice => 'Саусақ ізі немесе телефон коды';

  @override
  String get appLockEntrySubtitlePin => 'Өз PIN коды';

  @override
  String get appLockEntrySubtitlePinAndBio => 'PIN және саусақ ізі';

  @override
  String get appLockModeDeviceTitle => 'Саусақ ізі немесе телефон коды';

  @override
  String get appLockModeDeviceSubtitle => 'Бөлек PIN-сіз жылдам кіру';

  @override
  String get appLockModePinTitle => 'Өз Fetu PIN коды';

  @override
  String get appLockModePinSubtitle => 'Тек Fetu үшін бөлек код';

  @override
  String get appLockDeviceAuthActiveTitle => 'Телефон қорғанысы қосулы';

  @override
  String get appLockDeviceAuthActiveBody =>
      'Кіру саусақ ізімен немесе телефон экранының кодымен ашылады.';

  @override
  String get appLockDeviceAuthDisable => 'Қорғанысты өшіру';

  @override
  String get appLockSwitchToPin => 'Өз PIN-ге ауысу';

  @override
  String get appLockBiometricToggleTitle => 'Саусақ ізімен кіру';

  @override
  String get appLockBiometricToggleSubtitle =>
      'PIN енгізбей Fetu-ді жылдам ашу';

  @override
  String get appLockBiometricPromptTitle => 'Fetu-ді ашу';

  @override
  String get appLockBiometricPromptSubtitle => 'Жалғастыру үшін растаңыз';

  @override
  String get appLockDevicePromptSubtitle =>
      'Саусақ ізін немесе телефон кодын қолданыңыз';

  @override
  String get appLockUsePinInstead => 'PIN енгізу';

  @override
  String get appLockUseDeviceCode => 'Телефон коды';

  @override
  String get appLockBiometricButton => 'Саусақ ізімен кіру';

  @override
  String get appLockDeviceAuthTitle => 'Fetu қорғалған';

  @override
  String get appLockDeviceAuthHint =>
      'Саусақ ізімен немесе телефон кодымен растаңыз';

  @override
  String get appLockUnlockWithDevice => 'Ашу';

  @override
  String get appLockBiometricLockout =>
      'Әрекет тым көп. Күте тұрыңыз немесе қосалқы тәсілді қолданыңыз.';

  @override
  String get appLockBiometricUnavailable =>
      'Саусақ ізі қазір қолжетімсіз. PIN енгізіңіз немесе телефон баптауын тексеріңіз.';

  @override
  String get appLockDeviceAuthUnavailable =>
      'Телефонда экран құлпы өшірулі. Оны баптаудан қосыңыз немесе Fetu қорғанысын алыңыз.';

  @override
  String get appLockDeviceAuthRemove => 'Fetu қорғанысын алу';

  @override
  String get appLockRetry => 'Қайталау';

  @override
  String get appLockAuthCancelled => 'Тексеру тоқтатылды.';

  @override
  String get appLockAuthFailed => 'Тексеру сәтсіз аяқталды. Қайталаңыз.';

  @override
  String get appLockReturnDelayTitle => 'Оралғаннан кейін қорғанысты сұрау';

  @override
  String get appLockSheetIntroModes =>
      'Құлыптау тек Fetu экранын жабады. VPN, тақташа, виджет және хабарландырулар жұмыс істей береді.';

  @override
  String get homeUseForSession => 'Осы сессияға қосу';

  @override
  String get subProtectedResetAction => 'Қауіпсіз сақтауды қалпына келтіру';

  @override
  String get subProtectedResetTitle =>
      'Қауіпсіз сақтау қалпына келтірілсін бе?';

  @override
  String get subProtectedResetBody =>
      'Сақталған жазылымдар мен кілттер жойылады және қайта қосылуы керек. Параметрлер, бағыттау ережелері және желі жады сақталады.';

  @override
  String get subProtectedResetConfirm => 'Сақтауды қалпына келтіру';

  @override
  String get subProtectedResetDone =>
      'Қауіпсіз сақтау тазартылды. Жазылымыңызды қайта қосыңыз.';

  @override
  String get subProtectedResetFailed =>
      'Қауіпсіз сақтауды тазарту мүмкін болмады. Қайталаңыз.';

  @override
  String get homeSessionOnly =>
      'Бұл жазылым қайта іске қосқаннан кейін сақталмайды.';

  @override
  String get homeDisconnectToChooseServer =>
      'Басқа сервер таңдау үшін ажыратыңыз.';

  @override
  String get protocolSelectorLabel => 'Байланыс арнасы';

  @override
  String get protocolAuto => 'Авто';

  @override
  String get protocolAutoHint => 'Алдымен жылдам арна, сәтсіз болса балама';

  @override
  String get protocolUdpHint => 'Жылдам арна: кідіріс аз';

  @override
  String get protocolTcpHint => 'Сенімді арна: желі шектеулеріне төзімдірек';

  @override
  String get protocolMenuCurrent => 'Қазір белсенді';

  @override
  String get homeProviderTelegram => 'Telegram';

  @override
  String get homeProviderBot => 'Бот';

  @override
  String get homeProviderWebsite => 'Веб-сайт';

  @override
  String get homeProviderSupport => 'Қолдау';

  @override
  String get homeProviderLink => 'Сілтеме';

  @override
  String get homeLinkFailed => 'Сілтемені ашу мүмкін болмады';

  @override
  String get homeDownload => 'Жүктеп алу';

  @override
  String get serverCountryGermany => 'Германия';

  @override
  String get serverCountryLatvia => 'Латвия';

  @override
  String get serverCountryNetherlands => 'Нидерланд';

  @override
  String get serverCountryJapan => 'Жапония';

  @override
  String get serverCountryUS => 'АҚШ';

  @override
  String get serverCountryRussia => 'Ресей';

  @override
  String get serverCountryFrance => 'Франция';

  @override
  String get serverCountryFinland => 'Финляндия';

  @override
  String get serverCountryUK => 'Ұлыбритания';

  @override
  String get serverCountryKazakhstan => 'Қазақстан';

  @override
  String get serverCountrySingapore => 'Сингапур';

  @override
  String homeProtectionMode(String mode) {
    return 'Қорғау режимі: $mode';
  }

  @override
  String get settingsTitle => 'Параметрлер';

  @override
  String get settingsSectionInterface => 'Интерфейс';

  @override
  String get settingsSectionAppearance => 'Сыртқы түрі';

  @override
  String get settingsSectionInterfaceAndTheme => 'Сыртқы түрі және интерфейс';

  @override
  String get settingsThemeLabel => 'Тақырып';

  @override
  String get settingsLanguageLabel => 'Тіл';

  @override
  String get languageSystem => 'Жүйе';

  @override
  String get languageRussian => 'Орысша';

  @override
  String get languageEnglish => 'Ағылшынша';

  @override
  String get languageUrdu => 'Урдуша';

  @override
  String get languageTurkish => 'Түрікше';

  @override
  String get languagePersian => 'Парсыша';

  @override
  String get languageArabic => 'Арабша';

  @override
  String get languageKazakh => 'Қазақша';

  @override
  String get settingsThemeSubtitle => 'Ашық, қараңғы немесе жүйеге сәйкес';

  @override
  String get settingsLanguageSubtitle => 'Қолданба интерфейсінің тілі';

  @override
  String get themeModeLight => 'Ашық';

  @override
  String get themeModeDark => 'Қараңғы';

  @override
  String get themeModeSystem => 'Жүйе';

  @override
  String get settingsSectionNetwork => 'Желі және ережелер';

  @override
  String get settingsSplitSubtitle =>
      'Қайсысы VPN арқылы өтіп, қайсысы тікелей қалады';

  @override
  String get settingsSectionHelp => 'Көмек және диагностика';

  @override
  String get settingsAdvancedDisclosure => 'Кеңейтілген';

  @override
  String get settingsAdvancedDisclosureSubtitle =>
      'IPv6, Android қорғауы, мекенжай тексеру';

  @override
  String get settingsDiagnosticsSubtitle => 'Байланыс тексерісі, күй және есеп';

  @override
  String get settingsFactsTitle => 'Fetu не көреді';

  @override
  String get settingsFactsSubtitle => 'Құпиялылық пен қолданба туралы фактілер';

  @override
  String get settingsFactsTelemetryTitle => 'Телеметрия';

  @override
  String get settingsFactsTelemetryValue =>
      'Жоқ. Fetu ешқандай пайдалану статистикасын жібермейді және жарнама немесе аналитика SDK қолданбайды.';

  @override
  String get settingsFactsServersTitle => 'Кірістірілген серверлер';

  @override
  String get settingsFactsServersValue =>
      'Жоқ. Сервер мекенжайлары тек сіздің жазылымыңыздан алынады.';

  @override
  String get settingsFactsStoredTitle => 'Құрылғыда не сақталады';

  @override
  String get settingsFactsStoredValue =>
      'Параметрлер мен ережелер жергілікті. Жазылымыңыз, тіркелгі деректері және кездейсоқ орнату идентификаторы қауіпсіз сақтауда. PIN тек тұздалған хэш ретінде сақталады.';

  @override
  String get settingsFactsVersionTitle => 'Нұсқа';

  @override
  String get settingsFactsSignatureTitle => 'APK қолтаңба саусақ ізі';

  @override
  String settingsFactsSignatureValue(String value) {
    return 'SHA-256: $value';
  }

  @override
  String get settingsFactsSignatureHint =>
      'Шығарылымда жарияланған саусақ ізімен салыстырыңыз.';

  @override
  String get settingsFactsSignatureLoading => 'Саусақ ізі оқылуда…';

  @override
  String get settingsFactsSignatureUnavailable => 'Саусақ ізі қолжетімсіз.';

  @override
  String get settingsFactsNetworkNote =>
      'Жаңартуды тексеру тек сіз басқанда GitHub пен jsDelivr-ге хабарласады; жазылымдар мен ережелер провайдеріңіздің серверлерінен келеді.';

  @override
  String get settingsActionOpen => 'Ашу';

  @override
  String get settingsSectionAbout => 'Қолданба туралы';

  @override
  String get settingsGroupAppearance => 'Сыртқы түрі';

  @override
  String get settingsGroupConnection => 'Желі және байланыс';

  @override
  String get settingsGroupConnectionHint => 'Автоқосылу, DNS, жазылымдар';

  @override
  String get settingsGroupProtection => 'Қорғау және құпиялылық';

  @override
  String get settingsGroupProtectionHint =>
      'Ағып кетуден қорғау және толық қорғау';

  @override
  String get settingsGroupRouting => 'Бағыттар';

  @override
  String get settingsGroupSystem => 'Жүйе';

  @override
  String get settingsGroupSystemHint =>
      'Хабарландырулар, тақташа, батарея үнемдегіш';

  @override
  String get settingsGroupSystemDesktopHint => 'Кіру кезінде іске қосу';

  @override
  String get settingsGroupSystemResetHint =>
      'Қолданба деректерін қалпына келтіру';

  @override
  String settingsVersion(String version) {
    return 'Нұсқа $version';
  }

  @override
  String get settingsResetTitle => 'Қолданбаны толық қалпына келтіру';

  @override
  String get settingsResetSubtitle =>
      'Жазылымдарды, параметрлерді, ереже кэшін жою және жаңадан бастау';

  @override
  String get settingsResetButton => 'Қалпына келтіру';

  @override
  String get settingsResetConfirmTitle =>
      'Fetu жаңа орнату сияқты қалпына келтірілсін бе?';

  @override
  String get settingsResetConfirmBody =>
      'VPN және автозапуск өшеді, барлық жазылымдар, бағыттау ережелері, кэштер мен параметрлер біржола жойылады.';

  @override
  String get settingsResetConfirmAction => 'Барлығын жою';

  @override
  String get settingsResetFailedMessage =>
      'Барлық деректерді қалпына келтіру мүмкін болмады. Қайталаңыз.';

  @override
  String get uxTermSmartAccess => 'Ақылды қатынау';

  @override
  String get uxTermMaxStealth => 'Ең жоғары жасырындық';

  @override
  String get uxTermClassicProtection => 'Классикалық қорғау';

  @override
  String get uxTermCascade => 'Қос бағытты қорғау';

  @override
  String get failoverTitle => 'Протоколды ауыстыру';

  @override
  String get failoverReasonTimeout =>
      'Арна жауап беруді тоқтатты — балама арнаға ауыстырылды';

  @override
  String get failoverReasonPacketLoss =>
      'Байланыс тұрақсызданды — балама арнаға ауыстырылды';

  @override
  String get failoverReasonBlocked =>
      'Арна блокталды — жасырын режимге ауыстырылды';

  @override
  String get failoverReasonHandshake => 'Арна орнатылмады — басқасы сыналуда';

  @override
  String get failoverReasonManual => 'Қолмен ауыстыру';

  @override
  String get failoverReasonNetworkChange =>
      'Желі өзгерді — байланыс операторға бейімделді';

  @override
  String failoverSwitchedTo(String protocol) {
    return '$protocol протоколына ауыстырылуда…';
  }

  @override
  String get connectionErrorNodeMissing =>
      'Сервер таңдалмаған. Тізімнен таңдаңыз.';

  @override
  String get connectionErrorConnectFailed =>
      'Қосылу мүмкін болмады. Интернетті тексеріңіз немесе басқа сервер таңдаңыз.';

  @override
  String get connectionErrorSwitchFailed =>
      'Серверді немесе арнаны ауыстыру мүмкін болмады. Алдыңғы туннель әлі белсенді — басқа серверді сынаңыз.';

  @override
  String get connectionErrorCoreUnavailable =>
      'Бұл Fetu нұсқасы VPN-ді қоса алмайды. Fetu-ді ресми көзден орнатыңыз.';

  @override
  String get connectionErrorCoreIntegrityFailed =>
      'Fetu желі қозғалтқышының файлдарын тексере алмады. Fetu-ді ресми көзден қайта орнатыңыз.';

  @override
  String get connectionErrorElevationRequired =>
      'Fetu-ді әкімші ретінде іске қосыңыз: желі адаптері үшін қажет';

  @override
  String get connectionErrorDnsUnsupported =>
      'Желі қозғалтқышы таңдалған DNS-ті қолдамайды. Параметрлер → DNS ашып, https://, tls:// немесе h3:// мекенжайын қолданыңыз';

  @override
  String get connectionErrorRulesUnsupported =>
      'Бұл Fetu нұсқасы ағымдағы бағыттау ережелерін қолдамайды. Ережелерді жеңілдетіңіз немесе Параметрлерден басқа нұсқа таңдаңыз.';

  @override
  String get homeDisconnect => 'Ажырату';

  @override
  String get homeStatusOff => 'Қорғалмаған';

  @override
  String get homeStatusOffHint => 'Қосылу үшін серверді басыңыз';

  @override
  String get homeStatusProtected => 'Қорғалған';

  @override
  String get homeStatusSwitching => 'Сервер ауыстырылуда';

  @override
  String get connectionStagePreparing => 'Байланыс дайындалуда';

  @override
  String get connectionStageSecuring => 'Қосылуда…';

  @override
  String get connectionStageHint =>
      'Әдетте бірнеше секунд. Басқа серверді бірден таңдауға болады.';

  @override
  String get connectionStageDisconnectingHint =>
      'Күте тұрыңыз, байланыс үзілуде.';

  @override
  String get connectionStageSwitchingHint =>
      'Жаңа сервер тексерілгенше қорғаныс үзілмейді.';

  @override
  String homeSwitchedTo(String name) {
    return '$name серверіне ауыстырылды';
  }

  @override
  String get homeUndo => 'Болдырмау';

  @override
  String homeServerActive(int ms) {
    return 'Қосылды · $ms ms';
  }

  @override
  String get homeServerActiveNoPing => 'Қосылды';

  @override
  String get homeSubscriptionMenu => 'Жазылым әрекеттері';

  @override
  String get homeSelectServer => 'Сервер таңдау';

  @override
  String get homeChooseServerHint => 'Төмендегі тізімнен сервер таңдаңыз';

  @override
  String get homeSelectedServer => 'Таңдалған';

  @override
  String get smartSelectionTitle => 'Ақылды сервер таңдау';

  @override
  String get smartSelectionSubtitle => 'Ең жақсы серверді автоматты таңдау';

  @override
  String get smartSelectionFinding => 'Ең жақсы сервер ізделуде…';

  @override
  String get smartSelectionUnavailable =>
      'Сервер ұсыну мүмкін болмады. Қайталаңыз немесе қолмен таңдаңыз.';

  @override
  String get connectionErrorDisconnectFailed =>
      'Ажырату мүмкін болмады. Қайталаңыз.';

  @override
  String get metricTime => 'Уақыт';

  @override
  String get metricPing => 'Пинг';

  @override
  String get metricTraffic => 'Трафик';

  @override
  String serverHealthScoreValue(int score) {
    return 'Ұпай $score';
  }

  @override
  String get splitTitle => 'Бөлінген туннель';

  @override
  String get splitTooltipAddRule => 'Ереже қосу';

  @override
  String get splitSectionPresets => 'Дайын жиынтықтар';

  @override
  String get splitSectionMyRules => 'Менің ережелерім';

  @override
  String get splitEmptyRules =>
      'Әзірге ереже жоқ.\nДайын жиынтықты қолданыңыз немесе «+» түймесімен ереже қосыңыз.';

  @override
  String get splitNewRule => 'Жаңа ереже';

  @override
  String get splitEditRule => 'Ережені өңдеу';

  @override
  String get splitFieldPattern => 'Үлгі';

  @override
  String get splitFieldType => 'Ереже түрі';

  @override
  String get splitFieldAction => 'Әрекет';

  @override
  String get splitPatternRequired => 'Үлгі енгізіңіз';

  @override
  String get ruleTypeDomain => 'Нақты домен';

  @override
  String get ruleTypeDomainSuffix => 'Домен және субдомендер';

  @override
  String get ruleTypeKeyword => 'Кілтсөз';

  @override
  String get ruleTypeRegex => 'Regex';

  @override
  String get ruleTypeCidr => 'IP / CIDR';

  @override
  String get ruleTypeGeoip => 'Жеке IP (GeoIP)';

  @override
  String get ruleGeoipCountriesUnsupported =>
      'Ел кодтары еленбейді. .srs ереже жиынтығын қолданыңыз.';

  @override
  String get ruleTypeApp => 'Қолданба (Android)';

  @override
  String get ruleTypeDomainHint => 'мыс. vk.com';

  @override
  String get ruleTypeDomainSuffixHint => 'мыс. google.com';

  @override
  String get ruleTypeKeywordHint => 'мыс. youtube';

  @override
  String get ruleTypeRegexHint => 'мыс. ^ads\\d*\\.';

  @override
  String get ruleTypeCidrHint => 'мыс. 192.168.1.0/24';

  @override
  String get ruleTypeGeoipHint => 'private';

  @override
  String get ruleTypeAppHint => 'мыс. com.example.app';

  @override
  String get ruleTypeProcess => 'Жұмыс үстелі қолданбасы';

  @override
  String get ruleTypeProcessHint => 'мыс. steam.exe';

  @override
  String get ruleActionProxy => 'VPN арқылы';

  @override
  String get ruleActionDirect => 'Тікелей';

  @override
  String get ruleActionBlock => 'Блоктау';

  @override
  String get ruleActionServer => 'Сервер арқылы';

  @override
  String get ruleSourcePreset => 'алдын ала';

  @override
  String ruleEnabledSemantic(String pattern) {
    return '$pattern ережесі белсенді';
  }

  @override
  String ruleDisabledSemantic(String pattern) {
    return '$pattern ережесі өшірулі';
  }

  @override
  String get splitTooltipDeleteRule => 'Ережені жою';

  @override
  String get splitTooltipApplyPreset => 'Жиынтықты қолдану';

  @override
  String get splitTooltipRemovePreset => 'Жиынтықты алып тастау';

  @override
  String presetDomainsSuffix(int count) {
    return '$count домен';
  }

  @override
  String get presetRuDirectTitle => 'Ресей сайттары';

  @override
  String get presetRuDirectDescription =>
      'RU ресурстары туннельден тыс тікелей өтеді';

  @override
  String get presetBlockedProxyTitle => 'Блокталған ресурстар';

  @override
  String get presetBlockedProxyDescription =>
      'Елге қарамастан әрқашан туннель арқылы';

  @override
  String get presetAdsBlockTitle => 'Жарнамалар мен трекерлер';

  @override
  String get presetAdsBlockDescription => 'Жарнама домендерін блоктайды';

  @override
  String get presetSocialProxyTitle => 'Әлеуметтік желілер';

  @override
  String get presetSocialProxyDescription =>
      'Әлеуметтік желілер әрқашан туннель арқылы';

  @override
  String get splitErrorLoadFailed => 'Ережелерді жүктеу мүмкін болмады';

  @override
  String get splitErrorSaveFailed => 'Ережелерді сақтау мүмкін болмады';

  @override
  String get splitErrorRuleNotFound => 'Ереже табылмады';

  @override
  String get splitErrorPresetUnknown => 'Белгісіз ереже жиынтығы';

  @override
  String get splitErrorNoProviderRules => 'Жазылымда қолданылатын ереже жоқ';

  @override
  String splitErrorLimitReached(int limit) {
    return 'Ереже шегіне жетті ($limit)';
  }

  @override
  String splitErrorPatternTooShort(int min) {
    return 'Үлгі тым қысқа (кемінде $min таңба)';
  }

  @override
  String splitErrorPatternTooLong(int max) {
    return 'Үлгі тым ұзын (ең көп $max таңба)';
  }

  @override
  String get splitErrorPatternEmpty => 'Нормалдаудан кейін үлгі бос';

  @override
  String get splitErrorDuplicate => 'Бұл ереже бар';

  @override
  String get splitErrorInvalidRegex => 'Жарамсыз тұрақты өрнек';

  @override
  String get splitErrorInvalidDomain => 'Домен күтілуде, мыс. vk.com';

  @override
  String get splitErrorInvalidKeyword =>
      'Кілтсөз: әріптер, сандар, нүктелер мен сызықшалар';

  @override
  String get splitErrorInvalidGeoip =>
      'private енгізіңіз. Елдер үшін .srs ереже жиынтығын қолданыңыз.';

  @override
  String get splitErrorInvalidPackage =>
      'Пакет атауы күтілуде, мыс. com.example.app';

  @override
  String get splitErrorInvalidProcess =>
      'Процесс атауы күтілуде, мыс. steam.exe';

  @override
  String get splitErrorInvalidPathPattern =>
      'Қолданба қалтасының үлгісі жарамсыз';

  @override
  String get splitErrorInvalidCidr => 'Жарамсыз IP/CIDR (мыс.: 192.168.1.0/24)';

  @override
  String get splitErrorReloadFailed =>
      'Ережелер сақталды, бірақ белсенді байланысқа қолданылмады';

  @override
  String get splitErrorRulesAfterReconnect =>
      'Ережелер сақталды. Қайта қосылғаннан кейін күшіне енеді: ағымдағы байланыс оларды қолдана алмайды';

  @override
  String get splitErrorRulesUnsupportedByCore =>
      'Ережелер сақталды, бірақ VPN олармен қосылмайды: таңдалған қозғалтқыш оларды қолдана алмайды. Параметрлерден басқа қозғалтқыш таңдаңыз немесе бұл ережелерді жойыңыз';

  @override
  String get subTooltipRefresh => 'Жазылымды жаңарту';

  @override
  String get subTooltipAdd => 'Жазылым қосу';

  @override
  String get subTooltipRemove => 'Жазылымды алып тастау';

  @override
  String get subRemoveTitle => 'Жазылым алынып тасталсын ба?';

  @override
  String get subRemoveBody =>
      'Жазылым серверлері тізімнен жоғалады. VPN қосылған болса, ажыратылады.';

  @override
  String get subRemoveConfirm => 'Алып тастау';

  @override
  String get subRemoved => 'Жазылым алынып тасталды';

  @override
  String get subSectionServers => 'Серверлер';

  @override
  String get subEmptyTitle => 'Жазылым қосылмаған';

  @override
  String get subEmptyHint => 'Провайдеріңізден сілтеме алып, осында қосыңыз';

  @override
  String get subAddButton => 'Жазылым қосу';

  @override
  String get subDefaultTitle => 'Жазылым';

  @override
  String subCopied(String value) {
    return 'Көшірілді: $value';
  }

  @override
  String subConnectingTo(String node) {
    return '«$node» серверіне қосылуда…';
  }

  @override
  String subConnectFailed(String node) {
    return '«$node» серверіне қосылу мүмкін болмады';
  }

  @override
  String subProviderRulesApplied(int count) {
    return 'Провайдер ережелері қолданылды ($count)';
  }

  @override
  String get subDialogAddTitle => 'Жазылым қосу';

  @override
  String get subDialogHint =>
      'Провайдеріңізден сілтемені қойыңыз немесе QR кодты сканерлеңіз.';

  @override
  String get subDialogFieldLabel => 'Жазылым URL-і';

  @override
  String get subDialogFieldHint => 'https://provider.example/sub';

  @override
  String get subDialogLoad => 'Жүктеу';

  @override
  String get subPasteAndLoad => 'Қою және жүктеу';

  @override
  String get subPasteTooltip => 'Алмасу буферінен қою';

  @override
  String get subScanQrButton => 'QR кодты сканерлеу';

  @override
  String get subFileButton => 'Файлды ашу';

  @override
  String get subFileInvalid => 'Файлда жазылым сілтемесі табылмады.';

  @override
  String get subTvShareButton => 'Телефоннан QR арқылы алу';

  @override
  String get subQrScannerTitle => 'QR код сканері';

  @override
  String get subQrScannerHint =>
      'Камераны жазылым QR кодына немесе теледидар экранына бағыттаңыз';

  @override
  String get subQrInvalid => 'Бұл QR кодта жазылым сілтемесі жоқ';

  @override
  String get subQrCameraDenied =>
      'Камераға қатынау қажет. Параметрлерден қосыңыз.';

  @override
  String get subTvReceiveTitle => 'Телефоннан QR арқылы алу';

  @override
  String get subTvReceiveHint =>
      'Телефоныңызда Fetu ашып, осы кодты сканерлеңіз.';

  @override
  String get subTvReceiveWaiting => 'Телефоннан жазылым күтілуде…';

  @override
  String get subTvReceiveNoNetwork =>
      'Бұл құрылғыны үйдегі Wi-Fi немесе сымды желіге қосыңыз';

  @override
  String get subTvSendTitle => 'Теледидарға жіберу';

  @override
  String get subTvSendHint =>
      'Теледидарыңызға жазылым таңдаңыз немесе бөлек кілт қойыңыз.';

  @override
  String subTvTargetAddress(String address) {
    return 'Теледидар мекенжайы: $address';
  }

  @override
  String get subTvTargetPublicWarning =>
      'Бұл мекенжай үй желіңізде емес. Тек өз теледидарыңыз екеніне сенімді болсаңыз жіберіңіз.';

  @override
  String get subImportLinkLookalikeWarning =>
      'Ескерту: мекенжайда әдеттен тыс таңбалар бар, ол басқа сайтты еліктеуі мүмкін. Тек дереккөзге сенсеңіз қосыңыз.';

  @override
  String get subTvSendOtherUrl => 'Басқа сілтеме жіберу';

  @override
  String get subTvSendOneDeviceNote =>
      'Провайдеріңіз кілттерді 1 құрылғыға шектесе, теледидарға бөлек кілт қойыңыз.';

  @override
  String get subTvIssueNewTitle => 'Осы құрылғыға бөлек кілт беру';

  @override
  String get subTvIssueNewHint =>
      'Жоспарыңыздың бос орнын пайдаланады. Өз параметрлері мен трафик статистикасы бар және тек бір құрылғыда жұмыс істейді.';

  @override
  String get subTvDeviceNameLabel => 'Құрылғы атауы';

  @override
  String get subTvDeviceNameHint => 'Мысалы: Қонақ бөлме теледидары';

  @override
  String get subTvNoFreeSlot =>
      'Жоспардың барлық орны толған. Ауыстыру үшін құрылғы таңдаңыз.';

  @override
  String get subTvPickReplace => 'Ауыстырылатын құрылғыны таңдаңыз';

  @override
  String get subTvIssueNotAllowed =>
      'Бұл кілт құрылғы қоса алмайды. Қолданбаны жоспар иесінің кілтімен ашыңыз.';

  @override
  String get subTvIssueUnavailable =>
      'Жаңа құрылғыға кілт алу мүмкін болмады. Байланысты тексеріп қайталаңыз.';

  @override
  String get subTvSendButton => 'Теледидарға жіберу';

  @override
  String get subTvSendSuccess => 'Жазылым теледидарға жіберілді';

  @override
  String get subImportLinkTitle => 'Жазылым қосылсын ба?';

  @override
  String subImportLinkBody(String host) {
    return 'Бұл сілтеме Fetu сыртынан келді. Жазылым мекенжайы: $host';
  }

  @override
  String get subImportLinkConfirm => 'Қосу';

  @override
  String get subImportLinkAdded => 'Жазылым қосылды';

  @override
  String get subTvSendUnreachable =>
      'Теледидарға қатынау жоқ. Телефон мен теледидар бір Wi-Fi желісінде екеніне көз жеткізіңіз.';

  @override
  String get subTvSendRejected =>
      'Теледидар сілтемені қабылдамады. URL-ді тексеріп қайталаңыз.';

  @override
  String get subClipboardEmpty => 'Алмасу буферінде жазылым сілтемесі жоқ';

  @override
  String get subCopiedSafely => 'Көшірілді';

  @override
  String get subLinkCopiedSafely =>
      'Сілтеме көшірілді. Оны кіру кілті сияқты құпия сақтаңыз.';

  @override
  String get subTooltipRefreshShort => 'Жаңарту';

  @override
  String get subTooltipRemoveShort => 'Алып тастау';

  @override
  String get subTooltipMoreActions => 'Қосымша әрекеттер';

  @override
  String get subActionRemove => 'Жазылымды алып тастау';

  @override
  String get subTooltipAddShort => 'Қосу';

  @override
  String get subUrlEmpty => 'Жазылым URL-ін енгізіңіз';

  @override
  String get subUrlScheme => 'Тек https:// сілтемелері қолдау көрсетіледі';

  @override
  String get accountPlanNotSpecified => 'Жоспар көрсетілмеген';

  @override
  String get accountExpiredLabel => 'мерзімі өткен';

  @override
  String accountDevices(int used, int max) {
    return 'Құрылғылар: $max ішінен $used';
  }

  @override
  String accountBalance(String value) {
    return 'Баланс: $value';
  }

  @override
  String accountValidUntil(String date) {
    return '$date дейін жарамды';
  }

  @override
  String get trafficUnlimited => 'шектеусіз';

  @override
  String get trafficOutOf => 'ішінен';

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
    return 'Провайдер ережелері: $count';
  }

  @override
  String get providerRulesSubtitle => 'Жазылымнан бөлінген туннель';

  @override
  String get nodeConnect => 'Қосылу';

  @override
  String get subTooltipHideAnnouncement => 'Хабарламаны жасыру';

  @override
  String get subTooltipCopy => 'Көшіру';

  @override
  String get subErrorEnterUrl => 'Жазылым URL-ін енгізіңіз';

  @override
  String get subErrorNoUpdateUrl => 'Жаңарту URL-і орнатылмаған';

  @override
  String get subErrorNetwork =>
      'Желі қолжетімсіз немесе жазылым сервері жауап бермеді';

  @override
  String get subErrorServerError =>
      'Жазылым сервері уақытша қолжетімсіз — кейінірек қайталаңыз';

  @override
  String get subErrorAccessDenied =>
      'Жазылымға қатынау қабылданбады (құрылғы шегін немесе кілт күйін тексеріңіз)';

  @override
  String get subErrorNotFound =>
      'Жазылым табылмады немесе сілтеме мерзімі өтті';

  @override
  String get subErrorLoadFailed => 'Жазылымды жүктеу мүмкін болмады';

  @override
  String get subErrorBroken => 'Сақталған жазылым бүлінген';

  @override
  String get subErrorSaveFailed => 'Жазылымды сақтау мүмкін болмады';

  @override
  String get subErrorInvalidKey =>
      'Жарамсыз жазылым кілті (Base64 пен ұзындығын тексеріңіз)';

  @override
  String get subErrorExpired => 'Жазылым мерзімі өтті';

  @override
  String get subErrorOutdatedVersion => 'Жазылым пішімінің ескірген нұсқасы';

  @override
  String get subErrorNoNodes => 'Қолжетімді сервер жоқ';

  @override
  String get subErrorInvalid => 'Жарамсыз жазылым';

  @override
  String get subErrorSignature => 'Жазылым қолтаңбасы жарамсыз';

  @override
  String get subErrorSignatureRequired =>
      'Жаңарту қолтаңбасыз келді. Провайдеріңізден жаңа сілтеме арқылы жазылымды қайта импорттаңыз.';

  @override
  String get subBundleUnsupportedParameters =>
      'Бұл жазылым файлы қолдау көрсетілмейтін шифрлау параметрлерін пайдаланады.';

  @override
  String get realDelaySectionTitle => 'Байланыс тексерісі';

  @override
  String get realDelayReady => 'Белсенді VPN арқылы жауап уақытын өлшеу';

  @override
  String get realDelayProbing => 'Байланыс тексерілуде…';

  @override
  String get realDelayMeasure => 'Тексеру';

  @override
  String get realDelayRecheck => 'Қайта тексеру';

  @override
  String realDelayValue(int ms) {
    return '$ms ms';
  }

  @override
  String get realDelayFailed => 'Сервер жауап бермеді';

  @override
  String get realDelayNoTunnel => 'Тексеру үшін серверге қосылыңыз';

  @override
  String get telemetrySection => 'Туннель күйі';

  @override
  String get telemetryTunnelMode => 'Ядро';

  @override
  String get telemetryPlatform => 'Платформа';

  @override
  String get telemetryNetwork => 'Желі';

  @override
  String telemetryNetworkCaptive(String network) {
    return '$network (кіру қажет)';
  }

  @override
  String get telemetryRoutingMode => 'Бағыттау';

  @override
  String get telemetryLastError => 'Соңғы қате';

  @override
  String get telemetryLatency => 'Кідіріс (пинг)';

  @override
  String telemetryLatencyValue(int ms) {
    return '$ms ms';
  }

  @override
  String get telemetryDownload => 'Жүктеп алу';

  @override
  String get telemetryUpload => 'Жүктеу';

  @override
  String get telemetryDuration => 'Сессия уақыты';

  @override
  String get telemetrySplitRules => 'Ережелер';

  @override
  String telemetrySplitRulesValue(int active, int total) {
    return '$total ішінен $active белсенді';
  }

  @override
  String get telemetrySubscription => 'Жазылым';

  @override
  String telemetrySubscriptionValue(String provider, int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes сервер',
      one: '$nodes сервер',
    );
    return '$provider · $_temp0';
  }

  @override
  String telemetrySubscriptionNodesOnly(int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes сервер',
      one: '$nodes сервер',
    );
    return '$_temp0';
  }

  @override
  String get telemetryNoValue => '—';

  @override
  String get reportSection => 'Диагностикалық есеп';

  @override
  String get reportCopy => 'Көшіру';

  @override
  String get reportShare => 'Бөлісу';

  @override
  String get reportCopied => 'Есеп көшірілді';

  @override
  String get reportNote =>
      'Есепте сервер мекенжайлары немесе басқа жеке ақпарат жоқ';

  @override
  String get tunnelModeMock => 'mock';

  @override
  String reportLineGenerated(String date) {
    return '$date есебі';
  }

  @override
  String reportLineApp(String version) {
    return 'Қолданба: Fetu $version';
  }

  @override
  String reportLinePlatform(String platform) {
    return 'Платформа: $platform';
  }

  @override
  String reportLineTunnel(String state, String protocol) {
    return 'Туннель: $state, протокол: $protocol';
  }

  @override
  String reportLineTunnelNoProtocol(String state) {
    return 'Туннель: $state';
  }

  @override
  String reportLineError(String error) {
    return 'Қате: $error';
  }

  @override
  String reportLineMetrics(String down, String up, String ping) {
    return 'Көрсеткіштер: ↓ $down / ↑ $up, пинг $ping ms';
  }

  @override
  String reportLineRealDelay(int value) {
    return 'Кідіріс (HTTP 204): $value ms';
  }

  @override
  String get reportLineRealDelayMissing => 'Кідіріс (HTTP 204): өлшенбеді';

  @override
  String reportLineNetwork(String network) {
    return 'Желі: $network';
  }

  @override
  String reportLineRoutingMode(String mode, int active, int total) {
    return 'Бағыттау: $mode ($total ереженің $active белсенді)';
  }

  @override
  String reportLineRules(int active, int total) {
    return 'Бағыттау: $total ереженің $active белсенді';
  }

  @override
  String reportLineSubscription(String provider, int nodes) {
    return 'Жазылым: $provider, серверлер: $nodes';
  }

  @override
  String reportLineSubscriptionNodesOnly(int nodes) {
    return 'Жазылым: серверлер: $nodes';
  }

  @override
  String reportLineSubscriptionExpires(String date) {
    return 'Жазылым жарамды: $date дейін';
  }

  @override
  String get reportLineNoSubscription => 'Жазылым: қосылмаған';

  @override
  String reportLineCore(String mode) {
    return 'Ядро: $mode';
  }

  @override
  String reportLineCoreChoices(String entries) {
    return 'Ядро таңдаулары: $entries';
  }

  @override
  String coreJournalEntry(String core, String reason, int count) {
    return '$core ($reason): $count';
  }

  @override
  String get routingSectionMode => 'Не VPN арқылы өтсін?';

  @override
  String get routingTabApps => 'Қолданбалар';

  @override
  String get routingTabSites => 'Сайттар';

  @override
  String get routingTabLists => 'Тізімдер';

  @override
  String get routingAppsHintExcept =>
      'Белгілі қолданбаларға ерекшелік орнатыңыз — олар режим мен тізімдеріңізді қайта анықтайды.';

  @override
  String get routingAppsHintOnly =>
      'VPN арқылы жіберілетін қолданбаларды таңдаңыз. Қалған қолданбалар тікелей қосылады.';

  @override
  String get routingSitesHintExcept =>
      'Сайтты белгілеңіз немесе жалпы режимді қайта анықтайтын арнайы ереже қосыңыз.';

  @override
  String get routingSitesHintOnly =>
      'VPN арқылы өтуі керек сайттарды қосыңыз. Қалғандары тікелей жүреді.';

  @override
  String routingSummaryExceptions(int count) {
    return 'Ерекшеліктер: $count';
  }

  @override
  String get routingStrictNote =>
      'Толық қорғау қосулы: кез келген режимде бүкіл интернет VPN арқылы өтеді.';

  @override
  String get routingModeGlobalTitle => 'Барлығы VPN арқылы';

  @override
  String get routingModeGlobalDesc => 'Бүкіл интернетіңіз қорғалған';

  @override
  String get routingModeSmartTitle => 'Жергіліктіден басқасы';

  @override
  String get routingModeSmartDesc =>
      'Банктер мен жергілікті сайттар тікелей жүреді';

  @override
  String get routingModeSelectiveTitle => 'Тек таңдалғандар';

  @override
  String get routingModeSelectiveDesc => 'Тек сіз таңдағандар VPN арқылы өтеді';

  @override
  String get routingModeGlobalShort => 'Барлығы';

  @override
  String get routingModeSmartShort => 'Жергіліктіден басқа';

  @override
  String get routingModeSelectiveShort => 'Таңдалған';

  @override
  String routingModeEnabledNotice(String mode) {
    return '«$mode» режиміне ауыстырылды';
  }

  @override
  String get routingModeRefreshHint =>
      'Өзгерісті көру үшін ашық беттер мен қолданбаларды жаңартыңыз.';

  @override
  String get providersRefreshDone => 'Жазылымдар жаңартылды';

  @override
  String providersRefreshPartial(int updated, int total) {
    return '$total жазылымның $updated жаңартылды';
  }

  @override
  String get providersRefreshFailed => 'Жазылымдарды жаңарту мүмкін болмады';

  @override
  String get providersRefreshFailedHint => 'Байланысты тексеріп, қайталаңыз.';

  @override
  String get providersRefreshEmpty => 'Жаңартатын ештеңе жоқ';

  @override
  String get providersRefreshEmptyHint =>
      'Бұл жазылымдар үшін жаңарту сілтемесі жоқ.';

  @override
  String providersRefreshWithHealth(int reachable, int total) {
    return 'Жаңартылды · $reachable/$total';
  }

  @override
  String get serverHealthCheckAction => 'Серверлерді тексеру';

  @override
  String get serverHealthCheckingShort => 'Серверлер тексерілуде…';

  @override
  String serverHealthCheckingCount(int count) {
    return 'Тексеруде: $count';
  }

  @override
  String serverHealthChecking(int done, int total) {
    return 'Серверлер тексерілуде… $total ішінен $done';
  }

  @override
  String serverHealthReachable(int count) {
    return 'Жауап береді: $count';
  }

  @override
  String serverHealthUnreachable(int count) {
    return 'Жауап бермейді: $count';
  }

  @override
  String serverHealthUnsupported(int count) {
    return 'Тексерілмейді: $count';
  }

  @override
  String get serverHealthNoticeTitle => 'Серверлерді тексеру';

  @override
  String serverHealthNoticeSummary(
      int reachable, int total, int unreachable, int unsupported) {
    return 'Жауап береді: $total ішінен $reachable. Жауап бермейді: $unreachable. Тексерілмейді: $unsupported.';
  }

  @override
  String get serverHealthLegendHint =>
      'Жасыл нүкте — сервер жауап береді, қызыл нүкте — бермейді.';

  @override
  String get serverHealthNodeReachable => 'Сервер жауап береді';

  @override
  String get serverHealthNodeUnreachable => 'Сервер жауап бермейді';

  @override
  String get serverHealthNodeUnsupported => 'Қосылмай тексеру мүмкін емес';

  @override
  String get serverHealthNodeChecking => 'Сервер тексерілуде';

  @override
  String get routingSectionPacks => 'Дайын пакеттер';

  @override
  String get routingSectionProviderPacks => 'Провайдеріңізден';

  @override
  String get routingSectionSmartOptions => 'Ақылды опциялар';

  @override
  String get routingSectionQuickAdd => 'Сайтты тексеру немесе қосу';

  @override
  String get routingSectionExceptions => 'Менің ерекшеліктерім';

  @override
  String get routingSectionAdvanced => 'Кеңейтілген ережелер';

  @override
  String get routingRegionLabel => 'Сіздің еліңіз';

  @override
  String get routingRegionGlobal => 'Дүние жүзі';

  @override
  String get routingRegionRu => 'Ресей';

  @override
  String get routingRegionTr => 'Түркия';

  @override
  String get routingRegionIr => 'Иран';

  @override
  String get routingRegionCn => 'Қытай';

  @override
  String get routingRegionKz => 'Қазақстан';

  @override
  String get routingRegionBy => 'Беларусь';

  @override
  String get routingRegionAe => 'БАӘ';

  @override
  String get routingBypassLanTitle => 'Жергілікті желі тікелей';

  @override
  String get routingBypassLanDesc => 'Роутер, принтерлер және смарт үй';

  @override
  String get routingSplitDnsTitle => 'Ақылды DNS';

  @override
  String get routingSplitDnsDesc =>
      'Жергілікті сайттар мен банктерді жылдамдатып, қорғалған сұраныстарды шифрлаулы сақтайды';

  @override
  String routingRegionalDirectTitle(String region) {
    return '$region — тікелей ашу';
  }

  @override
  String get routingRegionalDirectDesc =>
      'Жергілікті сайттар мен қызметтер VPN-сіз жұмыс істейді. Қалғаны VPN арқылы өтеді.';

  @override
  String get routingRegionalDirectDescApps =>
      'Сайттар мен қолданбалар VPN-сіз жұмыс істейді. Қалғаны VPN арқылы өтеді.';

  @override
  String get routingRegionalDirectReady => 'Толық тізімдер жүктелді';

  @override
  String get routingRegionalDirectPending =>
      'Тізімдер VPN қосылғаннан кейін автоматты жүктеледі';

  @override
  String get routingRegionalDirectDownloading => 'Тізімдер жүктелуде…';

  @override
  String get routingRegionalDirectFailed =>
      'Тізімдер келесі VPN қосылысында жүктеледі';

  @override
  String get routingRegionalDirectOff =>
      'Өшірулі: барлық трафик VPN арқылы өтеді';

  @override
  String routingRegionalDirectAppsCount(int count) {
    return 'Тікелей жүретін қолданбалар: $count';
  }

  @override
  String get routingRegionalDirectVpnVisible =>
      'Кейбір қолданбалар VPN қосулы екенін әлі көруі мүмкін.';

  @override
  String get routingPackFilesTitle => 'Файлдар:';

  @override
  String routingPackRegionTitle(String region) {
    return 'Жергілікті сайттар мен банктер ($region) — тікелей';
  }

  @override
  String get routingPackRegionDesc =>
      'GitHub · RoscomVPN және SagerNet (банктер мен жергілікті қызметтер)';

  @override
  String get routingPackAdsTitle => 'Жарнама мен трекер блокаторы';

  @override
  String get routingPackAdsDesc =>
      'Мазасыз жарнамалар мен бақылау домендерін блоктайды';

  @override
  String get routingPackAiTitle => 'AI қызметтері — VPN арқылы';

  @override
  String get routingPackAiDesc => 'GitHub · SagerNet (ChatGPT, Claude, Gemini)';

  @override
  String get routingPackStreamingTitle =>
      'Бейне және әлеуметтік желі — VPN арқылы';

  @override
  String get routingPackStreamingDesc =>
      'GitHub · SagerNet (YouTube, Instagram, Discord)';

  @override
  String get routingPackProviderInlineTitle => 'Провайдер ережелері';

  @override
  String get routingPackProviderInlineDesc => 'Жазылымыңыздан бағыттау тізімі';

  @override
  String get routingPackProviderDefaultDesc =>
      'Провайдеріңізден автоматты жаңартылатын ереже пакеті';

  @override
  String get routingPackStatusReady => '.srs дайын';

  @override
  String get routingPackStatusPending => 'қосылғанда синхрондалады';

  @override
  String get routingPackStatusLkg => 'кэште (LKG)';

  @override
  String get routingPackStatusFailed => 'синхрондау сәтсіз';

  @override
  String get routingPackStatusInline => 'кірістірілген';

  @override
  String get routingQuickInputHint =>
      'Сайт табу немесе қосу (sber.ru, youtube)';

  @override
  String routingCheckResultProxy(String domain) {
    return '$domain қазір VPN арқылы өтеді';
  }

  @override
  String routingCheckResultDirect(String domain) {
    return '$domain қазір тікелей өтеді';
  }

  @override
  String routingCheckResultBlock(String domain) {
    return '$domain қазір блокталған';
  }

  @override
  String get routingCheckSourceUser => 'сіздің ережеңіз бойынша';

  @override
  String routingCheckSourcePack(String pack) {
    return '«$pack» пакеті бойынша';
  }

  @override
  String get routingCheckSourceMode => 'белсенді бағыттау режимі бойынша';

  @override
  String get routingQuickActionProxy => 'VPN арқылы';

  @override
  String get routingQuickActionDirect => 'Тікелей';

  @override
  String get routingQuickActionBlock => 'Блоктау';

  @override
  String routingServiceGroupHint(String service, int count) {
    return '$service анықталды — барлық $count домен мен CDN қосылады';
  }

  @override
  String routingQuickAdded(String target) {
    return 'Қосылды: $target';
  }

  @override
  String get routingProviderSuggestionTitle =>
      'Провайдеріңіз бөлек туннельдеудің басқа параметрлерін ұсынады. Қолдану керек пе?';

  @override
  String get routingProviderSuggestionApply =>
      'Провайдер параметрлерін қолдану';

  @override
  String get routingProviderSuggestionKeep => 'Өзімнің параметрлерімді қалдыру';

  @override
  String routingRulesSkippedOnLoad(int count) {
    return 'Сақталған кейбір ережелерді оқу мүмкін болмады: $count жазба өткізілді немесе түзетілді. Ережелер тізімін қайта тексеріңіз.';
  }

  @override
  String routingInlineLimitOverflow(int dropped, int limit) {
    return 'Кейбір ережелер шекке сыймады: $dropped жазба өткізіліп жіберілді (шек $limit). Тізімді қысқартыңыз немесе кейбір ережелерді өшіріңіз.';
  }

  @override
  String get routingEmptyExceptions =>
      'Мұнда әзірге ештеңе жоқ. Жоғарыдан сайт қосыңыз.';

  @override
  String get networkRoamingTitle => 'Желілер және роуминг';

  @override
  String get networkRoamingSubtitle => 'Ақылды желі ауыстыру';

  @override
  String get networkRoamingAutoNote =>
      'Fetu желіні, арнаны және MTU-ды өзі таңдайды';

  @override
  String get networkKindShortWifi => 'Wi-Fi';

  @override
  String get networkKindShortCellular => 'Мобильді';

  @override
  String get networkKindShortEthernet => 'Ethernet';

  @override
  String get networkKindShortOther => 'Желі';

  @override
  String get networkKindShortNone => 'Офлайн';

  @override
  String get settingsBackgroundProtectionTitle => 'Фондық жұмыс';

  @override
  String get settingsBackgroundProtectionSubtitle =>
      'Батарея үнемдеу ерекшелігі және автозапуск';

  @override
  String get settingsBackgroundProtectionValue => 'Ашу';

  @override
  String get networkRoamingCurrentTitle => 'Ағымдағы желі';

  @override
  String get networkRoamingSmartTitle => 'Ақылды желілік ауысу';

  @override
  String get networkRoamingSmartDesc =>
      'Wi-Fi мен мобильді деректер арасында тегіс ауысу';

  @override
  String get networkRoamingCellularStealthTitle => 'Мобильді желі қорғауы';

  @override
  String get networkRoamingCellularStealthDesc =>
      'UDP блокталғанда сенімді арна';

  @override
  String get networkRoamingTrustedTitle =>
      'Ағымдағы желіні сенімді деп белгілеу';

  @override
  String get networkRoamingTrustedDesc => 'Бұл желіні сенімді деп белгілеу';

  @override
  String get networkRoamingMakeTrusted => 'Сенімді деп белгілеу';

  @override
  String get networkRoamingIsTrusted => 'Сенімді желі (белсенді)';

  @override
  String networkRoamingMtuLabel(int mtu) {
    return 'MTU: $mtu';
  }

  @override
  String get networkRoamingMtuAuto => 'Авто';

  @override
  String get networkRoamingCaptiveDetected =>
      'Ескерту: Wi-Fi кіру порталы анықталды';

  @override
  String get networkRoamingHistoryTitle => 'Желі тарихы мен жады';

  @override
  String get networkRoamingHistoryEmpty => 'Әзірге желі тарихы тіркелмеген';

  @override
  String get networkRoamingClearHistory => 'Желі жадын тазарту';

  @override
  String get networkRoamingHistoryCleared => 'Желі жады тазартылды';

  @override
  String get networkRoamingStatusActive => 'Қосулы';

  @override
  String get networkRoamingStatusOff => 'Өшірулі';

  @override
  String get appNameFull => 'Fetu';

  @override
  String get settingsAboutCoreTitle => 'Желі ядросы';

  @override
  String get settingsAboutProtocolsTitle => 'Протоколдар';

  @override
  String get aboutTermsTitle => 'Пайдалану шарттары';

  @override
  String get aboutPrivacyTitle => 'Құпиялылық саясаты';

  @override
  String get legalLinkUnavailable => 'Құжатты браузерде ашу мүмкін болмады.';

  @override
  String get subscriptionDisclosureTitle => 'Жазылым деректері';

  @override
  String get subscriptionDisclosureBody =>
      'Жүктеу және жаңарту кезінде Fetu провайдерге жазылым сілтемесін, кездейсоқ орнату ID және ОЖ нұсқасын жібереді.';

  @override
  String get subscriptionDisclosureConfirm => 'Рұқсат ету';

  @override
  String get vpnDisclosureTitle => 'VPN қалай жұмыс істейді';

  @override
  String get vpnDisclosureBody =>
      'Android VPN трафикті таңдаған сервер арқылы өткізеді. Провайдер IP-ді көреді; Fetu тарихты әзірлеушіге жібермейді.';

  @override
  String get vpnDisclosureConfirm => 'Жалғастыру';

  @override
  String get aboutLicensesTitle => 'Ашық бастапқы лицензиялар';

  @override
  String get networkKindWifi => 'Wi-Fi желісі';

  @override
  String networkKindWifiNamed(String ssid) {
    return 'Wi-Fi ($ssid)';
  }

  @override
  String get networkKindCellular => 'Мобильді деректер';

  @override
  String get networkKindEthernet => 'Сымды желі';

  @override
  String get networkKindOther => 'Басқа желі';

  @override
  String get networkKindNone => 'Байланыс жоқ';

  @override
  String networkRoamingHistoryBest(String protocol, int count) {
    return 'Үздік: $protocol · $count үлгі';
  }

  @override
  String get homeConnectHint =>
      'VPN қосу үшін серверді басыңыз. Өшіру үшін қайта басыңыз.';

  @override
  String get homeConnectHintGotIt => 'Түсінікті';

  @override
  String get homeStatPing => 'Пинг';

  @override
  String get popoverMoreRules => 'Ережелер мен сайттар';

  @override
  String get popoverMoreNetworks => 'Ағымдағы желі және тарих';

  @override
  String get settingsSplitTitle => 'Бөлінген туннель';

  @override
  String get routingSectionLists => 'Дайын тізімдер';

  @override
  String get routingSectionMySites => 'Менің сайттарым';

  @override
  String routingSectionProviderNamed(String name) {
    return '$name тізімдері';
  }

  @override
  String get routingListsHintGlobal =>
      'Барлық трафик VPN арқылы өтеді. Мұнда жарнама блоктауды қосуға болады.';

  @override
  String get routingListsHintSmart =>
      'Қосылған тізімдер тікелей жүреді немесе блокталады, қалғаны VPN қолданады.';

  @override
  String get routingListsHintSelective =>
      'Тек қосылған тізімдер мен сайттарыңыз VPN арқылы өтеді. Қалғаны тікелей.';

  @override
  String get routingPackInactive => 'Бұл режимде пайдаланылмайды';

  @override
  String get routingNoProviderLists =>
      'Бұл провайдер өз тізімдерін ұсынбайды — Fetu-дің кірістірілген тізімдері қолданылады.';

  @override
  String get settingsSubAutoUpdateTitle => 'Жазылым жаңартулары';

  @override
  String get settingsSubAutoUpdateSubtitle => 'Серверлерді өзі жаңартады';

  @override
  String get subAutoUpdateAutoShort => 'Провайдер';

  @override
  String get subAutoUpdateAutoTitle => 'Провайдер әдепкісі (Авто)';

  @override
  String get subAutoUpdateAutoHint =>
      'Провайдер аралығын пайдаланады (қосалқы 1 сағ)';

  @override
  String get subAutoUpdateOffShort => 'Өшірулі';

  @override
  String get subAutoUpdateOffTitle => 'Өшірулі';

  @override
  String get subAutoUpdateOffHint => 'Тек қолмен жаңарту';

  @override
  String get subAutoUpdate30mShort => '30m';

  @override
  String get subAutoUpdate30mTitle => 'Әр 30 минут сайын';

  @override
  String get subAutoUpdate1hShort => '1h';

  @override
  String get subAutoUpdate1hTitle => 'Әр сағат сайын';

  @override
  String get subAutoUpdate90mShort => '1.5h';

  @override
  String get subAutoUpdate90mTitle => 'Әр 1,5 сағат сайын';

  @override
  String get subAutoUpdate2hShort => '2h';

  @override
  String get subAutoUpdate2hTitle => 'Әр 2 сағат сайын';

  @override
  String get subAutoUpdate6hShort => '6h';

  @override
  String get subAutoUpdate6hTitle => 'Әр 6 сағат сайын';

  @override
  String get subAutoUpdate12hShort => '12h';

  @override
  String get subAutoUpdate12hTitle => 'Әр 12 сағат сайын';

  @override
  String get subAutoUpdate24hShort => '24h';

  @override
  String get subAutoUpdate24hTitle => 'Әр 24 сағат сайын';

  @override
  String subAutoUpdateLastUpdated(String time) {
    return 'Жаңартылды: $time';
  }

  @override
  String get subUpdatedJustNow => 'Жаңа ғана жаңартылды';

  @override
  String get subUpdatedOneMinuteAgo => '1 минут бұрын жаңартылды';

  @override
  String subUpdatedMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes минут бұрын жаңартылды',
      one: '$minutes минут бұрын жаңартылды',
    );
    return '$_temp0';
  }

  @override
  String get subUpdatedOneHourAgo => '1 сағат бұрын жаңартылды';

  @override
  String subUpdatedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours сағат бұрын жаңартылды',
      one: '$hours сағат бұрын жаңартылды',
    );
    return '$_temp0';
  }

  @override
  String get subUpdatedYesterday => 'Кеше жаңартылды';

  @override
  String subUpdatedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days күн бұрын жаңартылды',
      one: '$days күн бұрын жаңартылды',
    );
    return '$_temp0';
  }

  @override
  String subUpdatedMinutesAgoShort(int minutes) {
    return '$minutes мин бұрын жаңартылды';
  }

  @override
  String subUpdatedHoursAgoShort(int hours) {
    return '$hours сағ бұрын жаңартылды';
  }

  @override
  String subUpdatedDaysAgoShort(int days) {
    return '$days күн бұрын жаңартылды';
  }

  @override
  String get connectionErrorKillSwitchActive =>
      'VPN үзілді — IP қорғау үшін интернет кідіртілді.';

  @override
  String get connectionErrorKillSwitchUnavailable =>
      'Желіні блоктауды қосу мүмкін болмады. Қайта қосылыңыз немесе жүйелік VPN параметрлерін тексеріңіз.';

  @override
  String get connectionErrorOperatorRestricted =>
      'Желіңіз қазір интернеттің бір бөлігін ғана өткізеді. Бұл Fetu кінәсі емес: Wi‑Fi немесе провайдеріңіз ұсынса, басқа кіру нүктесін сынаңыз.';

  @override
  String get connectionErrorChannelsExhausted =>
      'Бұл сервердің барлық арналары жауап беруді тоқтатты. Қайта қосылыңыз немесе басқа сервер таңдаңыз.';

  @override
  String get killSwitchBannerTitle =>
      'Қауіпсіздігіңіз үшін интернет тоқтатылды';

  @override
  String get killSwitchBannerSubtitle =>
      'VPN кенеттен үзілді, сондықтан интернет өшірулі — нақты IP-іңіз ағып кетпейді. Қайта қосылыңыз немесе қорғауды өшіріңіз.';

  @override
  String get killSwitchBannerUnlockAction => 'Ажырату және желіні ашу';

  @override
  String get settingsKillSwitchTitle => 'Ағып кетуден қорғау';

  @override
  String get settingsKillSwitchSubtitle => 'VPN үзілсе интернетті тоқтатады';

  @override
  String get settingsKillSwitchNeedsService =>
      '«Барлық пайдаланушылар үшін» орнату қажет — Fetu орнатушысын қайта іске қосыңыз';

  @override
  String get settingsKillSwitchServiceUnavailable =>
      'Fetu қызметі жауап бермейді. Қолданбаны немесе компьютерді қайта іске қосыңыз';

  @override
  String get settingsKillSwitchUnsupportedPlatform =>
      'Бұл платформада қолдау көрсетілмейді';

  @override
  String get settingsKillSwitchForcedHint => '«Максимум» режимімен қосылды';

  @override
  String get settingsKillSwitchToggleTitle => 'VPN-сіз желіні блоктау';

  @override
  String get settingsKillSwitchChangePending => 'Параметр қолданылуда…';

  @override
  String get settingsKillSwitchChangeFailed =>
      'Желі блогын өзгерту мүмкін болмады. Қайталаңыз.';

  @override
  String get settingsKillSwitchSystemTitle => 'Телефон Fetu-ді жапса';

  @override
  String get settingsKillSwitchSystemShortLocked => 'Қосулы';

  @override
  String get settingsKillSwitchSystemShortPartial => 'Ішінара';

  @override
  String get settingsKillSwitchSystemShortOff => 'Өшірулі';

  @override
  String get settingsKillSwitchSystemHintLocked =>
      'Қосулы · Fetu жабық болса да қорғайды';

  @override
  String get settingsKillSwitchSystemHintAlwaysOn =>
      'Ішінара · Android-те VPN-сіз блоктауды қосыңыз';

  @override
  String get settingsKillSwitchSystemHintOff =>
      'Өшірулі · тек Fetu ашық кезде қорғайды';

  @override
  String get settingsKillSwitchSystemAppBypassTitle => 'Тікелей қолданбалар';

  @override
  String get settingsKillSwitchSystemAppBypassValue => 'Жұмысын тоқтатады';

  @override
  String get networkRoamingCaptiveAutoPauseTitle => 'Wi-Fi кіруінде автоүзіліс';

  @override
  String get networkRoamingCaptiveAutoPauseDesc =>
      'VPN Wi-Fi кіру беттерінде тоқтап, өзі жалғасады';

  @override
  String get captiveBannerTitle => 'Wi-Fi кіру қажет';

  @override
  String captiveBannerNamedTitle(String ssid) {
    return 'Wi-Fi \"$ssid\" кіруді талап етеді';
  }

  @override
  String get captiveBannerSubtitleNeedPause =>
      'VPN белсенді кезде кіру беттері жүктелмейді. Кіруді аяқтау үшін қорғауды қысқа уақытқа тоқтатыңыз.';

  @override
  String get captiveBannerSubtitleKillSwitch =>
      'Kill Switch қосулы. Wi-Fi-ға кіру үшін қорғауды уақытша тоқтату үшін төменді басыңыз.';

  @override
  String get captiveBannerActionPause => 'VPN-ді тоқтатып кіру';

  @override
  String get captiveBannerSubtitleSystemLockdown =>
      'Android VPN-ден тыс Wi-Fi кіруін блоктайды. Блоктауды басқару үшін жүйелік VPN параметрлерін ашыңыз.';

  @override
  String get captiveBannerActionVpnSettings => 'VPN параметрлері';

  @override
  String get captiveBannerSubtitlePaused =>
      'Wi-Fi кіру үшін VPN тоқтатылды — қатынау ашылғанда қорғау автоматты жалғасады.';

  @override
  String get captiveBannerActionResume => 'VPN-ді жалғастыру';

  @override
  String get captiveBannerDismiss => 'Жабу';

  @override
  String get settingsDnsTitle => 'DNS және сүзгілеу';

  @override
  String get settingsDnsSubtitle => 'Жарнама мен бақылау сүзгісі';

  @override
  String get dnsSheetTitle => 'DNS серверлері және қорғау';

  @override
  String get dnsSheetSubtitle =>
      'Кіретін сайттарыңызды провайдер мен бөгде Wi-Fi-дан жасырады';

  @override
  String get dnsActiveCardLabel => 'Қазір белсенді';

  @override
  String dnsFallbackSummary(String name) {
    return 'Қосалқы: $name';
  }

  @override
  String get dnsSourceSubscription => 'Жазылым DNS қолданылуда';

  @override
  String get dnsSourceUser => 'Сіздің таңдауыңыз';

  @override
  String get dnsSourceCustom => 'Сіздің мекенжайыңыз';

  @override
  String get dnsSourceBadgeSubscription => 'Жазылымнан';

  @override
  String get dnsFallbackAutoTag => 'авто';

  @override
  String get dnsJurisdictionUs => 'АҚШ';

  @override
  String get dnsJurisdictionCh => 'Швейцария';

  @override
  String get dnsJurisdictionCy => 'Кипр';

  @override
  String get dnsJurisdictionCa => 'Канада';

  @override
  String get dnsJurisdictionEu => 'Еуропалық Одақ';

  @override
  String get dnsJurisdictionGr => 'Грекия';

  @override
  String get dnsJurisdictionRu => 'Ресей';

  @override
  String get dnsJurisdictionAt => 'Австрия';

  @override
  String get dnsJurisdictionDk => 'Дания';

  @override
  String get dnsJurisdictionDe => 'Германия';

  @override
  String get dnsJurisdictionRuEu => 'Ресей / ЕО';

  @override
  String get dnsJurisdictionOwn => 'Сіздікі';

  @override
  String dnsSubscriptionPresentOverridden(String name) {
    return 'Жазылымның өз DNS-і ($name) бар, бірақ қазір сіздің таңдауыңыз қолданылуда.';
  }

  @override
  String dnsSubscriptionPresentActive(String name) {
    return 'Жазылым DNS-і ($name) қолданылуда. Өзіңіздікін қолдану үшін жоғарыдағы режимді ауыстырыңыз.';
  }

  @override
  String get dnsConflictTitle => 'Қай DNS жеңеді';

  @override
  String get dnsConflictAlwaysUser => 'Менің таңдауым';

  @override
  String get dnsConflictAlwaysUserHint =>
      'Әрқашан төменде таңдалған серверді қолдан';

  @override
  String get dnsConflictSubscriptionFirst => 'Жазылымнан';

  @override
  String get dnsConflictSubscriptionFirstHint =>
      'Бар болса жазылым DNS-ін, әйтпесе төменде таңдалғанды қолдан';

  @override
  String get dnsCategoryAll => 'Барлығы';

  @override
  String get dnsCategoryGeneral => 'Жылдам';

  @override
  String get dnsCategoryAdblock => 'Жарнама блоктау';

  @override
  String get dnsCategorySecurity => 'Қауіпсіздік';

  @override
  String get dnsCategoryFamily => 'Отбасы';

  @override
  String get dnsCategoryRegional => 'Тәуелсіз';

  @override
  String get dnsCategoryCustom => 'Арнайы / NextDNS';

  @override
  String get dnsBadgeNoLogs => 'Логтар жоқ';

  @override
  String get dnsBadgeAdBlock => 'Жарнама блоктау';

  @override
  String get dnsBadgeSecurity => 'Зиянды бағдарлама қорғауы';

  @override
  String get dnsBadgeFamilySafe => 'Отбасыға қауіпсіз';

  @override
  String get dnsBadgeFast => 'Жылдам';

  @override
  String get dnsBadgeDnssec => 'Жалғандауға қарсы';

  @override
  String get dnsBadgeCensorFree => 'Сүзгісіз';

  @override
  String get dnsNextDnsIdLabel => 'NextDNS профиль ID';

  @override
  String get dnsNextDnsIdHint => 'Мысалы: a1b2c3 (my.nextdns.io тақтасынан)';

  @override
  String get dnsNextDnsInvalidId =>
      'Жарамды NextDNS профиль ID енгізіңіз (4–24 әріп/сан)';

  @override
  String get dnsCustomAddressLabel => 'DNS мекенжайы (DoH / DoT / DoQ / IP)';

  @override
  String get dnsCustomAddressHint =>
      'https://dns.example.com/dns-query немесе tls://... немесе IP';

  @override
  String get dnsCustomInvalidAddress =>
      'Жарамды https://, tls://, quic://, h3:// URI немесе IPv4/IPv6 мекенжайын енгізіңіз';

  @override
  String get dnsCustomApply => 'Қолдану';

  @override
  String get dnsProviderFromSubscription => 'Жазылым DNS-і';

  @override
  String get dnsVariantStandard => 'Стандартты';

  @override
  String get dnsVariantDefault => 'Әдепкі';

  @override
  String get dnsVariantUnfiltered => 'Сүзгісіз';

  @override
  String get dnsVariantAdblock => 'Жарнама блоктайтын';

  @override
  String get dnsVariantSecurity => 'Қауіпсіздік';

  @override
  String get dnsVariantFamily => 'Отбасы';

  @override
  String get dnsVariantAdult => 'Ересектер сүзгісі';

  @override
  String get dnsVariantSecured => 'Қорғалған';

  @override
  String get dnsVariantEcs => 'Сізге жақын жылдам';

  @override
  String get dnsVariantHome => 'Үй';

  @override
  String get dnsVariantBasic => 'Негізгі';

  @override
  String get dnsVariantSafe => 'Қауіпсіз';

  @override
  String get dnsVariantProtective => 'Қорғаныш (EU)';

  @override
  String get dnsVariantProfile => 'Арнайы профиль';

  @override
  String get dnsVariantCustom => 'Арнайы URL';

  @override
  String get dnsDescCloudflareStandard => 'Өте жылдам, сүзгілеусіз, логтарсыз.';

  @override
  String get dnsDescAdguardUnfiltered =>
      'AdGuard-тан: жылдам және қауіпсіз, сүзгілеусіз.';

  @override
  String get dnsDescGoogleDns =>
      'Жалғандауға қарсы қорғанысы бар жылдам Google DNS.';

  @override
  String get dnsDescQuad9Unsecured =>
      'Швейцариялық коммерциялық емес. Блоктаусыз, логтарсыз.';

  @override
  String get dnsDescControlDP0 =>
      'Тегін Control D DNS. Сүзгілер мен логтар жоқ.';

  @override
  String get dnsDescDns4EuUnfiltered =>
      'Еуропалық тәуелсіз DNS. Сүзгілеу немесе логтар жоқ.';

  @override
  String get dnsDescAdguardDefault =>
      'Барлық қолданбаларда жарнама мен бақылауды блоктайды.';

  @override
  String get dnsDescControlDP2 =>
      'Жарнама, бақылау және зиянды сайттарды блоктайды. Тіркелусіз.';

  @override
  String get dnsDescLibreDnsNoads =>
      'Тәуелсіз ашық еуропалық DNS. Жарнама мен бақылауды блоктайды.';

  @override
  String get dnsDescDns4EuNoads =>
      'Еуропалық DNS: жарнама мен қауіпті сайттарды блоктайды.';

  @override
  String get dnsDescRethinkDns =>
      'Ашық бастапқы жеке DNS. Жарнама мен трекерлерді блоктайды.';

  @override
  String get dnsDescQuad9Secured =>
      'Швейцариялық коммерциялық емес. Зиянды бағдарлама мен фишингті блоктайды.';

  @override
  String get dnsDescQuad9Ecs =>
      'Quad9 Secured сияқты, бірақ сізге жақын серверлерді таңдайды.';

  @override
  String get dnsDescCloudflareSecurity =>
      'Өте жылдам DNS. Зиянды бағдарлама мен фишингті блоктайды.';

  @override
  String get dnsDescControlDP1 =>
      'Тегін Control D. Қауіпті және жұқтырған сайттарды блоктайды.';

  @override
  String get dnsDescOpenDnsHome =>
      'Cisco DNS, жылдар бойы сыналған. Фишингті блоктайды.';

  @override
  String get dnsDescCleanBrowsingSecurity =>
      'Қауіпсіздік DNS: зиянды бағдарлама, майнерлер мен фишингті блоктайды.';

  @override
  String get dnsDescDns4EuProtective =>
      'Киберқауіптерден қорғайтын еуропалық DNS.';

  @override
  String get dnsDescYandexSafe =>
      'Ресей мен ТМД-да жылдам. Фишинг пен жалған сайттарды блоктайды.';

  @override
  String get dnsDescAdguardFamily =>
      'Жарнама мен 18+ сайттарды блоктайды, балаларға қауіпсіз іздеуді қосады.';

  @override
  String get dnsDescCloudflareFamily =>
      'Зиянды сайттар мен ересектер мазмұнын блоктайды.';

  @override
  String get dnsDescCleanBrowsingFamily =>
      'Қатаң сүзгі: 18+, проксилер және қауіпсіз іздеу.';

  @override
  String get dnsDescCleanBrowsingAdult =>
      'Ересектер мазмұнын және зиянды сайттарды блоктайды.';

  @override
  String get dnsDescControlDFamily =>
      'Жарнама, зиянды бағдарлама және 18+ сайттарды блоктайды.';

  @override
  String get dnsDescOpenDnsFamily =>
      'Cisco отбасылық DNS: 18+ және фишинг сайттарын блоктайды.';

  @override
  String get dnsDescYandexFamily =>
      'Жарнама мен 18+ сайттарды блоктайды, қауіпсіз іздеуді қосады.';

  @override
  String get dnsDescDigitaleGesellschaft =>
      'Швейцариялық коммерциялық емес. Логтар мен блоктаусыз.';

  @override
  String get dnsDescAppliedPrivacy =>
      'Австриялық тәуелсіз DNS. Сүзгілеу немесе дерек жинау жоқ.';

  @override
  String get dnsDescUncensoredDns =>
      'Дат тәуелсіз DNS. Сүзгілеу немесе логтар жоқ.';

  @override
  String get dnsDescDnsSb => 'Тәуелсіз: логтар жоқ, сүзгілеу жоқ.';

  @override
  String get dnsDescLibreDnsStandard =>
      'Еуропалық қауымдастық DNS. Сүзгілеу жоқ, логтар жоқ.';

  @override
  String get dnsDescYandexBasic =>
      'Ресей мен ТМД үшін жылдам DNS. Сүзгілеу жоқ.';

  @override
  String get dnsDescComssOne =>
      'Аймақтық DNS: жарнама мен қауіптерді блоктайды.';

  @override
  String get dnsDescNextDns => 'Профиліңіз: my.nextdns.io-дан ID қойыңыз.';

  @override
  String get dnsDescCustom => 'Мекенжайыңыз: DoH, DoT, DoQ немесе IP.';

  @override
  String get commonClose => 'Жабу';

  @override
  String get trayShowWindow => 'Fetu-ді ашу';

  @override
  String get trayQuit => 'Шығу';

  @override
  String get settingsSectionDesktop => 'ЖҮЙЕ ЖӘНЕ ІСКЕ ҚОСУ';

  @override
  String get settingsDesktopAutostartTitle => 'Автозапуск';

  @override
  String get settingsDesktopAutostartSubtitle =>
      'Кіру кезінде іске қосылады; жабу науаға жібереді';

  @override
  String get settingsDesktopAutostartFailed =>
      'Кіру кезінде іске қосуды жаңарту мүмкін болмады';

  @override
  String get actionClear => 'Тазарту';

  @override
  String get subQrToggleTorch => 'Шамды қосу/өшіру';

  @override
  String get startupRecoveryTitle => 'Қолданба сақтауын жүктеу мүмкін болмады';

  @override
  String get startupRecoverySubtitle =>
      'Жергілікті параметрлер файлы бүлінген немесе басқа процесс құлыптаған.';

  @override
  String get startupRecoveryErrorLabel => 'Техникалық код';

  @override
  String get startupRecoveryRetry => 'Іске қосуды қайталау';

  @override
  String get startupRecoveryReset => 'Параметрлер кэшін қалпына келтіру';

  @override
  String get startupRecoveryResetNote =>
      'Қауіпсіз сақтаудағы жазылымдар мен кілттер сақталады.';

  @override
  String get diagnosticsCoreLogSection => 'Оқиғалар журналы';

  @override
  String get diagnosticsCoreLogSubtitle => 'IP, домен немесе кілттер жоқ';

  @override
  String get diagnosticsStartupWarningsTitle => 'Іске қосу ескертулері';

  @override
  String get diagnosticsCoreLogEmpty =>
      'Әзірге ядро оқиғасы немесе ескерту жоқ';

  @override
  String get diagnosticsCoreLogRefresh => 'Журналды жаңарту';

  @override
  String get diagnosticsCoreLogCopy => 'Журналды көшіру';

  @override
  String get diagnosticsCoreLogCopied => 'Тазартылған журнал көшірілді';

  @override
  String reportLineStartupWarnings(String warnings) {
    return 'Іске қосу ескертулері: $warnings';
  }

  @override
  String get reportSectionCoreLogs => 'Ядро журналы (тазартылған):';

  @override
  String get settingsUpdateCheckButton => 'Жаңартуларды тексеру';

  @override
  String get settingsUpdateOpenPlay => 'Google Play-дегі жаңартулар';

  @override
  String get settingsUpdateChecking => 'Нұсқа тексерілуде…';

  @override
  String get settingsUpdateUpToDate => 'Сізде ең соңғы нұсқа бар';

  @override
  String settingsUpdateAvailable(String version) {
    return '$version нұсқасы қолжетімді';
  }

  @override
  String get settingsUpdateDownload => 'Жаңартуды жүктеп алу';

  @override
  String get settingsUpdateError => 'Жаңартуларды тексеру мүмкін болмады';

  @override
  String get settingsUpdateOpenReleases => 'Релиздер бетін ашу';

  @override
  String get subTooltipCabinet => 'Тіркелгі және жоспар';

  @override
  String get subCabinetFallbackSummary => 'Жазылым қорытындысы';

  @override
  String subCabinetNodesCount(int count) {
    return 'Жазылымдағы серверлер: $count';
  }

  @override
  String subTrafficResetAt(String date) {
    return 'Трафик $date күні қалпына келтіріледі';
  }

  @override
  String get subManageDevicesAction => 'Құрылғылар';

  @override
  String get subRenewAction => 'Жаңарту';

  @override
  String get subOpenLinkFailed => 'Сілтемені ашу мүмкін болмады';

  @override
  String get settingsLanBypassTitle => 'Жергілікті желі';

  @override
  String get settingsLanBypassSubtitle =>
      'Роутер мен принтер — тікелей, VPN-сіз';

  @override
  String get settingsIpv6Title => 'Заманауи мекенжайлар (IPv6)';

  @override
  String get settingsIpv6Subtitle =>
      'IPv6 ағып кетуі жабық. Тек сайт ашылмаса қосыңыз';

  @override
  String get settingsIpv6LockedStrict => '«Максимум» режимімен өшірілді';

  @override
  String get settingsAutoConnectTitle => 'Автоқосылу';

  @override
  String get settingsAutoConnectSubtitle => 'Іске қосылғанда VPN қосу';

  @override
  String get settingsAutoConnectOff => 'Қолмен';

  @override
  String get settingsAutoConnectOnLaunchLabel => 'Іске қосылғанда';

  @override
  String get settingsAutoConnectUntrustedLabel => 'Сенімсіз Wi-Fi';

  @override
  String get settingsAutoConnectBothLabel => 'Іске қосу және Wi-Fi';

  @override
  String get settingsAutoConnectLaunchTitle => 'Қолданба ашылғанда';

  @override
  String get settingsAutoConnectLaunchHint => 'Бірден соңғы серверге қосылу';

  @override
  String get settingsAutoConnectUntrustedTitle => 'Сенімсіз Wi-Fi желілерінде';

  @override
  String get settingsAutoConnectUntrustedHint =>
      'Кез келген бейтаныс Wi-Fi-да VPN қосылады';

  @override
  String networkRoamingTrustedHint(String name) {
    return 'Бұл желіде автоқосылуды өткізіп жіберу ($name)';
  }

  @override
  String get networkRoamingNoNetwork => 'Белсенді желі жоқ';

  @override
  String get networkRoamingMtuTitle => 'Арнайы MTU';

  @override
  String networkRoamingMtuValue(int mtu) {
    return '$mtu байт';
  }

  @override
  String get networkRoamingMtuHint =>
      'Мобильді желілерде беттер тежелсе азайтыңыз';

  @override
  String get settingsAppsSplitTitle => 'Әр қолданбаны бағыттау';

  @override
  String get settingsAppsSplitSubtitle =>
      'Қай қолданбалар VPN қолданатынын таңдаңыз';

  @override
  String settingsAppsSplitCount(int count) {
    return '$count ереже';
  }

  @override
  String get appsPickerTitle => 'Қолданбалар (Android)';

  @override
  String get appsPickerSearchHint => 'Қолданбаларды іздеу…';

  @override
  String get appsPickerShowSystem => 'Жүйе';

  @override
  String get appsPickerLoading => 'Орнатылған қолданбалар жүктелуде…';

  @override
  String get appsPickerEmpty => 'Сәйкес қолданба табылмады';

  @override
  String get appsPickerStateDefault => 'Режимді ұстану';

  @override
  String get appsPickerActionProxy => 'VPN арқылы';

  @override
  String get appsPickerActionDirect => 'Тікелей';

  @override
  String get appsPickerActionBlock => 'Блоктау';

  @override
  String get appsPickerActionServer => 'Сервер арқылы';

  @override
  String get appsPickerActionServerTitle => 'Сервер арқылы…';

  @override
  String get appsPickerActionServerHint =>
      'Әрқашан таңдалған сервер арқылы, қалған VPN-нан бөлек';

  @override
  String get appsPickerServerPickTitle => 'Қай сервер арқылы?';

  @override
  String get appsPickerServerEmpty =>
      'Бекітуге болатын сервер жоқ. Жазылымды қосыңыз немесе жаңартыңыз.';

  @override
  String get appsPickerServerUnavailable => 'Сервер қолжетімсіз';

  @override
  String get appsPickerServerUnavailableHint =>
      'Түйін жазылымнан жоғалды немесе қолдау көрсетілмейді. Қосымша күтіп, сіз басқа серверді таңдағанша интернетке шықпайды.';

  @override
  String get appsPickerServerStrictHint =>
      'Толық қорғау режимінде жеке серверді таңдау жұмыс істемейді';

  @override
  String get appsPickerActionDefault => 'Қалпына келтіру';

  @override
  String get appsPickerGooglePlayNote =>
      'Желіге қатынауы бар орнатылған қолданбаларды көрсетеді (Google Play талаптарына сай).';

  @override
  String get strictIsolationTooltip => 'Қорғау және құпиялылық';

  @override
  String get settingsStrictIsolationTitle => 'Толық қорғау';

  @override
  String get settingsStrictIsolationSubtitle =>
      'Бүкіл интернет тек VPN арқылы. Үш қорғауды да қосады';

  @override
  String get strictIsolationStatusActive => 'Белсенді';

  @override
  String get strictIsolationStatusOff => 'Өшірулі';

  @override
  String get strictIsolationToggleTitle => 'Толық қорғау';

  @override
  String get strictIsolationToggleHint =>
      'Бүкіл интернет VPN арқылы өтеді, ерекшеліксіз';

  @override
  String get strictIsolationNoticePendingHint =>
      'VPN қосылғанда қорғау басталады.';

  @override
  String get strictIsolationNoticeOffHint =>
      'Бағыттау ережелеріңіз қайта белсенді.';

  @override
  String get strictIsolationBlockLanTitle => 'Wi-Fi құрылғыларынан жасыру';

  @override
  String get strictIsolationBlockLanHint =>
      'Принтер мен ТВ көрінбейді; үйдегі интернет істей береді';

  @override
  String get strictIsolationPinIpTitle => 'Мекенжайыңызды бақылау';

  @override
  String get strictIsolationPinIpHint =>
      'Мекенжай немесе ел өзгерсе интернетті тоқтатады';

  @override
  String get strictIsolationStatusOffTitle => 'Стандартты қорғау';

  @override
  String get strictIsolationStatusOffHint =>
      'Үй желіңіз бен ережелеріңіз әдеттегідей жұмыс істейді';

  @override
  String get protectionStatusKillSwitchTitle => 'Желі блогы қосулы';

  @override
  String get protectionStatusKillSwitchHint =>
      'VPN үзілсе интернет бірден тоқтайды';

  @override
  String get protectionStatusKillSwitchHoldTitle =>
      'Қауіпсіздігіңіз үшін интернет тоқтатылды';

  @override
  String get protectionStatusKillSwitchHoldHint =>
      'VPN үзілді. Серверге қайта қосылыңыз немесе төменнен қорғауды өшіріңіз';

  @override
  String get protectionSummaryNormal => 'Стандартты';

  @override
  String get protectionSummaryStrict => 'Толық қорғау';

  @override
  String get protectionSummaryIpv6Off => 'IPv6 өшірулі';

  @override
  String get protectionSummaryIpv6On => 'IPv6 қосулы';

  @override
  String get protectionEnvExitTitle => 'Мекенжай мен орта тексеру';

  @override
  String get protectionEnvDisconnectedHint =>
      'Шығыс IP мен ортаны тексеру үшін VPN-ге қосылыңыз';

  @override
  String get protectionEnvConnectedHint =>
      'IP түрі, уақыт белдеуі және құрылғы тілі — тексеру үшін басыңыз';

  @override
  String get protectionEnvExitCheck => 'Тексеру';

  @override
  String get protectionEnvIpPinned => 'IP бекітілді';

  @override
  String get protectionEnvIpResidential => 'Тұрғын IP';

  @override
  String get protectionEnvIpIsp => 'ISP IP';

  @override
  String get protectionEnvIpDatacenter => 'Деректер орталығы';

  @override
  String get protectionEnvIpUnknown => 'IP түрі белгісіз';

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
    return 'Тіл $lang ✓';
  }

  @override
  String protectionEnvLangMismatch(String lang, String country) {
    return 'Тіл $lang ≠ $country';
  }

  @override
  String get routingBypassLanStrictHint =>
      '«Қорғау және құпиялылық» ішінде басқарылады';

  @override
  String get strictIsolationStatusWaitingTitle => 'Толық қорғау дайын';

  @override
  String get strictIsolationStatusWaitingHint =>
      'VPN-ге қосылыңыз — қорғау автоматты басталады';

  @override
  String get strictIsolationStatusCheckingTitle => 'Қорғау тексерілуде…';

  @override
  String get strictIsolationStatusCheckingHint => 'Бұл бірнеше секунд алады';

  @override
  String get strictIsolationStatusOkTitle => 'Толық қорғау қосулы';

  @override
  String strictIsolationStatusOkHint(String exit) {
    return 'Барлық трафик VPN арқылы · $exit';
  }

  @override
  String get strictIsolationStatusWarnTitle => 'Қорғау жұмыс істейді';

  @override
  String get strictIsolationStatusWarnDeviceHint =>
      'Құрылғы белдеуі немесе тілі сервер елінен өзгеше — бұл ағып кету емес';

  @override
  String get strictIsolationStatusWarnDatacenterHint =>
      'Деректер орталығы сервері — кей сайттар қосымша тексеру сұрауы мүмкін';

  @override
  String get strictIsolationStatusUnverifiedTitle => 'Толық қорғау қосулы';

  @override
  String get strictIsolationStatusUnverifiedHint =>
      'Интернеттегі мекенжайыңызды тексеру үшін басыңыз';

  @override
  String get strictIsolationStatusMismatchTitle => 'Мекенжай өзгерді';

  @override
  String get strictIsolationStatusMismatchHint =>
      'Интернет тоқтатылды — жаңа мекенжайды растаңыз';

  @override
  String get strictIsolationStatusMismatchDisconnectedHint =>
      'Туннель тоқтады — жаңа мекенжайды растаңыз';

  @override
  String get strictIsolationVerifyNow => 'Қайта тексеру';

  @override
  String get strictIsolationMismatchTitle => 'Интернет мекенжайыңыз өзгерді';

  @override
  String get strictIsolationDismissBanner => 'Хабарландыруды жабу';

  @override
  String strictIsolationMismatchSubtitle(String prev, String next) {
    return 'Бұрын: $prev, қазір: $next. Жаңа мекенжайды растағанша интернет үзілді.';
  }

  @override
  String strictIsolationMismatchDisconnectedSubtitle(String prev, String next) {
    return 'Бұрын: $prev, қазір: $next. Мекенжай өзгерді, сондықтан VPN тоқтады — жаңа мекенжайды растаңыз.';
  }

  @override
  String get strictIsolationConfirmNewExit => 'Жаңа шығысты растау';

  @override
  String get cabinetStatusActive => 'Белсенді';

  @override
  String get cabinetStatusExpired => 'Мерзімі өткен';

  @override
  String get cabinetStatusTrial => 'Сынақ';

  @override
  String get cabinetStatusLimited => 'Шектеулі';

  @override
  String get cabinetStatusDisabled => 'Өшірулі';

  @override
  String get cabinetMetricTraffic => 'Трафик';

  @override
  String get cabinetMetricDevices => 'Құрылғылар';

  @override
  String get cabinetMetricExpires => 'Жарамды';

  @override
  String get cabinetGroupCabinet => 'Тіркелгі және бот';

  @override
  String get cabinetGroupSupport => 'Қолдау';

  @override
  String get cabinetGroupSocial => 'Әлеуметтік желілер';

  @override
  String get cabinetGroupDocs => 'Құжаттар';

  @override
  String get cabinetGroupOther => 'Сілтемелер';

  @override
  String get cabinetLinkConfirmTitle => 'Сайтты браузерде ашу керек пе?';

  @override
  String cabinetLinkConfirmBody(String host) {
    return '$host сілтемесі Fetu-дан тыс ашылады. Сенімді болмасаңыз, құпиясөз не карта деректерін енгізбеңіз.';
  }

  @override
  String get cabinetLinkConfirmIdn =>
      'Ескерту: мекенжайда әдеттен тыс таңбалар бар — сайт басқасын еліктеуі мүмкін.';

  @override
  String get cabinetLinkOpen => 'Ашу';

  @override
  String get cabinetDevicesTitle => 'Құрылғылар';

  @override
  String get cabinetDevicesEmpty => 'Әзірге құрылғы жоқ';

  @override
  String get cabinetDevicesManage => 'Құрылғыларды басқару';

  @override
  String get cabinetDeviceCurrent => 'Бұл құрылғы';

  @override
  String cabinetDeviceLastSeen(String date) {
    return 'Соңғы көрінгені: $date';
  }

  @override
  String get cabinetDeviceRename => 'Атын өзгерту';

  @override
  String get cabinetDeviceRenameTitle => 'Құрылғы атауы';

  @override
  String get cabinetDeviceRemove => 'Алып тастау';

  @override
  String get cabinetDeviceRemoveTitle => 'Құрылғы алынып тасталсын ба?';

  @override
  String cabinetDeviceRemoveBody(String name) {
    return '«$name» VPN қатынауынан айырылады және жоспар орны босатылады.';
  }

  @override
  String get cabinetDeviceAdd => 'Құрылғы қосу';

  @override
  String get cabinetDeviceAddHint =>
      'Теледидар немесе басқа құрылғы үшін бөлек кілт жасайды.';

  @override
  String get cabinetDeviceIssued => 'Кілт жасалды';

  @override
  String get cabinetDeviceIssuedHint =>
      'Осы жазылым сілтемесін жаңа құрылғыда ашып, бөліспеңіз.';

  @override
  String get cabinetDeviceCopyLink => 'Сілтемені көшіру';

  @override
  String get cabinetErrUnavailable =>
      'Қызмет қолжетімсіз. Байланысты тексеріп қайталаңыз.';

  @override
  String get cabinetErrNotAllowed => 'Провайдер бұл әрекетке рұқсат бермеді.';

  @override
  String get cabinetErrNotFound => 'Құрылғы табылмады — тізімді жаңартыңыз.';

  @override
  String get cabinetErrRateLimited =>
      'Тым көп сұраныс. Бір минут күте тұрыңыз.';

  @override
  String get cabinetErrNoSlot =>
      'Жоспардың барлық орны толған. Пайдаланылмаған құрылғыны алып тастаңыз.';

  @override
  String get cabinetErrInvalid => 'Провайдер күтпеген жауап қайтарды.';

  @override
  String get cabinetDevicePickReplace =>
      'Жоспардың барлық орны толған. Жаңасы алмастыратын құрылғыны таңдаңыз';

  @override
  String get cabinetDeviceReplace => 'Ауыстыру';

  @override
  String cabinetTrafficLeft(String amount) {
    return '$amount қалды';
  }

  @override
  String get cabinetQuotaExhausted => 'Шекке жетті';

  @override
  String cabinetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days күн қалды',
      one: '$days күн қалды',
    );
    return '$_temp0';
  }

  @override
  String get cabinetExpiresToday => 'бүгін аяқталады';

  @override
  String get cabinetExpiredNote => 'мерзімі өткен';

  @override
  String get routingStrictActiveTitle => 'Қатаң қорғау белсенді';

  @override
  String get routingStrictActiveBody =>
      'Барлық трафик тек VPN арқылы өтеді. Жергілікті айналып өту ережелері кідіртілді — тек жарнама блоктау белсенді қалады.';

  @override
  String get routingSectionProviders => 'Қызмет ережелері';

  @override
  String get routingProviderAutoTitle => 'Авто (белсенді VPN)';

  @override
  String routingProviderAutoDescActive(String name) {
    return 'Белсенді ережелер: $name';
  }

  @override
  String get routingProviderAutoDescEmpty =>
      'Қосылған VPN қызметінің ережелерін қолданады';

  @override
  String get routingProviderBadgeActive => 'Белсенді';

  @override
  String get routingProviderBadgePinned => 'Бекітілген';

  @override
  String get routingProviderPinAction => 'Қолдану';

  @override
  String routingProviderDetailsLabel(int count) {
    return 'Кіреді ($count)';
  }

  @override
  String get routingProviderNoRulesDesc =>
      'Бұл қызметтің арнайы тізімдері жоқ — Fetu гео-базалары белсенді';

  @override
  String get routingPackDownloadAction => 'Жүктеп алу';

  @override
  String get routingPackRefreshAction => 'Жаңарту';

  @override
  String get routingPackDeleteAction => 'Жою';

  @override
  String get routingPackActionsTooltip => 'Әрекеттер';

  @override
  String get routingProviderSummaryReady => 'Тізім дайын және белсенді';

  @override
  String get routingProviderSummaryInline => 'Қызмет ережелері белсенді';

  @override
  String get routingProviderSummaryPending => 'VPN қосылғанда жүктеледі';

  @override
  String get routingProviderSummaryLkg => 'Сақталған тізім қолданылуда';

  @override
  String get routingProviderSummaryFailed => 'VPN қосылғанда жүктеледі';

  @override
  String get routingProviderSummaryDisabled => 'Қызмет тізімі өшірулі';

  @override
  String get routingProviderRemoveTooltip => 'Тізімді алып тастау';

  @override
  String get routingSectionGeoBases => 'Дайын тізімдер · GitHub';

  @override
  String get routingGeoNeedVpnNote =>
      'Бұл тізімді жүктеу үшін VPN-ге қосылыңыз';

  @override
  String routingGeoSummaryReady(int ready, int total) {
    return 'GitHub-тан жүктелді: $total тізімнің $ready';
  }

  @override
  String get routingGeoSummaryNeedDownload =>
      'VPN қосылғаннан кейін автоматты жүктеледі';

  @override
  String get routingGeoSummaryFailed =>
      'Бұл тізімдерді жүктеу үшін VPN-ге қосылыңыз';

  @override
  String get routingGeoStatusReady => 'Жүктелді';

  @override
  String get routingGeoStatusLkg => 'Кэштен';

  @override
  String get routingRegionSelectHint =>
      'Жергілікті сайттар мен банктер тікелей өтуі үшін еліңізді таңдаңыз';

  @override
  String get routingPackRknTitle =>
      'Тікелей қолжетімсіз ресурстар — VPN арқылы';

  @override
  String get routingPackRknDesc =>
      'GitHub · RunetFreedom (блокталған домендер мен IP)';

  @override
  String get routingSectionBaseProtection => 'Негізгі қорғау және желі';

  @override
  String get routingSectionCustomLists => 'Арнайы тізімдер (.srs)';

  @override
  String get routingCustomAddBtn => '.srs сілтемесін қосу';

  @override
  String get routingCustomSheetTitle => 'Арнайы ереже тізімі (.srs)';

  @override
  String get routingCustomSheetHint =>
      '.srs тізіміне HTTPS сілтеме қойыңыз (мысалы, GitHub немесе провайдерден).';

  @override
  String get routingCustomUrlLabel => 'Сілтеме https://.../*.srs';

  @override
  String get routingCustomNameLabel => 'Атауы (қосымша)';

  @override
  String get routingCustomNameHint => 'Мысалы: Ойындар немесе Жаңалықтар';

  @override
  String get routingCustomActionLabel =>
      'Бұл тізімдегі сайттар қалай бағытталсын?';

  @override
  String get routingCustomActionHint =>
      '.srs файлы тек мекенжайларды сақтайды, сондықтан олармен жұмыс тәсілін таңдаңыз:';

  @override
  String get routingCustomActionProxyDesc =>
      'Блокталған сайттар, әлеуметтік қолданбалар мен қызметтер үшін';

  @override
  String get routingCustomActionDirectDesc =>
      'Банктер, жергілікті сайттар және жылдам тікелей қатынау үшін';

  @override
  String get routingCustomActionBlockDesc =>
      'Жарнама, баннер және трекер блоктау тізімдері үшін';

  @override
  String get routingCustomStatusPending => 'VPN-де жүктеледі';

  @override
  String get routingCustomSubmitBtn => 'Жүктеп алу және қосу';

  @override
  String get routingCustomPasteBtn => 'Қою және қосу';

  @override
  String get routingCustomErrEmpty => '.srs файлына HTTPS сілтеме енгізіңіз';

  @override
  String get routingCustomErrHttps =>
      'Тек қауіпсіз https:// сілтемелеріне рұқсат берілген';

  @override
  String get routingCustomErrDuplicate => 'Бұл сілтеме әлдеқашан қосылған';

  @override
  String get routingCustomErrLimit => 'Арнайы тізімдер шегіне жетті';

  @override
  String routingCustomSizeKb(int kb) {
    return '$kb KB';
  }

  @override
  String get routingCustomRefreshTooltip => 'Файлды жаңарту';

  @override
  String get routingCustomDeleteTooltip => 'Тізімді алып тастау';

  @override
  String get routingRuleAlreadyViaVpn => 'Әлдеқашан VPN арқылы';

  @override
  String get routingRuleAlreadyDirect => 'Әлдеқашан тікелей';

  @override
  String get routingAppsConfiguredSection => 'Бапталған';

  @override
  String get routingAppsCatalogSection => 'Барлық қолданбалар';

  @override
  String get routingAppsSystemSection => 'Жүйелік компоненттер';

  @override
  String get routingAppsSystemEmpty =>
      'Жасырын жүйелік желі қолданбасы табылмады';

  @override
  String get routingAppActionDefaultHint => 'Таңдалған режимді ұстанады';

  @override
  String get routingAppActionDirectHint => 'Әрқашан тікелей, VPN-сіз';

  @override
  String get routingAppActionProxyHint =>
      'Әрқашан VPN арқылы (жергілікті болса да)';

  @override
  String get routingAppActionBlockHint => 'Интернет қатынауын блоктау';

  @override
  String get routingAppActionServerHint =>
      'Әрқашан таңдалған сервер арқылы, негізгі VPN-нан бөлек';

  @override
  String get routingRuleUnavailableExit => 'Сервер қолжетімсіз';

  @override
  String get desktopAppsHintExcept =>
      'Қолданба таңдаңыз — оның қызметтері мен қалтасындағы әр процесс осы ережені ұстанады.';

  @override
  String get desktopAppsHintOnly =>
      'VPN арқылы өтуі керек қолданбаларды белгілеңіз. Қалғандары тікелей қалады.';

  @override
  String get desktopAppsSearchHint => 'Қолданбаларды іздеу…';

  @override
  String get desktopAppsShowRunning => 'Жұмыс істеп тұрған';

  @override
  String get desktopAppsLoading => 'Қолданбалар ізделуде…';

  @override
  String get desktopAppsEmpty => 'Ештеңе табылмады';

  @override
  String get desktopAppsEmptyRunning =>
      'Қазір желіге қатынауы бар жұмыс істеп тұрған қолданба жоқ';

  @override
  String get desktopAppsCatalogSection => 'Бағдарламалар';

  @override
  String get desktopAppsRunningSection => 'Қазір жұмыс істеп тұр';

  @override
  String desktopAppsProcessCount(int count) {
    return 'Процестер: $count';
  }

  @override
  String desktopAppsMoreProcesses(int count) {
    return '+$count тағы';
  }

  @override
  String get desktopAppsRuleCovers => 'Ережеге кіреді';

  @override
  String get desktopAppsIncludeFolder =>
      'Қолданба қалтасындағы барлық процестер';

  @override
  String get desktopAppsIncludeFolderHint =>
      'Қолданба қалтасынан қызметтер, жаңартулар мен ойындар';

  @override
  String get desktopAppsRunningSubtitle => 'Қазір жұмыс істеп тұр';

  @override
  String get steamDirectPresetTitle => 'Steam және ойындар тікелей';

  @override
  String get steamDirectPresetSubtitleApplyGames =>
      'Steam клиенті, жаңартуларды жүктеу және Steam папкаларындағы ойындар VPN-сыз жүреді.';

  @override
  String get steamDirectPresetSubtitleApplyClientOnly =>
      'Steam клиенті мен қызметтері VPN-сыз жүреді. Ойындар папкасы табылмады — оны төмендегі Steam ережесіне қолмен қосуға болады.';

  @override
  String get steamDirectPresetSubtitleActiveGames =>
      'Steam клиенті, жаңартулар және Steam папкаларындағы ойындар VPN-сыз жүреді.';

  @override
  String get steamDirectPresetSubtitleActiveClientOnly =>
      'Steam клиенті VPN-сыз жүреді. Ойындар папкалары ережеге кірмейді.';

  @override
  String get routingSitesCatalogSection => 'Танымал сайттар';

  @override
  String get routingSitesCustomSection => 'Жаңа сайт';

  @override
  String routingSitesCatalogFooter(int count) {
    return 'Іздеуде $count+ сайт бар — атауын, доменін немесе бүркеншігін жазыңыз';
  }

  @override
  String routingSiteGroupSub(String domain, int count) {
    return '$domain · $count домен';
  }

  @override
  String get routingSiteActionDefaultHint =>
      'Режим ережелерін ұстан (ережені алып таста)';

  @override
  String get routingSiteNoCatalogMatch =>
      'Каталогта табылмады — толық доменді жазыңыз (мыс. site.org)';

  @override
  String get realDelaySuccess => 'Байланыс жұмыс істеп тұр';

  @override
  String get telemetryDetailsShow => 'Барлық параметрлер';

  @override
  String get telemetryDetailsHide => 'Жию';

  @override
  String get diagnosticsReportShow => 'Есеп мәтінін көрсету';

  @override
  String get diagnosticsReportHide => 'Есеп мәтінін жасыру';

  @override
  String diagnosticsLogShowAll(int count) {
    return 'Барлығын көрсету ($count)';
  }

  @override
  String get diagnosticsLogCollapse => 'Журналды жию';

  @override
  String get diagnosticsLevelInfo => 'Ақпарат';

  @override
  String get diagnosticsLevelWarn => 'Ескерту';

  @override
  String get diagnosticsLevelError => 'Қате';

  @override
  String get diagnosticsLevelFatal => 'Сыни';

  @override
  String get diagnosticsSourceStartup => 'Іске қосу';

  @override
  String get diagnosticsSourceCore => 'Ядро';

  @override
  String get diagnosticsSourceTunnel => 'Туннель';

  @override
  String get diagnosticsSourceFailover => 'Сақтық арналар';

  @override
  String get diagnosticsSourceFlutter => 'Интерфейс';

  @override
  String get diagnosticsSourcePlatform => 'Платформа';

  @override
  String get diagnosticsSourceZone => 'Қосымша қателері';

  @override
  String get diagnosticsSourceStrictIsolation => 'Толық қорғаныс';

  @override
  String get diagnosticsSourceAutoConnect => 'Автоқосылу';

  @override
  String get diagnosticsEventInitFailed => 'Компонент іске қосылмады';

  @override
  String get diagnosticsEventBootstrapFailed => 'Қосымша іске қосылмады';

  @override
  String get diagnosticsEventTunnelConnected => 'Туннель қосылды';

  @override
  String get diagnosticsEventTunnelDisconnected => 'Туннель ажыратылды';

  @override
  String get diagnosticsEventTunnelError => 'Туннель қатесі';

  @override
  String get diagnosticsEventTunnel => 'Туннель оқиғасы';

  @override
  String get diagnosticsEventChannelsExhausted => 'Барлық арналар қолжетімсіз';

  @override
  String get diagnosticsEventChannelSwitched => 'Сақтық арнаға ауысты';

  @override
  String get diagnosticsEventExitPinned => 'Шығу мекенжайы бекітілді';

  @override
  String get diagnosticsEventExitConfirmed => 'Шығу мекенжайы расталды';

  @override
  String get diagnosticsEventExitChanged => 'Шығу мекенжайы өзгерді';

  @override
  String get diagnosticsEventAutoConnectStarted => 'Автоқосылу басталды';

  @override
  String get diagnosticsEventAutoConnectSkipped => 'Автоқосылу өткізілді';

  @override
  String get diagnosticsEventCoreEvent => 'Ядро оқиғасы';

  @override
  String get diagnosticsEventCoreWarning => 'Ядро ескертуі';

  @override
  String get diagnosticsEventCoreError => 'Ядро қатесі';

  @override
  String get diagnosticsEventCoreFatal => 'Ядроның сыни қатесі';

  @override
  String get diagnosticsEventFrameworkError => 'Интерфейс қатесі';

  @override
  String get diagnosticsEventPlatformError => 'Платформа қатесі';

  @override
  String get diagnosticsEventUnhandledError => 'Өңделмеген қате';

  @override
  String get aboutTechnicalTitle => 'Техникалық мәліметтер';

  @override
  String get aboutTechnicalSubtitle =>
      'Ядро және қолдау көрсетілетін протоколдар';

  @override
  String get insecureTlsBannerTitle => 'TLS сертификатын тексеру әлсіретілген';

  @override
  String get insecureTlsBannerSubtitle =>
      'Таңдалған сервер үшін сертификат тексеруі өшірілген. Трафик ұсталуы мүмкін.';

  @override
  String get serverInsecureTlsTooltip => 'TLS сертификатын тексеру өшірілген';

  @override
  String get sensitiveContentUnavailable =>
      'Экран қорғауы қолжетімсіз. Құпиялылықты сақтау үшін мазмұн жасырылды.';

  @override
  String get sensitiveContentRetry => 'Қайталау';

  @override
  String get sensitiveContentCopyFailed =>
      'Қауіпсіз көшіру мүмкін болмады — мазмұн буферге қосылмады.';

  @override
  String get statusRestricted => 'Шектеулі';

  @override
  String get homeErrorMore => 'Тағы';

  @override
  String get homeErrorSheetTitle => 'Не істеуге болады';

  @override
  String get homeErrorActionFixTitle => 'Автоматты түрде жөндеу';

  @override
  String get homeErrorActionFixSubtitle =>
      'Желіні тексеріп, басқа протокол мен DNS қолданады';

  @override
  String get homeErrorActionRetryTitle => 'Қайталап көру';

  @override
  String get homeErrorActionRetrySubtitle => 'Сол серверге қайта қосылу';

  @override
  String get homeErrorActionCheckServersTitle => 'Барлық серверлерді тексеру';

  @override
  String get homeErrorActionCheckServersSubtitle =>
      'Қолжетімді серверлерді жасыл нүктемен белгілейді';

  @override
  String get homeErrorActionDismissTitle => 'Түсінікті, жабу';

  @override
  String get homeErrorActionDismissSubtitle => 'Бұл хабарламаны жасыру';

  @override
  String get homeErrorActionUnlockKillSwitch => 'Желіні ашу';

  @override
  String get subStillLoading =>
      'Қолданба сақталған деректерді әлі жүктеп жатыр. Бір секундтан кейін қайталап көріңіз.';

  @override
  String get settingsCheckServersOnRefreshTitle => 'Серверлерді тексеру';

  @override
  String get settingsCheckServersOnRefreshSubtitle =>
      'Жаңартқан соң жұмыс істейтіндерін көрсету';

  @override
  String get homeTourStepServer =>
      'VPN қосу үшін кез келген серверді басыңыз. Өшіру үшін қайта басыңыз.';

  @override
  String get homeTourStepProtocol =>
      'Серверде бірнеше хаттама болса, осы жерден қолмен таңдауға болады.';

  @override
  String get homeTourStepRefreshTouch =>
      'Жазылымды жаңартып, қай серверлер жұмыс істейтінін бірден тексеру үшін тізімді төмен тартыңыз.';

  @override
  String get homeTourStepRefreshDesktop =>
      'Тізімді жаңартып, қай серверлер жұмыс істейтінін бірден тексеру үшін F5 (немесе Ctrl+R) басыңыз.';

  @override
  String get homeTourNext => 'Келесі';

  @override
  String get homeTourDone => 'Түсінікті';

  @override
  String homeTourStepCounter(int current, int total) {
    return '$total ішінен $current';
  }

  @override
  String get actionClose => 'Жабу';

  @override
  String get actionDone => 'Дайын';

  @override
  String get subShareAction => 'Бөлісу';

  @override
  String get subShareSheetTitle => 'Жазылымдармен бөлісу';

  @override
  String get subShareSheetHint =>
      'Провайдерлерді белгілеп, жіберу тәсілін таңдаңыз.';

  @override
  String get subShareSelectAll => 'Бәрі';

  @override
  String get subShareClearSelection => 'Тазалау';

  @override
  String get subSharePickAtLeastOne => 'Кемінде бір провайдер таңдаңыз.';

  @override
  String get subShareDeviceTv => 'Теледидар';

  @override
  String get subShareDeviceDesktop => 'Компьютер';

  @override
  String get subShareDeviceTablet => 'Планшет';

  @override
  String get subShareDevicePhone => 'Телефон';

  @override
  String get subShareSendTitleDesktop => 'Компьютерге жіберу';

  @override
  String get subShareSendTitleTablet => 'Планшетке жіберу';

  @override
  String get subShareSendTitlePhone => 'Телефонға жіберу';

  @override
  String get subShareManualLink => 'Сілтемені қолмен қою';

  @override
  String get subShareBackToList => 'Тізімнен таңдау';

  @override
  String subShareFromDevice(String device) {
    return '«$device» құрылғысынан';
  }

  @override
  String subShareConnectedTo(String device) {
    return 'Қосылды: $device';
  }

  @override
  String subShareFreeSlots(int count) {
    return 'Бос орын: $count';
  }

  @override
  String get subShareLimitHint => 'Кейбір жазылым сыймайды (9 провайдер шегі).';

  @override
  String get subShareWillUpdateBadge => 'Жаңартылады';

  @override
  String get subShareNewKeyBadge => 'Бөлек кілт';

  @override
  String get subShareSharedLinkBadge => 'Ортақ сілтеме';

  @override
  String subShareNearbyFound(String device) {
    return 'Жақын маңда: $device';
  }

  @override
  String get subShareNearbySendAction => 'Жазылым жіберу үшін түртіңіз';

  @override
  String get subShareNearbyReceiveAction => 'Жазылым қабылдау үшін түртіңіз';

  @override
  String get subShareScanReceiverButton => 'Құрылғы QR-кодын сканерлеу';

  @override
  String get subShareShowQrButton => 'Тарату QR-кодын көрсету';

  @override
  String get subShareNotReceiverQr =>
      'Бұл қабылдау QR-коды емес. Басқа құрылғыда «Телефоннан қабылдау» бөлімін ашыңыз.';

  @override
  String get subSharePullTitle => 'Жазылым тарату';

  @override
  String subSharePullCount(int count) {
    return 'Таңдалды: $count';
  }

  @override
  String get subSharePullHint => 'Бұл кодты басқа құрылғымен сканерлеңіз.';

  @override
  String get subShareVisibleNearby =>
      'Үй Wi-Fi желісінде жақын маңда да көрінеді';

  @override
  String get subShareWindowsFirewallHint =>
      'Қосылмаса, Windows брандмауэрінде Fetu-ге рұқсат беріңіз.';

  @override
  String get subShareSwitchToReceive => 'Камера жоқ па? QR көрсету';

  @override
  String get subShareSwitchToScan => 'Камерамен сканерлеу';

  @override
  String get subSharePickOnSenderHint =>
      'Басқа құрылғыда провайдерлерді таңдап, «Жіберу» түймесін басыңыз.';

  @override
  String get subShareSendingTitle => 'Жазылымдар жіберілуде…';

  @override
  String get subShareReceivingTitle => 'Жазылымдар алынуда…';

  @override
  String get subShareDoneTitle => 'Дайын';

  @override
  String get subShareStatusWaiting => 'Күтуде';

  @override
  String get subShareStatusLoading => 'Жүктелуде…';

  @override
  String get subShareStatusAdded => 'Қосылды';

  @override
  String get subShareStatusUpdated => 'Жаңартылды';

  @override
  String get subShareStatusLimit => 'Орын жоқ';

  @override
  String get subShareStatusFailed => 'Қате';

  @override
  String get subShareSasTitle => 'Кодты тексеріңіз';

  @override
  String get subShareSasHintSender =>
      'Екінші экранда дәл осы 4 цифр болса — растаңыз.';

  @override
  String subShareSasHintReceiver(String device) {
    return '«$device» қосылғысы келеді. Кодты тексеріңіз.';
  }

  @override
  String get subShareSasConfirm => 'Код сәйкес';

  @override
  String get subShareSasApprove => 'Рұқсат беру';

  @override
  String get subShareSasDeclined => 'Қосылу екінші құрылғыда қабылданбады.';

  @override
  String get subShareDiagOffline =>
      'Wi-Fi немесе кабель жоқ. Үй желісіне қосылыңыз.';

  @override
  String get subShareDiagCellular =>
      'Телефон мобильді желіде. Жіберу үшін Wi-Fi қосыңыз.';

  @override
  String get subShareDiagIsolated =>
      'Желі құрылғылар арасындағы байланысты бұғаттайды. Бір Wi-Fi желісін, брандмауэрді тексеріңіз немесе .fetu файлын жіберіңіз.';

  @override
  String get subBundleExportTitle => 'Шифрланған .fetu файлы';

  @override
  String subBundleExportHint(int count) {
    return '$count жазылым шифрланады. Файл мен кодты бөлек жіберіңіз.';
  }

  @override
  String get subBundleCodeLabel => 'Қорғау коды';

  @override
  String get subBundleRegenerateCode => 'Жаңа код';

  @override
  String get subBundleCodeCopied => 'Код көшірілді';

  @override
  String get subBundleCodeTip => 'Бұл кодсыз файл ашылмайды.';

  @override
  String get subBundleCodeTooShort => 'Кемінде 8 таңба.';

  @override
  String get subBundleSaveButton => '.fetu файлы ретінде сақтау';

  @override
  String get subBundleSaved => '.fetu файлы дайын';

  @override
  String get subBundleCreateFailed => '.fetu файлын жасау мүмкін болмады.';

  @override
  String get subBundleUnlockTitle => 'Қорғалған .fetu файлы';

  @override
  String get subBundleUnlockHint => 'Ашу үшін қорғау кодын енгізіңіз.';

  @override
  String get subBundleUnlockButton => 'Ашу';

  @override
  String get subBundleWrongCode => 'Код қате немесе файл бүлінген.';

  @override
  String subMultiFoundTitle(int count) {
    return 'Табылған жазылым: $count';
  }

  @override
  String subMultiImportButton(int count) {
    return 'Қосу ($count)';
  }

  @override
  String get subErrorLimitReached =>
      'Шекке жетті (9 провайдер). Алдымен біреуін өшіріңіз.';

  @override
  String get subShareDiagVpn =>
      'VPN қосулы — ол Wi-Fi арқылы жіберуге кедергі келтіруі мүмкін. Уақытша өшіріңіз немесе .fetu файлын жіберіңіз.';

  @override
  String get subShareInterrupted =>
      'Байланыс үзілді. Қайталап көріңіз немесе .fetu файлымен жіберіңіз.';

  @override
  String get subShareSasTimeout =>
      'Тексеру уақыты бітті немесе байланыс үзілді.';

  @override
  String get subShareStatusCancelled => 'Болдырылмады';

  @override
  String get subShareExpiredBadge => 'Мерзімі біткен';

  @override
  String get subShareSendToDeviceButton => 'Жіберу';

  @override
  String get subShareRetry => 'Қайталау';

  @override
  String get subShareReceiveMore => 'Тағы қабылдау';

  @override
  String get subShareConfirmBatchTitle => 'Жазылымдарды қосу керек пе?';

  @override
  String subShareConfirmBatchBody(String device, int count) {
    return '«$device» құрылғысынан $count жазылым алынды.';
  }

  @override
  String subShareConfirmPublicHost(String address) {
    return 'Мекенжай үй желісінен тыс: $address. Бәрібір қосылу керек пе?';
  }

  @override
  String get subShareLookalikeShort => 'Күмәнді ұқсас домен';

  @override
  String get subBundleSavedUnconfirmed =>
      'Жүйеге берілді. Кодты бөлек жіберіңіз.';

  @override
  String subBundleCodeReminder(String code) {
    return 'Файл коды: $code';
  }

  @override
  String get subBundleCustomPassHint =>
      'Осы кодты қалдырыңыз немесе өз құпиясөзіңізді жазыңыз (8+ таңба).';

  @override
  String get subBundleShowCode => 'Кодты көрсету';

  @override
  String get subBundleHideCode => 'Кодты жасыру';

  @override
  String get subBundleFileTooLarge => 'Файл тым үлкен (256 КБ шегі).';

  @override
  String subMultiImportSummary(int added, int failed) {
    return 'Қосылды: $added, қате: $failed';
  }

  @override
  String get subBundleUseCustomMode => 'Өз құпиясөзі (регистр ескеріледі)';

  @override
  String get templateGroupSemantics => 'Қорғаныс үлгісі';

  @override
  String get templateSmartShort => 'Жергілікті тікелей';

  @override
  String get templateMaxShort => 'Максимум';

  @override
  String get templateListShort => 'Тізімім';

  @override
  String get templateSmartTitle => 'Жергілікті тікелей';

  @override
  String get templateSmartDescActive =>
      'Банктер мен жергілікті сайттар тікелей, қалғаны VPN арқылы өтеді.';

  @override
  String get templateSmartDescPending =>
      'Қосылғанда қолданылады: банктер мен жергілікті сайттар тікелей, қалғаны VPN арқылы.';

  @override
  String get templateMaxTitle => 'Толық қорғаныс';

  @override
  String get templateMaxDescActive =>
      'Барлық интернет трафигі ерекшеліктерсіз және ағып кетусіз тек VPN арқылы өтеді.';

  @override
  String get templateMaxDescPending =>
      'Қосылғанда қолданылады: барлық трафик ерекшеліктерсіз тек VPN арқылы.';

  @override
  String get templateListTitle => 'Менің тізімім';

  @override
  String get templateListDescActive =>
      'VPN арқылы тек сіз таңдаған сайттар мен қолданбалар өтеді.';

  @override
  String get templateListDescPending =>
      'Қосылғанда қолданылады: VPN арқылы тек таңдалған сайттар мен қолданбалар өтеді.';

  @override
  String get templateListEmptyHint =>
      'Тізім әзірге бос — бағыттау баптауларында сайт не қолданба қосыңыз, әйтпесе VPN арқылы ештеңе өтпейді.';

  @override
  String get templatePartialHint =>
      'Кейбір баптауларды өзгерту мүмкін болмады. Қорғаныс пен бағыттауды тексеріңіз.';

  @override
  String get statusPaused => 'Үзілісте';

  @override
  String get templateSmartNoticeActive => 'Банктер мен жергілікті тікелей';

  @override
  String get templateSmartNoticePending => 'Жергілікті сайттар тікелей өтеді';

  @override
  String get templateMaxNoticeActive => 'Барлық трафик VPN арқылы';

  @override
  String get templateMaxNoticePending => 'Барлығы VPN арқылы өтеді';

  @override
  String get templateListNoticeActive => 'VPN арқылы тек тізім';

  @override
  String get templateListNoticePending => 'Тек тізіміңіз VPN арқылы өтеді';

  @override
  String get pauseActionContinue => 'Жалғастыру';

  @override
  String get pauseActionOpenNetwork => 'Желіні ашу';

  @override
  String get pauseActionDismiss => 'Жабу';

  @override
  String get pauseActionReconnect => 'Қайта қосу';

  @override
  String get pauseMismatchActive => 'Мекенжай өзгерді — интернет кідіртілді.';

  @override
  String get pauseMismatchDisconnected =>
      'Мекенжай өзгерді — жаңасын растаңыз.';

  @override
  String get protectionShieldKillSwitchMaxHint =>
      '«Максимум» режимімен қосылды';

  @override
  String get protectionPrivacyDetailsTitle => 'Тексеру деректері';

  @override
  String protectionShieldModeSubtitle(String mode) {
    return 'Режим: $mode';
  }

  @override
  String get protectionSummaryCustom => 'Қорғау күшейтілді';

  @override
  String get subActionRefreshHint => 'Серверлердің жаңа тізімін жүктеу';

  @override
  String get serverHealthCheckHint => 'Қай серверлер жауап беретінін көрсету';

  @override
  String get subShareActionHint => 'Жазылымды басқа құрылғыға жіберу';

  @override
  String get subTooltipCabinetHint => 'Тариф, трафик және құрылғылар';

  @override
  String get subActionRemoveHint => 'Провайдерді құрылғыдан өшіру';

  @override
  String get settingsUpdateActionCheck => 'Тексеру';

  @override
  String get settingsUpdateActionRetry => 'Қайталау';

  @override
  String get settingsUpdateDownloadShort => 'Жүктеу';

  @override
  String get settingsUpdateTapToDownload => 'Жүктеу үшін басыңыз';

  @override
  String updateBannerTitle(String version) {
    return '$version нұсқасы шықты';
  }

  @override
  String get updateBannerSubtitle => 'Қолданбаның жаңартуы қолжетімді';

  @override
  String get updateBannerSubtitleVerified =>
      'Қолтаңба расталды · жаңартуға болады';

  @override
  String get updateBannerAction => 'Жаңарту';

  @override
  String get updateBannerDismiss => 'Жаңарту хабарламасын жасыру';

  @override
  String get updateSheetTitle => 'Жаңарту қолжетімді';

  @override
  String get updateSheetBody =>
      'Ресми релиз беті ашылады — баптаулар мен жазылымдар сақталады.';

  @override
  String get updateSheetVerifiedBadge =>
      'Релиз метадеректерінің қолтаңбасы расталды';

  @override
  String get updateSheetFallbackNote =>
      'Құрылғыңызға сай файлды GitHub релиз бетінен жүктеңіз.';

  @override
  String get updateSheetLater => 'Кейінірек';

  @override
  String get settingsSignatureCopyTooltip => 'Ізді көшіру';

  @override
  String get settingsSignatureCopied => 'Із көшірілді';

  @override
  String get cabinetSettingsTitle => 'Құрылғы параметрлері';

  @override
  String get cabinetSettingsManagedNote =>
      'Бұл кілттің DNS қорғауын және тізімдерін әкімші белгілейді.';

  @override
  String get cabinetSettingsUnavailableNote =>
      'Сервер сүзгі каталогын әлі жүктемеді — сүзгілерді басқару қолжетімсіз.';

  @override
  String get cabinetSettingsProtectionSection => 'DNS қорғанысы және жарнама';

  @override
  String get cabinetSettingsListsTitle => 'Сүзгілеу тізімдері';

  @override
  String get cabinetSettingsAllowTitle => 'Блоктамау (ерекшеліктер)';

  @override
  String get cabinetSettingsBlockTitle => 'Қосымша блоктау';

  @override
  String get cabinetSettingsSaved =>
      'Сақталды. Өзгерістер VPN қайта қосылмай-ақ бірнеше секундта қолданылады.';

  @override
  String get cabinetSettingsTrafficTitle => 'Маршрут режимі';

  @override
  String get cabinetSettingsTrafficSmart => 'Ақылды';

  @override
  String get cabinetSettingsTrafficFull => 'Толық';

  @override
  String get cabinetSettingsStrictDnsTitle => 'Қатаң DNS';

  @override
  String get cabinetSettingsStrictDnsHint =>
      'Барлық DNS трафигі тек VPN арқылы өтеді';

  @override
  String get cabinetSettingsDomainHint => 'example.com';

  @override
  String get cabinetSettingsAddDomain => 'Домен қосу';

  @override
  String get cabinetSettingsDomainInvalid =>
      'Домен атауын енгізіңіз, мысалы example.com';

  @override
  String get cabinetSettingsDomainLimit =>
      'Ерекшелік домендер санының шегіне жетті';

  @override
  String get cabinetErrManaged =>
      'Бұл кілттің қорғау параметрлерін әкімші басқарады.';

  @override
  String get cabinetErrListNotAllowed =>
      'Бұл тізім провайдер ережесі бойынша рұқсат етілмеген.';

  @override
  String get cabinetDeviceSettings => 'Құрылғы параметрлері';
}
