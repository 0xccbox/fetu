// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get statusDisconnected => 'Отключено';

  @override
  String get statusConnecting => 'Подключается';

  @override
  String get statusConnected => 'Подключено';

  @override
  String get statusDisconnecting => 'Отключается';

  @override
  String get statusError => 'Ошибка';

  @override
  String get actionCancel => 'Отмена';

  @override
  String get actionSave => 'Сохранить';

  @override
  String get actionApply => 'Применить';

  @override
  String get actionRefresh => 'Обновить';

  @override
  String get notificationStatusConnected => 'VPN активен';

  @override
  String get notificationStatusConnecting => 'Подключение…';

  @override
  String get notificationStop => 'Стоп';

  @override
  String get notificationSpeedUnit => 'Мбит/с';

  @override
  String get notificationByteUnits => 'Б,КБ,МБ,ГБ';

  @override
  String get settingsQuickTileManualHint =>
      'Откройте быстрые настройки, нажмите «Изменить» и перетащите плитку Fetu';

  @override
  String get settingsQuickTileAdd => 'Добавить';

  @override
  String get notificationQualityDegraded => 'Нестабильно';

  @override
  String get settingsNotificationsSubtitle =>
      'Шторка со скоростью и кнопкой «Стоп»';

  @override
  String get settingsQuickTileSubtitle => 'Включать VPN из быстрых настроек';

  @override
  String get settingsNotificationsOn => 'Включены';

  @override
  String get settingsQuickTileAdded => 'Плитка добавлена';

  @override
  String get settingsQuickTileDone => 'Добавлена';

  @override
  String get settingsQuickTileAlreadyAdded => 'Плитка уже в быстрых настройках';

  @override
  String get settingsNotificationsEnable => 'Включить';

  @override
  String get settingsQuickTileTitle => 'Плитка в шторке';

  @override
  String get settingsNotificationsTitle => 'Уведомления';

  @override
  String get settingsSectionNotificationsAndQuickAccess =>
      'Уведомления и быстрый доступ';

  @override
  String get settingsSectionBackground => 'Фоновая работа';

  @override
  String get settingsBatteryProtectionTitle => 'Энергосбережение';

  @override
  String get settingsBatteryProtectionOnSubtitle =>
      'Работа в фоне без ограничений';

  @override
  String get settingsBatteryProtectionOffSubtitle =>
      'Защита от закрытия VPN системой';

  @override
  String get settingsBatteryProtectionOn => 'Защищено';

  @override
  String get settingsBatteryProtectionEnable => 'Включить';

  @override
  String get settingsBatteryProtectionActiveInfo =>
      'Защита от энергосбережения';

  @override
  String get settingsBatteryProtectionActiveValue => 'Активна';

  @override
  String get settingsBatteryProtectionOpenSystem => 'Настройки батареи';

  @override
  String get settingsAutostartTitle => 'Автозапуск';

  @override
  String get settingsAutostartSubtitle => 'Разрешить запуск в фоне';

  @override
  String get settingsAutostartConfigure => 'Настроить';

  @override
  String get notificationPingUnit => 'мс';

  @override
  String get notificationQualityBad => 'Нет связи';

  @override
  String get homeTooltipSubscription => 'Подписка';

  @override
  String get homeTooltipAnnouncement => 'Объявление';

  @override
  String get homeTooltipSplitTunnel => 'Раздельное туннелирование';

  @override
  String get homeTooltipSettings => 'Настройки';

  @override
  String get homeTooltipToggleTheme => 'Переключить тему';

  @override
  String get homeAppName => 'Fetu';

  @override
  String get homeMenu => 'Меню';

  @override
  String get homeStartTitle => 'Настройте подключение';

  @override
  String get homeStartHint =>
      'Добавьте ссылку от провайдера, чтобы получить список серверов.';

  @override
  String get homeNoServerSelected => 'Сервер не выбран';

  @override
  String get homeUnknownLocation => 'Локация не указана';

  @override
  String get homeLoadingSubscription => 'Загрузка подписки…';

  @override
  String get homeUpdatingSubscription => 'Обновление подписки…';

  @override
  String get homeSubscriptionUpdated => 'Подписка обновлена';

  @override
  String get homeServersAfterImport =>
      'Серверы появятся после добавления подписки.';

  @override
  String get homeEmptyTitle => 'Добавьте первую подписку';

  @override
  String get homeStatusEmptyHint => 'Серверы пока не добавлены';

  @override
  String get homeRenewHint =>
      'Обновите подписку у провайдера или добавьте новую.';

  @override
  String get homeRestoreFailed => 'Не удалось прочитать сохранённую подписку';

  @override
  String get homeRestoreHint =>
      'Не удалось открыть хранилище ключей. Нажмите «Повторить».';

  @override
  String get homeRetry => 'Повторить';

  @override
  String get homeFix => 'Починить';

  @override
  String get homeFixProgressTitle => 'Чиним подключение';

  @override
  String get homeFixProgressHint =>
      'Попробуем по очереди другой протокол и другой DNS. Можно отменить в любой момент.';

  @override
  String get homeFixCancel => 'Отмена';

  @override
  String get homeFixCancelling => 'Отменяем…';

  @override
  String get homeFixDone => 'Готово';

  @override
  String get homeFixStepRestriction =>
      'Проверяем, не ограничил ли оператор доступ';

  @override
  String get homeFixStepDoor => 'Пробуем другой вход';

  @override
  String get homeFixStepProtocol => 'Пробуем другой протокол';

  @override
  String get homeFixStepDns => 'Пробуем другой DNS';

  @override
  String get homeFixStepStatusPending => 'ожидает';

  @override
  String get homeFixStepStatusRunning => 'идёт';

  @override
  String get homeFixStepStatusSucceeded => 'готово';

  @override
  String get homeFixStepStatusFailed => 'не помогло';

  @override
  String get homeFixStepStatusSkipped => 'пропущено';

  @override
  String get homeFixOutcomeFixedDoor => 'Получилось: сменили вход.';

  @override
  String get homeFixOutcomeFixedProtocol =>
      'Получилось: переключились на другой протокол.';

  @override
  String get homeFixOutcomeFixedDns =>
      'Получилось: сменили DNS. Вернуть прежний можно в Настройках → DNS.';

  @override
  String get homeFixOutcomeNoInternet =>
      'Интернета сейчас нет. Проверьте Wi‑Fi или мобильный интернет и попробуйте снова.';

  @override
  String get homeFixOutcomeFailed =>
      'Починить не получилось. Выберите другой сервер или попробуйте Wi‑Fi.';

  @override
  String get homeFixOutcomeCancelled => 'Починку отменили.';

  @override
  String get homeFixOutcomeTimedOut =>
      'Не успели за полминуты. Попробуйте ещё раз.';

  @override
  String get appLockGroupTitle => 'Защита приложения';

  @override
  String get appLockPinTitle => 'PIN-код на вход';

  @override
  String get appLockPinSubtitleOn => 'Спрашиваем при запуске и после возврата';

  @override
  String get appLockPinSubtitleOff =>
      'Закрывает экран Fetu от случайного взгляда';

  @override
  String get appLockOn => 'Вкл';

  @override
  String get appLockOff => 'Выкл';

  @override
  String get appLockHideRecentsTitle => 'Скрывать в списке недавних';

  @override
  String get appLockHideRecentsSubtitle => 'Блокирует скриншоты и превью окна';

  @override
  String get appLockLockNow => 'Заблокировать сейчас';

  @override
  String get appLockSheetTitle => 'PIN-код';

  @override
  String get appLockSheetIntro =>
      'PIN закрывает только экран приложения. VPN, плитка, виджет и уведомления продолжают работать.';

  @override
  String get appLockSheetHonest =>
      'Это защита от случайного взгляда, а не от взлома или исследования телефона.';

  @override
  String get appLockSetPin => 'Задать PIN';

  @override
  String get appLockChangePin => 'Изменить PIN';

  @override
  String get appLockDisablePin => 'Выключить PIN';

  @override
  String get appLockAskCurrent => 'Введите текущий PIN';

  @override
  String get appLockAskNew => 'Придумайте PIN';

  @override
  String get appLockAskNewHint => '4–8 цифр';

  @override
  String get appLockAskConfirm => 'Повторите PIN';

  @override
  String get appLockMismatch => 'PIN-коды не совпадают';

  @override
  String get appLockInvalidPin => 'PIN — это 4–8 цифр';

  @override
  String get appLockWrongPin => 'Неверный PIN';

  @override
  String appLockBlocked(int seconds) {
    return 'Слишком много попыток. Попробуйте через $seconds с.';
  }

  @override
  String get appLockContinue => 'Далее';

  @override
  String get appLockSave => 'Сохранить';

  @override
  String get appLockCancel => 'Отмена';

  @override
  String get appLockClose => 'Закрыть';

  @override
  String get appLockReturnTitle => 'Спрашивать PIN после возврата';

  @override
  String get appLockReturnImmediate => 'Сразу';

  @override
  String get appLockReturn1m => 'Через 1 минуту';

  @override
  String get appLockReturn5m => 'Через 5 минут';

  @override
  String get appLockReturn15m => 'Через 15 минут';

  @override
  String get appLockForgotSettingsHint =>
      'Забыли PIN? Восстановить его нельзя — только полный сброс в Настройках → Система.';

  @override
  String get appLockTitle => 'Fetu закрыта PIN-кодом';

  @override
  String get appLockEnterPin => 'Введите PIN';

  @override
  String get appLockUnlock => 'Открыть';

  @override
  String appLockPinDigits(int count, int max) {
    return 'Введено $count из $max цифр';
  }

  @override
  String get appLockBackspace => 'Стереть цифру';

  @override
  String get appLockForgotPin => 'Забыли PIN?';

  @override
  String get appLockForgotTitle => 'Сбросить приложение?';

  @override
  String get appLockForgotBody =>
      'PIN восстановить нельзя. Полный сброс удалит подписки, настройки и сессию VPN — всё придётся настроить заново.';

  @override
  String get appLockForgotConfirm => 'Сбросить всё';

  @override
  String get appLockForgotCancel => 'Не сбрасывать';

  @override
  String get appLockResetFailed => 'Сброс не удался. Попробуйте ещё раз.';

  @override
  String get appLockStorageError =>
      'Не удалось сохранить PIN. Попробуйте ещё раз.';

  @override
  String get appLockEntryTitle => 'Блокировка входа';

  @override
  String get appLockEntrySubtitleOff => 'Отпечаток, код телефона или свой PIN';

  @override
  String get appLockEntrySubtitleDevice => 'Отпечаток или код телефона';

  @override
  String get appLockEntrySubtitlePin => 'Свой PIN-код';

  @override
  String get appLockEntrySubtitlePinAndBio => 'PIN-код и отпечаток';

  @override
  String get appLockModeDeviceTitle => 'Отпечаток или код телефона';

  @override
  String get appLockModeDeviceSubtitle => 'Быстрый вход без отдельного PIN';

  @override
  String get appLockModePinTitle => 'Свой PIN-код Fetu';

  @override
  String get appLockModePinSubtitle => 'Отдельный код только для Fetu';

  @override
  String get appLockDeviceAuthActiveTitle => 'Включена защита телефона';

  @override
  String get appLockDeviceAuthActiveBody =>
      'Вход открывается отпечатком или кодом экрана телефона.';

  @override
  String get appLockDeviceAuthDisable => 'Выключить защиту';

  @override
  String get appLockSwitchToPin => 'Перейти на свой PIN';

  @override
  String get appLockBiometricToggleTitle => 'Вход по отпечатку';

  @override
  String get appLockBiometricToggleSubtitle =>
      'Быстро открывать Fetu вместо ввода PIN';

  @override
  String get appLockBiometricPromptTitle => 'Открыть Fetu';

  @override
  String get appLockBiometricPromptSubtitle => 'Подтвердите, чтобы продолжить';

  @override
  String get appLockDevicePromptSubtitle =>
      'Используйте отпечаток или код телефона';

  @override
  String get appLockUsePinInstead => 'Ввести PIN';

  @override
  String get appLockUseDeviceCode => 'Код телефона';

  @override
  String get appLockBiometricButton => 'Войти по отпечатку';

  @override
  String get appLockDeviceAuthTitle => 'Fetu защищена';

  @override
  String get appLockDeviceAuthHint =>
      'Подтвердите отпечатком или кодом телефона';

  @override
  String get appLockUnlockWithDevice => 'Разблокировать';

  @override
  String get appLockBiometricLockout =>
      'Слишком много попыток. Подождите или используйте запасной способ.';

  @override
  String get appLockBiometricUnavailable =>
      'Отпечаток сейчас недоступен. Введите PIN или проверьте настройки телефона.';

  @override
  String get appLockDeviceAuthUnavailable =>
      'На телефоне отключена блокировка экрана. Включите её в настройках или снимите защиту Fetu.';

  @override
  String get appLockDeviceAuthRemove => 'Снять защиту Fetu';

  @override
  String get appLockRetry => 'Повторить';

  @override
  String get appLockAuthCancelled => 'Проверка отменена.';

  @override
  String get appLockAuthFailed =>
      'Не удалось выполнить проверку. Попробуйте ещё раз.';

  @override
  String get appLockReturnDelayTitle => 'Запрашивать защиту после возврата';

  @override
  String get appLockSheetIntroModes =>
      'Блокировка закрывает только экран Fetu. VPN, плитка, виджет и уведомления продолжают работать.';

  @override
  String get homeUseForSession => 'Добавить на этот сеанс';

  @override
  String get subProtectedResetAction => 'Сбросить защищённое хранилище';

  @override
  String get subProtectedResetTitle => 'Сбросить защищённое хранилище?';

  @override
  String get subProtectedResetBody =>
      'Сохранённые подписки и ключи будут удалены, их нужно будет добавить заново. Настройки, правила маршрутизации и память сетей сохранятся.';

  @override
  String get subProtectedResetConfirm => 'Сбросить хранилище';

  @override
  String get subProtectedResetDone =>
      'Защищённое хранилище очищено. Добавьте подписку заново.';

  @override
  String get subProtectedResetFailed =>
      'Не удалось очистить защищённое хранилище. Попробуйте ещё раз.';

  @override
  String get homeSessionOnly => 'Подписка не сохранится после перезапуска.';

  @override
  String get homeDisconnectToChooseServer =>
      'Отключите соединение, чтобы выбрать другой сервер.';

  @override
  String get protocolSelectorLabel => 'Канал подключения';

  @override
  String get protocolAuto => 'Авто';

  @override
  String get protocolAutoHint => 'Сначала быстрый канал, при сбое — резервный';

  @override
  String get protocolUdpHint => 'Быстрый канал: меньше задержка';

  @override
  String get protocolTcpHint =>
      'Надёжный канал: устойчивее к сетевым ограничениям';

  @override
  String get protocolMenuCurrent => 'Сейчас работает';

  @override
  String get homeProviderTelegram => 'Telegram';

  @override
  String get homeProviderBot => 'Бот';

  @override
  String get homeProviderWebsite => 'Сайт';

  @override
  String get homeProviderSupport => 'Поддержка';

  @override
  String get homeProviderLink => 'Ссылка';

  @override
  String get homeLinkFailed => 'Не удалось открыть ссылку';

  @override
  String get homeDownload => 'Загрузка';

  @override
  String get serverCountryGermany => 'Германия';

  @override
  String get serverCountryLatvia => 'Латвия';

  @override
  String get serverCountryNetherlands => 'Нидерланды';

  @override
  String get serverCountryJapan => 'Япония';

  @override
  String get serverCountryUS => 'США';

  @override
  String get serverCountryRussia => 'Россия';

  @override
  String get serverCountryFrance => 'Франция';

  @override
  String get serverCountryFinland => 'Финляндия';

  @override
  String get serverCountryUK => 'Великобритания';

  @override
  String get serverCountryKazakhstan => 'Казахстан';

  @override
  String get serverCountrySingapore => 'Сингапур';

  @override
  String homeProtectionMode(String mode) {
    return 'Режим защиты: $mode';
  }

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get settingsSectionInterface => 'Интерфейс';

  @override
  String get settingsSectionAppearance => 'Оформление';

  @override
  String get settingsSectionInterfaceAndTheme => 'Внешний вид и интерфейс';

  @override
  String get settingsThemeLabel => 'Тема';

  @override
  String get settingsLanguageLabel => 'Язык';

  @override
  String get languageSystem => 'Система';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageEnglish => 'Английский';

  @override
  String get languageUrdu => 'Урду';

  @override
  String get languageTurkish => 'Турецкий';

  @override
  String get languagePersian => 'Персидский';

  @override
  String get languageArabic => 'Арабский';

  @override
  String get languageKazakh => 'Казахский';

  @override
  String get settingsThemeSubtitle => 'Светлая, тёмная или как в системе';

  @override
  String get settingsLanguageSubtitle => 'Язык интерфейса приложения';

  @override
  String get themeModeLight => 'Светлая';

  @override
  String get themeModeDark => 'Тёмная';

  @override
  String get themeModeSystem => 'Системная';

  @override
  String get settingsSectionNetwork => 'Сеть и правила';

  @override
  String get settingsSplitSubtitle => 'Что идёт через VPN, а что напрямую';

  @override
  String get settingsSectionHelp => 'Помощь и диагностика';

  @override
  String get settingsAdvancedDisclosure => 'Дополнительно';

  @override
  String get settingsAdvancedDisclosureSubtitle =>
      'IPv6, защита Android, проверка адреса';

  @override
  String get settingsDiagnosticsSubtitle => 'Проверка сети, статус и отчёт';

  @override
  String get settingsFactsTitle => 'Что видит Fetu';

  @override
  String get settingsFactsSubtitle => 'Факты о приватности и приложении';

  @override
  String get settingsFactsTelemetryTitle => 'Телеметрия';

  @override
  String get settingsFactsTelemetryValue =>
      'Нет. Fetu не отправляет статистику и не использует рекламные или аналитические SDK.';

  @override
  String get settingsFactsServersTitle => 'Встроенные серверы';

  @override
  String get settingsFactsServersValue =>
      'Нет. Адреса серверов приходят только из вашей подписки.';

  @override
  String get settingsFactsStoredTitle => 'Что хранится на устройстве';

  @override
  String get settingsFactsStoredValue =>
      'Настройки и правила — локально. Подписка, ключи и случайный ID установки — в защищённом хранилище. PIN — только солёный хеш.';

  @override
  String get settingsFactsVersionTitle => 'Версия';

  @override
  String get settingsFactsSignatureTitle => 'Отпечаток подписи APK';

  @override
  String settingsFactsSignatureValue(String value) {
    return 'SHA-256: $value';
  }

  @override
  String get settingsFactsSignatureHint =>
      'Сверьте с отпечатком, опубликованным в релизе.';

  @override
  String get settingsFactsSignatureLoading => 'Получаем отпечаток…';

  @override
  String get settingsFactsSignatureUnavailable => 'Отпечаток недоступен.';

  @override
  String get settingsFactsNetworkNote =>
      'Проверка обновлений обращается к GitHub и jsDelivr только по нажатию; подписка и правила загружаются с серверов вашего провайдера.';

  @override
  String get settingsActionOpen => 'Открыть';

  @override
  String get settingsSectionAbout => 'О приложении';

  @override
  String get settingsGroupAppearance => 'Внешний вид';

  @override
  String get settingsGroupConnection => 'Сеть и подключение';

  @override
  String get settingsGroupConnectionHint => 'Автоподключение, DNS, подписки';

  @override
  String get settingsGroupProtection => 'Защита и приватность';

  @override
  String get settingsGroupProtectionHint => 'Защита от утечек и полная защита';

  @override
  String get settingsGroupRouting => 'Маршруты';

  @override
  String get settingsGroupSystem => 'Система';

  @override
  String get settingsGroupSystemHint => 'Уведомления, плитка, энергосбережение';

  @override
  String get settingsGroupSystemDesktopHint => 'Автозапуск при входе';

  @override
  String get settingsGroupSystemResetHint => 'Сброс данных приложения';

  @override
  String settingsVersion(String version) {
    return 'Версия $version';
  }

  @override
  String get settingsResetTitle => 'Полный сброс приложения';

  @override
  String get settingsResetSubtitle =>
      'Удалить подписки, настройки, кэш правил и начать с нуля';

  @override
  String get settingsResetButton => 'Сбросить';

  @override
  String get settingsResetConfirmTitle => 'Сбросить Fetu к начальному виду?';

  @override
  String get settingsResetConfirmBody =>
      'Будут отключены VPN и автозапуск, а также удалены все подписки, правила маршрутизации, кэши и настройки. Отменить это действие нельзя.';

  @override
  String get settingsResetConfirmAction => 'Сбросить всё';

  @override
  String get settingsResetFailedMessage =>
      'Не удалось полностью сбросить данные. Попробуйте ещё раз.';

  @override
  String get uxTermSmartAccess => 'Умный доступ';

  @override
  String get uxTermMaxStealth => 'Максимальная скрытность';

  @override
  String get uxTermClassicProtection => 'Классическая защита';

  @override
  String get uxTermCascade => 'Двойная защита маршрута';

  @override
  String get failoverTitle => 'Переключение протокола';

  @override
  String get failoverReasonTimeout => 'Канал не отвечает — включили запасной';

  @override
  String get failoverReasonPacketLoss =>
      'Связь стала нестабильной — включили запасной канал';

  @override
  String get failoverReasonBlocked => 'Канал заблокирован — включили скрытый';

  @override
  String get failoverReasonHandshake => 'Канал не установился — пробуем другой';

  @override
  String get failoverReasonManual => 'Ручное переключение';

  @override
  String get failoverReasonNetworkChange =>
      'Сеть сменилась — адаптировали канал под нового оператора';

  @override
  String failoverSwitchedTo(String protocol) {
    return 'Переключение на $protocol…';
  }

  @override
  String get connectionErrorNodeMissing =>
      'Сервер не выбран. Выберите сервер в списке.';

  @override
  String get connectionErrorConnectFailed =>
      'Не удалось подключиться. Проверьте интернет или выберите другой сервер.';

  @override
  String get connectionErrorSwitchFailed =>
      'Не удалось переключить сервер или канал. Туннель остался прежним — попробуйте другой сервер.';

  @override
  String get connectionErrorCoreUnavailable =>
      'Эта сборка Fetu не умеет включать VPN. Установите Fetu из официального источника.';

  @override
  String get connectionErrorCoreIntegrityFailed =>
      'Не удалось подтвердить подлинность файлов ядра. Переустановите Fetu из официального источника.';

  @override
  String get connectionErrorElevationRequired =>
      'Запустите Fetu от имени администратора: нужен для сетевого адаптера';

  @override
  String get connectionErrorDnsUnsupported =>
      'Ядро не поддерживает выбранный DNS. Откройте Настройки → DNS и укажите адрес https://, tls:// или h3://';

  @override
  String get connectionErrorRulesUnsupported =>
      'Эта сборка Fetu не поддерживает текущие правила маршрутизации. Упростите правила или выберите другую сборку в Настройках.';

  @override
  String get homeDisconnect => 'Отключить';

  @override
  String get homeStatusOff => 'Не защищено';

  @override
  String get homeStatusOffHint => 'Нажмите на сервер, чтобы подключиться';

  @override
  String get homeStatusProtected => 'Защищено';

  @override
  String get homeStatusSwitching => 'Переключаем сервер';

  @override
  String get connectionStagePreparing => 'Готовим подключение';

  @override
  String get connectionStageSecuring => 'Подключаемся…';

  @override
  String get connectionStageHint =>
      'Обычно пара секунд. Другой сервер можно выбрать сразу.';

  @override
  String get connectionStageDisconnectingHint =>
      'Подождите, завершаем отключение.';

  @override
  String get connectionStageSwitchingHint =>
      'Защита не прерывается, пока новый сервер проверяется.';

  @override
  String homeSwitchedTo(String name) {
    return 'Переключено на $name';
  }

  @override
  String get homeUndo => 'Отменить';

  @override
  String homeServerActive(int ms) {
    return 'Подключено · $ms мс';
  }

  @override
  String get homeServerActiveNoPing => 'Подключено';

  @override
  String get homeSubscriptionMenu => 'Действия с подпиской';

  @override
  String get homeSelectServer => 'Выбрать сервер';

  @override
  String get homeChooseServerHint => 'Выберите сервер из списка ниже';

  @override
  String get homeSelectedServer => 'Выбран';

  @override
  String get smartSelectionTitle => 'Умный выбор сервера';

  @override
  String get smartSelectionSubtitle => 'Автоматически выбрать лучший сервер';

  @override
  String get smartSelectionFinding => 'Подбираем лучший сервер…';

  @override
  String get smartSelectionUnavailable =>
      'Не удалось подобрать сервер. Попробуйте ещё раз или выберите вручную.';

  @override
  String get connectionErrorDisconnectFailed =>
      'Не удалось отключиться. Попробуйте ещё раз.';

  @override
  String get metricTime => 'Время';

  @override
  String get metricPing => 'Ping';

  @override
  String get metricTraffic => 'Трафик';

  @override
  String serverHealthScoreValue(int score) {
    return 'Рейтинг $score';
  }

  @override
  String get splitTitle => 'Раздельное туннелирование';

  @override
  String get splitTooltipAddRule => 'Добавить правило';

  @override
  String get splitSectionPresets => 'Готовые наборы';

  @override
  String get splitSectionMyRules => 'Мои правила';

  @override
  String get splitEmptyRules =>
      'Правил пока нет.\nПримените готовый набор или добавьте правило кнопкой «+».';

  @override
  String get splitNewRule => 'Новое правило';

  @override
  String get splitEditRule => 'Изменить правило';

  @override
  String get splitFieldPattern => 'Паттерн';

  @override
  String get splitFieldType => 'Тип правила';

  @override
  String get splitFieldAction => 'Действие';

  @override
  String get splitPatternRequired => 'Введите паттерн';

  @override
  String get ruleTypeDomain => 'Точный домен';

  @override
  String get ruleTypeDomainSuffix => 'Домен и поддомены';

  @override
  String get ruleTypeKeyword => 'Ключевое слово';

  @override
  String get ruleTypeRegex => 'Regex';

  @override
  String get ruleTypeCidr => 'IP / CIDR';

  @override
  String get ruleTypeGeoip => 'Частные IP (GeoIP)';

  @override
  String get ruleGeoipCountriesUnsupported =>
      'Коды стран пропускаются. Используйте набор правил .srs.';

  @override
  String get ruleTypeApp => 'Приложение (Android)';

  @override
  String get ruleTypeDomainHint => 'например: vk.com';

  @override
  String get ruleTypeDomainSuffixHint => 'например: google.com';

  @override
  String get ruleTypeKeywordHint => 'например: youtube';

  @override
  String get ruleTypeRegexHint => 'например: ^ads\\d*\\.';

  @override
  String get ruleTypeCidrHint => 'например: 192.168.1.0/24';

  @override
  String get ruleTypeGeoipHint => 'private';

  @override
  String get ruleTypeAppHint => 'например: com.example.app';

  @override
  String get ruleTypeProcess => 'Программа на компьютере';

  @override
  String get ruleTypeProcessHint => 'например: steam.exe';

  @override
  String get ruleActionProxy => 'Через VPN';

  @override
  String get ruleActionDirect => 'Напрямую';

  @override
  String get ruleActionBlock => 'Блокировать';

  @override
  String get ruleActionServer => 'Через сервер';

  @override
  String get ruleSourcePreset => 'набор';

  @override
  String ruleEnabledSemantic(String pattern) {
    return 'Правило $pattern активно';
  }

  @override
  String ruleDisabledSemantic(String pattern) {
    return 'Правило $pattern выключено';
  }

  @override
  String get splitTooltipDeleteRule => 'Удалить правило';

  @override
  String get splitTooltipApplyPreset => 'Применить набор';

  @override
  String get splitTooltipRemovePreset => 'Убрать набор';

  @override
  String presetDomainsSuffix(int count) {
    return '$count дом.';
  }

  @override
  String get presetRuDirectTitle => 'Российские сайты';

  @override
  String get presetRuDirectDescription =>
      'RU-ресурсы идут напрямую, без туннеля';

  @override
  String get presetBlockedProxyTitle => 'Заблокированные ресурсы';

  @override
  String get presetBlockedProxyDescription =>
      'Через туннель всегда, независимо от страны';

  @override
  String get presetAdsBlockTitle => 'Реклама и трекеры';

  @override
  String get presetAdsBlockDescription => 'Блокировка рекламных доменов';

  @override
  String get presetSocialProxyTitle => 'Социальные сети';

  @override
  String get presetSocialProxyDescription => 'Соцсети всегда через туннель';

  @override
  String get splitErrorLoadFailed => 'Не удалось загрузить правила';

  @override
  String get splitErrorSaveFailed => 'Не удалось сохранить правила';

  @override
  String get splitErrorRuleNotFound => 'Правило не найдено';

  @override
  String get splitErrorPresetUnknown => 'Неизвестный набор правил';

  @override
  String get splitErrorNoProviderRules => 'В подписке нет применимых правил';

  @override
  String splitErrorLimitReached(int limit) {
    return 'Достигнут лимит правил ($limit)';
  }

  @override
  String splitErrorPatternTooShort(int min) {
    return 'Паттерн слишком короткий (минимум $min символа)';
  }

  @override
  String splitErrorPatternTooLong(int max) {
    return 'Паттерн слишком длинный (максимум $max символов)';
  }

  @override
  String get splitErrorPatternEmpty => 'Паттерн пуст после нормализации';

  @override
  String get splitErrorDuplicate => 'Такое правило уже существует';

  @override
  String get splitErrorInvalidRegex => 'Некорректное регулярное выражение';

  @override
  String get splitErrorInvalidDomain => 'Ожидается домен, например vk.com';

  @override
  String get splitErrorInvalidKeyword =>
      'Ключевое слово: буквы, цифры, точки и дефисы';

  @override
  String get splitErrorInvalidGeoip =>
      'Введите private. Для стран используйте набор правил .srs.';

  @override
  String get splitErrorInvalidPackage =>
      'Ожидается имя пакета, например com.example.app';

  @override
  String get splitErrorInvalidProcess =>
      'Ожидается имя процесса, например steam.exe';

  @override
  String get splitErrorInvalidPathPattern =>
      'Некорректная маска папки программы';

  @override
  String get splitErrorInvalidCidr =>
      'Некорректный IP/CIDR (пример: 192.168.1.0/24)';

  @override
  String get splitErrorReloadFailed =>
      'Правила сохранены, но применить их к активному соединению не удалось';

  @override
  String get splitErrorRulesAfterReconnect =>
      'Правила сохранены и заработают после переподключения: текущее подключение их не принимает';

  @override
  String get splitErrorRulesUnsupportedByCore =>
      'Правила сохранены, но с ними подключение не заработает: ядро выбрано вручную и эти правила не умеет. Выберите другое ядро в Настройках или уберите эти правила';

  @override
  String get subTooltipRefresh => 'Обновить подписку';

  @override
  String get subTooltipAdd => 'Добавить подписку';

  @override
  String get subTooltipRemove => 'Удалить подписку';

  @override
  String get subRemoveTitle => 'Удалить подписку?';

  @override
  String get subRemoveBody =>
      'Серверы подписки пропадут из списка. Если VPN подключён, он будет отключён.';

  @override
  String get subRemoveConfirm => 'Удалить';

  @override
  String get subRemoved => 'Подписка удалена';

  @override
  String get subSectionServers => 'Серверы';

  @override
  String get subEmptyTitle => 'Подписка не добавлена';

  @override
  String get subEmptyHint => 'Получите ссылку у провайдера и добавьте её здесь';

  @override
  String get subAddButton => 'Добавить подписку';

  @override
  String get subDefaultTitle => 'Подписка';

  @override
  String subCopied(String value) {
    return 'Скопировано: $value';
  }

  @override
  String subConnectingTo(String node) {
    return 'Подключение к «$node»…';
  }

  @override
  String subConnectFailed(String node) {
    return 'Не удалось подключиться к «$node»';
  }

  @override
  String subProviderRulesApplied(int count) {
    return 'Правила провайдера применены ($count)';
  }

  @override
  String get subDialogAddTitle => 'Добавить подписку';

  @override
  String get subDialogHint =>
      'Вставьте ссылку от провайдера или отсканируйте QR-код.';

  @override
  String get subDialogFieldLabel => 'URL подписки';

  @override
  String get subDialogFieldHint => 'https://provider.example/sub';

  @override
  String get subDialogLoad => 'Загрузить';

  @override
  String get subPasteAndLoad => 'Вставить и загрузить';

  @override
  String get subPasteTooltip => 'Вставить из буфера';

  @override
  String get subScanQrButton => 'Сканировать QR-код';

  @override
  String get subFileButton => 'Открыть файл';

  @override
  String get subFileInvalid => 'В файле нет ссылки на подписку.';

  @override
  String get subTvShareButton => 'Принять с телефона по QR';

  @override
  String get subQrScannerTitle => 'Сканер QR-кода';

  @override
  String get subQrScannerHint =>
      'Наведите камеру на QR-код подписки или экран телевизора';

  @override
  String get subQrInvalid => 'Этот QR-код не содержит ссылку на подписку';

  @override
  String get subQrCameraDenied =>
      'Нет доступа к камере. Разрешите камеру в настройках.';

  @override
  String get subTvReceiveTitle => 'Принять с телефона по QR';

  @override
  String get subTvReceiveHint =>
      'Откройте Fetu на телефоне и отсканируйте этот код.';

  @override
  String get subTvReceiveWaiting => 'Ожидаем подписку с телефона…';

  @override
  String get subTvReceiveNoNetwork =>
      'Подключите устройство к домашней Wi-Fi или проводной сети';

  @override
  String get subTvSendTitle => 'Отправить на телевизор';

  @override
  String get subTvSendHint =>
      'Выберите подписку для телевизора или вставьте отдельный ключ.';

  @override
  String subTvTargetAddress(String address) {
    return 'Адрес ТВ: $address';
  }

  @override
  String get subTvTargetPublicWarning =>
      'Этот адрес не из вашей домашней сети. Отправляйте, только если уверены, что это ваш ТВ.';

  @override
  String get subImportLinkLookalikeWarning =>
      'Внимание: в адресе необычные символы, он может подделывать другой сайт. Добавляйте, только если доверяете источнику.';

  @override
  String get subTvSendOtherUrl => 'Отправить другую ссылку';

  @override
  String get subTvSendOneDeviceNote =>
      'Если провайдер выдаёт 1 ключ на 1 устройство, вставьте отдельный ключ для ТВ.';

  @override
  String get subTvIssueNewTitle => 'Выдать отдельный ключ для этого устройства';

  @override
  String get subTvIssueNewHint =>
      'Займёт свободное место вашего тарифа. Свои настройки и учёт трафика, ключ работает только на одном устройстве.';

  @override
  String get subTvDeviceNameLabel => 'Название устройства';

  @override
  String get subTvDeviceNameHint => 'Например: Телевизор в гостиной';

  @override
  String get subTvNoFreeSlot =>
      'Все места тарифа заняты. Выберите устройство, которое нужно заменить.';

  @override
  String get subTvPickReplace => 'Выберите устройство для замены';

  @override
  String get subTvIssueNotAllowed =>
      'Этот ключ не может добавлять устройства. Откройте приложение с основным ключом тарифа.';

  @override
  String get subTvIssueUnavailable =>
      'Не удалось получить ключ для нового устройства. Проверьте интернет и повторите.';

  @override
  String get subTvSendButton => 'Отправить на ТВ';

  @override
  String get subTvSendSuccess => 'Подписка отправлена на телевизор';

  @override
  String get subImportLinkTitle => 'Добавить подписку?';

  @override
  String subImportLinkBody(String host) {
    return 'Ссылка пришла из внешнего приложения. Адрес подписки: $host';
  }

  @override
  String get subImportLinkConfirm => 'Добавить';

  @override
  String get subImportLinkAdded => 'Подписка добавлена';

  @override
  String get subTvSendUnreachable =>
      'Телевизор не отвечает. Проверьте, что телефон и ТВ в одной сети Wi-Fi.';

  @override
  String get subTvSendRejected =>
      'Телевизор отклонил ссылку. Проверьте корректность URL.';

  @override
  String get subClipboardEmpty => 'В буфере обмена нет ссылки на подписку';

  @override
  String get subCopiedSafely => 'Скопировано';

  @override
  String get subLinkCopiedSafely =>
      'Ссылка скопирована. Храните её как ключ доступа.';

  @override
  String get subTooltipRefreshShort => 'Обновить';

  @override
  String get subTooltipRemoveShort => 'Удалить';

  @override
  String get subTooltipMoreActions => 'Ещё действия';

  @override
  String get subActionRemove => 'Удалить подписку';

  @override
  String get subTooltipAddShort => 'Добавить';

  @override
  String get subUrlEmpty => 'Введите URL подписки';

  @override
  String get subUrlScheme => 'Поддерживаются https:// ссылки';

  @override
  String get accountPlanNotSpecified => 'Тариф не указан';

  @override
  String get accountExpiredLabel => 'истёк';

  @override
  String accountDevices(int used, int max) {
    return 'Устройства: $used из $max';
  }

  @override
  String accountBalance(String value) {
    return 'Баланс: $value';
  }

  @override
  String accountValidUntil(String date) {
    return 'Действует до $date';
  }

  @override
  String get trafficUnlimited => 'безлимит';

  @override
  String get trafficOutOf => 'из';

  @override
  String get unitBytes => 'Б';

  @override
  String get unitKilobytes => 'КБ';

  @override
  String get unitMegabytes => 'МБ';

  @override
  String get unitGigabytes => 'ГБ';

  @override
  String providerRulesTitle(int count) {
    return 'Правила провайдера: $count';
  }

  @override
  String get providerRulesSubtitle => 'Раздельное туннелирование из подписки';

  @override
  String get nodeConnect => 'Подключить';

  @override
  String get subTooltipHideAnnouncement => 'Скрыть объявление';

  @override
  String get subTooltipCopy => 'Копировать';

  @override
  String get subErrorEnterUrl => 'Введите URL подписки';

  @override
  String get subErrorNoUpdateUrl => 'URL обновления не задан';

  @override
  String get subErrorNetwork =>
      'Сеть недоступна или сервер подписки не ответил';

  @override
  String get subErrorServerError =>
      'Сервер подписки временно недоступен — попробуйте позже';

  @override
  String get subErrorAccessDenied =>
      'Доступ к подписке отклонён (проверьте лимит устройств или статус ключа)';

  @override
  String get subErrorNotFound => 'Подписка не найдена или ссылка устарела';

  @override
  String get subErrorLoadFailed => 'Не удалось загрузить подписку';

  @override
  String get subErrorBroken => 'Сохранённая подписка повреждена';

  @override
  String get subErrorSaveFailed => 'Не удалось сохранить подписку';

  @override
  String get subErrorInvalidKey =>
      'Некорректный ключ подписки (проверьте Base64 и длину)';

  @override
  String get subErrorExpired => 'Подписка истекла';

  @override
  String get subErrorOutdatedVersion => 'Устаревшая версия формата подписки';

  @override
  String get subErrorNoNodes => 'Нет доступных серверов';

  @override
  String get subErrorInvalid => 'Некорректная подписка';

  @override
  String get subErrorSignature => 'Подпись подписки невалидна';

  @override
  String get subErrorSignatureRequired =>
      'Обновление пришло без подписи. Переимпортируйте подписку по новой ссылке от провайдера.';

  @override
  String get subBundleUnsupportedParameters =>
      'Подписка, которую вы открываете, зашифрована неподдерживаемыми параметрами.';

  @override
  String get realDelaySectionTitle => 'Проверка соединения';

  @override
  String get realDelayReady => 'Замер отклика через активный VPN';

  @override
  String get realDelayProbing => 'Проверяем соединение…';

  @override
  String get realDelayMeasure => 'Проверить';

  @override
  String get realDelayRecheck => 'Проверить снова';

  @override
  String realDelayValue(int ms) {
    return '$ms мс';
  }

  @override
  String get realDelayFailed => 'Сервер не ответил на проверку';

  @override
  String get realDelayNoTunnel => 'Подключитесь к серверу, чтобы проверить';

  @override
  String get telemetrySection => 'Состояние туннеля';

  @override
  String get telemetryTunnelMode => 'Ядро';

  @override
  String get telemetryPlatform => 'Платформа';

  @override
  String get telemetryNetwork => 'Сеть';

  @override
  String telemetryNetworkCaptive(String network) {
    return '$network (нужна авторизация)';
  }

  @override
  String get telemetryRoutingMode => 'Маршрутизация';

  @override
  String get telemetryLastError => 'Последняя ошибка';

  @override
  String get telemetryLatency => 'Задержка (ping)';

  @override
  String telemetryLatencyValue(int ms) {
    return '$ms мс';
  }

  @override
  String get telemetryDownload => 'Загрузка';

  @override
  String get telemetryUpload => 'Отдача';

  @override
  String get telemetryDuration => 'Время сессии';

  @override
  String get telemetrySplitRules => 'Правила';

  @override
  String telemetrySplitRulesValue(int active, int total) {
    return '$active активных из $total';
  }

  @override
  String get telemetrySubscription => 'Подписка';

  @override
  String telemetrySubscriptionValue(String provider, int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes серв.',
      many: '$nodes серверов',
      few: '$nodes сервера',
      one: '$nodes сервер',
    );
    return '$provider · $_temp0';
  }

  @override
  String telemetrySubscriptionNodesOnly(int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes серв.',
      many: '$nodes серверов',
      few: '$nodes сервера',
      one: '$nodes сервер',
    );
    return '$_temp0';
  }

  @override
  String get telemetryNoValue => '—';

  @override
  String get reportSection => 'Диагностический отчёт';

  @override
  String get reportCopy => 'Скопировать';

  @override
  String get reportShare => 'Поделиться';

  @override
  String get reportCopied => 'Отчёт скопирован';

  @override
  String get reportNote =>
      'Отчёт не содержит адресов серверов и другой приватной информации';

  @override
  String get tunnelModeMock => 'тест (mock)';

  @override
  String reportLineGenerated(String date) {
    return 'Отчёт от $date';
  }

  @override
  String reportLineApp(String version) {
    return 'Приложение: Fetu $version';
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
    return 'Ошибка: $error';
  }

  @override
  String reportLineMetrics(String down, String up, String ping) {
    return 'Метрики: ↓ $down / ↑ $up, ping $ping мс';
  }

  @override
  String reportLineRealDelay(int value) {
    return 'Задержка (HTTP 204): $value мс';
  }

  @override
  String get reportLineRealDelayMissing => 'Задержка (HTTP 204): не измерялась';

  @override
  String reportLineNetwork(String network) {
    return 'Сеть: $network';
  }

  @override
  String reportLineRoutingMode(String mode, int active, int total) {
    return 'Маршрутизация: $mode ($active активных правил из $total)';
  }

  @override
  String reportLineRules(int active, int total) {
    return 'Маршрутизация: $active активных правил из $total';
  }

  @override
  String reportLineSubscription(String provider, int nodes) {
    return 'Подписка: $provider, серверов: $nodes';
  }

  @override
  String reportLineSubscriptionNodesOnly(int nodes) {
    return 'Подписка: серверов: $nodes';
  }

  @override
  String reportLineSubscriptionExpires(String date) {
    return 'Подписка действительна до: $date';
  }

  @override
  String get reportLineNoSubscription => 'Подписка: не добавлена';

  @override
  String reportLineCore(String mode) {
    return 'Ядро: $mode';
  }

  @override
  String reportLineCoreChoices(String entries) {
    return 'Выбор ядра: $entries';
  }

  @override
  String coreJournalEntry(String core, String reason, int count) {
    return '$core ($reason) — $count';
  }

  @override
  String get routingSectionMode => 'Что идёт через VPN?';

  @override
  String get routingTabApps => 'Приложения';

  @override
  String get routingTabSites => 'Сайты';

  @override
  String get routingTabLists => 'Списки';

  @override
  String get routingAppsHintExcept =>
      'Задайте правила для отдельных приложений — они работают поверх общего режима и списков.';

  @override
  String get routingAppsHintOnly =>
      'Отметьте приложения, которые пойдут через VPN. Остальные работают напрямую.';

  @override
  String get routingSitesHintExcept =>
      'Проверьте сайт или добавьте своё правило поверх общего режима.';

  @override
  String get routingSitesHintOnly =>
      'Добавьте сайты, которые должны идти через VPN. Остальные — напрямую.';

  @override
  String routingSummaryExceptions(int count) {
    return 'Исключений: $count';
  }

  @override
  String get routingStrictNote =>
      'Включена полная защита: весь интернет идёт через VPN при любом режиме.';

  @override
  String get routingModeGlobalTitle => 'Всё через VPN';

  @override
  String get routingModeGlobalDesc => 'Весь интернет под защитой';

  @override
  String get routingModeSmartTitle => 'Всё, кроме местного';

  @override
  String get routingModeSmartDesc => 'Банки и местные сайты — напрямую';

  @override
  String get routingModeSelectiveTitle => 'Только выбранное';

  @override
  String get routingModeSelectiveDesc =>
      'Через VPN — только то, что отметите вы';

  @override
  String get routingModeGlobalShort => 'Всё';

  @override
  String get routingModeSmartShort => 'Кроме местного';

  @override
  String get routingModeSelectiveShort => 'Выбранное';

  @override
  String routingModeEnabledNotice(String mode) {
    return 'Режим «$mode» включён';
  }

  @override
  String get routingModeRefreshHint =>
      'Открытые страницы и приложения обновите вручную.';

  @override
  String get providersRefreshDone => 'Подписки обновлены';

  @override
  String providersRefreshPartial(int updated, int total) {
    return 'Обновлено $updated из $total';
  }

  @override
  String get providersRefreshFailed => 'Не удалось обновить подписки';

  @override
  String get providersRefreshFailedHint =>
      'Проверьте подключение и попробуйте ещё раз.';

  @override
  String get providersRefreshEmpty => 'Нечего обновлять';

  @override
  String get providersRefreshEmptyHint =>
      'У подписок нет ссылки для обновления.';

  @override
  String providersRefreshWithHealth(int reachable, int total) {
    return 'Обновлено · $reachable из $total';
  }

  @override
  String get serverHealthCheckAction => 'Проверить серверы';

  @override
  String get serverHealthCheckingShort => 'Проверяем серверы…';

  @override
  String serverHealthCheckingCount(int count) {
    return 'Проверяем: $count';
  }

  @override
  String serverHealthChecking(int done, int total) {
    return 'Проверяем серверы… $done из $total';
  }

  @override
  String serverHealthReachable(int count) {
    return 'Отвечают: $count';
  }

  @override
  String serverHealthUnreachable(int count) {
    return 'Не отвечают: $count';
  }

  @override
  String serverHealthUnsupported(int count) {
    return 'Без проверки: $count';
  }

  @override
  String get serverHealthNoticeTitle => 'Проверка серверов';

  @override
  String serverHealthNoticeSummary(
      int reachable, int total, int unreachable, int unsupported) {
    return 'Отвечают: $reachable из $total. Не отвечают: $unreachable. Без проверки: $unsupported.';
  }

  @override
  String get serverHealthLegendHint =>
      'Зелёная точка — сервер отвечает, красная — не отвечает.';

  @override
  String get serverHealthNodeReachable => 'Сервер отвечает';

  @override
  String get serverHealthNodeUnreachable => 'Сервер не отвечает';

  @override
  String get serverHealthNodeUnsupported =>
      'Сервер нельзя проверить без подключения';

  @override
  String get serverHealthNodeChecking => 'Проверяем сервер';

  @override
  String get routingSectionPacks => 'Готовые пакеты';

  @override
  String get routingSectionProviderPacks => 'От вашего провайдера';

  @override
  String get routingSectionSmartOptions => 'Умные настройки';

  @override
  String get routingSectionQuickAdd => 'Проверить или добавить сайт';

  @override
  String get routingSectionExceptions => 'Мои исключения';

  @override
  String get routingSectionAdvanced => 'Расширенные правила';

  @override
  String get routingRegionLabel => 'Ваша страна';

  @override
  String get routingRegionGlobal => 'Весь мир';

  @override
  String get routingRegionRu => 'Россия';

  @override
  String get routingRegionTr => 'Турция';

  @override
  String get routingRegionIr => 'Иран';

  @override
  String get routingRegionCn => 'Китай';

  @override
  String get routingRegionKz => 'Казахстан';

  @override
  String get routingRegionBy => 'Беларусь';

  @override
  String get routingRegionAe => 'ОАЭ';

  @override
  String get routingBypassLanTitle => 'Домашняя сеть напрямую';

  @override
  String get routingBypassLanDesc => 'Роутер, принтеры и умный дом';

  @override
  String get routingSplitDnsTitle => 'Умный DNS';

  @override
  String get routingSplitDnsDesc =>
      'Ускоряет местные сайты и банки, сохраняя защиту остальных запросов';

  @override
  String routingRegionalDirectTitle(String region) {
    return '$region — открывать напрямую';
  }

  @override
  String get routingRegionalDirectDesc =>
      'Местные сайты и сервисы работают без VPN. Остальное — через VPN.';

  @override
  String get routingRegionalDirectDescApps =>
      'Сайты и приложения работают без VPN. Остальное — через VPN.';

  @override
  String get routingRegionalDirectReady => 'Полные списки загружены';

  @override
  String get routingRegionalDirectPending =>
      'Списки докачаются сами после подключения VPN';

  @override
  String get routingRegionalDirectDownloading => 'Загружаем списки…';

  @override
  String get routingRegionalDirectFailed =>
      'Списки докачаются при следующем подключении VPN';

  @override
  String get routingRegionalDirectOff =>
      'Выключено: весь трафик идёт через VPN';

  @override
  String routingRegionalDirectAppsCount(int count) {
    return 'Приложений идут напрямую: $count';
  }

  @override
  String get routingRegionalDirectVpnVisible =>
      'Часть приложений всё равно может видеть, что VPN включён.';

  @override
  String get routingPackFilesTitle => 'Файлы:';

  @override
  String routingPackRegionTitle(String region) {
    return 'Сайты и банки ($region) — напрямую';
  }

  @override
  String get routingPackRegionDesc =>
      'GitHub · RoscomVPN и SagerNet (банки, Госуслуги, .ru)';

  @override
  String get routingPackAdsTitle => 'Блокировка рекламы и трекеров';

  @override
  String get routingPackAdsDesc => 'Убирает навязчивые баннеры и слежку';

  @override
  String get routingPackAiTitle => 'AI-сервисы — через VPN';

  @override
  String get routingPackAiDesc => 'GitHub · SagerNet (ChatGPT, Claude, Gemini)';

  @override
  String get routingPackStreamingTitle => 'Видео и соцсети — через VPN';

  @override
  String get routingPackStreamingDesc =>
      'GitHub · SagerNet (YouTube, Instagram, Discord)';

  @override
  String get routingPackProviderInlineTitle => 'Правила провайдера';

  @override
  String get routingPackProviderInlineDesc =>
      'Список маршрутизации из вашей подписки';

  @override
  String get routingPackProviderDefaultDesc =>
      'Автообновляемый список от провайдера';

  @override
  String get routingPackStatusReady => '.srs готов';

  @override
  String get routingPackStatusPending => 'загрузится при подключении';

  @override
  String get routingPackStatusLkg => 'из кэша (LKG)';

  @override
  String get routingPackStatusFailed => 'ошибка загрузки';

  @override
  String get routingPackStatusInline => 'встроенный';

  @override
  String get routingQuickInputHint => 'Найти или добавить сайт (sber.ru, ютуб)';

  @override
  String routingCheckResultProxy(String domain) {
    return '$domain сейчас идёт через VPN';
  }

  @override
  String routingCheckResultDirect(String domain) {
    return '$domain сейчас идёт напрямую';
  }

  @override
  String routingCheckResultBlock(String domain) {
    return '$domain сейчас заблокирован';
  }

  @override
  String get routingCheckSourceUser => 'по вашему правилу';

  @override
  String routingCheckSourcePack(String pack) {
    return 'по пакету «$pack»';
  }

  @override
  String get routingCheckSourceMode => 'по выбранному режиму';

  @override
  String get routingQuickActionProxy => 'Через VPN';

  @override
  String get routingQuickActionDirect => 'Напрямую';

  @override
  String get routingQuickActionBlock => 'Заблокировать';

  @override
  String routingServiceGroupHint(String service, int count) {
    return 'Распознан сервис $service — будут добавлены все $count доменов и CDN';
  }

  @override
  String routingQuickAdded(String target) {
    return 'Добавлено: $target';
  }

  @override
  String get routingProviderSuggestionTitle =>
      'Провайдер предлагает другие настройки раздельного туннеля. Применить их?';

  @override
  String get routingProviderSuggestionApply => 'Применить настройки провайдера';

  @override
  String get routingProviderSuggestionKeep => 'Оставить мои';

  @override
  String routingRulesSkippedOnLoad(int count) {
    return 'Не удалось прочитать сохранённые правила: пропущено или исправлено записей — $count. Проверьте список правил заново.';
  }

  @override
  String routingInlineLimitOverflow(int dropped, int limit) {
    return 'Не все правила поместились в лимит: пропущено записей — $dropped (лимит $limit). Сократите список или выключите часть правил.';
  }

  @override
  String get routingEmptyExceptions => 'Пока пусто. Добавьте сайт выше.';

  @override
  String get networkRoamingTitle => 'Сети и роуминг';

  @override
  String get networkRoamingSubtitle => 'Умная смена сети и Wi-Fi';

  @override
  String get networkRoamingAutoNote =>
      'Выбор сети, канала и MTU Fetu делает сам';

  @override
  String get networkKindShortWifi => 'Wi-Fi';

  @override
  String get networkKindShortCellular => 'Мобильная';

  @override
  String get networkKindShortEthernet => 'Кабель';

  @override
  String get networkKindShortOther => 'Сеть';

  @override
  String get networkKindShortNone => 'Нет сети';

  @override
  String get settingsBackgroundProtectionTitle => 'Фоновая работа';

  @override
  String get settingsBackgroundProtectionSubtitle =>
      'Защита от энергосбережения и автозапуск';

  @override
  String get settingsBackgroundProtectionValue => 'Открыть';

  @override
  String get networkRoamingCurrentTitle => 'Текущая сеть';

  @override
  String get networkRoamingSmartTitle => 'Умная смена сети';

  @override
  String get networkRoamingSmartDesc =>
      'Плавно переключает Wi-Fi и мобильный интернет';

  @override
  String get networkRoamingCellularStealthTitle => 'Защита в мобильной сети';

  @override
  String get networkRoamingCellularStealthDesc =>
      'Надёжный канал, если UDP блокируют';

  @override
  String get networkRoamingTrustedTitle => 'Доверенная сеть сейчас';

  @override
  String get networkRoamingTrustedDesc => 'Пометить эту сеть как доверенную';

  @override
  String get networkRoamingMakeTrusted => 'Сделать доверенной';

  @override
  String get networkRoamingIsTrusted => 'Доверенная сеть (активна)';

  @override
  String networkRoamingMtuLabel(int mtu) {
    return 'MTU: $mtu';
  }

  @override
  String get networkRoamingMtuAuto => 'Авто';

  @override
  String get networkRoamingCaptiveDetected =>
      'Внимание: обнаружен портал авторизации Wi-Fi';

  @override
  String get networkRoamingHistoryTitle => 'История и память сетей';

  @override
  String get networkRoamingHistoryEmpty => 'История подключений пуста';

  @override
  String get networkRoamingClearHistory => 'Очистить историю сетей';

  @override
  String get networkRoamingHistoryCleared => 'История сетей очищена';

  @override
  String get networkRoamingStatusActive => 'Вкл';

  @override
  String get networkRoamingStatusOff => 'Выкл';

  @override
  String get appNameFull => 'Fetu';

  @override
  String get settingsAboutCoreTitle => 'Сетевое ядро';

  @override
  String get settingsAboutProtocolsTitle => 'Протоколы';

  @override
  String get aboutTermsTitle => 'Условия использования';

  @override
  String get aboutPrivacyTitle => 'Политика конфиденциальности';

  @override
  String get legalLinkUnavailable => 'Не удалось открыть документ в браузере.';

  @override
  String get subscriptionDisclosureTitle => 'Данные для подписки';

  @override
  String get subscriptionDisclosureBody =>
      'При загрузке и обновлении Fetu передаёт провайдеру ссылку подписки, случайный идентификатор установки и версию ОС.';

  @override
  String get subscriptionDisclosureConfirm => 'Разрешить';

  @override
  String get vpnDisclosureTitle => 'Как работает VPN';

  @override
  String get vpnDisclosureBody =>
      'VPN Android ведёт трафик через выбранный сервер. Провайдер видит IP-адрес; Fetu не шлёт историю разработчику.';

  @override
  String get vpnDisclosureConfirm => 'Продолжить';

  @override
  String get aboutLicensesTitle => 'Лицензии открытого кода';

  @override
  String get networkKindWifi => 'Сеть Wi-Fi';

  @override
  String networkKindWifiNamed(String ssid) {
    return 'Wi-Fi ($ssid)';
  }

  @override
  String get networkKindCellular => 'Мобильный интернет';

  @override
  String get networkKindEthernet => 'Проводная сеть';

  @override
  String get networkKindOther => 'Другая сеть';

  @override
  String get networkKindNone => 'Нет подключения';

  @override
  String networkRoamingHistoryBest(String protocol, int count) {
    return 'Лучший: $protocol · $count замеров';
  }

  @override
  String get homeConnectHint =>
      'Нажмите на сервер — VPN включится. Нажмите на него ещё раз — отключится.';

  @override
  String get homeConnectHintGotIt => 'Понятно';

  @override
  String get homeStatPing => 'Пинг';

  @override
  String get popoverMoreRules => 'Правила и сайты';

  @override
  String get popoverMoreNetworks => 'Текущая сеть и история';

  @override
  String get settingsSplitTitle => 'Маршрутизация';

  @override
  String get routingSectionLists => 'Готовые списки';

  @override
  String get routingSectionMySites => 'Мои сайты';

  @override
  String routingSectionProviderNamed(String name) {
    return 'Списки $name';
  }

  @override
  String get routingListsHintGlobal =>
      'Весь трафик идёт через VPN. Здесь можно включить блокировку рекламы.';

  @override
  String get routingListsHintSmart =>
      'Включённые списки идут напрямую или блокируются, всё остальное — через VPN.';

  @override
  String get routingListsHintSelective =>
      'Через VPN идёт только то, что включено в списках, и ваши сайты. Остальное — напрямую.';

  @override
  String get routingPackInactive => 'Не действует в этом режиме';

  @override
  String get routingNoProviderLists =>
      'Провайдер не передаёт свои списки — работают встроенные списки Fetu.';

  @override
  String get settingsSubAutoUpdateTitle => 'Обновление подписок';

  @override
  String get settingsSubAutoUpdateSubtitle => 'Список обновляется сам';

  @override
  String get subAutoUpdateAutoShort => 'От сервиса';

  @override
  String get subAutoUpdateAutoTitle => 'Как у сервиса (Авто)';

  @override
  String get subAutoUpdateAutoHint =>
      'По интервалу провайдера (по умолчанию 1 ч)';

  @override
  String get subAutoUpdateOffShort => 'Выкл';

  @override
  String get subAutoUpdateOffTitle => 'Выключено';

  @override
  String get subAutoUpdateOffHint => 'Обновлять только вручную';

  @override
  String get subAutoUpdate30mShort => '30 мин';

  @override
  String get subAutoUpdate30mTitle => 'Каждые 30 минут';

  @override
  String get subAutoUpdate1hShort => '1 ч';

  @override
  String get subAutoUpdate1hTitle => 'Каждый час';

  @override
  String get subAutoUpdate90mShort => '1.5 ч';

  @override
  String get subAutoUpdate90mTitle => 'Каждые 1.5 часа';

  @override
  String get subAutoUpdate2hShort => '2 ч';

  @override
  String get subAutoUpdate2hTitle => 'Каждые 2 часа';

  @override
  String get subAutoUpdate6hShort => '6 ч';

  @override
  String get subAutoUpdate6hTitle => 'Каждые 6 часов';

  @override
  String get subAutoUpdate12hShort => '12 ч';

  @override
  String get subAutoUpdate12hTitle => 'Каждые 12 часов';

  @override
  String get subAutoUpdate24hShort => '24 ч';

  @override
  String get subAutoUpdate24hTitle => 'Каждые 24 часа';

  @override
  String subAutoUpdateLastUpdated(String time) {
    return 'Обновлено: $time';
  }

  @override
  String get subUpdatedJustNow => 'Обновлено только что';

  @override
  String get subUpdatedOneMinuteAgo => 'Обновлено минуту назад';

  @override
  String subUpdatedMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes мин. назад',
      many: '$minutes минут назад',
      few: '$minutes минуты назад',
      one: '$minutes минуту назад',
    );
    return 'Обновлено $_temp0';
  }

  @override
  String get subUpdatedOneHourAgo => 'Обновлено час назад';

  @override
  String subUpdatedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours ч. назад',
      many: '$hours часов назад',
      few: '$hours часа назад',
      one: '$hours час назад',
    );
    return 'Обновлено $_temp0';
  }

  @override
  String get subUpdatedYesterday => 'Обновлено вчера';

  @override
  String subUpdatedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days дн. назад',
      many: '$days дней назад',
      few: '$days дня назад',
      one: '$days день назад',
    );
    return 'Обновлено $_temp0';
  }

  @override
  String subUpdatedMinutesAgoShort(int minutes) {
    return 'Обновлено $minutes мин назад';
  }

  @override
  String subUpdatedHoursAgoShort(int hours) {
    return 'Обновлено $hours ч назад';
  }

  @override
  String subUpdatedDaysAgoShort(int days) {
    return 'Обновлено $days дн назад';
  }

  @override
  String get connectionErrorKillSwitchActive =>
      'VPN оборвался — интернет на паузе, IP не утёк.';

  @override
  String get connectionErrorKillSwitchUnavailable =>
      'Не получилось включить блокировку сети. Переподключитесь или проверьте настройки VPN в системе.';

  @override
  String get connectionErrorOperatorRestricted =>
      'Оператор сейчас пропускает только часть сайтов. Это не поломка Fetu: попробуйте Wi‑Fi или другой вход, если провайдер его даёт.';

  @override
  String get connectionErrorChannelsExhausted =>
      'Все каналы сервера перестали отвечать. Переподключитесь или выберите другой сервер.';

  @override
  String get killSwitchBannerTitle => 'Интернет остановлен для защиты';

  @override
  String get killSwitchBannerSubtitle =>
      'VPN неожиданно оборвался, поэтому интернет выключен — ваш настоящий IP не утечёт. Переподключитесь или отключите защиту.';

  @override
  String get killSwitchBannerUnlockAction => 'Отключиться и открыть сеть';

  @override
  String get settingsKillSwitchTitle => 'Защита от утечек';

  @override
  String get settingsKillSwitchSubtitle =>
      'Остановит интернет, если VPN оборвётся';

  @override
  String get settingsKillSwitchNeedsService =>
      'Нужна установка «Для всех пользователей» — запустите установщик Fetu ещё раз';

  @override
  String get settingsKillSwitchServiceUnavailable =>
      'Служба Fetu не отвечает. Перезапустите программу или компьютер';

  @override
  String get settingsKillSwitchUnsupportedPlatform =>
      'Не поддерживается на этой системе';

  @override
  String get settingsKillSwitchForcedHint => 'Включено режимом «Максимум»';

  @override
  String get settingsKillSwitchToggleTitle => 'Блокировка сети без VPN';

  @override
  String get settingsKillSwitchChangePending => 'Применяем настройку…';

  @override
  String get settingsKillSwitchChangeFailed =>
      'Не удалось изменить блокировку. Попробуйте ещё раз.';

  @override
  String get settingsKillSwitchSystemTitle => 'Если Fetu закроет телефон';

  @override
  String get settingsKillSwitchSystemShortLocked => 'Вкл';

  @override
  String get settingsKillSwitchSystemShortPartial => 'Частично';

  @override
  String get settingsKillSwitchSystemShortOff => 'Выкл';

  @override
  String get settingsKillSwitchSystemHintLocked =>
      'Вкл · защита работает, даже если Fetu закрыт';

  @override
  String get settingsKillSwitchSystemHintAlwaysOn =>
      'Частично · включите блокировку без VPN в Android';

  @override
  String get settingsKillSwitchSystemHintOff =>
      'Выкл · защищает только пока Fetu открыт';

  @override
  String get settingsKillSwitchSystemAppBypassTitle => 'Приложения напрямую';

  @override
  String get settingsKillSwitchSystemAppBypassValue => 'Перестанут работать';

  @override
  String get networkRoamingCaptiveAutoPauseTitle =>
      'Авто-пауза для входа в Wi-Fi';

  @override
  String get networkRoamingCaptiveAutoPauseDesc =>
      'VPN встанет на паузу на портале входа в Wi-Fi и вернётся сам';

  @override
  String get captiveBannerTitle => 'Сеть Wi-Fi требует авторизации';

  @override
  String captiveBannerNamedTitle(String ssid) {
    return 'Wi-Fi «$ssid» требует входа';
  }

  @override
  String get captiveBannerSubtitleNeedPause =>
      'Вход на портал не откроется через VPN. Поставьте защиту на паузу на время авторизации.';

  @override
  String get captiveBannerSubtitleKillSwitch =>
      'Kill Switch активен. Нажмите ниже, чтобы временно поставить защиту на паузу для входа в Wi-Fi.';

  @override
  String get captiveBannerActionPause => 'Пауза VPN и войти';

  @override
  String get captiveBannerSubtitleSystemLockdown =>
      'Android блокирует вход в Wi-Fi без VPN. Откройте системные настройки VPN, чтобы управлять блокировкой.';

  @override
  String get captiveBannerActionVpnSettings => 'Настройки VPN';

  @override
  String get captiveBannerSubtitlePaused =>
      'VPN на паузе на время авторизации в Wi-Fi — защита вернётся автоматически после входа.';

  @override
  String get captiveBannerActionResume => 'Вернуть VPN';

  @override
  String get captiveBannerDismiss => 'Скрыть';

  @override
  String get settingsDnsTitle => 'DNS и фильтрация';

  @override
  String get settingsDnsSubtitle => 'Фильтр рекламы и слежки';

  @override
  String get dnsSheetTitle => 'DNS-серверы и защита';

  @override
  String get dnsSheetSubtitle =>
      'Защищает адреса сайтов от провайдера и чужих Wi-Fi';

  @override
  String get dnsActiveCardLabel => 'Сейчас работает';

  @override
  String dnsFallbackSummary(String name) {
    return 'Запасной: $name';
  }

  @override
  String get dnsSourceSubscription => 'Работает DNS из подписки';

  @override
  String get dnsSourceUser => 'Ваш выбор';

  @override
  String get dnsSourceCustom => 'Ваш адрес';

  @override
  String get dnsSourceBadgeSubscription => 'Из подписки';

  @override
  String get dnsFallbackAutoTag => 'авто';

  @override
  String get dnsJurisdictionUs => 'США';

  @override
  String get dnsJurisdictionCh => 'Швейцария';

  @override
  String get dnsJurisdictionCy => 'Кипр';

  @override
  String get dnsJurisdictionCa => 'Канада';

  @override
  String get dnsJurisdictionEu => 'Евросоюз';

  @override
  String get dnsJurisdictionGr => 'Греция';

  @override
  String get dnsJurisdictionRu => 'Россия';

  @override
  String get dnsJurisdictionAt => 'Австрия';

  @override
  String get dnsJurisdictionDk => 'Дания';

  @override
  String get dnsJurisdictionDe => 'Германия';

  @override
  String get dnsJurisdictionRuEu => 'Россия / ЕС';

  @override
  String get dnsJurisdictionOwn => 'Свой';

  @override
  String dnsSubscriptionPresentOverridden(String name) {
    return 'В подписке есть свой DNS ($name), но сейчас используется ваш выбор.';
  }

  @override
  String dnsSubscriptionPresentActive(String name) {
    return 'Сейчас используется DNS из подписки ($name). Переключите режим выше, чтобы выбрать свой.';
  }

  @override
  String get dnsConflictTitle => 'Чей DNS главнее';

  @override
  String get dnsConflictAlwaysUser => 'Мой выбор';

  @override
  String get dnsConflictAlwaysUserHint =>
      'Всегда используется сервер, выбранный ниже';

  @override
  String get dnsConflictSubscriptionFirst => 'Из подписки';

  @override
  String get dnsConflictSubscriptionFirstHint =>
      'Если подписка даёт свой DNS — используется он, иначе выбранный ниже';

  @override
  String get dnsCategoryAll => 'Все';

  @override
  String get dnsCategoryGeneral => 'Быстрые';

  @override
  String get dnsCategoryAdblock => 'Без рекламы';

  @override
  String get dnsCategorySecurity => 'Защита';

  @override
  String get dnsCategoryFamily => 'Семейные';

  @override
  String get dnsCategoryRegional => 'Независимые';

  @override
  String get dnsCategoryCustom => 'Свой / NextDNS';

  @override
  String get dnsBadgeNoLogs => 'Без логов';

  @override
  String get dnsBadgeAdBlock => 'Без рекламы';

  @override
  String get dnsBadgeSecurity => 'Антивирус';

  @override
  String get dnsBadgeFamilySafe => '18+ фильтр';

  @override
  String get dnsBadgeFast => 'Быстрый';

  @override
  String get dnsBadgeDnssec => 'Защита от подмены';

  @override
  String get dnsBadgeCensorFree => 'Без фильтрации';

  @override
  String get dnsNextDnsIdLabel => 'ID профиля NextDNS';

  @override
  String get dnsNextDnsIdHint =>
      'Например: a1b2c3 (из личного кабинета my.nextdns.io)';

  @override
  String get dnsNextDnsInvalidId =>
      'Введите корректный ID профиля NextDNS (4–24 латинских символа или цифры)';

  @override
  String get dnsCustomAddressLabel => 'Адрес DNS (DoH / DoT / DoQ / IP)';

  @override
  String get dnsCustomAddressHint =>
      'https://dns.example.com/dns-query или tls://... или IP';

  @override
  String get dnsCustomInvalidAddress =>
      'Укажите валидный адрес https://, tls://, quic://, h3:// или IPv4/IPv6';

  @override
  String get dnsCustomApply => 'Применить';

  @override
  String get dnsProviderFromSubscription => 'DNS подписки';

  @override
  String get dnsVariantStandard => 'Стандартный';

  @override
  String get dnsVariantDefault => 'По умолчанию';

  @override
  String get dnsVariantUnfiltered => 'Без фильтрации';

  @override
  String get dnsVariantAdblock => 'Без рекламы';

  @override
  String get dnsVariantSecurity => 'Безопасный';

  @override
  String get dnsVariantFamily => 'Семейный';

  @override
  String get dnsVariantAdult => 'Взрослый фильтр';

  @override
  String get dnsVariantSecured => 'Защищённый';

  @override
  String get dnsVariantEcs => 'Быстрый рядом с вами';

  @override
  String get dnsVariantHome => 'Домашний';

  @override
  String get dnsVariantBasic => 'Базовый';

  @override
  String get dnsVariantSafe => 'Безопасный';

  @override
  String get dnsVariantProtective => 'Защитный (EU)';

  @override
  String get dnsVariantProfile => 'Свой профиль';

  @override
  String get dnsVariantCustom => 'Произвольный';

  @override
  String get dnsDescCloudflareStandard =>
      'Очень быстрый, без фильтрации и логов.';

  @override
  String get dnsDescAdguardUnfiltered =>
      'От AdGuard: быстрый и защищённый, без фильтрации.';

  @override
  String get dnsDescGoogleDns =>
      'Быстрый DNS от Google с защитой от подмены адресов.';

  @override
  String get dnsDescQuad9Unsecured =>
      'Швейцарский некоммерческий. Без блокировок и истории.';

  @override
  String get dnsDescControlDP0 =>
      'Бесплатный DNS от Control D. Без фильтров и логов.';

  @override
  String get dnsDescDns4EuUnfiltered =>
      'Европейский независимый. Без фильтрации и истории.';

  @override
  String get dnsDescAdguardDefault =>
      'Режет рекламу и слежку во всех приложениях.';

  @override
  String get dnsDescControlDP2 =>
      'Убирает рекламу, слежку и опасные сайты. Без регистрации.';

  @override
  String get dnsDescLibreDnsNoads =>
      'Независимый открытый DNS из Европы. Убирает рекламу и слежку.';

  @override
  String get dnsDescDns4EuNoads =>
      'Европейский: режет рекламу и защищает от угроз.';

  @override
  String get dnsDescRethinkDns =>
      'Открытый приватный DNS. Режет рекламу и слежку.';

  @override
  String get dnsDescQuad9Secured =>
      'Швейцарский некоммерческий. Ловит вирусы и обман.';

  @override
  String get dnsDescQuad9Ecs =>
      'Как Quad9 «Защищённый», но выбирает серверы ближе к вам.';

  @override
  String get dnsDescCloudflareSecurity =>
      'Очень быстрый DNS. Сам блокирует вирусы и сайты-обманки.';

  @override
  String get dnsDescControlDP1 =>
      'Бесплатный Control D. Закрывает опасные и заражённые сайты.';

  @override
  String get dnsDescOpenDnsHome =>
      'DNS от Cisco, проверенный годами. Защищает от обманок.';

  @override
  String get dnsDescCleanBrowsingSecurity =>
      'Для безопасности: блокирует вирусы, майнеры и обманки.';

  @override
  String get dnsDescDns4EuProtective =>
      'Европейский DNS с защитой от киберугроз.';

  @override
  String get dnsDescYandexSafe =>
      'Быстрый в РФ и СНГ. Защищает от обманок и подделок.';

  @override
  String get dnsDescAdguardFamily =>
      'Без рекламы и сайтов 18+, безопасный поиск для детей.';

  @override
  String get dnsDescCloudflareFamily =>
      'Блокирует опасные сайты и контент для взрослых.';

  @override
  String get dnsDescCleanBrowsingFamily =>
      'Строгий фильтр: сайты 18+, прокси и безопасный поиск.';

  @override
  String get dnsDescCleanBrowsingAdult =>
      'Закрывает сайты 18+ и защищает от опасных сайтов.';

  @override
  String get dnsDescControlDFamily => 'Убирает рекламу, вирусы и сайты 18+.';

  @override
  String get dnsDescOpenDnsFamily =>
      'Семейный DNS от Cisco: закрывает сайты 18+ и обманки.';

  @override
  String get dnsDescYandexFamily =>
      'Без рекламы и сайтов 18+, безопасный поиск для детей.';

  @override
  String get dnsDescDigitaleGesellschaft =>
      'Некоммерческий из Швейцарии. Без логов и блокировок.';

  @override
  String get dnsDescAppliedPrivacy =>
      'Австрийский независимый DNS. Не фильтрует и не собирает данные.';

  @override
  String get dnsDescUncensoredDns =>
      'Датский независимый DNS. Без фильтрации и истории.';

  @override
  String get dnsDescDnsSb => 'Независимый проект: без логов и фильтрации.';

  @override
  String get dnsDescLibreDnsStandard =>
      'Европейский общественный DNS. Без фильтров и логов.';

  @override
  String get dnsDescYandexBasic =>
      'Быстрый DNS для России и СНГ. Ничего не фильтрует.';

  @override
  String get dnsDescComssOne => 'Региональный DNS: режет рекламу и угрозы.';

  @override
  String get dnsDescNextDns => 'Свой профиль: вставьте ID из my.nextdns.io.';

  @override
  String get dnsDescCustom => 'Свой адрес: DoH, DoT, DoQ или IP.';

  @override
  String get commonClose => 'Закрыть';

  @override
  String get trayShowWindow => 'Открыть Fetu';

  @override
  String get trayQuit => 'Выйти';

  @override
  String get settingsSectionDesktop => 'СИСТЕМА И АВТОЗАПУСК';

  @override
  String get settingsDesktopAutostartTitle => 'Автозапуск';

  @override
  String get settingsDesktopAutostartSubtitle =>
      'Старт при входе; закрытие — в трей';

  @override
  String get settingsDesktopAutostartFailed => 'Не удалось изменить автозапуск';

  @override
  String get actionClear => 'Очистить';

  @override
  String get subQrToggleTorch => 'Фонарик';

  @override
  String get startupRecoveryTitle => 'Не удалось загрузить хранилище';

  @override
  String get startupRecoverySubtitle =>
      'Локальный файл настроек повреждён или заблокирован другим процессом.';

  @override
  String get startupRecoveryErrorLabel => 'Технический код';

  @override
  String get startupRecoveryRetry => 'Повторить запуск';

  @override
  String get startupRecoveryReset => 'Сбросить кэш настроек';

  @override
  String get startupRecoveryResetNote =>
      'Подписки и ключи в защищённом хранилище сохранятся.';

  @override
  String get diagnosticsCoreLogSection => 'Журнал событий';

  @override
  String get diagnosticsCoreLogSubtitle => 'Без IP-адресов, доменов и ключей';

  @override
  String get diagnosticsStartupWarningsTitle => 'Предупреждения запуска';

  @override
  String get diagnosticsCoreLogEmpty => 'Событий и ошибок пока нет';

  @override
  String get diagnosticsCoreLogRefresh => 'Обновить лог';

  @override
  String get diagnosticsCoreLogCopy => 'Копировать лог';

  @override
  String get diagnosticsCoreLogCopied => 'Обезличенный лог скопирован';

  @override
  String reportLineStartupWarnings(String warnings) {
    return 'Предупреждения запуска: $warnings';
  }

  @override
  String get reportSectionCoreLogs => 'Лог ядра (обезличенный):';

  @override
  String get settingsUpdateCheckButton => 'Проверить обновления';

  @override
  String get settingsUpdateOpenPlay => 'Обновления в Google Play';

  @override
  String get settingsUpdateChecking => 'Проверяем версию…';

  @override
  String get settingsUpdateUpToDate => 'Установлена актуальная версия';

  @override
  String settingsUpdateAvailable(String version) {
    return 'Доступна версия $version';
  }

  @override
  String get settingsUpdateDownload => 'Скачать обновление';

  @override
  String get settingsUpdateError => 'Не удалось проверить обновления';

  @override
  String get settingsUpdateOpenReleases => 'Открыть страницу релизов';

  @override
  String get subTooltipCabinet => 'Кабинет и тариф';

  @override
  String get subCabinetFallbackSummary => 'Сводка подписки';

  @override
  String subCabinetNodesCount(int count) {
    return 'Серверов в подписке: $count';
  }

  @override
  String subTrafficResetAt(String date) {
    return 'Сброс трафика $date';
  }

  @override
  String get subManageDevicesAction => 'Устройства';

  @override
  String get subRenewAction => 'Продлить';

  @override
  String get subOpenLinkFailed => 'Не удалось открыть ссылку';

  @override
  String get settingsLanBypassTitle => 'Локальная сеть';

  @override
  String get settingsLanBypassSubtitle =>
      'Роутер и принтер — напрямую, без VPN';

  @override
  String get settingsIpv6Title => 'Новые адреса (IPv6)';

  @override
  String get settingsIpv6Subtitle =>
      'Утечки IPv6 уже закрыты. Включайте, только если сайт не открывается';

  @override
  String get settingsIpv6LockedStrict => 'Отключено режимом «Максимум»';

  @override
  String get settingsAutoConnectTitle => 'Автоподключение';

  @override
  String get settingsAutoConnectSubtitle => 'Подключать VPN сразу';

  @override
  String get settingsAutoConnectOff => 'Вручную';

  @override
  String get settingsAutoConnectOnLaunchLabel => 'При запуске';

  @override
  String get settingsAutoConnectUntrustedLabel => 'Чужой Wi-Fi';

  @override
  String get settingsAutoConnectBothLabel => 'Старт и Wi-Fi';

  @override
  String get settingsAutoConnectLaunchTitle => 'При запуске приложения';

  @override
  String get settingsAutoConnectLaunchHint =>
      'Сразу подключаться к последнему серверу';

  @override
  String get settingsAutoConnectUntrustedTitle => 'В недоверенных Wi-Fi сетях';

  @override
  String get settingsAutoConnectUntrustedHint =>
      'VPN включится в любом незнакомом Wi-Fi';

  @override
  String networkRoamingTrustedHint(String name) {
    return 'Не запускать автоподключение в этой сети ($name)';
  }

  @override
  String get networkRoamingNoNetwork => 'Сеть не определена';

  @override
  String get networkRoamingMtuTitle => 'Размер MTU';

  @override
  String networkRoamingMtuValue(int mtu) {
    return '$mtu байт';
  }

  @override
  String get networkRoamingMtuHint =>
      'Снизьте при зависании сайтов в мобильной сети';

  @override
  String get settingsAppsSplitTitle => 'Выбор приложений';

  @override
  String get settingsAppsSplitSubtitle => 'Какие приложения идут через VPN';

  @override
  String settingsAppsSplitCount(int count) {
    return 'Правил: $count';
  }

  @override
  String get appsPickerTitle => 'Приложения (Android)';

  @override
  String get appsPickerSearchHint => 'Поиск приложения…';

  @override
  String get appsPickerShowSystem => 'Системные';

  @override
  String get appsPickerLoading => 'Загружаем список приложений…';

  @override
  String get appsPickerEmpty => 'Ничего не найдено';

  @override
  String get appsPickerStateDefault => 'По режиму';

  @override
  String get appsPickerActionProxy => 'Через VPN';

  @override
  String get appsPickerActionDirect => 'Напрямую';

  @override
  String get appsPickerActionBlock => 'Блок';

  @override
  String get appsPickerActionServer => 'Через сервер';

  @override
  String get appsPickerActionServerTitle => 'Через сервер…';

  @override
  String get appsPickerActionServerHint =>
      'Всегда через выбранный сервер, отдельно от остального VPN';

  @override
  String get appsPickerServerPickTitle => 'Через какой сервер?';

  @override
  String get appsPickerServerEmpty =>
      'Нет серверов, которые можно закрепить. Добавьте или обновите подписку.';

  @override
  String get appsPickerServerUnavailable => 'Сервер недоступен';

  @override
  String get appsPickerServerUnavailableHint =>
      'Узел пропал из подписки или не поддерживается. Приложение ждёт и не выходит в интернет, пока вы не выберете другой сервер.';

  @override
  String get appsPickerServerStrictHint =>
      'В режиме «Полная защита» выбор своего сервера не действует';

  @override
  String get appsPickerActionDefault => 'Сброс';

  @override
  String get appsPickerGooglePlayNote =>
      'Показаны приложения с выходом в сеть (совместимо с Google Play).';

  @override
  String get strictIsolationTooltip => 'Защита и приватность';

  @override
  String get settingsStrictIsolationTitle => 'Полная защита';

  @override
  String get settingsStrictIsolationSubtitle =>
      'Весь интернет — только через VPN. Включает все три защиты';

  @override
  String get strictIsolationStatusActive => 'Активна';

  @override
  String get strictIsolationStatusOff => 'Выкл';

  @override
  String get strictIsolationToggleTitle => 'Полная защита';

  @override
  String get strictIsolationToggleHint =>
      'Весь интернет идёт через VPN, без исключений';

  @override
  String get strictIsolationNoticePendingHint =>
      'Защита сработает при подключении VPN.';

  @override
  String get strictIsolationNoticeOffHint =>
      'Снова действуют ваши правила маршрутизации.';

  @override
  String get strictIsolationBlockLanTitle => 'Скрыть от устройств в Wi-Fi';

  @override
  String get strictIsolationBlockLanHint =>
      'Принтеры и ТВ не видны; интернет дома работает';

  @override
  String get strictIsolationPinIpTitle => 'Следить за адресом';

  @override
  String get strictIsolationPinIpHint =>
      'Остановит интернет, если сменится адрес или страна';

  @override
  String get strictIsolationStatusOffTitle => 'Обычная защита';

  @override
  String get strictIsolationStatusOffHint =>
      'Домашняя сеть и ваши правила работают как обычно';

  @override
  String get protectionStatusKillSwitchTitle => 'Блокировка сети включена';

  @override
  String get protectionStatusKillSwitchHint =>
      'Если VPN упадёт, интернет сразу остановится';

  @override
  String get protectionStatusKillSwitchHoldTitle =>
      'Интернет остановлен для защиты';

  @override
  String get protectionStatusKillSwitchHoldHint =>
      'VPN оборвался. Переподключитесь к серверу или отключите защиту ниже';

  @override
  String get protectionSummaryNormal => 'Обычный режим';

  @override
  String get protectionSummaryStrict => 'Полная защита';

  @override
  String get protectionSummaryIpv6Off => 'IPv6 выкл';

  @override
  String get protectionSummaryIpv6On => 'IPv6 вкл';

  @override
  String get protectionEnvExitTitle => 'Проверка адреса и окружения';

  @override
  String get protectionEnvDisconnectedHint =>
      'Подключитесь к VPN, чтобы проверить внешний IP и окружение';

  @override
  String get protectionEnvConnectedHint =>
      'Тип IP, часовой пояс и язык устройства — нажмите для проверки';

  @override
  String get protectionEnvExitCheck => 'Проверить';

  @override
  String get protectionEnvIpPinned => 'IP закреплён';

  @override
  String get protectionEnvIpResidential => 'Домашний IP';

  @override
  String get protectionEnvIpIsp => 'Провайдерский IP';

  @override
  String get protectionEnvIpDatacenter => 'Дата-центр';

  @override
  String get protectionEnvIpUnknown => 'Тип IP не указан';

  @override
  String protectionEnvTzMatch(String offset) {
    return 'Пояс $offset ✓';
  }

  @override
  String protectionEnvTzMismatch(String offset, String country) {
    return 'Пояс $offset ≠ $country';
  }

  @override
  String protectionEnvLangMatch(String lang) {
    return 'Язык $lang ✓';
  }

  @override
  String protectionEnvLangMismatch(String lang, String country) {
    return 'Язык $lang ≠ $country';
  }

  @override
  String get routingBypassLanStrictHint =>
      'Управляется в «Защита и приватность»';

  @override
  String get strictIsolationStatusWaitingTitle => 'Полная защита готова';

  @override
  String get strictIsolationStatusWaitingHint =>
      'Подключитесь к VPN — защита включится сама';

  @override
  String get strictIsolationStatusCheckingTitle => 'Проверяем защиту…';

  @override
  String get strictIsolationStatusCheckingHint => 'Это займёт пару секунд';

  @override
  String get strictIsolationStatusOkTitle => 'Полная защита включена';

  @override
  String strictIsolationStatusOkHint(String exit) {
    return 'Весь трафик через VPN · $exit';
  }

  @override
  String get strictIsolationStatusWarnTitle => 'Защита работает';

  @override
  String get strictIsolationStatusWarnDeviceHint =>
      'Пояс или язык телефона отличаются от страны сервера — это не утечка';

  @override
  String get strictIsolationStatusWarnDatacenterHint =>
      'Сервер в дата-центре — редкие сайты могут чаще просить капчу';

  @override
  String get strictIsolationStatusUnverifiedTitle => 'Полная защита включена';

  @override
  String get strictIsolationStatusUnverifiedHint =>
      'Нажмите, чтобы проверить ваш адрес в интернете';

  @override
  String get strictIsolationStatusMismatchTitle => 'Адрес изменился';

  @override
  String get strictIsolationStatusMismatchHint =>
      'Интернет остановлен — подтвердите новый адрес';

  @override
  String get strictIsolationStatusMismatchDisconnectedHint =>
      'Туннель остановлен — подтвердите новый адрес';

  @override
  String get strictIsolationVerifyNow => 'Проверить ещё раз';

  @override
  String get strictIsolationMismatchTitle => 'Ваш адрес в интернете изменился';

  @override
  String get strictIsolationDismissBanner => 'Закрыть уведомление';

  @override
  String strictIsolationMismatchSubtitle(String prev, String next) {
    return 'Было: $prev, стало: $next. Интернет на паузе, пока вы не подтвердите новый адрес.';
  }

  @override
  String strictIsolationMismatchDisconnectedSubtitle(String prev, String next) {
    return 'Было: $prev, стало: $next. Адрес изменился, поэтому VPN остановлен — подтвердите новый адрес.';
  }

  @override
  String get strictIsolationConfirmNewExit => 'Подтвердить новый адрес';

  @override
  String get cabinetStatusActive => 'Активна';

  @override
  String get cabinetStatusExpired => 'Истекла';

  @override
  String get cabinetStatusTrial => 'Пробный период';

  @override
  String get cabinetStatusLimited => 'Ограничена';

  @override
  String get cabinetStatusDisabled => 'Отключена';

  @override
  String get cabinetMetricTraffic => 'Трафик';

  @override
  String get cabinetMetricDevices => 'Устройства';

  @override
  String get cabinetMetricExpires => 'Действует до';

  @override
  String get cabinetGroupCabinet => 'Кабинет и бот';

  @override
  String get cabinetGroupSupport => 'Поддержка';

  @override
  String get cabinetGroupSocial => 'Мы в соцсетях';

  @override
  String get cabinetGroupDocs => 'Документы';

  @override
  String get cabinetGroupOther => 'Ссылки';

  @override
  String get cabinetLinkConfirmTitle => 'Открыть сайт в браузере?';

  @override
  String cabinetLinkConfirmBody(String host) {
    return 'Ссылка $host откроется вне Fetu. Не вводите пароли и данные карты, если не уверены в сайте.';
  }

  @override
  String get cabinetLinkConfirmIdn =>
      'Внимание: в адресе необычные символы — сайт может имитировать другой.';

  @override
  String get cabinetLinkOpen => 'Открыть';

  @override
  String get cabinetDevicesTitle => 'Устройства';

  @override
  String get cabinetDevicesEmpty => 'Устройств пока нет';

  @override
  String get cabinetDevicesManage => 'Управление устройствами';

  @override
  String get cabinetDeviceCurrent => 'Это устройство';

  @override
  String cabinetDeviceLastSeen(String date) {
    return 'Был в сети: $date';
  }

  @override
  String get cabinetDeviceRename => 'Переименовать';

  @override
  String get cabinetDeviceRenameTitle => 'Название устройства';

  @override
  String get cabinetDeviceRemove => 'Удалить';

  @override
  String get cabinetDeviceRemoveTitle => 'Удалить устройство?';

  @override
  String cabinetDeviceRemoveBody(String name) {
    return '«$name» потеряет доступ к VPN, а место в тарифе освободится.';
  }

  @override
  String get cabinetDeviceAdd => 'Добавить устройство';

  @override
  String get cabinetDeviceAddHint =>
      'Создаст отдельный ключ для телевизора или другого устройства.';

  @override
  String get cabinetDeviceIssued => 'Ключ создан';

  @override
  String get cabinetDeviceIssuedHint =>
      'Откройте эту ссылку подписки на новом устройстве и никому её не показывайте.';

  @override
  String get cabinetDeviceCopyLink => 'Скопировать ссылку';

  @override
  String get cabinetErrUnavailable =>
      'Сервис недоступен. Проверьте интернет и повторите.';

  @override
  String get cabinetErrNotAllowed => 'Провайдер не разрешил это действие.';

  @override
  String get cabinetErrNotFound => 'Устройство не найдено — обновите список.';

  @override
  String get cabinetErrRateLimited =>
      'Слишком много запросов. Подождите минуту.';

  @override
  String get cabinetErrNoSlot =>
      'Все места тарифа заняты. Удалите ненужное устройство.';

  @override
  String get cabinetErrInvalid => 'Провайдер вернул неожиданный ответ.';

  @override
  String get cabinetDevicePickReplace =>
      'Все места тарифа заняты. Выберите устройство, место которого получит новое';

  @override
  String get cabinetDeviceReplace => 'Заменить';

  @override
  String cabinetTrafficLeft(String amount) {
    return 'Осталось $amount';
  }

  @override
  String get cabinetQuotaExhausted => 'Лимит исчерпан';

  @override
  String cabinetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'осталось $days дн.',
      many: 'осталось $days дней',
      few: 'осталось $days дня',
      one: 'остался $days день',
    );
    return '$_temp0';
  }

  @override
  String get cabinetExpiresToday => 'истекает сегодня';

  @override
  String get cabinetExpiredNote => 'истекла';

  @override
  String get routingStrictActiveTitle => 'Строгая защита активна';

  @override
  String get routingStrictActiveBody =>
      'Весь трафик идёт только через VPN. Местные исключения временно на паузе — работает лишь блокировка рекламы.';

  @override
  String get routingSectionProviders => 'Правила сервисов';

  @override
  String get routingProviderAutoTitle => 'Авто (по активному VPN)';

  @override
  String routingProviderAutoDescActive(String name) {
    return 'Сейчас работают правила: $name';
  }

  @override
  String get routingProviderAutoDescEmpty =>
      'Подхватывает правила того сервиса, к которому вы подключены';

  @override
  String get routingProviderBadgeActive => 'Активен';

  @override
  String get routingProviderBadgePinned => 'Выбран вручную';

  @override
  String get routingProviderPinAction => 'Выбрать';

  @override
  String routingProviderDetailsLabel(int count) {
    return 'Что внутри ($count)';
  }

  @override
  String get routingProviderNoRulesDesc =>
      'Этот сервис не передаёт свои списки — работают готовые базы Fetu';

  @override
  String get routingPackDownloadAction => 'Скачать';

  @override
  String get routingPackRefreshAction => 'Обновить';

  @override
  String get routingPackDeleteAction => 'Удалить';

  @override
  String get routingPackActionsTooltip => 'Действия';

  @override
  String get routingProviderSummaryReady => 'Список готов и используется';

  @override
  String get routingProviderSummaryInline => 'Правила сервиса активны';

  @override
  String get routingProviderSummaryPending => 'Загрузится при подключении VPN';

  @override
  String get routingProviderSummaryLkg => 'Работает сохранённый список';

  @override
  String get routingProviderSummaryFailed => 'Загрузится при подключении VPN';

  @override
  String get routingProviderSummaryDisabled => 'Список этого сервиса выключен';

  @override
  String get routingProviderRemoveTooltip => 'Удалить список';

  @override
  String get routingSectionGeoBases => 'Готовые списки · GitHub';

  @override
  String get routingGeoNeedVpnNote => 'Подключите VPN, чтобы скачать базу';

  @override
  String routingGeoSummaryReady(int ready, int total) {
    return 'Скачано с GitHub: $ready из $total';
  }

  @override
  String get routingGeoSummaryNeedDownload =>
      'Загрузятся сами после подключения VPN';

  @override
  String get routingGeoSummaryFailed => 'Подключите VPN, чтобы загрузить базы';

  @override
  String get routingGeoStatusReady => 'Скачано';

  @override
  String get routingGeoStatusLkg => 'Из кэша';

  @override
  String get routingRegionSelectHint =>
      'Выберите страну, чтобы банки и местные сайты шли напрямую';

  @override
  String get routingPackRknTitle => 'Недоступные напрямую ресурсы — через VPN';

  @override
  String get routingPackRknDesc =>
      'GitHub · RunetFreedom (реестр заблокированных сайтов)';

  @override
  String get routingSectionBaseProtection => 'Базовая защита и сеть';

  @override
  String get routingSectionCustomLists => 'Свои списки (.srs)';

  @override
  String get routingCustomAddBtn => 'Добавить ссылку на .srs';

  @override
  String get routingCustomSheetTitle => 'Свой список правил (.srs)';

  @override
  String get routingCustomSheetHint =>
      'Вставьте HTTPS-ссылку на файл .srs — например, из GitHub или от провайдера.';

  @override
  String get routingCustomUrlLabel => 'Ссылка https://.../*.srs';

  @override
  String get routingCustomNameLabel => 'Название (необязательно)';

  @override
  String get routingCustomNameHint => 'Например: Игры или Новости';

  @override
  String get routingCustomActionLabel => 'Что делать с адресами из списка?';

  @override
  String get routingCustomActionHint =>
      'Файл .srs содержит только адреса — выберите, как открывать эти сайты:';

  @override
  String get routingCustomActionProxyDesc =>
      'Для заблокированных сайтов, соцсетей и сервисов';

  @override
  String get routingCustomActionDirectDesc =>
      'Для банков, российских сайтов и локальных сервисов';

  @override
  String get routingCustomActionBlockDesc =>
      'Для списков рекламы, баннеров и трекеров';

  @override
  String get routingCustomStatusPending => 'Загрузится при VPN';

  @override
  String get routingCustomSubmitBtn => 'Скачать и добавить';

  @override
  String get routingCustomPasteBtn => 'Вставить и добавить';

  @override
  String get routingCustomErrEmpty => 'Введите HTTPS-ссылку на файл .srs';

  @override
  String get routingCustomErrHttps =>
      'Разрешены только безопасные ссылки https://';

  @override
  String get routingCustomErrDuplicate => 'Эта ссылка уже добавлена';

  @override
  String get routingCustomErrLimit => 'Достигнут лимит своих списков';

  @override
  String routingCustomSizeKb(int kb) {
    return '$kb КБ';
  }

  @override
  String get routingCustomRefreshTooltip => 'Обновить файл';

  @override
  String get routingCustomDeleteTooltip => 'Удалить список';

  @override
  String get routingRuleAlreadyViaVpn => 'Сейчас и так через VPN';

  @override
  String get routingRuleAlreadyDirect => 'Сейчас и так напрямую';

  @override
  String get routingAppsConfiguredSection => 'Настроенные';

  @override
  String get routingAppsCatalogSection => 'Все приложения';

  @override
  String get routingAppsSystemSection => 'Системные компоненты';

  @override
  String get routingAppsSystemEmpty =>
      'Скрытых системных компонентов с доступом в сеть нет';

  @override
  String get routingAppActionDefaultHint => 'Работает по выбранному режиму';

  @override
  String get routingAppActionDirectHint => 'Всегда напрямую, без VPN';

  @override
  String get routingAppActionProxyHint => 'Всегда через VPN (даже местное)';

  @override
  String get routingAppActionBlockHint => 'Запретить доступ в интернет';

  @override
  String get routingAppActionServerHint =>
      'Всегда через выбранный сервер, отдельно от основного VPN';

  @override
  String get routingRuleUnavailableExit => 'Сервер недоступен';

  @override
  String get desktopAppsHintExcept =>
      'Выберите программу — её службы и все процессы из её папки пойдут по этому правилу.';

  @override
  String get desktopAppsHintOnly =>
      'Отметьте программы, которые пойдут через VPN. Остальные работают напрямую.';

  @override
  String get desktopAppsSearchHint => 'Поиск программы…';

  @override
  String get desktopAppsShowRunning => 'Запущенные';

  @override
  String get desktopAppsLoading => 'Ищем программы…';

  @override
  String get desktopAppsEmpty => 'Ничего не найдено';

  @override
  String get desktopAppsEmptyRunning =>
      'Сейчас нет запущенных программ с доступом в сеть';

  @override
  String get desktopAppsCatalogSection => 'Программы';

  @override
  String get desktopAppsRunningSection => 'Запущенные сейчас';

  @override
  String desktopAppsProcessCount(int count) {
    return 'Процессов: $count';
  }

  @override
  String desktopAppsMoreProcesses(int count) {
    return '+ ещё $count';
  }

  @override
  String get desktopAppsRuleCovers => 'В правило войдёт';

  @override
  String get desktopAppsIncludeFolder => 'Все процессы из папки программы';

  @override
  String get desktopAppsIncludeFolderHint =>
      'Службы, обновления и игры из папки программы';

  @override
  String get desktopAppsRunningSubtitle => 'Запущено сейчас';

  @override
  String get steamDirectPresetTitle => 'Steam и игры напрямую';

  @override
  String get steamDirectPresetSubtitleApplyGames =>
      'Клиент, скачивание обновлений и игры из папок Steam пойдут без VPN.';

  @override
  String get steamDirectPresetSubtitleApplyClientOnly =>
      'Клиент и службы Steam пойдут без VPN. Папку игр определить не удалось — её можно добавить в правиле Steam ниже.';

  @override
  String get steamDirectPresetSubtitleActiveGames =>
      'Клиент, обновления и игры из папок Steam идут мимо VPN.';

  @override
  String get steamDirectPresetSubtitleActiveClientOnly =>
      'Клиент Steam идёт мимо VPN. Папки игр в правило не входят.';

  @override
  String get routingSitesCatalogSection => 'Популярные сайты';

  @override
  String get routingSitesCustomSection => 'Новый сайт';

  @override
  String routingSitesCatalogFooter(int count) {
    return 'В поиске ещё $count+ сайтов — введите название, домен или с опечаткой';
  }

  @override
  String routingSiteGroupSub(String domain, int count) {
    return '$domain · $count адр.';
  }

  @override
  String get routingSiteActionDefaultHint =>
      'По выбранному режиму (убрать правило)';

  @override
  String get routingSiteNoCatalogMatch =>
      'В каталоге не найдено — введите домен целиком (например, site.ru)';

  @override
  String get realDelaySuccess => 'Соединение работает';

  @override
  String get telemetryDetailsShow => 'Все параметры';

  @override
  String get telemetryDetailsHide => 'Свернуть';

  @override
  String get diagnosticsReportShow => 'Показать текст отчёта';

  @override
  String get diagnosticsReportHide => 'Скрыть текст отчёта';

  @override
  String diagnosticsLogShowAll(int count) {
    return 'Показать все ($count)';
  }

  @override
  String get diagnosticsLogCollapse => 'Свернуть журнал';

  @override
  String get diagnosticsLevelInfo => 'Инфо';

  @override
  String get diagnosticsLevelWarn => 'Предупреждение';

  @override
  String get diagnosticsLevelError => 'Ошибка';

  @override
  String get diagnosticsLevelFatal => 'Критично';

  @override
  String get diagnosticsSourceStartup => 'Запуск';

  @override
  String get diagnosticsSourceCore => 'Ядро';

  @override
  String get diagnosticsSourceTunnel => 'Туннель';

  @override
  String get diagnosticsSourceFailover => 'Резервные каналы';

  @override
  String get diagnosticsSourceFlutter => 'Интерфейс';

  @override
  String get diagnosticsSourcePlatform => 'Платформа';

  @override
  String get diagnosticsSourceZone => 'Ошибки приложения';

  @override
  String get diagnosticsSourceStrictIsolation => 'Полная защита';

  @override
  String get diagnosticsSourceAutoConnect => 'Автоподключение';

  @override
  String get diagnosticsEventInitFailed => 'Компонент не запустился';

  @override
  String get diagnosticsEventBootstrapFailed => 'Приложение не запустилось';

  @override
  String get diagnosticsEventTunnelConnected => 'Туннель подключён';

  @override
  String get diagnosticsEventTunnelDisconnected => 'Туннель отключён';

  @override
  String get diagnosticsEventTunnelError => 'Ошибка туннеля';

  @override
  String get diagnosticsEventTunnel => 'Событие туннеля';

  @override
  String get diagnosticsEventChannelsExhausted => 'Все каналы недоступны';

  @override
  String get diagnosticsEventChannelSwitched =>
      'Переключение на резервный канал';

  @override
  String get diagnosticsEventExitPinned => 'Выходной адрес закреплён';

  @override
  String get diagnosticsEventExitConfirmed => 'Выходной адрес подтверждён';

  @override
  String get diagnosticsEventExitChanged => 'Выходной адрес изменился';

  @override
  String get diagnosticsEventAutoConnectStarted => 'Автоподключение запущено';

  @override
  String get diagnosticsEventAutoConnectSkipped => 'Автоподключение пропущено';

  @override
  String get diagnosticsEventCoreEvent => 'Событие ядра';

  @override
  String get diagnosticsEventCoreWarning => 'Предупреждение ядра';

  @override
  String get diagnosticsEventCoreError => 'Ошибка ядра';

  @override
  String get diagnosticsEventCoreFatal => 'Критическая ошибка ядра';

  @override
  String get diagnosticsEventFrameworkError => 'Сбой интерфейса';

  @override
  String get diagnosticsEventPlatformError => 'Сбой платформы';

  @override
  String get diagnosticsEventUnhandledError => 'Необработанная ошибка';

  @override
  String get aboutTechnicalTitle => 'Технические сведения';

  @override
  String get aboutTechnicalSubtitle => 'Ядро и поддерживаемые протоколы';

  @override
  String get insecureTlsBannerTitle => 'Проверка TLS-сертификата ослаблена';

  @override
  String get insecureTlsBannerSubtitle =>
      'Для выбранного сервера отключена проверка сертификата. Трафик может быть перехвачен.';

  @override
  String get serverInsecureTlsTooltip => 'Проверка TLS-сертификата отключена';

  @override
  String get sensitiveContentUnavailable =>
      'Защита экрана недоступна. Содержимое скрыто, чтобы сохранить приватность.';

  @override
  String get sensitiveContentRetry => 'Повторить';

  @override
  String get sensitiveContentCopyFailed =>
      'Не удалось безопасно скопировать — содержимое не попало в буфер.';

  @override
  String get statusRestricted => 'Ограничение';

  @override
  String get homeErrorMore => 'Ещё';

  @override
  String get homeErrorSheetTitle => 'Что можно сделать';

  @override
  String get homeErrorActionFixTitle => 'Починить автоматически';

  @override
  String get homeErrorActionFixSubtitle =>
      'Сам проверит сеть, другой протокол и DNS';

  @override
  String get homeErrorActionRetryTitle => 'Повторить попытку';

  @override
  String get homeErrorActionRetrySubtitle =>
      'Подключиться к тому же серверу ещё раз';

  @override
  String get homeErrorActionCheckServersTitle => 'Проверить все серверы';

  @override
  String get homeErrorActionCheckServersSubtitle =>
      'Подсветит живые серверы зелёной точкой';

  @override
  String get homeErrorActionDismissTitle => 'Понятно, закрыть';

  @override
  String get homeErrorActionDismissSubtitle => 'Скрыть это сообщение';

  @override
  String get homeErrorActionUnlockKillSwitch => 'Открыть сеть';

  @override
  String get subStillLoading =>
      'Приложение ещё загружает данные. Попробуйте снова через секунду.';

  @override
  String get settingsCheckServersOnRefreshTitle => 'Проверка серверов';

  @override
  String get settingsCheckServersOnRefreshSubtitle =>
      'Показывать рабочие после обновления';

  @override
  String get homeTourStepServer =>
      'Нажмите на любой сервер, чтобы включить VPN. Повторное нажатие выключит его.';

  @override
  String get homeTourStepProtocol =>
      'Здесь можно вручную выбрать другой протокол, если у сервера их несколько.';

  @override
  String get homeTourStepRefreshTouch =>
      'Потяните список вниз — обновим подписку и сразу проверим, какие серверы работают.';

  @override
  String get homeTourStepRefreshDesktop =>
      'Нажмите F5 (или Ctrl+R) — обновим список и сразу проверим, какие серверы работают.';

  @override
  String get homeTourNext => 'Далее';

  @override
  String get homeTourDone => 'Понятно';

  @override
  String homeTourStepCounter(int current, int total) {
    return '$current из $total';
  }

  @override
  String get actionClose => 'Закрыть';

  @override
  String get actionDone => 'Готово';

  @override
  String get subShareAction => 'Поделиться';

  @override
  String get subShareSheetTitle => 'Поделиться подписками';

  @override
  String get subShareSheetHint =>
      'Отметьте нужных провайдеров и выберите способ.';

  @override
  String get subShareSelectAll => 'Все';

  @override
  String get subShareClearSelection => 'Снять';

  @override
  String get subSharePickAtLeastOne => 'Выберите хотя бы одного провайдера.';

  @override
  String get subShareDeviceTv => 'Телевизор';

  @override
  String get subShareDeviceDesktop => 'Компьютер';

  @override
  String get subShareDeviceTablet => 'Планшет';

  @override
  String get subShareDevicePhone => 'Телефон';

  @override
  String get subShareSendTitleDesktop => 'Отправить на компьютер';

  @override
  String get subShareSendTitleTablet => 'Отправить на планшет';

  @override
  String get subShareSendTitlePhone => 'Отправить на телефон';

  @override
  String get subShareManualLink => 'Вставить ссылку вручную';

  @override
  String get subShareBackToList => 'Выбрать из списка';

  @override
  String subShareFromDevice(String device) {
    return 'От «$device»';
  }

  @override
  String subShareConnectedTo(String device) {
    return 'Подключено: $device';
  }

  @override
  String subShareFreeSlots(int count) {
    return 'Свободно мест: $count';
  }

  @override
  String get subShareLimitHint =>
      'Часть подписок не поместится (лимит 9 провайдеров).';

  @override
  String get subShareWillUpdateBadge => 'Обновится';

  @override
  String get subShareNewKeyBadge => 'Отдельный ключ';

  @override
  String get subShareSharedLinkBadge => 'Общая ссылка';

  @override
  String subShareNearbyFound(String device) {
    return 'Рядом: $device';
  }

  @override
  String get subShareNearbySendAction => 'Нажмите, чтобы отправить подписки';

  @override
  String get subShareNearbyReceiveAction => 'Нажмите, чтобы принять подписки';

  @override
  String get subShareScanReceiverButton => 'Сканировать QR устройства';

  @override
  String get subShareShowQrButton => 'Показать QR раздачи';

  @override
  String get subShareNotReceiverQr =>
      'Это не QR для приёма. Откройте «Принять с телефона» на другом устройстве.';

  @override
  String get subSharePullTitle => 'Раздача подписок';

  @override
  String subSharePullCount(int count) {
    return 'Выбрано: $count';
  }

  @override
  String get subSharePullHint => 'Отсканируйте код другим устройством.';

  @override
  String get subShareVisibleNearby => 'Также видно рядом в домашней Wi-Fi';

  @override
  String get subShareWindowsFirewallHint =>
      'Если не подключается — разрешите Fetu в брандмауэре Windows.';

  @override
  String get subShareSwitchToReceive => 'Нет камеры? Показать QR';

  @override
  String get subShareSwitchToScan => 'У меня есть камера — сканировать';

  @override
  String get subSharePickOnSenderHint =>
      'Выберите провайдеров на втором устройстве и нажмите «Отправить».';

  @override
  String get subShareSendingTitle => 'Отправляем подписки…';

  @override
  String get subShareReceivingTitle => 'Получаем подписки…';

  @override
  String get subShareDoneTitle => 'Готово';

  @override
  String get subShareStatusWaiting => 'Ждёт';

  @override
  String get subShareStatusLoading => 'Загрузка…';

  @override
  String get subShareStatusAdded => 'Добавлено';

  @override
  String get subShareStatusUpdated => 'Обновлено';

  @override
  String get subShareStatusLimit => 'Нет места';

  @override
  String get subShareStatusFailed => 'Ошибка';

  @override
  String get subShareSasTitle => 'Сверьте код';

  @override
  String get subShareSasHintSender =>
      'Если эти же 4 цифры на втором экране — подтвердите.';

  @override
  String subShareSasHintReceiver(String device) {
    return 'Устройство «$device» хочет подключиться. Сверьте код.';
  }

  @override
  String get subShareSasConfirm => 'Код совпадает';

  @override
  String get subShareSasApprove => 'Разрешить';

  @override
  String get subShareSasDeclined =>
      'Подключение отклонено на втором устройстве.';

  @override
  String get subShareDiagOffline =>
      'Нет Wi-Fi или кабеля. Подключитесь к домашней сети.';

  @override
  String get subShareDiagCellular =>
      'Телефон на мобильной сети. Включите Wi-Fi для отправки.';

  @override
  String get subShareDiagIsolated =>
      'Сеть блокирует связь между устройствами. Проверьте один Wi-Fi, брандмауэр или отправьте файлом .fetu.';

  @override
  String get subBundleExportTitle => 'Файл-пакет .fetu';

  @override
  String subBundleExportHint(int count) {
    return 'Зашифруем $count подп. Передайте файл и код отдельно.';
  }

  @override
  String get subBundleCodeLabel => 'Код защиты';

  @override
  String get subBundleRegenerateCode => 'Новый код';

  @override
  String get subBundleCodeCopied => 'Код скопирован';

  @override
  String get subBundleCodeTip => 'Без этого кода файл открыть нельзя.';

  @override
  String get subBundleCodeTooShort => 'Минимум 8 символов.';

  @override
  String get subBundleSaveButton => 'Сохранить файлом .fetu';

  @override
  String get subBundleSaved => 'Файл .fetu готов';

  @override
  String get subBundleCreateFailed => 'Не удалось создать файл .fetu.';

  @override
  String get subBundleUnlockTitle => 'Защищённый файл .fetu';

  @override
  String get subBundleUnlockHint =>
      'Введите код защиты, чтобы открыть подписки.';

  @override
  String get subBundleUnlockButton => 'Открыть';

  @override
  String get subBundleWrongCode => 'Неверный код или файл повреждён.';

  @override
  String subMultiFoundTitle(int count) {
    return 'Найдено подписок: $count';
  }

  @override
  String subMultiImportButton(int count) {
    return 'Добавить ($count)';
  }

  @override
  String get subErrorLimitReached =>
      'Достигнут лимит (9 провайдеров). Удалите лишнего.';

  @override
  String get subShareDiagVpn =>
      'Включён VPN — он может мешать обмену по Wi-Fi. Выключите его на минуту или сохраните файлом .fetu.';

  @override
  String get subShareInterrupted =>
      'Связь прервалась. Попробуйте ещё раз или передайте файлом .fetu.';

  @override
  String get subShareSasTimeout =>
      'Время проверки истекло или связь прервалась.';

  @override
  String get subShareStatusCancelled => 'Отменено';

  @override
  String get subShareExpiredBadge => 'Истекла';

  @override
  String get subShareSendToDeviceButton => 'Отправить';

  @override
  String get subShareRetry => 'Повторить';

  @override
  String get subShareReceiveMore => 'Принять ещё';

  @override
  String get subShareConfirmBatchTitle => 'Добавить подписки?';

  @override
  String subShareConfirmBatchBody(String device, int count) {
    return 'От «$device» получено подписок: $count.';
  }

  @override
  String subShareConfirmPublicHost(String address) {
    return 'Адрес вне домашней сети: $address. Всё равно подключиться?';
  }

  @override
  String get subShareLookalikeShort => 'Подозрительный домен';

  @override
  String get subBundleSavedUnconfirmed =>
      'Передано системе. Отправьте код отдельно.';

  @override
  String subBundleCodeReminder(String code) {
    return 'Код файла: $code';
  }

  @override
  String get subBundleCustomPassHint =>
      'Можно оставить этот код или ввести свой пароль (8+ символов).';

  @override
  String get subBundleShowCode => 'Показать код';

  @override
  String get subBundleHideCode => 'Скрыть код';

  @override
  String get subBundleFileTooLarge => 'Файл слишком большой (лимит 256 КБ).';

  @override
  String subMultiImportSummary(int added, int failed) {
    return 'Добавлено: $added, ошибок: $failed';
  }

  @override
  String get subBundleUseCustomMode => 'Свой пароль (учитывать регистр)';

  @override
  String get templateGroupSemantics => 'Шаблон защиты';

  @override
  String get templateSmartShort => 'Местные напрямую';

  @override
  String get templateMaxShort => 'Максимум';

  @override
  String get templateListShort => 'Мой список';

  @override
  String get templateSmartTitle => 'Местные напрямую';

  @override
  String get templateSmartDescActive =>
      'Банки и местные сайты напрямую, остальное через VPN.';

  @override
  String get templateSmartDescPending =>
      'Включится при подключении: банки и местные сайты напрямую, остальное через VPN.';

  @override
  String get templateMaxTitle => 'Полная защита';

  @override
  String get templateMaxDescActive =>
      'Весь интернет идёт только через VPN, без исключений и утечек.';

  @override
  String get templateMaxDescPending =>
      'Включится при подключении: весь интернет только через VPN, без исключений.';

  @override
  String get templateListTitle => 'Мой список';

  @override
  String get templateListDescActive =>
      'Через VPN идут только выбранные вами сайты и приложения.';

  @override
  String get templateListDescPending =>
      'Включится при подключении: через VPN пойдут только выбранные сайты и приложения.';

  @override
  String get templateListEmptyHint =>
      'Список пока пуст — добавьте сайты или приложения в настройках маршрутизации, иначе через VPN ничего не пойдёт.';

  @override
  String get templatePartialHint =>
      'Часть настроек не удалось изменить. Проверьте защиту и маршрутизацию.';

  @override
  String get statusPaused => 'На паузе';

  @override
  String get templateSmartNoticeActive => 'Банки и местные мимо VPN';

  @override
  String get templateSmartNoticePending => 'Местные пойдут напрямую';

  @override
  String get templateMaxNoticeActive => 'Весь трафик через VPN';

  @override
  String get templateMaxNoticePending => 'Всё пойдёт через VPN';

  @override
  String get templateListNoticeActive => 'Через VPN только список';

  @override
  String get templateListNoticePending => 'Пойдёт только ваш список';

  @override
  String get pauseActionContinue => 'Продолжить';

  @override
  String get pauseActionOpenNetwork => 'Открыть сеть';

  @override
  String get pauseActionDismiss => 'Скрыть';

  @override
  String get pauseActionReconnect => 'Подключить';

  @override
  String get pauseMismatchActive => 'Адрес сменился — интернет на паузе.';

  @override
  String get pauseMismatchDisconnected => 'Адрес сменился — подтвердите новый.';

  @override
  String get protectionShieldKillSwitchMaxHint => 'Включено режимом «Максимум»';

  @override
  String get protectionPrivacyDetailsTitle => 'Детали проверки';

  @override
  String protectionShieldModeSubtitle(String mode) {
    return 'Режим: $mode';
  }

  @override
  String get protectionSummaryCustom => 'Защита усилена';

  @override
  String get subActionRefreshHint => 'Загрузить свежий список серверов';

  @override
  String get serverHealthCheckHint => 'Показать, какие серверы отвечают';

  @override
  String get subShareActionHint => 'Передать подписку на другое устройство';

  @override
  String get subTooltipCabinetHint => 'Оплата, трафик и устройства';

  @override
  String get subActionRemoveHint => 'Убрать провайдера с устройства';

  @override
  String get settingsUpdateActionCheck => 'Проверить';

  @override
  String get settingsUpdateActionRetry => 'Повторить';

  @override
  String get settingsUpdateDownloadShort => 'Скачать';

  @override
  String get settingsUpdateTapToDownload => 'Нажмите, чтобы скачать';

  @override
  String updateBannerTitle(String version) {
    return 'Вышла версия $version';
  }

  @override
  String get updateBannerSubtitle => 'Доступно обновление приложения';

  @override
  String get updateBannerSubtitleVerified =>
      'Подпись проверена · можно обновиться';

  @override
  String get updateBannerAction => 'Обновить';

  @override
  String get updateBannerDismiss => 'Скрыть уведомление об обновлении';

  @override
  String get updateSheetTitle => 'Доступно обновление';

  @override
  String get updateSheetBody =>
      'Откроется официальная страница релиза — настройки и подписки сохранятся.';

  @override
  String get updateSheetVerifiedBadge => 'Подпись метаданных проверена';

  @override
  String get updateSheetFallbackNote =>
      'Скачайте файл для вашего устройства со страницы релиза GitHub.';

  @override
  String get updateSheetLater => 'Позже';

  @override
  String get settingsSignatureCopyTooltip => 'Скопировать отпечаток';

  @override
  String get settingsSignatureCopied => 'Отпечаток скопирован';

  @override
  String get cabinetSettingsTitle => 'Настройки устройства';

  @override
  String get cabinetSettingsManagedNote =>
      'Списки и настройки DNS-защиты этого ключа задаёт администратор.';

  @override
  String get cabinetSettingsUnavailableNote =>
      'Сервер пока не загрузил каталог списков — управление фильтрами недоступно.';

  @override
  String get cabinetSettingsProtectionSection => 'Защита DNS и реклама';

  @override
  String get cabinetSettingsListsTitle => 'Списки фильтрации';

  @override
  String get cabinetSettingsAllowTitle => 'Не блокировать (исключения)';

  @override
  String get cabinetSettingsBlockTitle => 'Блокировать дополнительно';

  @override
  String get cabinetSettingsSaved =>
      'Сохранено. Изменения применятся за несколько секунд без переподключения VPN.';

  @override
  String get cabinetSettingsTrafficTitle => 'Режим маршрута';

  @override
  String get cabinetSettingsTrafficSmart => 'Умный';

  @override
  String get cabinetSettingsTrafficFull => 'Полный';

  @override
  String get cabinetSettingsStrictDnsTitle => 'Строгий DNS';

  @override
  String get cabinetSettingsStrictDnsHint => 'Весь DNS идёт только через VPN';

  @override
  String get cabinetSettingsDomainHint => 'example.com';

  @override
  String get cabinetSettingsAddDomain => 'Добавить домен';

  @override
  String get cabinetSettingsDomainInvalid =>
      'Введите имя домена, например example.com';

  @override
  String get cabinetSettingsDomainLimit =>
      'Достигнут предел числа доменов-исключений';

  @override
  String get cabinetErrManaged =>
      'Настройки защиты этого ключа задаёт администратор.';

  @override
  String get cabinetErrListNotAllowed =>
      'Этот список недоступен по правилам провайдера.';

  @override
  String get cabinetDeviceSettings => 'Настройки устройства';
}
