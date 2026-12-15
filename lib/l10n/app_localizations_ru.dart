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
      'Защищённое хранилище недоступно. Повторите загрузку.';

  @override
  String get homeRetry => 'Повторить';

  @override
  String get homeUseForSession => 'Добавить на этот сеанс';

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
  String get protocolTcpHint => 'Надёжный канал: лучше обходит блокировки';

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
  String get homeMoreLinks => 'Другие ссылки';

  @override
  String get homeLinkFailed => 'Не удалось открыть ссылку';

  @override
  String get homeDownload => 'Загрузка';

  @override
  String get serverCountryGermany => 'Германия';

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
  String get modeSelectionTitle => 'Выберите режим';

  @override
  String get modeSelectionSubtitle =>
      'Как вам удобнее пользоваться приложением?';

  @override
  String get modeSimpleTitle => 'Простой режим';

  @override
  String get modeSimpleDescription =>
      'Умный доступ, максимальная скрытность и двойная защита маршрута включаются автоматически. Сетевые термины переведены на человеческий язык.';

  @override
  String get modeAdvancedTitle => 'Расширенный режим';

  @override
  String get modeAdvancedDescription =>
      'Полная телеметрия: протоколы, Real-Delay 204, статусы .srs-правил и developer_meta провайдера.';

  @override
  String get modeSelectionHint =>
      'Режим можно изменить в настройках в любой момент.';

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
  String get settingsModeLabel => 'Режим';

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
  String get settingsSectionAdvanced => 'Для профи';

  @override
  String get settingsDiagnosticsTitle => 'Диагностика';

  @override
  String get settingsDiagnosticsSubtitle => 'Проверка сети, статус и отчёт';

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
  String get settingsGroupProtectionHint => 'Kill Switch, изоляция, IPv6';

  @override
  String get settingsGroupRouting => 'Маршруты';

  @override
  String get settingsGroupSystem => 'Система';

  @override
  String get settingsGroupSystemHint => 'Уведомления, плитка, энергосбережение';

  @override
  String get settingsGroupSystemDesktopHint => 'Автозапуск при входе';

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
  String get uiModeSimpleLabel => 'простой';

  @override
  String get uiModeAdvancedLabel => 'расширенный';

  @override
  String get failoverTitle => 'Переключение протокола';

  @override
  String get failoverReasonTimeoutSimple =>
      'Канал не отвечает — включили запасной';

  @override
  String failoverReasonTimeoutAdvanced(String protocol) {
    return 'Таймаут подключения $protocol';
  }

  @override
  String get failoverReasonPacketLossSimple =>
      'Связь стала нестабильной — включили запасной канал';

  @override
  String failoverReasonPacketLossAdvanced(String protocol) {
    return 'Потеря пакетов на $protocol';
  }

  @override
  String get failoverReasonBlockedSimple =>
      'Канал заблокирован — включили скрытый';

  @override
  String failoverReasonBlockedAdvanced(String protocol) {
    return '$protocol заблокирован';
  }

  @override
  String get failoverReasonHandshakeSimple =>
      'Канал не установился — пробуем другой';

  @override
  String failoverReasonHandshakeAdvanced(String protocol) {
    return 'Ошибка handshake $protocol';
  }

  @override
  String get failoverReasonManual => 'Ручное переключение';

  @override
  String get failoverReasonNetworkChangeSimple =>
      'Сеть сменилась — адаптировали канал под нового оператора';

  @override
  String failoverReasonNetworkChangeAdvanced(String protocol) {
    return 'Смена сети: переход на $protocol';
  }

  @override
  String failoverSwitchedTo(String protocol) {
    return 'Переключение на $protocol…';
  }

  @override
  String get connectionErrorNodeMissing => 'Не выбран сервер для подключения';

  @override
  String get connectionErrorConnectFailed => 'Не удалось подключиться';

  @override
  String get connectionErrorSwitchFailed =>
      'Не удалось переключить сервер или канал. Туннель остался прежним.';

  @override
  String get connectionErrorCoreUnavailable =>
      'В этой сборке отсутствует сетевое ядро';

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
      'Выбранное вручную ядро не поддерживает текущие правила маршрутизации. Выберите другое ядро в Настройках или упростите правила';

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
  String get connectionErrorDisconnectFailed => 'Не удалось отключиться';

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
  String get ruleActionProxy => 'Через VPN';

  @override
  String get ruleActionDirect => 'Напрямую';

  @override
  String get ruleActionBlock => 'Блокировать';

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
      'RU-ресурсы идут напрямую, в обход туннеля';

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
      'Откройте «Сканировать QR-код» в Fetu на телефоне и наведите камеру на экран.';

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
  String get diagnosticsTitle => 'Диагностика';

  @override
  String get realDelayTitle => 'Real-Delay (HTTP 204)';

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
  String get telemetryState => 'Состояние';

  @override
  String get telemetryProtocol => 'Протокол';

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
  String get reportRefresh => 'Обновить';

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
  String reportLineApp(String version, String mode) {
    return 'Приложение: Fetu $version (режим: $mode)';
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
      'Строгая изоляция включена: весь трафик идёт через VPN независимо от режима.';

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
  String get routingEmptyExceptions => 'Пока пусто. Добавьте сайт выше.';

  @override
  String get networkRoamingTitle => 'Сети и роуминг';

  @override
  String get networkRoamingSubtitle => 'Смена Wi-Fi и мобильной сети';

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
      'При загрузке и обновлении, в том числе автоматически, Fetu отправляет провайдеру ссылку подписки, случайный идентификатор установки и сведения об операционной системе. Это нужно, чтобы получить подписку и учесть устройство.';

  @override
  String get subscriptionDisclosureConfirm => 'Разрешить';

  @override
  String get vpnDisclosureTitle => 'Как работает VPN';

  @override
  String get vpnDisclosureBody =>
      'Fetu использует VPN Android, чтобы направлять интернет-трафик через выбранный сервер. Провайдер видит IP-адрес подключения и обрабатывает трафик. Fetu не отправляет разработчику историю посещений и содержимое трафика.';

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
  String get modeSimpleHint => 'Всё включается само, без сложных терминов';

  @override
  String get modeAdvancedHint => 'Протоколы, задержка и подробная статистика';

  @override
  String get settingsSplitTitle => 'Маршрутизация';

  @override
  String get modeSimpleShort => 'Простой';

  @override
  String get modeAdvancedShort => 'Расширенный';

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
  String get settingsSubAutoUpdateSubtitle => 'Список серверов обновляется сам';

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
      'Kill Switch заблокировал выход в сеть для защиты от утечки IP';

  @override
  String get connectionErrorKillSwitchUnavailable =>
      'Fetu не смог подтвердить блокировку трафика. Переподключитесь или проверьте системные настройки VPN.';

  @override
  String get connectionErrorChannelsExhausted =>
      'Все каналы сервера перестали отвечать. Переподключитесь или выберите другой сервер.';

  @override
  String get killSwitchBannerTitle => 'Сеть заблокирована Kill Switch';

  @override
  String get killSwitchBannerSubtitle =>
      'Интернет отключён после сбоя VPN, чтобы не утёк реальный IP. Переподключитесь или отключите защиту.';

  @override
  String get killSwitchBannerUnlockAction => 'Отключиться и открыть сеть';

  @override
  String get settingsKillSwitchTitle => 'Kill Switch';

  @override
  String get settingsKillSwitchSubtitleSimple =>
      'Перекроет интернет, если VPN внезапно упадёт';

  @override
  String get settingsKillSwitchSubtitleAdvanced =>
      'Блокирует трафик вне туннеля при сбое ядра или обрыве';

  @override
  String get settingsKillSwitchNeedsService =>
      'Нужна системная служба (переустановите Fetu «Для всех пользователей»)';

  @override
  String get settingsKillSwitchServiceUnavailable =>
      'Системная служба VPN не отвечает — перезапустите её в службах Windows';

  @override
  String get settingsKillSwitchUnsupportedPlatform =>
      'Не поддерживается на этой системе';

  @override
  String get settingsKillSwitchForcedHint =>
      'Включено автоматически строгой изоляцией';

  @override
  String get settingsKillSwitchToggleTitle => 'Блокировка сети без VPN';

  @override
  String get settingsKillSwitchToggleHintSimple =>
      'При сбое VPN Fetu блокирует интернет, пока работает служба VPN.';

  @override
  String get settingsKillSwitchToggleHintAdvanced =>
      'При сбое ядра Fetu удерживает блокировку, пока работает служба VPN. Защита между перезапусками зависит от настроек системы.';

  @override
  String get settingsKillSwitchChangePending => 'Применяем настройку…';

  @override
  String get settingsKillSwitchChangeFailed =>
      'Не удалось изменить блокировку. Попробуйте ещё раз.';

  @override
  String get settingsKillSwitchSystemTitle => 'Системная блокировка Android';

  @override
  String get settingsKillSwitchSystemShortLocked => 'Вкл';

  @override
  String get settingsKillSwitchSystemShortPartial => 'Частично';

  @override
  String get settingsKillSwitchSystemShortOff => 'Выкл';

  @override
  String get settingsKillSwitchSystemHintLocked =>
      'Включена: Android не выпускает трафик без VPN, даже если приложение закрыто. Fetu сам восстановит туннель, когда сможет.';

  @override
  String get settingsKillSwitchSystemHintAlwaysOn =>
      'Частично: система перезапустит Fetu, но без «Блокировки подключений без VPN» трафик при сбое может пойти мимо туннеля. Включите её в настройках Android.';

  @override
  String get settingsKillSwitchSystemHintOff =>
      'Выключена: защита работает, только пока приложение запущено. Включите «Постоянный VPN» и «Блокировку подключений без VPN» в настройках Android.';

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
  String get settingsDnsSubtitle => 'Защита от слежки и рекламы';

  @override
  String get dnsSheetTitle => 'DNS-серверы и защита';

  @override
  String get dnsSheetSubtitle =>
      'Зашифрованный DoH-туннель с автоматическим резервным сервером';

  @override
  String get dnsActiveCardLabel => 'Сейчас работает';

  @override
  String dnsFallbackSummary(String name) {
    return 'Резерв: $name';
  }

  @override
  String get dnsSourceSubscription => 'Источник: активная подписка';

  @override
  String get dnsSourceUser => 'Источник: ваш выбор';

  @override
  String get dnsSourceCustom => 'Источник: ваш адрес';

  @override
  String dnsSubscriptionPresentOverridden(String name) {
    return 'Подписка передала свой DNS ($name), но сейчас принудительно действует ваш выбор.';
  }

  @override
  String dnsSubscriptionPresentActive(String name) {
    return 'Работает DNS от активной подписки ($name). При желании переключите режим выше на «Мой выбор».';
  }

  @override
  String get dnsConflictTitle => 'Приоритет с DNS из подписок';

  @override
  String get dnsConflictAlwaysUser => 'Всегда мой DNS';

  @override
  String get dnsConflictAlwaysUserHint =>
      'Перекрывает DNS любой подписки, чтобы провайдер не подменил ваш выбор незаметно';

  @override
  String get dnsConflictSubscriptionFirst => 'От подписки (если есть)';

  @override
  String get dnsConflictSubscriptionFirstHint =>
      'Берёт DNS подписки (для SmartDNS или локальных ресурсов сервиса), иначе работает ваш выбор';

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
  String get dnsBadgeDnssec => 'DNSSEC';

  @override
  String get dnsBadgeCensorFree => 'Без цензуры';

  @override
  String get dnsFallbackSectionTitle => 'Резервный DNS (при сбое основного)';

  @override
  String get dnsFallbackAutoOption => 'Авто (независимый провайдер)';

  @override
  String get dnsFallbackAutoHint =>
      'Подбирает запасной DoH от другого провайдера — защита от падения или блокировки основного';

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
  String get dnsVariantEcs => 'Быстрый (с ECS)';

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
      'Один из самых быстрых публичных DNS в мире без какой-либо блокировки доменов.';

  @override
  String get dnsDescAdguardUnfiltered =>
      'Шифрованный DNS от AdGuard без блокировки рекламы и фильтрации контента.';

  @override
  String get dnsDescGoogleDns =>
      'Высоконагруженный публичный резолвер Google с проверкой DNSSEC.';

  @override
  String get dnsDescQuad9Unsecured =>
      'Швейцарский некоммерческий DNS без блокировки доменов и без журналов запросов.';

  @override
  String get dnsDescControlDP0 =>
      'Чистый бесплатный резолвер от Control D (Windscribe) без фильтрации и логов.';

  @override
  String get dnsDescDns4EuUnfiltered =>
      'Официальный европейский суверенный DNS без модификации ответов.';

  @override
  String get dnsDescAdguardDefault =>
      'Блокирует рекламу, аналитику, трекеры и известные фишинговые сайты во всех приложениях.';

  @override
  String get dnsDescControlDP2 =>
      'Режет рекламу, трекеры слежки и вредоносные домены без регистрации.';

  @override
  String get dnsDescLibreDnsNoads =>
      'Независимый open-source резолвер в Европе, фильтрующий рекламу и трекеры.';

  @override
  String get dnsDescDns4EuNoads =>
      'Европейский DNS с защитой от вредоносных сайтов и блокировкой рекламы.';

  @override
  String get dnsDescRethinkDns =>
      'Приватный DNS-фильтр с открытым исходным кодом и минимальной задержкой.';

  @override
  String get dnsDescQuad9Secured =>
      'Рекомендуемый швейцарский DNS: блокирует вредоносные сайты и фишинг с DNSSEC, без логов.';

  @override
  String get dnsDescQuad9Ecs =>
      'То же самое, что Quad9 Secured, но с EDNS Client Subnet для более близких CDN-серверов.';

  @override
  String get dnsDescCloudflareSecurity =>
      '1.1.1.2: сверхбыстрый резолвер с автоматической блокировкой вирусов и фишинга.';

  @override
  String get dnsDescControlDP1 =>
      'Бесплатный DNS от Control D, отсекающий только опасные и заражённые домены.';

  @override
  String get dnsDescOpenDnsHome =>
      'Крупнейший проверенный временем DNS от Cisco с защитой от фишинга.';

  @override
  String get dnsDescCleanBrowsingSecurity =>
      'Специализированный DNS для блокировки вредоносных ресурсов, криптомайнеров и фишинга.';

  @override
  String get dnsDescDns4EuProtective =>
      'Европейский резолвер с киберзащитой на основе сертификационной базы ЕС.';

  @override
  String get dnsDescYandexSafe =>
      'Оперативный DNS для СНГ/РФ с защитой от фишинга и опасных поддельных сайтов.';

  @override
  String get dnsDescAdguardFamily =>
      'Блокирует рекламу, сайты 18+ и включает безопасный поиск (SafeSearch) для детей.';

  @override
  String get dnsDescCloudflareFamily =>
      '1.1.1.3: блокирует вредоносные ресурсы и контент для взрослых на уровне сети.';

  @override
  String get dnsDescCleanBrowsingFamily =>
      'Жёсткий семейный фильтр: закрывает сайты 18+, обходные прокси и включает SafeSearch.';

  @override
  String get dnsDescCleanBrowsingAdult =>
      'Блокирует сайты для взрослых и угрозы безопасности без лишних ограничений.';

  @override
  String get dnsDescControlDFamily =>
      'Комплексный фильтр Control D: антивирус, блокировка рекламы и контента 18+.';

  @override
  String get dnsDescOpenDnsFamily =>
      'Преднастроенный Cisco FamilyShield с фильтрацией сайтов 18+ и фишинга.';

  @override
  String get dnsDescYandexFamily =>
      'Фильтрация рекламы для взрослых, угроз и включение безопасного поиска.';

  @override
  String get dnsDescDigitaleGesellschaft =>
      'Некоммерческая швейцарская ассоциация цифровых прав: строгий No-Logs и без цензуры.';

  @override
  String get dnsDescAppliedPrivacy =>
      'Австрийский независимый DoH-резолвер без фильтрации и сбора метаданных.';

  @override
  String get dnsDescUncensoredDns =>
      'Старейший датский публичный DNS без цензуры и логирования обращений.';

  @override
  String get dnsDescDnsSb =>
      'Независимый privacy-проект: чистый DoH без журналов и вмешательства.';

  @override
  String get dnsDescLibreDnsStandard =>
      'Европейский общественный DNS с акцентом на свободу сети и приватность.';

  @override
  String get dnsDescYandexBasic =>
      'Быстрый региональный DNS без фильтрации с минимальным пингом в РФ и СНГ.';

  @override
  String get dnsDescComssOne =>
      'Региональный DNS-сервис с фильтрацией рекламы и угроз для стабильной работы сервисов.';

  @override
  String get dnsDescNextDns =>
      'Персональный облачный брандмауэр: подключите собственный ID профиля со своими чёрными списками.';

  @override
  String get dnsDescCustom =>
      'Укажите любой собственный DoH, DoT, DoQ сервер или прямой IP-адрес резолвера.';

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
  String get diagnosticsCoreLogSection => 'ЖУРНАЛ ЯДРА И СОБЫТИЙ';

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
  String get settingsIpv6Title => 'Поддержка IPv6';

  @override
  String get settingsIpv6SubtitleSimple =>
      'Выключено от утечек. Включайте, если сайт требует IPv6';

  @override
  String get settingsIpv6SubtitleAdvanced =>
      'Выкл — только IPv4 · Вкл — через защищённый IPv6-туннель';

  @override
  String get settingsIpv6LockedStrict =>
      'Отключено строгой изоляцией (защита от утечек)';

  @override
  String get settingsAutoConnectTitle => 'Автоподключение';

  @override
  String get settingsAutoConnectSubtitle => 'Включать VPN автоматически';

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
  String get appsPickerActionDefault => 'Сброс';

  @override
  String get appsPickerGooglePlayNote =>
      'Показаны приложения с выходом в сеть (совместимо с Google Play).';

  @override
  String get strictIsolationTooltip => 'Защита и приватность';

  @override
  String get settingsStrictIsolationTitle => 'Строгая изоляция';

  @override
  String get settingsStrictIsolationSubtitleSimple =>
      'Весь трафик только через VPN — без исключений и скрытых утечек';

  @override
  String get settingsStrictIsolationSubtitleAdvanced =>
      'Режим Global без исключений и IPv6, блок WebRTC/STUN и смены сервера';

  @override
  String get strictIsolationStatusActive => 'Активна';

  @override
  String get strictIsolationStatusOff => 'Выкл';

  @override
  String get strictIsolationToggleTitle => 'Строгая изоляция';

  @override
  String get strictIsolationToggleHint =>
      'Весь интернет идёт через VPN, без исключений';

  @override
  String get strictIsolationBlockLanTitle => 'Закрыть домашнюю сеть';

  @override
  String get strictIsolationBlockLanHint =>
      'Скрыть роутер, принтеры и устройства в Wi-Fi';

  @override
  String get strictIsolationPinIpTitle => 'Следить за адресом';

  @override
  String get strictIsolationPinIpHint =>
      'Остановит интернет, если выходной IP или страна сменятся';

  @override
  String get strictIsolationStatusOffTitle => 'Обычная защита';

  @override
  String get strictIsolationStatusOffHint =>
      'Работают ваши правила маршрутизации и домашняя сеть';

  @override
  String get protectionStatusKillSwitchTitle => 'Kill Switch включён';

  @override
  String get protectionStatusKillSwitchHint =>
      'Если VPN упадёт, интернет будет сразу остановлен';

  @override
  String get protectionStatusKillSwitchHoldTitle =>
      'Сеть заблокирована Kill Switch';

  @override
  String get protectionStatusKillSwitchHoldHint =>
      'Переподключитесь к серверу или отключите защиту ниже';

  @override
  String get protectionSummaryNormal => 'Обычный режим';

  @override
  String get protectionSummaryStrict => 'Строгая изоляция';

  @override
  String get protectionSummaryKillSwitch => 'Kill Switch';

  @override
  String get protectionSummaryIpv6Off => 'IPv6 выкл';

  @override
  String get protectionSummaryIpv6On => 'IPv6 вкл';

  @override
  String get protectionEnvExitTitle => 'Выход и окружение';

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
      'Управляется в разделе «Строгая изоляция»';

  @override
  String get strictIsolationStatusWaitingTitle => 'Строгая изоляция готова';

  @override
  String get strictIsolationStatusWaitingHint =>
      'Подключитесь к VPN — строгая защита включится сама';

  @override
  String get strictIsolationStatusCheckingTitle => 'Проверяем защиту…';

  @override
  String get strictIsolationStatusCheckingHint => 'Это займёт пару секунд';

  @override
  String get strictIsolationStatusOkTitle => 'Строгая изоляция активна';

  @override
  String strictIsolationStatusOkHint(String exit) {
    return 'Весь трафик через VPN · $exit';
  }

  @override
  String get strictIsolationStatusWarnTitle =>
      'Защита работает · заметки по маскировке';

  @override
  String get strictIsolationStatusWarnDeviceHint =>
      'Часовой пояс или язык устройства не совпадают со страной VPN';

  @override
  String get strictIsolationStatusWarnDatacenterHint =>
      'Сервер в дата-центре — сайты могут чаще проверять вход';

  @override
  String get strictIsolationStatusUnverifiedTitle => 'Строгая изоляция активна';

  @override
  String get strictIsolationStatusUnverifiedHint =>
      'Нажмите, чтобы проверить выходной адрес';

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
  String get strictIsolationMismatchTitle => 'Выходной адрес изменился';

  @override
  String get strictIsolationDismissBanner => 'Закрыть уведомление';

  @override
  String strictIsolationMismatchSubtitle(String prev, String next) {
    return 'Было: $prev, стало: $next. Строгая изоляция удерживает трафик до подтверждения.';
  }

  @override
  String strictIsolationMismatchDisconnectedSubtitle(String prev, String next) {
    return 'Было: $prev, стало: $next. Туннель остановлен из-за смены выхода — подтвердите новый адрес.';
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
  String get cabinetLinkConfirmTitle => 'Открыть внешнюю ссылку?';

  @override
  String cabinetLinkConfirmBody(String host) {
    return 'Вы переходите на сайт $host. Он откроется в браузере, не в Fetu. Не вводите пароли и данные карты, если не уверены в этом сайте.';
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
  String get routingProviderRefreshBtn => 'Обновить файлы';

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
  String get routingSectionGeoBases => 'Готовые геобазы · GitHub';

  @override
  String get routingGeoDownloadBtn => 'Скачать все';

  @override
  String get routingGeoUpdateBtn => 'Обновить все';

  @override
  String get routingGeoDownloadingBtn => 'Скачиваем...';

  @override
  String get routingGeoSingleDownloadBtn => 'Скачать';

  @override
  String get routingGeoNeedVpnNote => 'Подключите VPN, чтобы скачать базу';

  @override
  String routingGeoSummaryReady(int ready, int total) {
    return '$ready из $total баз скачано с GitHub';
  }

  @override
  String get routingGeoSummaryNeedDownload =>
      'Нажмите «Скачать» на нужных списках, чтобы загрузить их с GitHub';

  @override
  String get routingGeoSummaryFailed => 'Подключите VPN, чтобы загрузить базы';

  @override
  String get routingGeoStatusReady => 'Скачано';

  @override
  String get routingGeoStatusFallback => 'Не скачано';

  @override
  String get routingGeoStatusLkg => 'Из кэша';

  @override
  String get routingGeoStatusRetry => 'При VPN';

  @override
  String get routingRegionSelectHint =>
      'Выберите страну, чтобы банки и местные сайты шли напрямую';

  @override
  String get routingPackRknTitle => 'Обход блокировок РКН — через VPN';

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
  String get routingAppActionDirectHint => 'Всегда в обход VPN';

  @override
  String get routingAppActionProxyHint => 'Всегда через VPN (даже местное)';

  @override
  String get routingAppActionBlockHint => 'Запретить доступ в интернет';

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
}
