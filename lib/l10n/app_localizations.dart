import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_fa.dart';
import 'app_localizations_kk.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_ur.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('fa'),
    Locale('kk'),
    Locale('ru'),
    Locale('tr'),
    Locale('ur')
  ];

  /// No description provided for @statusDisconnected.
  ///
  /// In ru, this message translates to:
  /// **'Отключено'**
  String get statusDisconnected;

  /// No description provided for @statusConnecting.
  ///
  /// In ru, this message translates to:
  /// **'Подключается'**
  String get statusConnecting;

  /// No description provided for @statusConnected.
  ///
  /// In ru, this message translates to:
  /// **'Подключено'**
  String get statusConnected;

  /// No description provided for @statusDisconnecting.
  ///
  /// In ru, this message translates to:
  /// **'Отключается'**
  String get statusDisconnecting;

  /// No description provided for @statusError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка'**
  String get statusError;

  /// No description provided for @actionCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get actionCancel;

  /// No description provided for @actionSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get actionSave;

  /// No description provided for @actionApply.
  ///
  /// In ru, this message translates to:
  /// **'Применить'**
  String get actionApply;

  /// No description provided for @actionRefresh.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get actionRefresh;

  /// No description provided for @notificationStatusConnected.
  ///
  /// In ru, this message translates to:
  /// **'VPN активен'**
  String get notificationStatusConnected;

  /// No description provided for @notificationStatusConnecting.
  ///
  /// In ru, this message translates to:
  /// **'Подключение…'**
  String get notificationStatusConnecting;

  /// No description provided for @notificationStop.
  ///
  /// In ru, this message translates to:
  /// **'Стоп'**
  String get notificationStop;

  /// No description provided for @notificationSpeedUnit.
  ///
  /// In ru, this message translates to:
  /// **'Мбит/с'**
  String get notificationSpeedUnit;

  /// No description provided for @notificationByteUnits.
  ///
  /// In ru, this message translates to:
  /// **'Б,КБ,МБ,ГБ'**
  String get notificationByteUnits;

  /// No description provided for @settingsQuickTileManualHint.
  ///
  /// In ru, this message translates to:
  /// **'Откройте быстрые настройки, нажмите «Изменить» и перетащите плитку Fetu'**
  String get settingsQuickTileManualHint;

  /// No description provided for @settingsQuickTileAdd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get settingsQuickTileAdd;

  /// No description provided for @notificationQualityDegraded.
  ///
  /// In ru, this message translates to:
  /// **'Нестабильно'**
  String get notificationQualityDegraded;

  /// No description provided for @settingsNotificationsSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Шторка со скоростью и кнопкой «Стоп»'**
  String get settingsNotificationsSubtitle;

  /// No description provided for @settingsQuickTileSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Включать VPN из быстрых настроек'**
  String get settingsQuickTileSubtitle;

  /// No description provided for @settingsNotificationsOn.
  ///
  /// In ru, this message translates to:
  /// **'Включены'**
  String get settingsNotificationsOn;

  /// No description provided for @settingsQuickTileAdded.
  ///
  /// In ru, this message translates to:
  /// **'Плитка добавлена'**
  String get settingsQuickTileAdded;

  /// No description provided for @settingsQuickTileDone.
  ///
  /// In ru, this message translates to:
  /// **'Добавлена'**
  String get settingsQuickTileDone;

  /// No description provided for @settingsQuickTileAlreadyAdded.
  ///
  /// In ru, this message translates to:
  /// **'Плитка уже в быстрых настройках'**
  String get settingsQuickTileAlreadyAdded;

  /// No description provided for @settingsNotificationsEnable.
  ///
  /// In ru, this message translates to:
  /// **'Включить'**
  String get settingsNotificationsEnable;

  /// No description provided for @settingsQuickTileTitle.
  ///
  /// In ru, this message translates to:
  /// **'Плитка в шторке'**
  String get settingsQuickTileTitle;

  /// No description provided for @settingsNotificationsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления'**
  String get settingsNotificationsTitle;

  /// No description provided for @settingsSectionNotificationsAndQuickAccess.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления и быстрый доступ'**
  String get settingsSectionNotificationsAndQuickAccess;

  /// No description provided for @settingsSectionBackground.
  ///
  /// In ru, this message translates to:
  /// **'Фоновая работа'**
  String get settingsSectionBackground;

  /// No description provided for @settingsBatteryProtectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Энергосбережение'**
  String get settingsBatteryProtectionTitle;

  /// No description provided for @settingsBatteryProtectionOnSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Работа в фоне без ограничений'**
  String get settingsBatteryProtectionOnSubtitle;

  /// No description provided for @settingsBatteryProtectionOffSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Защита от закрытия VPN системой'**
  String get settingsBatteryProtectionOffSubtitle;

  /// No description provided for @settingsBatteryProtectionOn.
  ///
  /// In ru, this message translates to:
  /// **'Защищено'**
  String get settingsBatteryProtectionOn;

  /// No description provided for @settingsBatteryProtectionEnable.
  ///
  /// In ru, this message translates to:
  /// **'Включить'**
  String get settingsBatteryProtectionEnable;

  /// No description provided for @settingsBatteryProtectionActiveInfo.
  ///
  /// In ru, this message translates to:
  /// **'Защита от энергосбережения'**
  String get settingsBatteryProtectionActiveInfo;

  /// No description provided for @settingsBatteryProtectionActiveValue.
  ///
  /// In ru, this message translates to:
  /// **'Активна'**
  String get settingsBatteryProtectionActiveValue;

  /// No description provided for @settingsBatteryProtectionOpenSystem.
  ///
  /// In ru, this message translates to:
  /// **'Настройки батареи'**
  String get settingsBatteryProtectionOpenSystem;

  /// No description provided for @settingsAutostartTitle.
  ///
  /// In ru, this message translates to:
  /// **'Автозапуск'**
  String get settingsAutostartTitle;

  /// No description provided for @settingsAutostartSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Разрешить запуск в фоне'**
  String get settingsAutostartSubtitle;

  /// No description provided for @settingsAutostartConfigure.
  ///
  /// In ru, this message translates to:
  /// **'Настроить'**
  String get settingsAutostartConfigure;

  /// No description provided for @notificationPingUnit.
  ///
  /// In ru, this message translates to:
  /// **'мс'**
  String get notificationPingUnit;

  /// No description provided for @notificationQualityBad.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи'**
  String get notificationQualityBad;

  /// No description provided for @homeTooltipSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Подписка'**
  String get homeTooltipSubscription;

  /// No description provided for @homeTooltipAnnouncement.
  ///
  /// In ru, this message translates to:
  /// **'Объявление'**
  String get homeTooltipAnnouncement;

  /// No description provided for @homeTooltipSplitTunnel.
  ///
  /// In ru, this message translates to:
  /// **'Раздельное туннелирование'**
  String get homeTooltipSplitTunnel;

  /// No description provided for @homeTooltipSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get homeTooltipSettings;

  /// No description provided for @homeTooltipToggleTheme.
  ///
  /// In ru, this message translates to:
  /// **'Переключить тему'**
  String get homeTooltipToggleTheme;

  /// No description provided for @homeAppName.
  ///
  /// In ru, this message translates to:
  /// **'Fetu'**
  String get homeAppName;

  /// No description provided for @homeMenu.
  ///
  /// In ru, this message translates to:
  /// **'Меню'**
  String get homeMenu;

  /// No description provided for @homeStartTitle.
  ///
  /// In ru, this message translates to:
  /// **'Настройте подключение'**
  String get homeStartTitle;

  /// No description provided for @homeStartHint.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте ссылку от провайдера, чтобы получить список серверов.'**
  String get homeStartHint;

  /// No description provided for @homeNoServerSelected.
  ///
  /// In ru, this message translates to:
  /// **'Сервер не выбран'**
  String get homeNoServerSelected;

  /// No description provided for @homeUnknownLocation.
  ///
  /// In ru, this message translates to:
  /// **'Локация не указана'**
  String get homeUnknownLocation;

  /// No description provided for @homeLoadingSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка подписки…'**
  String get homeLoadingSubscription;

  /// No description provided for @homeUpdatingSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Обновление подписки…'**
  String get homeUpdatingSubscription;

  /// No description provided for @homeSubscriptionUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Подписка обновлена'**
  String get homeSubscriptionUpdated;

  /// No description provided for @homeServersAfterImport.
  ///
  /// In ru, this message translates to:
  /// **'Серверы появятся после добавления подписки.'**
  String get homeServersAfterImport;

  /// No description provided for @homeEmptyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте первую подписку'**
  String get homeEmptyTitle;

  /// No description provided for @homeStatusEmptyHint.
  ///
  /// In ru, this message translates to:
  /// **'Серверы пока не добавлены'**
  String get homeStatusEmptyHint;

  /// No description provided for @homeRenewHint.
  ///
  /// In ru, this message translates to:
  /// **'Обновите подписку у провайдера или добавьте новую.'**
  String get homeRenewHint;

  /// No description provided for @homeRestoreFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прочитать сохранённую подписку'**
  String get homeRestoreFailed;

  /// No description provided for @homeRestoreHint.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть хранилище ключей. Нажмите «Повторить».'**
  String get homeRestoreHint;

  /// No description provided for @homeRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get homeRetry;

  /// No description provided for @homeFix.
  ///
  /// In ru, this message translates to:
  /// **'Починить'**
  String get homeFix;

  /// No description provided for @homeFixProgressTitle.
  ///
  /// In ru, this message translates to:
  /// **'Чиним подключение'**
  String get homeFixProgressTitle;

  /// No description provided for @homeFixProgressHint.
  ///
  /// In ru, this message translates to:
  /// **'Попробуем по очереди другой протокол и другой DNS. Можно отменить в любой момент.'**
  String get homeFixProgressHint;

  /// No description provided for @homeFixCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get homeFixCancel;

  /// No description provided for @homeFixCancelling.
  ///
  /// In ru, this message translates to:
  /// **'Отменяем…'**
  String get homeFixCancelling;

  /// No description provided for @homeFixDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get homeFixDone;

  /// No description provided for @homeFixStepRestriction.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем, не ограничил ли оператор доступ'**
  String get homeFixStepRestriction;

  /// No description provided for @homeFixStepDoor.
  ///
  /// In ru, this message translates to:
  /// **'Пробуем другой вход'**
  String get homeFixStepDoor;

  /// No description provided for @homeFixStepProtocol.
  ///
  /// In ru, this message translates to:
  /// **'Пробуем другой протокол'**
  String get homeFixStepProtocol;

  /// No description provided for @homeFixStepDns.
  ///
  /// In ru, this message translates to:
  /// **'Пробуем другой DNS'**
  String get homeFixStepDns;

  /// No description provided for @homeFixStepStatusPending.
  ///
  /// In ru, this message translates to:
  /// **'ожидает'**
  String get homeFixStepStatusPending;

  /// No description provided for @homeFixStepStatusRunning.
  ///
  /// In ru, this message translates to:
  /// **'идёт'**
  String get homeFixStepStatusRunning;

  /// No description provided for @homeFixStepStatusSucceeded.
  ///
  /// In ru, this message translates to:
  /// **'готово'**
  String get homeFixStepStatusSucceeded;

  /// No description provided for @homeFixStepStatusFailed.
  ///
  /// In ru, this message translates to:
  /// **'не помогло'**
  String get homeFixStepStatusFailed;

  /// No description provided for @homeFixStepStatusSkipped.
  ///
  /// In ru, this message translates to:
  /// **'пропущено'**
  String get homeFixStepStatusSkipped;

  /// No description provided for @homeFixOutcomeFixedDoor.
  ///
  /// In ru, this message translates to:
  /// **'Получилось: сменили вход.'**
  String get homeFixOutcomeFixedDoor;

  /// No description provided for @homeFixOutcomeFixedProtocol.
  ///
  /// In ru, this message translates to:
  /// **'Получилось: переключились на другой протокол.'**
  String get homeFixOutcomeFixedProtocol;

  /// No description provided for @homeFixOutcomeFixedDns.
  ///
  /// In ru, this message translates to:
  /// **'Получилось: сменили DNS. Вернуть прежний можно в Настройках → DNS.'**
  String get homeFixOutcomeFixedDns;

  /// No description provided for @homeFixOutcomeNoInternet.
  ///
  /// In ru, this message translates to:
  /// **'Интернета сейчас нет. Проверьте Wi‑Fi или мобильный интернет и попробуйте снова.'**
  String get homeFixOutcomeNoInternet;

  /// No description provided for @homeFixOutcomeFailed.
  ///
  /// In ru, this message translates to:
  /// **'Починить не получилось. Выберите другой сервер или попробуйте Wi‑Fi.'**
  String get homeFixOutcomeFailed;

  /// No description provided for @homeFixOutcomeCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Починку отменили.'**
  String get homeFixOutcomeCancelled;

  /// No description provided for @homeFixOutcomeTimedOut.
  ///
  /// In ru, this message translates to:
  /// **'Не успели за полминуты. Попробуйте ещё раз.'**
  String get homeFixOutcomeTimedOut;

  /// No description provided for @appLockGroupTitle.
  ///
  /// In ru, this message translates to:
  /// **'Защита приложения'**
  String get appLockGroupTitle;

  /// No description provided for @appLockPinTitle.
  ///
  /// In ru, this message translates to:
  /// **'PIN-код на вход'**
  String get appLockPinTitle;

  /// No description provided for @appLockPinSubtitleOn.
  ///
  /// In ru, this message translates to:
  /// **'Спрашиваем при запуске и после возврата'**
  String get appLockPinSubtitleOn;

  /// No description provided for @appLockPinSubtitleOff.
  ///
  /// In ru, this message translates to:
  /// **'Закрывает экран Fetu от случайного взгляда'**
  String get appLockPinSubtitleOff;

  /// No description provided for @appLockOn.
  ///
  /// In ru, this message translates to:
  /// **'Вкл'**
  String get appLockOn;

  /// No description provided for @appLockOff.
  ///
  /// In ru, this message translates to:
  /// **'Выкл'**
  String get appLockOff;

  /// No description provided for @appLockHideRecentsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Скрывать в списке недавних'**
  String get appLockHideRecentsTitle;

  /// No description provided for @appLockHideRecentsSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Блокирует скриншоты и превью окна'**
  String get appLockHideRecentsSubtitle;

  /// No description provided for @appLockLockNow.
  ///
  /// In ru, this message translates to:
  /// **'Заблокировать сейчас'**
  String get appLockLockNow;

  /// No description provided for @appLockSheetTitle.
  ///
  /// In ru, this message translates to:
  /// **'PIN-код'**
  String get appLockSheetTitle;

  /// No description provided for @appLockSheetIntro.
  ///
  /// In ru, this message translates to:
  /// **'PIN закрывает только экран приложения. VPN, плитка, виджет и уведомления продолжают работать.'**
  String get appLockSheetIntro;

  /// No description provided for @appLockSheetHonest.
  ///
  /// In ru, this message translates to:
  /// **'Это защита от случайного взгляда, а не от взлома или исследования телефона.'**
  String get appLockSheetHonest;

  /// No description provided for @appLockSetPin.
  ///
  /// In ru, this message translates to:
  /// **'Задать PIN'**
  String get appLockSetPin;

  /// No description provided for @appLockChangePin.
  ///
  /// In ru, this message translates to:
  /// **'Изменить PIN'**
  String get appLockChangePin;

  /// No description provided for @appLockDisablePin.
  ///
  /// In ru, this message translates to:
  /// **'Выключить PIN'**
  String get appLockDisablePin;

  /// No description provided for @appLockAskCurrent.
  ///
  /// In ru, this message translates to:
  /// **'Введите текущий PIN'**
  String get appLockAskCurrent;

  /// No description provided for @appLockAskNew.
  ///
  /// In ru, this message translates to:
  /// **'Придумайте PIN'**
  String get appLockAskNew;

  /// No description provided for @appLockAskNewHint.
  ///
  /// In ru, this message translates to:
  /// **'4–8 цифр'**
  String get appLockAskNewHint;

  /// No description provided for @appLockAskConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Повторите PIN'**
  String get appLockAskConfirm;

  /// No description provided for @appLockMismatch.
  ///
  /// In ru, this message translates to:
  /// **'PIN-коды не совпадают'**
  String get appLockMismatch;

  /// No description provided for @appLockInvalidPin.
  ///
  /// In ru, this message translates to:
  /// **'PIN — это 4–8 цифр'**
  String get appLockInvalidPin;

  /// No description provided for @appLockWrongPin.
  ///
  /// In ru, this message translates to:
  /// **'Неверный PIN'**
  String get appLockWrongPin;

  /// No description provided for @appLockBlocked.
  ///
  /// In ru, this message translates to:
  /// **'Слишком много попыток. Попробуйте через {seconds} с.'**
  String appLockBlocked(int seconds);

  /// No description provided for @appLockContinue.
  ///
  /// In ru, this message translates to:
  /// **'Далее'**
  String get appLockContinue;

  /// No description provided for @appLockSave.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get appLockSave;

  /// No description provided for @appLockCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get appLockCancel;

  /// No description provided for @appLockClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get appLockClose;

  /// No description provided for @appLockReturnTitle.
  ///
  /// In ru, this message translates to:
  /// **'Спрашивать PIN после возврата'**
  String get appLockReturnTitle;

  /// No description provided for @appLockReturnImmediate.
  ///
  /// In ru, this message translates to:
  /// **'Сразу'**
  String get appLockReturnImmediate;

  /// No description provided for @appLockReturn1m.
  ///
  /// In ru, this message translates to:
  /// **'Через 1 минуту'**
  String get appLockReturn1m;

  /// No description provided for @appLockReturn5m.
  ///
  /// In ru, this message translates to:
  /// **'Через 5 минут'**
  String get appLockReturn5m;

  /// No description provided for @appLockReturn15m.
  ///
  /// In ru, this message translates to:
  /// **'Через 15 минут'**
  String get appLockReturn15m;

  /// No description provided for @appLockForgotSettingsHint.
  ///
  /// In ru, this message translates to:
  /// **'Забыли PIN? Восстановить его нельзя — только полный сброс в Настройках → Система.'**
  String get appLockForgotSettingsHint;

  /// No description provided for @appLockTitle.
  ///
  /// In ru, this message translates to:
  /// **'Fetu закрыта PIN-кодом'**
  String get appLockTitle;

  /// No description provided for @appLockEnterPin.
  ///
  /// In ru, this message translates to:
  /// **'Введите PIN'**
  String get appLockEnterPin;

  /// No description provided for @appLockUnlock.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get appLockUnlock;

  /// No description provided for @appLockPinDigits.
  ///
  /// In ru, this message translates to:
  /// **'Введено {count} из {max} цифр'**
  String appLockPinDigits(int count, int max);

  /// No description provided for @appLockBackspace.
  ///
  /// In ru, this message translates to:
  /// **'Стереть цифру'**
  String get appLockBackspace;

  /// No description provided for @appLockForgotPin.
  ///
  /// In ru, this message translates to:
  /// **'Забыли PIN?'**
  String get appLockForgotPin;

  /// No description provided for @appLockForgotTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить приложение?'**
  String get appLockForgotTitle;

  /// No description provided for @appLockForgotBody.
  ///
  /// In ru, this message translates to:
  /// **'PIN восстановить нельзя. Полный сброс удалит подписки, настройки и сессию VPN — всё придётся настроить заново.'**
  String get appLockForgotBody;

  /// No description provided for @appLockForgotConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить всё'**
  String get appLockForgotConfirm;

  /// No description provided for @appLockForgotCancel.
  ///
  /// In ru, this message translates to:
  /// **'Не сбрасывать'**
  String get appLockForgotCancel;

  /// No description provided for @appLockResetFailed.
  ///
  /// In ru, this message translates to:
  /// **'Сброс не удался. Попробуйте ещё раз.'**
  String get appLockResetFailed;

  /// No description provided for @appLockStorageError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить PIN. Попробуйте ещё раз.'**
  String get appLockStorageError;

  /// No description provided for @appLockEntryTitle.
  ///
  /// In ru, this message translates to:
  /// **'Блокировка входа'**
  String get appLockEntryTitle;

  /// No description provided for @appLockEntrySubtitleOff.
  ///
  /// In ru, this message translates to:
  /// **'Отпечаток, код телефона или свой PIN'**
  String get appLockEntrySubtitleOff;

  /// No description provided for @appLockEntrySubtitleDevice.
  ///
  /// In ru, this message translates to:
  /// **'Отпечаток или код телефона'**
  String get appLockEntrySubtitleDevice;

  /// No description provided for @appLockEntrySubtitlePin.
  ///
  /// In ru, this message translates to:
  /// **'Свой PIN-код'**
  String get appLockEntrySubtitlePin;

  /// No description provided for @appLockEntrySubtitlePinAndBio.
  ///
  /// In ru, this message translates to:
  /// **'PIN-код и отпечаток'**
  String get appLockEntrySubtitlePinAndBio;

  /// No description provided for @appLockModeDeviceTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отпечаток или код телефона'**
  String get appLockModeDeviceTitle;

  /// No description provided for @appLockModeDeviceSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Быстрый вход без отдельного PIN'**
  String get appLockModeDeviceSubtitle;

  /// No description provided for @appLockModePinTitle.
  ///
  /// In ru, this message translates to:
  /// **'Свой PIN-код Fetu'**
  String get appLockModePinTitle;

  /// No description provided for @appLockModePinSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Отдельный код только для Fetu'**
  String get appLockModePinSubtitle;

  /// No description provided for @appLockDeviceAuthActiveTitle.
  ///
  /// In ru, this message translates to:
  /// **'Включена защита телефона'**
  String get appLockDeviceAuthActiveTitle;

  /// No description provided for @appLockDeviceAuthActiveBody.
  ///
  /// In ru, this message translates to:
  /// **'Вход открывается отпечатком или кодом экрана телефона.'**
  String get appLockDeviceAuthActiveBody;

  /// No description provided for @appLockDeviceAuthDisable.
  ///
  /// In ru, this message translates to:
  /// **'Выключить защиту'**
  String get appLockDeviceAuthDisable;

  /// No description provided for @appLockSwitchToPin.
  ///
  /// In ru, this message translates to:
  /// **'Перейти на свой PIN'**
  String get appLockSwitchToPin;

  /// No description provided for @appLockBiometricToggleTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход по отпечатку'**
  String get appLockBiometricToggleTitle;

  /// No description provided for @appLockBiometricToggleSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Быстро открывать Fetu вместо ввода PIN'**
  String get appLockBiometricToggleSubtitle;

  /// No description provided for @appLockBiometricPromptTitle.
  ///
  /// In ru, this message translates to:
  /// **'Открыть Fetu'**
  String get appLockBiometricPromptTitle;

  /// No description provided for @appLockBiometricPromptSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердите, чтобы продолжить'**
  String get appLockBiometricPromptSubtitle;

  /// No description provided for @appLockDevicePromptSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Используйте отпечаток или код телефона'**
  String get appLockDevicePromptSubtitle;

  /// No description provided for @appLockUsePinInstead.
  ///
  /// In ru, this message translates to:
  /// **'Ввести PIN'**
  String get appLockUsePinInstead;

  /// No description provided for @appLockUseDeviceCode.
  ///
  /// In ru, this message translates to:
  /// **'Код телефона'**
  String get appLockUseDeviceCode;

  /// No description provided for @appLockBiometricButton.
  ///
  /// In ru, this message translates to:
  /// **'Войти по отпечатку'**
  String get appLockBiometricButton;

  /// No description provided for @appLockDeviceAuthTitle.
  ///
  /// In ru, this message translates to:
  /// **'Fetu защищена'**
  String get appLockDeviceAuthTitle;

  /// No description provided for @appLockDeviceAuthHint.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердите отпечатком или кодом телефона'**
  String get appLockDeviceAuthHint;

  /// No description provided for @appLockUnlockWithDevice.
  ///
  /// In ru, this message translates to:
  /// **'Разблокировать'**
  String get appLockUnlockWithDevice;

  /// No description provided for @appLockBiometricLockout.
  ///
  /// In ru, this message translates to:
  /// **'Слишком много попыток. Подождите или используйте запасной способ.'**
  String get appLockBiometricLockout;

  /// No description provided for @appLockBiometricUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Отпечаток сейчас недоступен. Введите PIN или проверьте настройки телефона.'**
  String get appLockBiometricUnavailable;

  /// No description provided for @appLockDeviceAuthUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'На телефоне отключена блокировка экрана. Включите её в настройках или снимите защиту Fetu.'**
  String get appLockDeviceAuthUnavailable;

  /// No description provided for @appLockDeviceAuthRemove.
  ///
  /// In ru, this message translates to:
  /// **'Снять защиту Fetu'**
  String get appLockDeviceAuthRemove;

  /// No description provided for @appLockRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get appLockRetry;

  /// No description provided for @appLockAuthCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Проверка отменена.'**
  String get appLockAuthCancelled;

  /// No description provided for @appLockAuthFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось выполнить проверку. Попробуйте ещё раз.'**
  String get appLockAuthFailed;

  /// No description provided for @appLockReturnDelayTitle.
  ///
  /// In ru, this message translates to:
  /// **'Запрашивать защиту после возврата'**
  String get appLockReturnDelayTitle;

  /// No description provided for @appLockSheetIntroModes.
  ///
  /// In ru, this message translates to:
  /// **'Блокировка закрывает только экран Fetu. VPN, плитка, виджет и уведомления продолжают работать.'**
  String get appLockSheetIntroModes;

  /// No description provided for @homeUseForSession.
  ///
  /// In ru, this message translates to:
  /// **'Добавить на этот сеанс'**
  String get homeUseForSession;

  /// No description provided for @subProtectedResetAction.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить защищённое хранилище'**
  String get subProtectedResetAction;

  /// No description provided for @subProtectedResetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить защищённое хранилище?'**
  String get subProtectedResetTitle;

  /// No description provided for @subProtectedResetBody.
  ///
  /// In ru, this message translates to:
  /// **'Сохранённые подписки и ключи будут удалены, их нужно будет добавить заново. Настройки, правила маршрутизации и память сетей сохранятся.'**
  String get subProtectedResetBody;

  /// No description provided for @subProtectedResetConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить хранилище'**
  String get subProtectedResetConfirm;

  /// No description provided for @subProtectedResetDone.
  ///
  /// In ru, this message translates to:
  /// **'Защищённое хранилище очищено. Добавьте подписку заново.'**
  String get subProtectedResetDone;

  /// No description provided for @subProtectedResetFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось очистить защищённое хранилище. Попробуйте ещё раз.'**
  String get subProtectedResetFailed;

  /// No description provided for @homeSessionOnly.
  ///
  /// In ru, this message translates to:
  /// **'Подписка не сохранится после перезапуска.'**
  String get homeSessionOnly;

  /// No description provided for @homeDisconnectToChooseServer.
  ///
  /// In ru, this message translates to:
  /// **'Отключите соединение, чтобы выбрать другой сервер.'**
  String get homeDisconnectToChooseServer;

  /// No description provided for @protocolSelectorLabel.
  ///
  /// In ru, this message translates to:
  /// **'Канал подключения'**
  String get protocolSelectorLabel;

  /// No description provided for @protocolAuto.
  ///
  /// In ru, this message translates to:
  /// **'Авто'**
  String get protocolAuto;

  /// No description provided for @protocolAutoHint.
  ///
  /// In ru, this message translates to:
  /// **'Сначала быстрый канал, при сбое — резервный'**
  String get protocolAutoHint;

  /// No description provided for @protocolUdpHint.
  ///
  /// In ru, this message translates to:
  /// **'Быстрый канал: меньше задержка'**
  String get protocolUdpHint;

  /// No description provided for @protocolTcpHint.
  ///
  /// In ru, this message translates to:
  /// **'Надёжный канал: устойчивее к сетевым ограничениям'**
  String get protocolTcpHint;

  /// No description provided for @protocolMenuCurrent.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас работает'**
  String get protocolMenuCurrent;

  /// No description provided for @homeProviderTelegram.
  ///
  /// In ru, this message translates to:
  /// **'Telegram'**
  String get homeProviderTelegram;

  /// No description provided for @homeProviderBot.
  ///
  /// In ru, this message translates to:
  /// **'Бот'**
  String get homeProviderBot;

  /// No description provided for @homeProviderWebsite.
  ///
  /// In ru, this message translates to:
  /// **'Сайт'**
  String get homeProviderWebsite;

  /// No description provided for @homeProviderSupport.
  ///
  /// In ru, this message translates to:
  /// **'Поддержка'**
  String get homeProviderSupport;

  /// No description provided for @homeProviderLink.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка'**
  String get homeProviderLink;

  /// No description provided for @homeLinkFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть ссылку'**
  String get homeLinkFailed;

  /// No description provided for @homeDownload.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка'**
  String get homeDownload;

  /// No description provided for @serverCountryGermany.
  ///
  /// In ru, this message translates to:
  /// **'Германия'**
  String get serverCountryGermany;

  /// No description provided for @serverCountryLatvia.
  ///
  /// In ru, this message translates to:
  /// **'Латвия'**
  String get serverCountryLatvia;

  /// No description provided for @serverCountryNetherlands.
  ///
  /// In ru, this message translates to:
  /// **'Нидерланды'**
  String get serverCountryNetherlands;

  /// No description provided for @serverCountryJapan.
  ///
  /// In ru, this message translates to:
  /// **'Япония'**
  String get serverCountryJapan;

  /// No description provided for @serverCountryUS.
  ///
  /// In ru, this message translates to:
  /// **'США'**
  String get serverCountryUS;

  /// No description provided for @serverCountryRussia.
  ///
  /// In ru, this message translates to:
  /// **'Россия'**
  String get serverCountryRussia;

  /// No description provided for @serverCountryFrance.
  ///
  /// In ru, this message translates to:
  /// **'Франция'**
  String get serverCountryFrance;

  /// No description provided for @serverCountryFinland.
  ///
  /// In ru, this message translates to:
  /// **'Финляндия'**
  String get serverCountryFinland;

  /// No description provided for @serverCountryUK.
  ///
  /// In ru, this message translates to:
  /// **'Великобритания'**
  String get serverCountryUK;

  /// No description provided for @serverCountryKazakhstan.
  ///
  /// In ru, this message translates to:
  /// **'Казахстан'**
  String get serverCountryKazakhstan;

  /// No description provided for @serverCountrySingapore.
  ///
  /// In ru, this message translates to:
  /// **'Сингапур'**
  String get serverCountrySingapore;

  /// No description provided for @homeProtectionMode.
  ///
  /// In ru, this message translates to:
  /// **'Режим защиты: {mode}'**
  String homeProtectionMode(String mode);

  /// No description provided for @settingsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get settingsTitle;

  /// No description provided for @settingsSectionInterface.
  ///
  /// In ru, this message translates to:
  /// **'Интерфейс'**
  String get settingsSectionInterface;

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In ru, this message translates to:
  /// **'Оформление'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsSectionInterfaceAndTheme.
  ///
  /// In ru, this message translates to:
  /// **'Внешний вид и интерфейс'**
  String get settingsSectionInterfaceAndTheme;

  /// No description provided for @settingsThemeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Тема'**
  String get settingsThemeLabel;

  /// No description provided for @settingsLanguageLabel.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get settingsLanguageLabel;

  /// No description provided for @languageSystem.
  ///
  /// In ru, this message translates to:
  /// **'Система'**
  String get languageSystem;

  /// No description provided for @languageRussian.
  ///
  /// In ru, this message translates to:
  /// **'Русский'**
  String get languageRussian;

  /// No description provided for @languageEnglish.
  ///
  /// In ru, this message translates to:
  /// **'Английский'**
  String get languageEnglish;

  /// No description provided for @languageUrdu.
  ///
  /// In ru, this message translates to:
  /// **'Урду'**
  String get languageUrdu;

  /// No description provided for @languageTurkish.
  ///
  /// In ru, this message translates to:
  /// **'Турецкий'**
  String get languageTurkish;

  /// No description provided for @languagePersian.
  ///
  /// In ru, this message translates to:
  /// **'Персидский'**
  String get languagePersian;

  /// No description provided for @languageArabic.
  ///
  /// In ru, this message translates to:
  /// **'Арабский'**
  String get languageArabic;

  /// No description provided for @languageKazakh.
  ///
  /// In ru, this message translates to:
  /// **'Казахский'**
  String get languageKazakh;

  /// No description provided for @settingsThemeSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Светлая, тёмная или как в системе'**
  String get settingsThemeSubtitle;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Язык интерфейса приложения'**
  String get settingsLanguageSubtitle;

  /// No description provided for @themeModeLight.
  ///
  /// In ru, this message translates to:
  /// **'Светлая'**
  String get themeModeLight;

  /// No description provided for @themeModeDark.
  ///
  /// In ru, this message translates to:
  /// **'Тёмная'**
  String get themeModeDark;

  /// No description provided for @themeModeSystem.
  ///
  /// In ru, this message translates to:
  /// **'Системная'**
  String get themeModeSystem;

  /// No description provided for @settingsSectionNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Сеть и правила'**
  String get settingsSectionNetwork;

  /// No description provided for @settingsSplitSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Что идёт через VPN, а что напрямую'**
  String get settingsSplitSubtitle;

  /// No description provided for @settingsSectionHelp.
  ///
  /// In ru, this message translates to:
  /// **'Помощь и диагностика'**
  String get settingsSectionHelp;

  /// No description provided for @settingsAdvancedDisclosure.
  ///
  /// In ru, this message translates to:
  /// **'Дополнительно'**
  String get settingsAdvancedDisclosure;

  /// No description provided for @settingsAdvancedDisclosureSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'IPv6, защита Android, проверка адреса'**
  String get settingsAdvancedDisclosureSubtitle;

  /// No description provided for @settingsDiagnosticsSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверка сети, статус и отчёт'**
  String get settingsDiagnosticsSubtitle;

  /// No description provided for @settingsFactsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Что видит Fetu'**
  String get settingsFactsTitle;

  /// No description provided for @settingsFactsSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Факты о приватности и приложении'**
  String get settingsFactsSubtitle;

  /// No description provided for @settingsFactsTelemetryTitle.
  ///
  /// In ru, this message translates to:
  /// **'Телеметрия'**
  String get settingsFactsTelemetryTitle;

  /// No description provided for @settingsFactsTelemetryValue.
  ///
  /// In ru, this message translates to:
  /// **'Нет. Fetu не отправляет статистику и не использует рекламные или аналитические SDK.'**
  String get settingsFactsTelemetryValue;

  /// No description provided for @settingsFactsServersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Встроенные серверы'**
  String get settingsFactsServersTitle;

  /// No description provided for @settingsFactsServersValue.
  ///
  /// In ru, this message translates to:
  /// **'Нет. Адреса серверов приходят только из вашей подписки.'**
  String get settingsFactsServersValue;

  /// No description provided for @settingsFactsStoredTitle.
  ///
  /// In ru, this message translates to:
  /// **'Что хранится на устройстве'**
  String get settingsFactsStoredTitle;

  /// No description provided for @settingsFactsStoredValue.
  ///
  /// In ru, this message translates to:
  /// **'Настройки и правила — локально. Подписка, ключи и случайный ID установки — в защищённом хранилище. PIN — только солёный хеш.'**
  String get settingsFactsStoredValue;

  /// No description provided for @settingsFactsVersionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Версия'**
  String get settingsFactsVersionTitle;

  /// No description provided for @settingsFactsSignatureTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отпечаток подписи APK'**
  String get settingsFactsSignatureTitle;

  /// No description provided for @settingsFactsSignatureValue.
  ///
  /// In ru, this message translates to:
  /// **'SHA-256: {value}'**
  String settingsFactsSignatureValue(String value);

  /// No description provided for @settingsFactsSignatureHint.
  ///
  /// In ru, this message translates to:
  /// **'Сверьте с отпечатком, опубликованным в релизе.'**
  String get settingsFactsSignatureHint;

  /// No description provided for @settingsFactsSignatureLoading.
  ///
  /// In ru, this message translates to:
  /// **'Получаем отпечаток…'**
  String get settingsFactsSignatureLoading;

  /// No description provided for @settingsFactsSignatureUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Отпечаток недоступен.'**
  String get settingsFactsSignatureUnavailable;

  /// No description provided for @settingsFactsNetworkNote.
  ///
  /// In ru, this message translates to:
  /// **'Проверка обновлений обращается к GitHub и jsDelivr только по нажатию; подписка и правила загружаются с серверов вашего провайдера.'**
  String get settingsFactsNetworkNote;

  /// No description provided for @settingsActionOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get settingsActionOpen;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In ru, this message translates to:
  /// **'О приложении'**
  String get settingsSectionAbout;

  /// No description provided for @settingsGroupAppearance.
  ///
  /// In ru, this message translates to:
  /// **'Внешний вид'**
  String get settingsGroupAppearance;

  /// No description provided for @settingsGroupConnection.
  ///
  /// In ru, this message translates to:
  /// **'Сеть и подключение'**
  String get settingsGroupConnection;

  /// No description provided for @settingsGroupConnectionHint.
  ///
  /// In ru, this message translates to:
  /// **'Автоподключение, DNS, подписки'**
  String get settingsGroupConnectionHint;

  /// No description provided for @settingsGroupProtection.
  ///
  /// In ru, this message translates to:
  /// **'Защита и приватность'**
  String get settingsGroupProtection;

  /// No description provided for @settingsGroupProtectionHint.
  ///
  /// In ru, this message translates to:
  /// **'Защита от утечек и полная защита'**
  String get settingsGroupProtectionHint;

  /// No description provided for @settingsGroupRouting.
  ///
  /// In ru, this message translates to:
  /// **'Маршруты'**
  String get settingsGroupRouting;

  /// No description provided for @settingsGroupSystem.
  ///
  /// In ru, this message translates to:
  /// **'Система'**
  String get settingsGroupSystem;

  /// No description provided for @settingsGroupSystemHint.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления, плитка, энергосбережение'**
  String get settingsGroupSystemHint;

  /// No description provided for @settingsGroupSystemDesktopHint.
  ///
  /// In ru, this message translates to:
  /// **'Автозапуск при входе'**
  String get settingsGroupSystemDesktopHint;

  /// No description provided for @settingsGroupSystemResetHint.
  ///
  /// In ru, this message translates to:
  /// **'Сброс данных приложения'**
  String get settingsGroupSystemResetHint;

  /// No description provided for @settingsVersion.
  ///
  /// In ru, this message translates to:
  /// **'Версия {version}'**
  String settingsVersion(String version);

  /// No description provided for @settingsResetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Полный сброс приложения'**
  String get settingsResetTitle;

  /// No description provided for @settingsResetSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить подписки, настройки, кэш правил и начать с нуля'**
  String get settingsResetSubtitle;

  /// No description provided for @settingsResetButton.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить'**
  String get settingsResetButton;

  /// No description provided for @settingsResetConfirmTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить Fetu к начальному виду?'**
  String get settingsResetConfirmTitle;

  /// No description provided for @settingsResetConfirmBody.
  ///
  /// In ru, this message translates to:
  /// **'Будут отключены VPN и автозапуск, а также удалены все подписки, правила маршрутизации, кэши и настройки. Отменить это действие нельзя.'**
  String get settingsResetConfirmBody;

  /// No description provided for @settingsResetConfirmAction.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить всё'**
  String get settingsResetConfirmAction;

  /// No description provided for @settingsResetFailedMessage.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось полностью сбросить данные. Попробуйте ещё раз.'**
  String get settingsResetFailedMessage;

  /// No description provided for @uxTermSmartAccess.
  ///
  /// In ru, this message translates to:
  /// **'Умный доступ'**
  String get uxTermSmartAccess;

  /// No description provided for @uxTermMaxStealth.
  ///
  /// In ru, this message translates to:
  /// **'Максимальная скрытность'**
  String get uxTermMaxStealth;

  /// No description provided for @uxTermClassicProtection.
  ///
  /// In ru, this message translates to:
  /// **'Классическая защита'**
  String get uxTermClassicProtection;

  /// No description provided for @uxTermCascade.
  ///
  /// In ru, this message translates to:
  /// **'Двойная защита маршрута'**
  String get uxTermCascade;

  /// No description provided for @failoverTitle.
  ///
  /// In ru, this message translates to:
  /// **'Переключение протокола'**
  String get failoverTitle;

  /// No description provided for @failoverReasonTimeout.
  ///
  /// In ru, this message translates to:
  /// **'Канал не отвечает — включили запасной'**
  String get failoverReasonTimeout;

  /// No description provided for @failoverReasonPacketLoss.
  ///
  /// In ru, this message translates to:
  /// **'Связь стала нестабильной — включили запасной канал'**
  String get failoverReasonPacketLoss;

  /// No description provided for @failoverReasonBlocked.
  ///
  /// In ru, this message translates to:
  /// **'Канал заблокирован — включили скрытый'**
  String get failoverReasonBlocked;

  /// No description provided for @failoverReasonHandshake.
  ///
  /// In ru, this message translates to:
  /// **'Канал не установился — пробуем другой'**
  String get failoverReasonHandshake;

  /// No description provided for @failoverReasonManual.
  ///
  /// In ru, this message translates to:
  /// **'Ручное переключение'**
  String get failoverReasonManual;

  /// No description provided for @failoverReasonNetworkChange.
  ///
  /// In ru, this message translates to:
  /// **'Сеть сменилась — адаптировали канал под нового оператора'**
  String get failoverReasonNetworkChange;

  /// No description provided for @failoverSwitchedTo.
  ///
  /// In ru, this message translates to:
  /// **'Переключение на {protocol}…'**
  String failoverSwitchedTo(String protocol);

  /// No description provided for @connectionErrorNodeMissing.
  ///
  /// In ru, this message translates to:
  /// **'Сервер не выбран. Выберите сервер в списке.'**
  String get connectionErrorNodeMissing;

  /// No description provided for @connectionErrorConnectFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подключиться. Проверьте интернет или выберите другой сервер.'**
  String get connectionErrorConnectFailed;

  /// No description provided for @connectionErrorSwitchFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось переключить сервер или канал. Туннель остался прежним — попробуйте другой сервер.'**
  String get connectionErrorSwitchFailed;

  /// No description provided for @connectionErrorCoreUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Эта сборка Fetu не умеет включать VPN. Установите Fetu из официального источника.'**
  String get connectionErrorCoreUnavailable;

  /// No description provided for @connectionErrorCoreIntegrityFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подтвердить подлинность файлов ядра. Переустановите Fetu из официального источника.'**
  String get connectionErrorCoreIntegrityFailed;

  /// No description provided for @connectionErrorElevationRequired.
  ///
  /// In ru, this message translates to:
  /// **'Запустите Fetu от имени администратора: нужен для сетевого адаптера'**
  String get connectionErrorElevationRequired;

  /// No description provided for @connectionErrorDnsUnsupported.
  ///
  /// In ru, this message translates to:
  /// **'Ядро не поддерживает выбранный DNS. Откройте Настройки → DNS и укажите адрес https://, tls:// или h3://'**
  String get connectionErrorDnsUnsupported;

  /// No description provided for @connectionErrorRulesUnsupported.
  ///
  /// In ru, this message translates to:
  /// **'Эта сборка Fetu не поддерживает текущие правила маршрутизации. Упростите правила или выберите другую сборку в Настройках.'**
  String get connectionErrorRulesUnsupported;

  /// No description provided for @homeDisconnect.
  ///
  /// In ru, this message translates to:
  /// **'Отключить'**
  String get homeDisconnect;

  /// No description provided for @homeStatusOff.
  ///
  /// In ru, this message translates to:
  /// **'Не защищено'**
  String get homeStatusOff;

  /// No description provided for @homeStatusOffHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на сервер, чтобы подключиться'**
  String get homeStatusOffHint;

  /// No description provided for @homeStatusProtected.
  ///
  /// In ru, this message translates to:
  /// **'Защищено'**
  String get homeStatusProtected;

  /// No description provided for @homeStatusSwitching.
  ///
  /// In ru, this message translates to:
  /// **'Переключаем сервер'**
  String get homeStatusSwitching;

  /// No description provided for @connectionStagePreparing.
  ///
  /// In ru, this message translates to:
  /// **'Готовим подключение'**
  String get connectionStagePreparing;

  /// No description provided for @connectionStageSecuring.
  ///
  /// In ru, this message translates to:
  /// **'Подключаемся…'**
  String get connectionStageSecuring;

  /// No description provided for @connectionStageHint.
  ///
  /// In ru, this message translates to:
  /// **'Обычно пара секунд. Другой сервер можно выбрать сразу.'**
  String get connectionStageHint;

  /// No description provided for @connectionStageDisconnectingHint.
  ///
  /// In ru, this message translates to:
  /// **'Подождите, завершаем отключение.'**
  String get connectionStageDisconnectingHint;

  /// No description provided for @connectionStageSwitchingHint.
  ///
  /// In ru, this message translates to:
  /// **'Защита не прерывается, пока новый сервер проверяется.'**
  String get connectionStageSwitchingHint;

  /// No description provided for @homeSwitchedTo.
  ///
  /// In ru, this message translates to:
  /// **'Переключено на {name}'**
  String homeSwitchedTo(String name);

  /// No description provided for @homeUndo.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get homeUndo;

  /// No description provided for @homeServerActive.
  ///
  /// In ru, this message translates to:
  /// **'Подключено · {ms} мс'**
  String homeServerActive(int ms);

  /// No description provided for @homeServerActiveNoPing.
  ///
  /// In ru, this message translates to:
  /// **'Подключено'**
  String get homeServerActiveNoPing;

  /// No description provided for @homeSubscriptionMenu.
  ///
  /// In ru, this message translates to:
  /// **'Действия с подпиской'**
  String get homeSubscriptionMenu;

  /// No description provided for @homeSelectServer.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать сервер'**
  String get homeSelectServer;

  /// No description provided for @homeChooseServerHint.
  ///
  /// In ru, this message translates to:
  /// **'Выберите сервер из списка ниже'**
  String get homeChooseServerHint;

  /// No description provided for @homeSelectedServer.
  ///
  /// In ru, this message translates to:
  /// **'Выбран'**
  String get homeSelectedServer;

  /// No description provided for @smartSelectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Умный выбор сервера'**
  String get smartSelectionTitle;

  /// No description provided for @smartSelectionSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Автоматически выбрать лучший сервер'**
  String get smartSelectionSubtitle;

  /// No description provided for @smartSelectionFinding.
  ///
  /// In ru, this message translates to:
  /// **'Подбираем лучший сервер…'**
  String get smartSelectionFinding;

  /// No description provided for @smartSelectionUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подобрать сервер. Попробуйте ещё раз или выберите вручную.'**
  String get smartSelectionUnavailable;

  /// No description provided for @connectionErrorDisconnectFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось отключиться. Попробуйте ещё раз.'**
  String get connectionErrorDisconnectFailed;

  /// No description provided for @metricTime.
  ///
  /// In ru, this message translates to:
  /// **'Время'**
  String get metricTime;

  /// No description provided for @metricPing.
  ///
  /// In ru, this message translates to:
  /// **'Ping'**
  String get metricPing;

  /// No description provided for @metricTraffic.
  ///
  /// In ru, this message translates to:
  /// **'Трафик'**
  String get metricTraffic;

  /// No description provided for @serverHealthScoreValue.
  ///
  /// In ru, this message translates to:
  /// **'Рейтинг {score}'**
  String serverHealthScoreValue(int score);

  /// No description provided for @splitTitle.
  ///
  /// In ru, this message translates to:
  /// **'Раздельное туннелирование'**
  String get splitTitle;

  /// No description provided for @splitTooltipAddRule.
  ///
  /// In ru, this message translates to:
  /// **'Добавить правило'**
  String get splitTooltipAddRule;

  /// No description provided for @splitSectionPresets.
  ///
  /// In ru, this message translates to:
  /// **'Готовые наборы'**
  String get splitSectionPresets;

  /// No description provided for @splitSectionMyRules.
  ///
  /// In ru, this message translates to:
  /// **'Мои правила'**
  String get splitSectionMyRules;

  /// No description provided for @splitEmptyRules.
  ///
  /// In ru, this message translates to:
  /// **'Правил пока нет.\nПримените готовый набор или добавьте правило кнопкой «+».'**
  String get splitEmptyRules;

  /// No description provided for @splitNewRule.
  ///
  /// In ru, this message translates to:
  /// **'Новое правило'**
  String get splitNewRule;

  /// No description provided for @splitEditRule.
  ///
  /// In ru, this message translates to:
  /// **'Изменить правило'**
  String get splitEditRule;

  /// No description provided for @splitFieldPattern.
  ///
  /// In ru, this message translates to:
  /// **'Паттерн'**
  String get splitFieldPattern;

  /// No description provided for @splitFieldType.
  ///
  /// In ru, this message translates to:
  /// **'Тип правила'**
  String get splitFieldType;

  /// No description provided for @splitFieldAction.
  ///
  /// In ru, this message translates to:
  /// **'Действие'**
  String get splitFieldAction;

  /// No description provided for @splitPatternRequired.
  ///
  /// In ru, this message translates to:
  /// **'Введите паттерн'**
  String get splitPatternRequired;

  /// No description provided for @ruleTypeDomain.
  ///
  /// In ru, this message translates to:
  /// **'Точный домен'**
  String get ruleTypeDomain;

  /// No description provided for @ruleTypeDomainSuffix.
  ///
  /// In ru, this message translates to:
  /// **'Домен и поддомены'**
  String get ruleTypeDomainSuffix;

  /// No description provided for @ruleTypeKeyword.
  ///
  /// In ru, this message translates to:
  /// **'Ключевое слово'**
  String get ruleTypeKeyword;

  /// No description provided for @ruleTypeRegex.
  ///
  /// In ru, this message translates to:
  /// **'Regex'**
  String get ruleTypeRegex;

  /// No description provided for @ruleTypeCidr.
  ///
  /// In ru, this message translates to:
  /// **'IP / CIDR'**
  String get ruleTypeCidr;

  /// No description provided for @ruleTypeGeoip.
  ///
  /// In ru, this message translates to:
  /// **'Частные IP (GeoIP)'**
  String get ruleTypeGeoip;

  /// No description provided for @ruleGeoipCountriesUnsupported.
  ///
  /// In ru, this message translates to:
  /// **'Коды стран пропускаются. Используйте набор правил .srs.'**
  String get ruleGeoipCountriesUnsupported;

  /// No description provided for @ruleTypeApp.
  ///
  /// In ru, this message translates to:
  /// **'Приложение (Android)'**
  String get ruleTypeApp;

  /// No description provided for @ruleTypeDomainHint.
  ///
  /// In ru, this message translates to:
  /// **'например: vk.com'**
  String get ruleTypeDomainHint;

  /// No description provided for @ruleTypeDomainSuffixHint.
  ///
  /// In ru, this message translates to:
  /// **'например: google.com'**
  String get ruleTypeDomainSuffixHint;

  /// No description provided for @ruleTypeKeywordHint.
  ///
  /// In ru, this message translates to:
  /// **'например: youtube'**
  String get ruleTypeKeywordHint;

  /// No description provided for @ruleTypeRegexHint.
  ///
  /// In ru, this message translates to:
  /// **'например: ^ads\\d*\\.'**
  String get ruleTypeRegexHint;

  /// No description provided for @ruleTypeCidrHint.
  ///
  /// In ru, this message translates to:
  /// **'например: 192.168.1.0/24'**
  String get ruleTypeCidrHint;

  /// No description provided for @ruleTypeGeoipHint.
  ///
  /// In ru, this message translates to:
  /// **'private'**
  String get ruleTypeGeoipHint;

  /// No description provided for @ruleTypeAppHint.
  ///
  /// In ru, this message translates to:
  /// **'например: com.example.app'**
  String get ruleTypeAppHint;

  /// No description provided for @ruleTypeProcess.
  ///
  /// In ru, this message translates to:
  /// **'Программа на компьютере'**
  String get ruleTypeProcess;

  /// No description provided for @ruleTypeProcessHint.
  ///
  /// In ru, this message translates to:
  /// **'например: steam.exe'**
  String get ruleTypeProcessHint;

  /// No description provided for @ruleActionProxy.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN'**
  String get ruleActionProxy;

  /// No description provided for @ruleActionDirect.
  ///
  /// In ru, this message translates to:
  /// **'Напрямую'**
  String get ruleActionDirect;

  /// No description provided for @ruleActionBlock.
  ///
  /// In ru, this message translates to:
  /// **'Блокировать'**
  String get ruleActionBlock;

  /// No description provided for @ruleActionServer.
  ///
  /// In ru, this message translates to:
  /// **'Через сервер'**
  String get ruleActionServer;

  /// No description provided for @ruleSourcePreset.
  ///
  /// In ru, this message translates to:
  /// **'набор'**
  String get ruleSourcePreset;

  /// No description provided for @ruleEnabledSemantic.
  ///
  /// In ru, this message translates to:
  /// **'Правило {pattern} активно'**
  String ruleEnabledSemantic(String pattern);

  /// No description provided for @ruleDisabledSemantic.
  ///
  /// In ru, this message translates to:
  /// **'Правило {pattern} выключено'**
  String ruleDisabledSemantic(String pattern);

  /// No description provided for @splitTooltipDeleteRule.
  ///
  /// In ru, this message translates to:
  /// **'Удалить правило'**
  String get splitTooltipDeleteRule;

  /// No description provided for @splitTooltipApplyPreset.
  ///
  /// In ru, this message translates to:
  /// **'Применить набор'**
  String get splitTooltipApplyPreset;

  /// No description provided for @splitTooltipRemovePreset.
  ///
  /// In ru, this message translates to:
  /// **'Убрать набор'**
  String get splitTooltipRemovePreset;

  /// No description provided for @presetDomainsSuffix.
  ///
  /// In ru, this message translates to:
  /// **'{count} дом.'**
  String presetDomainsSuffix(int count);

  /// No description provided for @presetRuDirectTitle.
  ///
  /// In ru, this message translates to:
  /// **'Российские сайты'**
  String get presetRuDirectTitle;

  /// No description provided for @presetRuDirectDescription.
  ///
  /// In ru, this message translates to:
  /// **'RU-ресурсы идут напрямую, без туннеля'**
  String get presetRuDirectDescription;

  /// No description provided for @presetBlockedProxyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заблокированные ресурсы'**
  String get presetBlockedProxyTitle;

  /// No description provided for @presetBlockedProxyDescription.
  ///
  /// In ru, this message translates to:
  /// **'Через туннель всегда, независимо от страны'**
  String get presetBlockedProxyDescription;

  /// No description provided for @presetAdsBlockTitle.
  ///
  /// In ru, this message translates to:
  /// **'Реклама и трекеры'**
  String get presetAdsBlockTitle;

  /// No description provided for @presetAdsBlockDescription.
  ///
  /// In ru, this message translates to:
  /// **'Блокировка рекламных доменов'**
  String get presetAdsBlockDescription;

  /// No description provided for @presetSocialProxyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Социальные сети'**
  String get presetSocialProxyTitle;

  /// No description provided for @presetSocialProxyDescription.
  ///
  /// In ru, this message translates to:
  /// **'Соцсети всегда через туннель'**
  String get presetSocialProxyDescription;

  /// No description provided for @splitErrorLoadFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить правила'**
  String get splitErrorLoadFailed;

  /// No description provided for @splitErrorSaveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить правила'**
  String get splitErrorSaveFailed;

  /// No description provided for @splitErrorRuleNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Правило не найдено'**
  String get splitErrorRuleNotFound;

  /// No description provided for @splitErrorPresetUnknown.
  ///
  /// In ru, this message translates to:
  /// **'Неизвестный набор правил'**
  String get splitErrorPresetUnknown;

  /// No description provided for @splitErrorNoProviderRules.
  ///
  /// In ru, this message translates to:
  /// **'В подписке нет применимых правил'**
  String get splitErrorNoProviderRules;

  /// No description provided for @splitErrorLimitReached.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут лимит правил ({limit})'**
  String splitErrorLimitReached(int limit);

  /// No description provided for @splitErrorPatternTooShort.
  ///
  /// In ru, this message translates to:
  /// **'Паттерн слишком короткий (минимум {min} символа)'**
  String splitErrorPatternTooShort(int min);

  /// No description provided for @splitErrorPatternTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Паттерн слишком длинный (максимум {max} символов)'**
  String splitErrorPatternTooLong(int max);

  /// No description provided for @splitErrorPatternEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Паттерн пуст после нормализации'**
  String get splitErrorPatternEmpty;

  /// No description provided for @splitErrorDuplicate.
  ///
  /// In ru, this message translates to:
  /// **'Такое правило уже существует'**
  String get splitErrorDuplicate;

  /// No description provided for @splitErrorInvalidRegex.
  ///
  /// In ru, this message translates to:
  /// **'Некорректное регулярное выражение'**
  String get splitErrorInvalidRegex;

  /// No description provided for @splitErrorInvalidDomain.
  ///
  /// In ru, this message translates to:
  /// **'Ожидается домен, например vk.com'**
  String get splitErrorInvalidDomain;

  /// No description provided for @splitErrorInvalidKeyword.
  ///
  /// In ru, this message translates to:
  /// **'Ключевое слово: буквы, цифры, точки и дефисы'**
  String get splitErrorInvalidKeyword;

  /// No description provided for @splitErrorInvalidGeoip.
  ///
  /// In ru, this message translates to:
  /// **'Введите private. Для стран используйте набор правил .srs.'**
  String get splitErrorInvalidGeoip;

  /// No description provided for @splitErrorInvalidPackage.
  ///
  /// In ru, this message translates to:
  /// **'Ожидается имя пакета, например com.example.app'**
  String get splitErrorInvalidPackage;

  /// No description provided for @splitErrorInvalidProcess.
  ///
  /// In ru, this message translates to:
  /// **'Ожидается имя процесса, например steam.exe'**
  String get splitErrorInvalidProcess;

  /// No description provided for @splitErrorInvalidPathPattern.
  ///
  /// In ru, this message translates to:
  /// **'Некорректная маска папки программы'**
  String get splitErrorInvalidPathPattern;

  /// No description provided for @splitErrorInvalidCidr.
  ///
  /// In ru, this message translates to:
  /// **'Некорректный IP/CIDR (пример: 192.168.1.0/24)'**
  String get splitErrorInvalidCidr;

  /// No description provided for @splitErrorReloadFailed.
  ///
  /// In ru, this message translates to:
  /// **'Правила сохранены, но применить их к активному соединению не удалось'**
  String get splitErrorReloadFailed;

  /// No description provided for @splitErrorRulesAfterReconnect.
  ///
  /// In ru, this message translates to:
  /// **'Правила сохранены и заработают после переподключения: текущее подключение их не принимает'**
  String get splitErrorRulesAfterReconnect;

  /// No description provided for @splitErrorRulesUnsupportedByCore.
  ///
  /// In ru, this message translates to:
  /// **'Правила сохранены, но с ними подключение не заработает: ядро выбрано вручную и эти правила не умеет. Выберите другое ядро в Настройках или уберите эти правила'**
  String get splitErrorRulesUnsupportedByCore;

  /// No description provided for @subTooltipRefresh.
  ///
  /// In ru, this message translates to:
  /// **'Обновить подписку'**
  String get subTooltipRefresh;

  /// No description provided for @subTooltipAdd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить подписку'**
  String get subTooltipAdd;

  /// No description provided for @subTooltipRemove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить подписку'**
  String get subTooltipRemove;

  /// No description provided for @subRemoveTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить подписку?'**
  String get subRemoveTitle;

  /// No description provided for @subRemoveBody.
  ///
  /// In ru, this message translates to:
  /// **'Серверы подписки пропадут из списка. Если VPN подключён, он будет отключён.'**
  String get subRemoveBody;

  /// No description provided for @subRemoveConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get subRemoveConfirm;

  /// No description provided for @subRemoved.
  ///
  /// In ru, this message translates to:
  /// **'Подписка удалена'**
  String get subRemoved;

  /// No description provided for @subSectionServers.
  ///
  /// In ru, this message translates to:
  /// **'Серверы'**
  String get subSectionServers;

  /// No description provided for @subEmptyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подписка не добавлена'**
  String get subEmptyTitle;

  /// No description provided for @subEmptyHint.
  ///
  /// In ru, this message translates to:
  /// **'Получите ссылку у провайдера и добавьте её здесь'**
  String get subEmptyHint;

  /// No description provided for @subAddButton.
  ///
  /// In ru, this message translates to:
  /// **'Добавить подписку'**
  String get subAddButton;

  /// No description provided for @subDefaultTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подписка'**
  String get subDefaultTitle;

  /// No description provided for @subCopied.
  ///
  /// In ru, this message translates to:
  /// **'Скопировано: {value}'**
  String subCopied(String value);

  /// No description provided for @subConnectingTo.
  ///
  /// In ru, this message translates to:
  /// **'Подключение к «{node}»…'**
  String subConnectingTo(String node);

  /// No description provided for @subConnectFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось подключиться к «{node}»'**
  String subConnectFailed(String node);

  /// No description provided for @subProviderRulesApplied.
  ///
  /// In ru, this message translates to:
  /// **'Правила провайдера применены ({count})'**
  String subProviderRulesApplied(int count);

  /// No description provided for @subDialogAddTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавить подписку'**
  String get subDialogAddTitle;

  /// No description provided for @subDialogHint.
  ///
  /// In ru, this message translates to:
  /// **'Вставьте ссылку от провайдера или отсканируйте QR-код.'**
  String get subDialogHint;

  /// No description provided for @subDialogFieldLabel.
  ///
  /// In ru, this message translates to:
  /// **'URL подписки'**
  String get subDialogFieldLabel;

  /// No description provided for @subDialogFieldHint.
  ///
  /// In ru, this message translates to:
  /// **'https://provider.example/sub'**
  String get subDialogFieldHint;

  /// No description provided for @subDialogLoad.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить'**
  String get subDialogLoad;

  /// No description provided for @subPasteAndLoad.
  ///
  /// In ru, this message translates to:
  /// **'Вставить и загрузить'**
  String get subPasteAndLoad;

  /// No description provided for @subPasteTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Вставить из буфера'**
  String get subPasteTooltip;

  /// No description provided for @subScanQrButton.
  ///
  /// In ru, this message translates to:
  /// **'Сканировать QR-код'**
  String get subScanQrButton;

  /// No description provided for @subFileButton.
  ///
  /// In ru, this message translates to:
  /// **'Открыть файл'**
  String get subFileButton;

  /// No description provided for @subFileInvalid.
  ///
  /// In ru, this message translates to:
  /// **'В файле нет ссылки на подписку.'**
  String get subFileInvalid;

  /// No description provided for @subTvShareButton.
  ///
  /// In ru, this message translates to:
  /// **'Принять с телефона по QR'**
  String get subTvShareButton;

  /// No description provided for @subQrScannerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сканер QR-кода'**
  String get subQrScannerTitle;

  /// No description provided for @subQrScannerHint.
  ///
  /// In ru, this message translates to:
  /// **'Наведите камеру на QR-код подписки или экран телевизора'**
  String get subQrScannerHint;

  /// No description provided for @subQrInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Этот QR-код не содержит ссылку на подписку'**
  String get subQrInvalid;

  /// No description provided for @subQrCameraDenied.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступа к камере. Разрешите камеру в настройках.'**
  String get subQrCameraDenied;

  /// No description provided for @subTvReceiveTitle.
  ///
  /// In ru, this message translates to:
  /// **'Принять с телефона по QR'**
  String get subTvReceiveTitle;

  /// No description provided for @subTvReceiveHint.
  ///
  /// In ru, this message translates to:
  /// **'Откройте Fetu на телефоне и отсканируйте этот код.'**
  String get subTvReceiveHint;

  /// No description provided for @subTvReceiveWaiting.
  ///
  /// In ru, this message translates to:
  /// **'Ожидаем подписку с телефона…'**
  String get subTvReceiveWaiting;

  /// No description provided for @subTvReceiveNoNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Подключите устройство к домашней Wi-Fi или проводной сети'**
  String get subTvReceiveNoNetwork;

  /// No description provided for @subTvSendTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отправить на телевизор'**
  String get subTvSendTitle;

  /// No description provided for @subTvSendHint.
  ///
  /// In ru, this message translates to:
  /// **'Выберите подписку для телевизора или вставьте отдельный ключ.'**
  String get subTvSendHint;

  /// No description provided for @subTvTargetAddress.
  ///
  /// In ru, this message translates to:
  /// **'Адрес ТВ: {address}'**
  String subTvTargetAddress(String address);

  /// No description provided for @subTvTargetPublicWarning.
  ///
  /// In ru, this message translates to:
  /// **'Этот адрес не из вашей домашней сети. Отправляйте, только если уверены, что это ваш ТВ.'**
  String get subTvTargetPublicWarning;

  /// No description provided for @subImportLinkLookalikeWarning.
  ///
  /// In ru, this message translates to:
  /// **'Внимание: в адресе необычные символы, он может подделывать другой сайт. Добавляйте, только если доверяете источнику.'**
  String get subImportLinkLookalikeWarning;

  /// No description provided for @subTvSendOtherUrl.
  ///
  /// In ru, this message translates to:
  /// **'Отправить другую ссылку'**
  String get subTvSendOtherUrl;

  /// No description provided for @subTvSendOneDeviceNote.
  ///
  /// In ru, this message translates to:
  /// **'Если провайдер выдаёт 1 ключ на 1 устройство, вставьте отдельный ключ для ТВ.'**
  String get subTvSendOneDeviceNote;

  /// No description provided for @subTvIssueNewTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выдать отдельный ключ для этого устройства'**
  String get subTvIssueNewTitle;

  /// No description provided for @subTvIssueNewHint.
  ///
  /// In ru, this message translates to:
  /// **'Займёт свободное место вашего тарифа. Свои настройки и учёт трафика, ключ работает только на одном устройстве.'**
  String get subTvIssueNewHint;

  /// No description provided for @subTvDeviceNameLabel.
  ///
  /// In ru, this message translates to:
  /// **'Название устройства'**
  String get subTvDeviceNameLabel;

  /// No description provided for @subTvDeviceNameHint.
  ///
  /// In ru, this message translates to:
  /// **'Например: Телевизор в гостиной'**
  String get subTvDeviceNameHint;

  /// No description provided for @subTvNoFreeSlot.
  ///
  /// In ru, this message translates to:
  /// **'Все места тарифа заняты. Выберите устройство, которое нужно заменить.'**
  String get subTvNoFreeSlot;

  /// No description provided for @subTvPickReplace.
  ///
  /// In ru, this message translates to:
  /// **'Выберите устройство для замены'**
  String get subTvPickReplace;

  /// No description provided for @subTvIssueNotAllowed.
  ///
  /// In ru, this message translates to:
  /// **'Этот ключ не может добавлять устройства. Откройте приложение с основным ключом тарифа.'**
  String get subTvIssueNotAllowed;

  /// No description provided for @subTvIssueUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось получить ключ для нового устройства. Проверьте интернет и повторите.'**
  String get subTvIssueUnavailable;

  /// No description provided for @subTvSendButton.
  ///
  /// In ru, this message translates to:
  /// **'Отправить на ТВ'**
  String get subTvSendButton;

  /// No description provided for @subTvSendSuccess.
  ///
  /// In ru, this message translates to:
  /// **'Подписка отправлена на телевизор'**
  String get subTvSendSuccess;

  /// No description provided for @subImportLinkTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавить подписку?'**
  String get subImportLinkTitle;

  /// No description provided for @subImportLinkBody.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка пришла из внешнего приложения. Адрес подписки: {host}'**
  String subImportLinkBody(String host);

  /// No description provided for @subImportLinkConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get subImportLinkConfirm;

  /// No description provided for @subImportLinkAdded.
  ///
  /// In ru, this message translates to:
  /// **'Подписка добавлена'**
  String get subImportLinkAdded;

  /// No description provided for @subTvSendUnreachable.
  ///
  /// In ru, this message translates to:
  /// **'Телевизор не отвечает. Проверьте, что телефон и ТВ в одной сети Wi-Fi.'**
  String get subTvSendUnreachable;

  /// No description provided for @subTvSendRejected.
  ///
  /// In ru, this message translates to:
  /// **'Телевизор отклонил ссылку. Проверьте корректность URL.'**
  String get subTvSendRejected;

  /// No description provided for @subClipboardEmpty.
  ///
  /// In ru, this message translates to:
  /// **'В буфере обмена нет ссылки на подписку'**
  String get subClipboardEmpty;

  /// No description provided for @subCopiedSafely.
  ///
  /// In ru, this message translates to:
  /// **'Скопировано'**
  String get subCopiedSafely;

  /// No description provided for @subLinkCopiedSafely.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка скопирована. Храните её как ключ доступа.'**
  String get subLinkCopiedSafely;

  /// No description provided for @subTooltipRefreshShort.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get subTooltipRefreshShort;

  /// No description provided for @subTooltipRemoveShort.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get subTooltipRemoveShort;

  /// No description provided for @subTooltipMoreActions.
  ///
  /// In ru, this message translates to:
  /// **'Ещё действия'**
  String get subTooltipMoreActions;

  /// No description provided for @subActionRemove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить подписку'**
  String get subActionRemove;

  /// No description provided for @subTooltipAddShort.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get subTooltipAddShort;

  /// No description provided for @subUrlEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Введите URL подписки'**
  String get subUrlEmpty;

  /// No description provided for @subUrlScheme.
  ///
  /// In ru, this message translates to:
  /// **'Поддерживаются https:// ссылки'**
  String get subUrlScheme;

  /// No description provided for @accountPlanNotSpecified.
  ///
  /// In ru, this message translates to:
  /// **'Тариф не указан'**
  String get accountPlanNotSpecified;

  /// No description provided for @accountExpiredLabel.
  ///
  /// In ru, this message translates to:
  /// **'истёк'**
  String get accountExpiredLabel;

  /// No description provided for @accountDevices.
  ///
  /// In ru, this message translates to:
  /// **'Устройства: {used} из {max}'**
  String accountDevices(int used, int max);

  /// No description provided for @accountBalance.
  ///
  /// In ru, this message translates to:
  /// **'Баланс: {value}'**
  String accountBalance(String value);

  /// No description provided for @accountValidUntil.
  ///
  /// In ru, this message translates to:
  /// **'Действует до {date}'**
  String accountValidUntil(String date);

  /// No description provided for @trafficUnlimited.
  ///
  /// In ru, this message translates to:
  /// **'безлимит'**
  String get trafficUnlimited;

  /// No description provided for @trafficOutOf.
  ///
  /// In ru, this message translates to:
  /// **'из'**
  String get trafficOutOf;

  /// No description provided for @unitBytes.
  ///
  /// In ru, this message translates to:
  /// **'Б'**
  String get unitBytes;

  /// No description provided for @unitKilobytes.
  ///
  /// In ru, this message translates to:
  /// **'КБ'**
  String get unitKilobytes;

  /// No description provided for @unitMegabytes.
  ///
  /// In ru, this message translates to:
  /// **'МБ'**
  String get unitMegabytes;

  /// No description provided for @unitGigabytes.
  ///
  /// In ru, this message translates to:
  /// **'ГБ'**
  String get unitGigabytes;

  /// No description provided for @providerRulesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Правила провайдера: {count}'**
  String providerRulesTitle(int count);

  /// No description provided for @providerRulesSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Раздельное туннелирование из подписки'**
  String get providerRulesSubtitle;

  /// No description provided for @nodeConnect.
  ///
  /// In ru, this message translates to:
  /// **'Подключить'**
  String get nodeConnect;

  /// No description provided for @subTooltipHideAnnouncement.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть объявление'**
  String get subTooltipHideAnnouncement;

  /// No description provided for @subTooltipCopy.
  ///
  /// In ru, this message translates to:
  /// **'Копировать'**
  String get subTooltipCopy;

  /// No description provided for @subErrorEnterUrl.
  ///
  /// In ru, this message translates to:
  /// **'Введите URL подписки'**
  String get subErrorEnterUrl;

  /// No description provided for @subErrorNoUpdateUrl.
  ///
  /// In ru, this message translates to:
  /// **'URL обновления не задан'**
  String get subErrorNoUpdateUrl;

  /// No description provided for @subErrorNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Сеть недоступна или сервер подписки не ответил'**
  String get subErrorNetwork;

  /// No description provided for @subErrorServerError.
  ///
  /// In ru, this message translates to:
  /// **'Сервер подписки временно недоступен — попробуйте позже'**
  String get subErrorServerError;

  /// No description provided for @subErrorAccessDenied.
  ///
  /// In ru, this message translates to:
  /// **'Доступ к подписке отклонён (проверьте лимит устройств или статус ключа)'**
  String get subErrorAccessDenied;

  /// No description provided for @subErrorNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Подписка не найдена или ссылка устарела'**
  String get subErrorNotFound;

  /// No description provided for @subErrorLoadFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить подписку'**
  String get subErrorLoadFailed;

  /// No description provided for @subErrorBroken.
  ///
  /// In ru, this message translates to:
  /// **'Сохранённая подписка повреждена'**
  String get subErrorBroken;

  /// No description provided for @subErrorSaveFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить подписку'**
  String get subErrorSaveFailed;

  /// No description provided for @subErrorInvalidKey.
  ///
  /// In ru, this message translates to:
  /// **'Некорректный ключ подписки (проверьте Base64 и длину)'**
  String get subErrorInvalidKey;

  /// No description provided for @subErrorExpired.
  ///
  /// In ru, this message translates to:
  /// **'Подписка истекла'**
  String get subErrorExpired;

  /// No description provided for @subErrorOutdatedVersion.
  ///
  /// In ru, this message translates to:
  /// **'Устаревшая версия формата подписки'**
  String get subErrorOutdatedVersion;

  /// No description provided for @subErrorNoNodes.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступных серверов'**
  String get subErrorNoNodes;

  /// No description provided for @subErrorInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Некорректная подписка'**
  String get subErrorInvalid;

  /// No description provided for @subErrorSignature.
  ///
  /// In ru, this message translates to:
  /// **'Подпись подписки невалидна'**
  String get subErrorSignature;

  /// No description provided for @subErrorSignatureRequired.
  ///
  /// In ru, this message translates to:
  /// **'Обновление пришло без подписи. Переимпортируйте подписку по новой ссылке от провайдера.'**
  String get subErrorSignatureRequired;

  /// No description provided for @subBundleUnsupportedParameters.
  ///
  /// In ru, this message translates to:
  /// **'Подписка, которую вы открываете, зашифрована неподдерживаемыми параметрами.'**
  String get subBundleUnsupportedParameters;

  /// No description provided for @realDelaySectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверка соединения'**
  String get realDelaySectionTitle;

  /// No description provided for @realDelayReady.
  ///
  /// In ru, this message translates to:
  /// **'Замер отклика через активный VPN'**
  String get realDelayReady;

  /// No description provided for @realDelayProbing.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем соединение…'**
  String get realDelayProbing;

  /// No description provided for @realDelayMeasure.
  ///
  /// In ru, this message translates to:
  /// **'Проверить'**
  String get realDelayMeasure;

  /// No description provided for @realDelayRecheck.
  ///
  /// In ru, this message translates to:
  /// **'Проверить снова'**
  String get realDelayRecheck;

  /// No description provided for @realDelayValue.
  ///
  /// In ru, this message translates to:
  /// **'{ms} мс'**
  String realDelayValue(int ms);

  /// No description provided for @realDelayFailed.
  ///
  /// In ru, this message translates to:
  /// **'Сервер не ответил на проверку'**
  String get realDelayFailed;

  /// No description provided for @realDelayNoTunnel.
  ///
  /// In ru, this message translates to:
  /// **'Подключитесь к серверу, чтобы проверить'**
  String get realDelayNoTunnel;

  /// No description provided for @telemetrySection.
  ///
  /// In ru, this message translates to:
  /// **'Состояние туннеля'**
  String get telemetrySection;

  /// No description provided for @telemetryTunnelMode.
  ///
  /// In ru, this message translates to:
  /// **'Ядро'**
  String get telemetryTunnelMode;

  /// No description provided for @telemetryPlatform.
  ///
  /// In ru, this message translates to:
  /// **'Платформа'**
  String get telemetryPlatform;

  /// No description provided for @telemetryNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Сеть'**
  String get telemetryNetwork;

  /// No description provided for @telemetryNetworkCaptive.
  ///
  /// In ru, this message translates to:
  /// **'{network} (нужна авторизация)'**
  String telemetryNetworkCaptive(String network);

  /// No description provided for @telemetryRoutingMode.
  ///
  /// In ru, this message translates to:
  /// **'Маршрутизация'**
  String get telemetryRoutingMode;

  /// No description provided for @telemetryLastError.
  ///
  /// In ru, this message translates to:
  /// **'Последняя ошибка'**
  String get telemetryLastError;

  /// No description provided for @telemetryLatency.
  ///
  /// In ru, this message translates to:
  /// **'Задержка (ping)'**
  String get telemetryLatency;

  /// No description provided for @telemetryLatencyValue.
  ///
  /// In ru, this message translates to:
  /// **'{ms} мс'**
  String telemetryLatencyValue(int ms);

  /// No description provided for @telemetryDownload.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка'**
  String get telemetryDownload;

  /// No description provided for @telemetryUpload.
  ///
  /// In ru, this message translates to:
  /// **'Отдача'**
  String get telemetryUpload;

  /// No description provided for @telemetryDuration.
  ///
  /// In ru, this message translates to:
  /// **'Время сессии'**
  String get telemetryDuration;

  /// No description provided for @telemetrySplitRules.
  ///
  /// In ru, this message translates to:
  /// **'Правила'**
  String get telemetrySplitRules;

  /// No description provided for @telemetrySplitRulesValue.
  ///
  /// In ru, this message translates to:
  /// **'{active} активных из {total}'**
  String telemetrySplitRulesValue(int active, int total);

  /// No description provided for @telemetrySubscription.
  ///
  /// In ru, this message translates to:
  /// **'Подписка'**
  String get telemetrySubscription;

  /// No description provided for @telemetrySubscriptionValue.
  ///
  /// In ru, this message translates to:
  /// **'{provider} · {nodes, plural, one{{nodes} сервер} few{{nodes} сервера} many{{nodes} серверов} other{{nodes} серв.}}'**
  String telemetrySubscriptionValue(String provider, int nodes);

  /// No description provided for @telemetrySubscriptionNodesOnly.
  ///
  /// In ru, this message translates to:
  /// **'{nodes, plural, one{{nodes} сервер} few{{nodes} сервера} many{{nodes} серверов} other{{nodes} серв.}}'**
  String telemetrySubscriptionNodesOnly(int nodes);

  /// No description provided for @telemetryNoValue.
  ///
  /// In ru, this message translates to:
  /// **'—'**
  String get telemetryNoValue;

  /// No description provided for @reportSection.
  ///
  /// In ru, this message translates to:
  /// **'Диагностический отчёт'**
  String get reportSection;

  /// No description provided for @reportCopy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать'**
  String get reportCopy;

  /// No description provided for @reportShare.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get reportShare;

  /// No description provided for @reportCopied.
  ///
  /// In ru, this message translates to:
  /// **'Отчёт скопирован'**
  String get reportCopied;

  /// No description provided for @reportNote.
  ///
  /// In ru, this message translates to:
  /// **'Отчёт не содержит адресов серверов и другой приватной информации'**
  String get reportNote;

  /// No description provided for @tunnelModeMock.
  ///
  /// In ru, this message translates to:
  /// **'тест (mock)'**
  String get tunnelModeMock;

  /// No description provided for @reportLineGenerated.
  ///
  /// In ru, this message translates to:
  /// **'Отчёт от {date}'**
  String reportLineGenerated(String date);

  /// No description provided for @reportLineApp.
  ///
  /// In ru, this message translates to:
  /// **'Приложение: Fetu {version}'**
  String reportLineApp(String version);

  /// No description provided for @reportLinePlatform.
  ///
  /// In ru, this message translates to:
  /// **'Платформа: {platform}'**
  String reportLinePlatform(String platform);

  /// No description provided for @reportLineTunnel.
  ///
  /// In ru, this message translates to:
  /// **'Туннель: {state}, протокол: {protocol}'**
  String reportLineTunnel(String state, String protocol);

  /// No description provided for @reportLineTunnelNoProtocol.
  ///
  /// In ru, this message translates to:
  /// **'Туннель: {state}'**
  String reportLineTunnelNoProtocol(String state);

  /// No description provided for @reportLineError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка: {error}'**
  String reportLineError(String error);

  /// No description provided for @reportLineMetrics.
  ///
  /// In ru, this message translates to:
  /// **'Метрики: ↓ {down} / ↑ {up}, ping {ping} мс'**
  String reportLineMetrics(String down, String up, String ping);

  /// No description provided for @reportLineRealDelay.
  ///
  /// In ru, this message translates to:
  /// **'Задержка (HTTP 204): {value} мс'**
  String reportLineRealDelay(int value);

  /// No description provided for @reportLineRealDelayMissing.
  ///
  /// In ru, this message translates to:
  /// **'Задержка (HTTP 204): не измерялась'**
  String get reportLineRealDelayMissing;

  /// No description provided for @reportLineNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Сеть: {network}'**
  String reportLineNetwork(String network);

  /// No description provided for @reportLineRoutingMode.
  ///
  /// In ru, this message translates to:
  /// **'Маршрутизация: {mode} ({active} активных правил из {total})'**
  String reportLineRoutingMode(String mode, int active, int total);

  /// No description provided for @reportLineRules.
  ///
  /// In ru, this message translates to:
  /// **'Маршрутизация: {active} активных правил из {total}'**
  String reportLineRules(int active, int total);

  /// No description provided for @reportLineSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Подписка: {provider}, серверов: {nodes}'**
  String reportLineSubscription(String provider, int nodes);

  /// No description provided for @reportLineSubscriptionNodesOnly.
  ///
  /// In ru, this message translates to:
  /// **'Подписка: серверов: {nodes}'**
  String reportLineSubscriptionNodesOnly(int nodes);

  /// No description provided for @reportLineSubscriptionExpires.
  ///
  /// In ru, this message translates to:
  /// **'Подписка действительна до: {date}'**
  String reportLineSubscriptionExpires(String date);

  /// No description provided for @reportLineNoSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Подписка: не добавлена'**
  String get reportLineNoSubscription;

  /// No description provided for @reportLineCore.
  ///
  /// In ru, this message translates to:
  /// **'Ядро: {mode}'**
  String reportLineCore(String mode);

  /// No description provided for @reportLineCoreChoices.
  ///
  /// In ru, this message translates to:
  /// **'Выбор ядра: {entries}'**
  String reportLineCoreChoices(String entries);

  /// No description provided for @coreJournalEntry.
  ///
  /// In ru, this message translates to:
  /// **'{core} ({reason}) — {count}'**
  String coreJournalEntry(String core, String reason, int count);

  /// No description provided for @routingSectionMode.
  ///
  /// In ru, this message translates to:
  /// **'Что идёт через VPN?'**
  String get routingSectionMode;

  /// No description provided for @routingTabApps.
  ///
  /// In ru, this message translates to:
  /// **'Приложения'**
  String get routingTabApps;

  /// No description provided for @routingTabSites.
  ///
  /// In ru, this message translates to:
  /// **'Сайты'**
  String get routingTabSites;

  /// No description provided for @routingTabLists.
  ///
  /// In ru, this message translates to:
  /// **'Списки'**
  String get routingTabLists;

  /// No description provided for @routingAppsHintExcept.
  ///
  /// In ru, this message translates to:
  /// **'Задайте правила для отдельных приложений — они работают поверх общего режима и списков.'**
  String get routingAppsHintExcept;

  /// No description provided for @routingAppsHintOnly.
  ///
  /// In ru, this message translates to:
  /// **'Отметьте приложения, которые пойдут через VPN. Остальные работают напрямую.'**
  String get routingAppsHintOnly;

  /// No description provided for @routingSitesHintExcept.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте сайт или добавьте своё правило поверх общего режима.'**
  String get routingSitesHintExcept;

  /// No description provided for @routingSitesHintOnly.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте сайты, которые должны идти через VPN. Остальные — напрямую.'**
  String get routingSitesHintOnly;

  /// No description provided for @routingSummaryExceptions.
  ///
  /// In ru, this message translates to:
  /// **'Исключений: {count}'**
  String routingSummaryExceptions(int count);

  /// No description provided for @routingStrictNote.
  ///
  /// In ru, this message translates to:
  /// **'Включена полная защита: весь интернет идёт через VPN при любом режиме.'**
  String get routingStrictNote;

  /// No description provided for @routingModeGlobalTitle.
  ///
  /// In ru, this message translates to:
  /// **'Всё через VPN'**
  String get routingModeGlobalTitle;

  /// No description provided for @routingModeGlobalDesc.
  ///
  /// In ru, this message translates to:
  /// **'Весь интернет под защитой'**
  String get routingModeGlobalDesc;

  /// No description provided for @routingModeSmartTitle.
  ///
  /// In ru, this message translates to:
  /// **'Всё, кроме местного'**
  String get routingModeSmartTitle;

  /// No description provided for @routingModeSmartDesc.
  ///
  /// In ru, this message translates to:
  /// **'Банки и местные сайты — напрямую'**
  String get routingModeSmartDesc;

  /// No description provided for @routingModeSelectiveTitle.
  ///
  /// In ru, this message translates to:
  /// **'Только выбранное'**
  String get routingModeSelectiveTitle;

  /// No description provided for @routingModeSelectiveDesc.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN — только то, что отметите вы'**
  String get routingModeSelectiveDesc;

  /// No description provided for @routingModeGlobalShort.
  ///
  /// In ru, this message translates to:
  /// **'Всё'**
  String get routingModeGlobalShort;

  /// No description provided for @routingModeSmartShort.
  ///
  /// In ru, this message translates to:
  /// **'Кроме местного'**
  String get routingModeSmartShort;

  /// No description provided for @routingModeSelectiveShort.
  ///
  /// In ru, this message translates to:
  /// **'Выбранное'**
  String get routingModeSelectiveShort;

  /// No description provided for @routingModeEnabledNotice.
  ///
  /// In ru, this message translates to:
  /// **'Режим «{mode}» включён'**
  String routingModeEnabledNotice(String mode);

  /// No description provided for @routingModeRefreshHint.
  ///
  /// In ru, this message translates to:
  /// **'Открытые страницы и приложения обновите вручную.'**
  String get routingModeRefreshHint;

  /// No description provided for @providersRefreshDone.
  ///
  /// In ru, this message translates to:
  /// **'Подписки обновлены'**
  String get providersRefreshDone;

  /// No description provided for @providersRefreshPartial.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено {updated} из {total}'**
  String providersRefreshPartial(int updated, int total);

  /// No description provided for @providersRefreshFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновить подписки'**
  String get providersRefreshFailed;

  /// No description provided for @providersRefreshFailedHint.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте подключение и попробуйте ещё раз.'**
  String get providersRefreshFailedHint;

  /// No description provided for @providersRefreshEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Нечего обновлять'**
  String get providersRefreshEmpty;

  /// No description provided for @providersRefreshEmptyHint.
  ///
  /// In ru, this message translates to:
  /// **'У подписок нет ссылки для обновления.'**
  String get providersRefreshEmptyHint;

  /// No description provided for @providersRefreshWithHealth.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено · {reachable} из {total}'**
  String providersRefreshWithHealth(int reachable, int total);

  /// No description provided for @serverHealthCheckAction.
  ///
  /// In ru, this message translates to:
  /// **'Проверить серверы'**
  String get serverHealthCheckAction;

  /// No description provided for @serverHealthCheckingShort.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем серверы…'**
  String get serverHealthCheckingShort;

  /// No description provided for @serverHealthCheckingCount.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем: {count}'**
  String serverHealthCheckingCount(int count);

  /// No description provided for @serverHealthChecking.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем серверы… {done} из {total}'**
  String serverHealthChecking(int done, int total);

  /// No description provided for @serverHealthReachable.
  ///
  /// In ru, this message translates to:
  /// **'Отвечают: {count}'**
  String serverHealthReachable(int count);

  /// No description provided for @serverHealthUnreachable.
  ///
  /// In ru, this message translates to:
  /// **'Не отвечают: {count}'**
  String serverHealthUnreachable(int count);

  /// No description provided for @serverHealthUnsupported.
  ///
  /// In ru, this message translates to:
  /// **'Без проверки: {count}'**
  String serverHealthUnsupported(int count);

  /// No description provided for @serverHealthNoticeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверка серверов'**
  String get serverHealthNoticeTitle;

  /// No description provided for @serverHealthNoticeSummary.
  ///
  /// In ru, this message translates to:
  /// **'Отвечают: {reachable} из {total}. Не отвечают: {unreachable}. Без проверки: {unsupported}.'**
  String serverHealthNoticeSummary(
      int reachable, int total, int unreachable, int unsupported);

  /// No description provided for @serverHealthLegendHint.
  ///
  /// In ru, this message translates to:
  /// **'Зелёная точка — сервер отвечает, красная — не отвечает.'**
  String get serverHealthLegendHint;

  /// No description provided for @serverHealthNodeReachable.
  ///
  /// In ru, this message translates to:
  /// **'Сервер отвечает'**
  String get serverHealthNodeReachable;

  /// No description provided for @serverHealthNodeUnreachable.
  ///
  /// In ru, this message translates to:
  /// **'Сервер не отвечает'**
  String get serverHealthNodeUnreachable;

  /// No description provided for @serverHealthNodeUnsupported.
  ///
  /// In ru, this message translates to:
  /// **'Сервер нельзя проверить без подключения'**
  String get serverHealthNodeUnsupported;

  /// No description provided for @serverHealthNodeChecking.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем сервер'**
  String get serverHealthNodeChecking;

  /// No description provided for @routingSectionPacks.
  ///
  /// In ru, this message translates to:
  /// **'Готовые пакеты'**
  String get routingSectionPacks;

  /// No description provided for @routingSectionProviderPacks.
  ///
  /// In ru, this message translates to:
  /// **'От вашего провайдера'**
  String get routingSectionProviderPacks;

  /// No description provided for @routingSectionSmartOptions.
  ///
  /// In ru, this message translates to:
  /// **'Умные настройки'**
  String get routingSectionSmartOptions;

  /// No description provided for @routingSectionQuickAdd.
  ///
  /// In ru, this message translates to:
  /// **'Проверить или добавить сайт'**
  String get routingSectionQuickAdd;

  /// No description provided for @routingSectionExceptions.
  ///
  /// In ru, this message translates to:
  /// **'Мои исключения'**
  String get routingSectionExceptions;

  /// No description provided for @routingSectionAdvanced.
  ///
  /// In ru, this message translates to:
  /// **'Расширенные правила'**
  String get routingSectionAdvanced;

  /// No description provided for @routingRegionLabel.
  ///
  /// In ru, this message translates to:
  /// **'Ваша страна'**
  String get routingRegionLabel;

  /// No description provided for @routingRegionGlobal.
  ///
  /// In ru, this message translates to:
  /// **'Весь мир'**
  String get routingRegionGlobal;

  /// No description provided for @routingRegionRu.
  ///
  /// In ru, this message translates to:
  /// **'Россия'**
  String get routingRegionRu;

  /// No description provided for @routingRegionTr.
  ///
  /// In ru, this message translates to:
  /// **'Турция'**
  String get routingRegionTr;

  /// No description provided for @routingRegionIr.
  ///
  /// In ru, this message translates to:
  /// **'Иран'**
  String get routingRegionIr;

  /// No description provided for @routingRegionCn.
  ///
  /// In ru, this message translates to:
  /// **'Китай'**
  String get routingRegionCn;

  /// No description provided for @routingRegionKz.
  ///
  /// In ru, this message translates to:
  /// **'Казахстан'**
  String get routingRegionKz;

  /// No description provided for @routingRegionBy.
  ///
  /// In ru, this message translates to:
  /// **'Беларусь'**
  String get routingRegionBy;

  /// No description provided for @routingRegionAe.
  ///
  /// In ru, this message translates to:
  /// **'ОАЭ'**
  String get routingRegionAe;

  /// No description provided for @routingBypassLanTitle.
  ///
  /// In ru, this message translates to:
  /// **'Домашняя сеть напрямую'**
  String get routingBypassLanTitle;

  /// No description provided for @routingBypassLanDesc.
  ///
  /// In ru, this message translates to:
  /// **'Роутер, принтеры и умный дом'**
  String get routingBypassLanDesc;

  /// No description provided for @routingSplitDnsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Умный DNS'**
  String get routingSplitDnsTitle;

  /// No description provided for @routingSplitDnsDesc.
  ///
  /// In ru, this message translates to:
  /// **'Ускоряет местные сайты и банки, сохраняя защиту остальных запросов'**
  String get routingSplitDnsDesc;

  /// No description provided for @routingRegionalDirectTitle.
  ///
  /// In ru, this message translates to:
  /// **'{region} — открывать напрямую'**
  String routingRegionalDirectTitle(String region);

  /// No description provided for @routingRegionalDirectDesc.
  ///
  /// In ru, this message translates to:
  /// **'Местные сайты и сервисы работают без VPN. Остальное — через VPN.'**
  String get routingRegionalDirectDesc;

  /// No description provided for @routingRegionalDirectDescApps.
  ///
  /// In ru, this message translates to:
  /// **'Сайты и приложения работают без VPN. Остальное — через VPN.'**
  String get routingRegionalDirectDescApps;

  /// No description provided for @routingRegionalDirectReady.
  ///
  /// In ru, this message translates to:
  /// **'Полные списки загружены'**
  String get routingRegionalDirectReady;

  /// No description provided for @routingRegionalDirectPending.
  ///
  /// In ru, this message translates to:
  /// **'Списки докачаются сами после подключения VPN'**
  String get routingRegionalDirectPending;

  /// No description provided for @routingRegionalDirectDownloading.
  ///
  /// In ru, this message translates to:
  /// **'Загружаем списки…'**
  String get routingRegionalDirectDownloading;

  /// No description provided for @routingRegionalDirectFailed.
  ///
  /// In ru, this message translates to:
  /// **'Списки докачаются при следующем подключении VPN'**
  String get routingRegionalDirectFailed;

  /// No description provided for @routingRegionalDirectOff.
  ///
  /// In ru, this message translates to:
  /// **'Выключено: весь трафик идёт через VPN'**
  String get routingRegionalDirectOff;

  /// No description provided for @routingRegionalDirectAppsCount.
  ///
  /// In ru, this message translates to:
  /// **'Приложений идут напрямую: {count}'**
  String routingRegionalDirectAppsCount(int count);

  /// No description provided for @routingRegionalDirectVpnVisible.
  ///
  /// In ru, this message translates to:
  /// **'Часть приложений всё равно может видеть, что VPN включён.'**
  String get routingRegionalDirectVpnVisible;

  /// No description provided for @routingPackFilesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Файлы:'**
  String get routingPackFilesTitle;

  /// No description provided for @routingPackRegionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сайты и банки ({region}) — напрямую'**
  String routingPackRegionTitle(String region);

  /// No description provided for @routingPackRegionDesc.
  ///
  /// In ru, this message translates to:
  /// **'GitHub · RoscomVPN и SagerNet (банки, Госуслуги, .ru)'**
  String get routingPackRegionDesc;

  /// No description provided for @routingPackAdsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Блокировка рекламы и трекеров'**
  String get routingPackAdsTitle;

  /// No description provided for @routingPackAdsDesc.
  ///
  /// In ru, this message translates to:
  /// **'Убирает навязчивые баннеры и слежку'**
  String get routingPackAdsDesc;

  /// No description provided for @routingPackAiTitle.
  ///
  /// In ru, this message translates to:
  /// **'AI-сервисы — через VPN'**
  String get routingPackAiTitle;

  /// No description provided for @routingPackAiDesc.
  ///
  /// In ru, this message translates to:
  /// **'GitHub · SagerNet (ChatGPT, Claude, Gemini)'**
  String get routingPackAiDesc;

  /// No description provided for @routingPackStreamingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Видео и соцсети — через VPN'**
  String get routingPackStreamingTitle;

  /// No description provided for @routingPackStreamingDesc.
  ///
  /// In ru, this message translates to:
  /// **'GitHub · SagerNet (YouTube, Instagram, Discord)'**
  String get routingPackStreamingDesc;

  /// No description provided for @routingPackProviderInlineTitle.
  ///
  /// In ru, this message translates to:
  /// **'Правила провайдера'**
  String get routingPackProviderInlineTitle;

  /// No description provided for @routingPackProviderInlineDesc.
  ///
  /// In ru, this message translates to:
  /// **'Список маршрутизации из вашей подписки'**
  String get routingPackProviderInlineDesc;

  /// No description provided for @routingPackProviderDefaultDesc.
  ///
  /// In ru, this message translates to:
  /// **'Автообновляемый список от провайдера'**
  String get routingPackProviderDefaultDesc;

  /// No description provided for @routingPackStatusReady.
  ///
  /// In ru, this message translates to:
  /// **'.srs готов'**
  String get routingPackStatusReady;

  /// No description provided for @routingPackStatusPending.
  ///
  /// In ru, this message translates to:
  /// **'загрузится при подключении'**
  String get routingPackStatusPending;

  /// No description provided for @routingPackStatusLkg.
  ///
  /// In ru, this message translates to:
  /// **'из кэша (LKG)'**
  String get routingPackStatusLkg;

  /// No description provided for @routingPackStatusFailed.
  ///
  /// In ru, this message translates to:
  /// **'ошибка загрузки'**
  String get routingPackStatusFailed;

  /// No description provided for @routingPackStatusInline.
  ///
  /// In ru, this message translates to:
  /// **'встроенный'**
  String get routingPackStatusInline;

  /// No description provided for @routingQuickInputHint.
  ///
  /// In ru, this message translates to:
  /// **'Найти или добавить сайт (sber.ru, ютуб)'**
  String get routingQuickInputHint;

  /// No description provided for @routingCheckResultProxy.
  ///
  /// In ru, this message translates to:
  /// **'{domain} сейчас идёт через VPN'**
  String routingCheckResultProxy(String domain);

  /// No description provided for @routingCheckResultDirect.
  ///
  /// In ru, this message translates to:
  /// **'{domain} сейчас идёт напрямую'**
  String routingCheckResultDirect(String domain);

  /// No description provided for @routingCheckResultBlock.
  ///
  /// In ru, this message translates to:
  /// **'{domain} сейчас заблокирован'**
  String routingCheckResultBlock(String domain);

  /// No description provided for @routingCheckSourceUser.
  ///
  /// In ru, this message translates to:
  /// **'по вашему правилу'**
  String get routingCheckSourceUser;

  /// No description provided for @routingCheckSourcePack.
  ///
  /// In ru, this message translates to:
  /// **'по пакету «{pack}»'**
  String routingCheckSourcePack(String pack);

  /// No description provided for @routingCheckSourceMode.
  ///
  /// In ru, this message translates to:
  /// **'по выбранному режиму'**
  String get routingCheckSourceMode;

  /// No description provided for @routingQuickActionProxy.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN'**
  String get routingQuickActionProxy;

  /// No description provided for @routingQuickActionDirect.
  ///
  /// In ru, this message translates to:
  /// **'Напрямую'**
  String get routingQuickActionDirect;

  /// No description provided for @routingQuickActionBlock.
  ///
  /// In ru, this message translates to:
  /// **'Заблокировать'**
  String get routingQuickActionBlock;

  /// No description provided for @routingServiceGroupHint.
  ///
  /// In ru, this message translates to:
  /// **'Распознан сервис {service} — будут добавлены все {count} доменов и CDN'**
  String routingServiceGroupHint(String service, int count);

  /// No description provided for @routingQuickAdded.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено: {target}'**
  String routingQuickAdded(String target);

  /// No description provided for @routingProviderSuggestionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Провайдер предлагает другие настройки раздельного туннеля. Применить их?'**
  String get routingProviderSuggestionTitle;

  /// No description provided for @routingProviderSuggestionApply.
  ///
  /// In ru, this message translates to:
  /// **'Применить настройки провайдера'**
  String get routingProviderSuggestionApply;

  /// No description provided for @routingProviderSuggestionKeep.
  ///
  /// In ru, this message translates to:
  /// **'Оставить мои'**
  String get routingProviderSuggestionKeep;

  /// No description provided for @routingRulesSkippedOnLoad.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прочитать сохранённые правила: пропущено или исправлено записей — {count}. Проверьте список правил заново.'**
  String routingRulesSkippedOnLoad(int count);

  /// No description provided for @routingInlineLimitOverflow.
  ///
  /// In ru, this message translates to:
  /// **'Не все правила поместились в лимит: пропущено записей — {dropped} (лимит {limit}). Сократите список или выключите часть правил.'**
  String routingInlineLimitOverflow(int dropped, int limit);

  /// No description provided for @routingEmptyExceptions.
  ///
  /// In ru, this message translates to:
  /// **'Пока пусто. Добавьте сайт выше.'**
  String get routingEmptyExceptions;

  /// No description provided for @networkRoamingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сети и роуминг'**
  String get networkRoamingTitle;

  /// No description provided for @networkRoamingSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Умная смена сети и Wi-Fi'**
  String get networkRoamingSubtitle;

  /// No description provided for @networkRoamingAutoNote.
  ///
  /// In ru, this message translates to:
  /// **'Выбор сети, канала и MTU Fetu делает сам'**
  String get networkRoamingAutoNote;

  /// No description provided for @networkKindShortWifi.
  ///
  /// In ru, this message translates to:
  /// **'Wi-Fi'**
  String get networkKindShortWifi;

  /// No description provided for @networkKindShortCellular.
  ///
  /// In ru, this message translates to:
  /// **'Мобильная'**
  String get networkKindShortCellular;

  /// No description provided for @networkKindShortEthernet.
  ///
  /// In ru, this message translates to:
  /// **'Кабель'**
  String get networkKindShortEthernet;

  /// No description provided for @networkKindShortOther.
  ///
  /// In ru, this message translates to:
  /// **'Сеть'**
  String get networkKindShortOther;

  /// No description provided for @networkKindShortNone.
  ///
  /// In ru, this message translates to:
  /// **'Нет сети'**
  String get networkKindShortNone;

  /// No description provided for @settingsBackgroundProtectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Фоновая работа'**
  String get settingsBackgroundProtectionTitle;

  /// No description provided for @settingsBackgroundProtectionSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Защита от энергосбережения и автозапуск'**
  String get settingsBackgroundProtectionSubtitle;

  /// No description provided for @settingsBackgroundProtectionValue.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get settingsBackgroundProtectionValue;

  /// No description provided for @networkRoamingCurrentTitle.
  ///
  /// In ru, this message translates to:
  /// **'Текущая сеть'**
  String get networkRoamingCurrentTitle;

  /// No description provided for @networkRoamingSmartTitle.
  ///
  /// In ru, this message translates to:
  /// **'Умная смена сети'**
  String get networkRoamingSmartTitle;

  /// No description provided for @networkRoamingSmartDesc.
  ///
  /// In ru, this message translates to:
  /// **'Плавно переключает Wi-Fi и мобильный интернет'**
  String get networkRoamingSmartDesc;

  /// No description provided for @networkRoamingCellularStealthTitle.
  ///
  /// In ru, this message translates to:
  /// **'Защита в мобильной сети'**
  String get networkRoamingCellularStealthTitle;

  /// No description provided for @networkRoamingCellularStealthDesc.
  ///
  /// In ru, this message translates to:
  /// **'Надёжный канал, если UDP блокируют'**
  String get networkRoamingCellularStealthDesc;

  /// No description provided for @networkRoamingTrustedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Доверенная сеть сейчас'**
  String get networkRoamingTrustedTitle;

  /// No description provided for @networkRoamingTrustedDesc.
  ///
  /// In ru, this message translates to:
  /// **'Пометить эту сеть как доверенную'**
  String get networkRoamingTrustedDesc;

  /// No description provided for @networkRoamingMakeTrusted.
  ///
  /// In ru, this message translates to:
  /// **'Сделать доверенной'**
  String get networkRoamingMakeTrusted;

  /// No description provided for @networkRoamingIsTrusted.
  ///
  /// In ru, this message translates to:
  /// **'Доверенная сеть (активна)'**
  String get networkRoamingIsTrusted;

  /// No description provided for @networkRoamingMtuLabel.
  ///
  /// In ru, this message translates to:
  /// **'MTU: {mtu}'**
  String networkRoamingMtuLabel(int mtu);

  /// No description provided for @networkRoamingMtuAuto.
  ///
  /// In ru, this message translates to:
  /// **'Авто'**
  String get networkRoamingMtuAuto;

  /// No description provided for @networkRoamingCaptiveDetected.
  ///
  /// In ru, this message translates to:
  /// **'Внимание: обнаружен портал авторизации Wi-Fi'**
  String get networkRoamingCaptiveDetected;

  /// No description provided for @networkRoamingHistoryTitle.
  ///
  /// In ru, this message translates to:
  /// **'История и память сетей'**
  String get networkRoamingHistoryTitle;

  /// No description provided for @networkRoamingHistoryEmpty.
  ///
  /// In ru, this message translates to:
  /// **'История подключений пуста'**
  String get networkRoamingHistoryEmpty;

  /// No description provided for @networkRoamingClearHistory.
  ///
  /// In ru, this message translates to:
  /// **'Очистить историю сетей'**
  String get networkRoamingClearHistory;

  /// No description provided for @networkRoamingHistoryCleared.
  ///
  /// In ru, this message translates to:
  /// **'История сетей очищена'**
  String get networkRoamingHistoryCleared;

  /// No description provided for @networkRoamingStatusActive.
  ///
  /// In ru, this message translates to:
  /// **'Вкл'**
  String get networkRoamingStatusActive;

  /// No description provided for @networkRoamingStatusOff.
  ///
  /// In ru, this message translates to:
  /// **'Выкл'**
  String get networkRoamingStatusOff;

  /// No description provided for @appNameFull.
  ///
  /// In ru, this message translates to:
  /// **'Fetu'**
  String get appNameFull;

  /// No description provided for @settingsAboutCoreTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сетевое ядро'**
  String get settingsAboutCoreTitle;

  /// No description provided for @settingsAboutProtocolsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Протоколы'**
  String get settingsAboutProtocolsTitle;

  /// No description provided for @aboutTermsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Условия использования'**
  String get aboutTermsTitle;

  /// No description provided for @aboutPrivacyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Политика конфиденциальности'**
  String get aboutPrivacyTitle;

  /// No description provided for @legalLinkUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть документ в браузере.'**
  String get legalLinkUnavailable;

  /// No description provided for @subscriptionDisclosureTitle.
  ///
  /// In ru, this message translates to:
  /// **'Данные для подписки'**
  String get subscriptionDisclosureTitle;

  /// No description provided for @subscriptionDisclosureBody.
  ///
  /// In ru, this message translates to:
  /// **'При загрузке и обновлении Fetu передаёт провайдеру ссылку подписки, случайный идентификатор установки и версию ОС.'**
  String get subscriptionDisclosureBody;

  /// No description provided for @subscriptionDisclosureConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Разрешить'**
  String get subscriptionDisclosureConfirm;

  /// No description provided for @vpnDisclosureTitle.
  ///
  /// In ru, this message translates to:
  /// **'Как работает VPN'**
  String get vpnDisclosureTitle;

  /// No description provided for @vpnDisclosureBody.
  ///
  /// In ru, this message translates to:
  /// **'VPN Android ведёт трафик через выбранный сервер. Провайдер видит IP-адрес; Fetu не шлёт историю разработчику.'**
  String get vpnDisclosureBody;

  /// No description provided for @vpnDisclosureConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get vpnDisclosureConfirm;

  /// No description provided for @aboutLicensesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Лицензии открытого кода'**
  String get aboutLicensesTitle;

  /// No description provided for @networkKindWifi.
  ///
  /// In ru, this message translates to:
  /// **'Сеть Wi-Fi'**
  String get networkKindWifi;

  /// No description provided for @networkKindWifiNamed.
  ///
  /// In ru, this message translates to:
  /// **'Wi-Fi ({ssid})'**
  String networkKindWifiNamed(String ssid);

  /// No description provided for @networkKindCellular.
  ///
  /// In ru, this message translates to:
  /// **'Мобильный интернет'**
  String get networkKindCellular;

  /// No description provided for @networkKindEthernet.
  ///
  /// In ru, this message translates to:
  /// **'Проводная сеть'**
  String get networkKindEthernet;

  /// No description provided for @networkKindOther.
  ///
  /// In ru, this message translates to:
  /// **'Другая сеть'**
  String get networkKindOther;

  /// No description provided for @networkKindNone.
  ///
  /// In ru, this message translates to:
  /// **'Нет подключения'**
  String get networkKindNone;

  /// No description provided for @networkRoamingHistoryBest.
  ///
  /// In ru, this message translates to:
  /// **'Лучший: {protocol} · {count} замеров'**
  String networkRoamingHistoryBest(String protocol, int count);

  /// No description provided for @homeConnectHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на сервер — VPN включится. Нажмите на него ещё раз — отключится.'**
  String get homeConnectHint;

  /// No description provided for @homeConnectHintGotIt.
  ///
  /// In ru, this message translates to:
  /// **'Понятно'**
  String get homeConnectHintGotIt;

  /// No description provided for @homeStatPing.
  ///
  /// In ru, this message translates to:
  /// **'Пинг'**
  String get homeStatPing;

  /// No description provided for @popoverMoreRules.
  ///
  /// In ru, this message translates to:
  /// **'Правила и сайты'**
  String get popoverMoreRules;

  /// No description provided for @popoverMoreNetworks.
  ///
  /// In ru, this message translates to:
  /// **'Текущая сеть и история'**
  String get popoverMoreNetworks;

  /// No description provided for @settingsSplitTitle.
  ///
  /// In ru, this message translates to:
  /// **'Маршрутизация'**
  String get settingsSplitTitle;

  /// No description provided for @routingSectionLists.
  ///
  /// In ru, this message translates to:
  /// **'Готовые списки'**
  String get routingSectionLists;

  /// No description provided for @routingSectionMySites.
  ///
  /// In ru, this message translates to:
  /// **'Мои сайты'**
  String get routingSectionMySites;

  /// No description provided for @routingSectionProviderNamed.
  ///
  /// In ru, this message translates to:
  /// **'Списки {name}'**
  String routingSectionProviderNamed(String name);

  /// No description provided for @routingListsHintGlobal.
  ///
  /// In ru, this message translates to:
  /// **'Весь трафик идёт через VPN. Здесь можно включить блокировку рекламы.'**
  String get routingListsHintGlobal;

  /// No description provided for @routingListsHintSmart.
  ///
  /// In ru, this message translates to:
  /// **'Включённые списки идут напрямую или блокируются, всё остальное — через VPN.'**
  String get routingListsHintSmart;

  /// No description provided for @routingListsHintSelective.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN идёт только то, что включено в списках, и ваши сайты. Остальное — напрямую.'**
  String get routingListsHintSelective;

  /// No description provided for @routingPackInactive.
  ///
  /// In ru, this message translates to:
  /// **'Не действует в этом режиме'**
  String get routingPackInactive;

  /// No description provided for @routingNoProviderLists.
  ///
  /// In ru, this message translates to:
  /// **'Провайдер не передаёт свои списки — работают встроенные списки Fetu.'**
  String get routingNoProviderLists;

  /// No description provided for @settingsSubAutoUpdateTitle.
  ///
  /// In ru, this message translates to:
  /// **'Обновление подписок'**
  String get settingsSubAutoUpdateTitle;

  /// No description provided for @settingsSubAutoUpdateSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Список обновляется сам'**
  String get settingsSubAutoUpdateSubtitle;

  /// No description provided for @subAutoUpdateAutoShort.
  ///
  /// In ru, this message translates to:
  /// **'От сервиса'**
  String get subAutoUpdateAutoShort;

  /// No description provided for @subAutoUpdateAutoTitle.
  ///
  /// In ru, this message translates to:
  /// **'Как у сервиса (Авто)'**
  String get subAutoUpdateAutoTitle;

  /// No description provided for @subAutoUpdateAutoHint.
  ///
  /// In ru, this message translates to:
  /// **'По интервалу провайдера (по умолчанию 1 ч)'**
  String get subAutoUpdateAutoHint;

  /// No description provided for @subAutoUpdateOffShort.
  ///
  /// In ru, this message translates to:
  /// **'Выкл'**
  String get subAutoUpdateOffShort;

  /// No description provided for @subAutoUpdateOffTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выключено'**
  String get subAutoUpdateOffTitle;

  /// No description provided for @subAutoUpdateOffHint.
  ///
  /// In ru, this message translates to:
  /// **'Обновлять только вручную'**
  String get subAutoUpdateOffHint;

  /// No description provided for @subAutoUpdate30mShort.
  ///
  /// In ru, this message translates to:
  /// **'30 мин'**
  String get subAutoUpdate30mShort;

  /// No description provided for @subAutoUpdate30mTitle.
  ///
  /// In ru, this message translates to:
  /// **'Каждые 30 минут'**
  String get subAutoUpdate30mTitle;

  /// No description provided for @subAutoUpdate1hShort.
  ///
  /// In ru, this message translates to:
  /// **'1 ч'**
  String get subAutoUpdate1hShort;

  /// No description provided for @subAutoUpdate1hTitle.
  ///
  /// In ru, this message translates to:
  /// **'Каждый час'**
  String get subAutoUpdate1hTitle;

  /// No description provided for @subAutoUpdate90mShort.
  ///
  /// In ru, this message translates to:
  /// **'1.5 ч'**
  String get subAutoUpdate90mShort;

  /// No description provided for @subAutoUpdate90mTitle.
  ///
  /// In ru, this message translates to:
  /// **'Каждые 1.5 часа'**
  String get subAutoUpdate90mTitle;

  /// No description provided for @subAutoUpdate2hShort.
  ///
  /// In ru, this message translates to:
  /// **'2 ч'**
  String get subAutoUpdate2hShort;

  /// No description provided for @subAutoUpdate2hTitle.
  ///
  /// In ru, this message translates to:
  /// **'Каждые 2 часа'**
  String get subAutoUpdate2hTitle;

  /// No description provided for @subAutoUpdate6hShort.
  ///
  /// In ru, this message translates to:
  /// **'6 ч'**
  String get subAutoUpdate6hShort;

  /// No description provided for @subAutoUpdate6hTitle.
  ///
  /// In ru, this message translates to:
  /// **'Каждые 6 часов'**
  String get subAutoUpdate6hTitle;

  /// No description provided for @subAutoUpdate12hShort.
  ///
  /// In ru, this message translates to:
  /// **'12 ч'**
  String get subAutoUpdate12hShort;

  /// No description provided for @subAutoUpdate12hTitle.
  ///
  /// In ru, this message translates to:
  /// **'Каждые 12 часов'**
  String get subAutoUpdate12hTitle;

  /// No description provided for @subAutoUpdate24hShort.
  ///
  /// In ru, this message translates to:
  /// **'24 ч'**
  String get subAutoUpdate24hShort;

  /// No description provided for @subAutoUpdate24hTitle.
  ///
  /// In ru, this message translates to:
  /// **'Каждые 24 часа'**
  String get subAutoUpdate24hTitle;

  /// No description provided for @subAutoUpdateLastUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено: {time}'**
  String subAutoUpdateLastUpdated(String time);

  /// No description provided for @subUpdatedJustNow.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено только что'**
  String get subUpdatedJustNow;

  /// No description provided for @subUpdatedOneMinuteAgo.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено минуту назад'**
  String get subUpdatedOneMinuteAgo;

  /// No description provided for @subUpdatedMinutesAgo.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено {minutes, plural, one{{minutes} минуту назад} few{{minutes} минуты назад} many{{minutes} минут назад} other{{minutes} мин. назад}}'**
  String subUpdatedMinutesAgo(int minutes);

  /// No description provided for @subUpdatedOneHourAgo.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено час назад'**
  String get subUpdatedOneHourAgo;

  /// No description provided for @subUpdatedHoursAgo.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено {hours, plural, one{{hours} час назад} few{{hours} часа назад} many{{hours} часов назад} other{{hours} ч. назад}}'**
  String subUpdatedHoursAgo(int hours);

  /// No description provided for @subUpdatedYesterday.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено вчера'**
  String get subUpdatedYesterday;

  /// No description provided for @subUpdatedDaysAgo.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено {days, plural, one{{days} день назад} few{{days} дня назад} many{{days} дней назад} other{{days} дн. назад}}'**
  String subUpdatedDaysAgo(int days);

  /// No description provided for @subUpdatedMinutesAgoShort.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено {minutes} мин назад'**
  String subUpdatedMinutesAgoShort(int minutes);

  /// No description provided for @subUpdatedHoursAgoShort.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено {hours} ч назад'**
  String subUpdatedHoursAgoShort(int hours);

  /// No description provided for @subUpdatedDaysAgoShort.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено {days} дн назад'**
  String subUpdatedDaysAgoShort(int days);

  /// No description provided for @connectionErrorKillSwitchActive.
  ///
  /// In ru, this message translates to:
  /// **'VPN оборвался — интернет на паузе, IP не утёк.'**
  String get connectionErrorKillSwitchActive;

  /// No description provided for @connectionErrorKillSwitchUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не получилось включить блокировку сети. Переподключитесь или проверьте настройки VPN в системе.'**
  String get connectionErrorKillSwitchUnavailable;

  /// No description provided for @connectionErrorOperatorRestricted.
  ///
  /// In ru, this message translates to:
  /// **'Оператор сейчас пропускает только часть сайтов. Это не поломка Fetu: попробуйте Wi‑Fi или другой вход, если провайдер его даёт.'**
  String get connectionErrorOperatorRestricted;

  /// No description provided for @connectionErrorChannelsExhausted.
  ///
  /// In ru, this message translates to:
  /// **'Все каналы сервера перестали отвечать. Переподключитесь или выберите другой сервер.'**
  String get connectionErrorChannelsExhausted;

  /// No description provided for @killSwitchBannerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Интернет остановлен для защиты'**
  String get killSwitchBannerTitle;

  /// No description provided for @killSwitchBannerSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'VPN неожиданно оборвался, поэтому интернет выключен — ваш настоящий IP не утечёт. Переподключитесь или отключите защиту.'**
  String get killSwitchBannerSubtitle;

  /// No description provided for @killSwitchBannerUnlockAction.
  ///
  /// In ru, this message translates to:
  /// **'Отключиться и открыть сеть'**
  String get killSwitchBannerUnlockAction;

  /// No description provided for @settingsKillSwitchTitle.
  ///
  /// In ru, this message translates to:
  /// **'Защита от утечек'**
  String get settingsKillSwitchTitle;

  /// No description provided for @settingsKillSwitchSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Остановит интернет, если VPN оборвётся'**
  String get settingsKillSwitchSubtitle;

  /// No description provided for @settingsKillSwitchNeedsService.
  ///
  /// In ru, this message translates to:
  /// **'Нужна установка «Для всех пользователей» — запустите установщик Fetu ещё раз'**
  String get settingsKillSwitchNeedsService;

  /// No description provided for @settingsKillSwitchServiceUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Служба Fetu не отвечает. Перезапустите программу или компьютер'**
  String get settingsKillSwitchServiceUnavailable;

  /// No description provided for @settingsKillSwitchUnsupportedPlatform.
  ///
  /// In ru, this message translates to:
  /// **'Не поддерживается на этой системе'**
  String get settingsKillSwitchUnsupportedPlatform;

  /// No description provided for @settingsKillSwitchForcedHint.
  ///
  /// In ru, this message translates to:
  /// **'Включено режимом «Максимум»'**
  String get settingsKillSwitchForcedHint;

  /// No description provided for @settingsKillSwitchToggleTitle.
  ///
  /// In ru, this message translates to:
  /// **'Блокировка сети без VPN'**
  String get settingsKillSwitchToggleTitle;

  /// No description provided for @settingsKillSwitchChangePending.
  ///
  /// In ru, this message translates to:
  /// **'Применяем настройку…'**
  String get settingsKillSwitchChangePending;

  /// No description provided for @settingsKillSwitchChangeFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить блокировку. Попробуйте ещё раз.'**
  String get settingsKillSwitchChangeFailed;

  /// No description provided for @settingsKillSwitchSystemTitle.
  ///
  /// In ru, this message translates to:
  /// **'Если Fetu закроет телефон'**
  String get settingsKillSwitchSystemTitle;

  /// No description provided for @settingsKillSwitchSystemShortLocked.
  ///
  /// In ru, this message translates to:
  /// **'Вкл'**
  String get settingsKillSwitchSystemShortLocked;

  /// No description provided for @settingsKillSwitchSystemShortPartial.
  ///
  /// In ru, this message translates to:
  /// **'Частично'**
  String get settingsKillSwitchSystemShortPartial;

  /// No description provided for @settingsKillSwitchSystemShortOff.
  ///
  /// In ru, this message translates to:
  /// **'Выкл'**
  String get settingsKillSwitchSystemShortOff;

  /// No description provided for @settingsKillSwitchSystemHintLocked.
  ///
  /// In ru, this message translates to:
  /// **'Вкл · защита работает, даже если Fetu закрыт'**
  String get settingsKillSwitchSystemHintLocked;

  /// No description provided for @settingsKillSwitchSystemHintAlwaysOn.
  ///
  /// In ru, this message translates to:
  /// **'Частично · включите блокировку без VPN в Android'**
  String get settingsKillSwitchSystemHintAlwaysOn;

  /// No description provided for @settingsKillSwitchSystemHintOff.
  ///
  /// In ru, this message translates to:
  /// **'Выкл · защищает только пока Fetu открыт'**
  String get settingsKillSwitchSystemHintOff;

  /// No description provided for @settingsKillSwitchSystemAppBypassTitle.
  ///
  /// In ru, this message translates to:
  /// **'Приложения напрямую'**
  String get settingsKillSwitchSystemAppBypassTitle;

  /// No description provided for @settingsKillSwitchSystemAppBypassValue.
  ///
  /// In ru, this message translates to:
  /// **'Перестанут работать'**
  String get settingsKillSwitchSystemAppBypassValue;

  /// No description provided for @networkRoamingCaptiveAutoPauseTitle.
  ///
  /// In ru, this message translates to:
  /// **'Авто-пауза для входа в Wi-Fi'**
  String get networkRoamingCaptiveAutoPauseTitle;

  /// No description provided for @networkRoamingCaptiveAutoPauseDesc.
  ///
  /// In ru, this message translates to:
  /// **'VPN встанет на паузу на портале входа в Wi-Fi и вернётся сам'**
  String get networkRoamingCaptiveAutoPauseDesc;

  /// No description provided for @captiveBannerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сеть Wi-Fi требует авторизации'**
  String get captiveBannerTitle;

  /// No description provided for @captiveBannerNamedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Wi-Fi «{ssid}» требует входа'**
  String captiveBannerNamedTitle(String ssid);

  /// No description provided for @captiveBannerSubtitleNeedPause.
  ///
  /// In ru, this message translates to:
  /// **'Вход на портал не откроется через VPN. Поставьте защиту на паузу на время авторизации.'**
  String get captiveBannerSubtitleNeedPause;

  /// No description provided for @captiveBannerSubtitleKillSwitch.
  ///
  /// In ru, this message translates to:
  /// **'Kill Switch активен. Нажмите ниже, чтобы временно поставить защиту на паузу для входа в Wi-Fi.'**
  String get captiveBannerSubtitleKillSwitch;

  /// No description provided for @captiveBannerActionPause.
  ///
  /// In ru, this message translates to:
  /// **'Пауза VPN и войти'**
  String get captiveBannerActionPause;

  /// No description provided for @captiveBannerSubtitleSystemLockdown.
  ///
  /// In ru, this message translates to:
  /// **'Android блокирует вход в Wi-Fi без VPN. Откройте системные настройки VPN, чтобы управлять блокировкой.'**
  String get captiveBannerSubtitleSystemLockdown;

  /// No description provided for @captiveBannerActionVpnSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки VPN'**
  String get captiveBannerActionVpnSettings;

  /// No description provided for @captiveBannerSubtitlePaused.
  ///
  /// In ru, this message translates to:
  /// **'VPN на паузе на время авторизации в Wi-Fi — защита вернётся автоматически после входа.'**
  String get captiveBannerSubtitlePaused;

  /// No description provided for @captiveBannerActionResume.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть VPN'**
  String get captiveBannerActionResume;

  /// No description provided for @captiveBannerDismiss.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть'**
  String get captiveBannerDismiss;

  /// No description provided for @settingsDnsTitle.
  ///
  /// In ru, this message translates to:
  /// **'DNS и фильтрация'**
  String get settingsDnsTitle;

  /// No description provided for @settingsDnsSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Фильтр рекламы и слежки'**
  String get settingsDnsSubtitle;

  /// No description provided for @dnsSheetTitle.
  ///
  /// In ru, this message translates to:
  /// **'DNS-серверы и защита'**
  String get dnsSheetTitle;

  /// No description provided for @dnsSheetSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Защищает адреса сайтов от провайдера и чужих Wi-Fi'**
  String get dnsSheetSubtitle;

  /// No description provided for @dnsActiveCardLabel.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас работает'**
  String get dnsActiveCardLabel;

  /// No description provided for @dnsFallbackSummary.
  ///
  /// In ru, this message translates to:
  /// **'Запасной: {name}'**
  String dnsFallbackSummary(String name);

  /// No description provided for @dnsSourceSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Работает DNS из подписки'**
  String get dnsSourceSubscription;

  /// No description provided for @dnsSourceUser.
  ///
  /// In ru, this message translates to:
  /// **'Ваш выбор'**
  String get dnsSourceUser;

  /// No description provided for @dnsSourceCustom.
  ///
  /// In ru, this message translates to:
  /// **'Ваш адрес'**
  String get dnsSourceCustom;

  /// No description provided for @dnsSourceBadgeSubscription.
  ///
  /// In ru, this message translates to:
  /// **'Из подписки'**
  String get dnsSourceBadgeSubscription;

  /// No description provided for @dnsFallbackAutoTag.
  ///
  /// In ru, this message translates to:
  /// **'авто'**
  String get dnsFallbackAutoTag;

  /// No description provided for @dnsJurisdictionUs.
  ///
  /// In ru, this message translates to:
  /// **'США'**
  String get dnsJurisdictionUs;

  /// No description provided for @dnsJurisdictionCh.
  ///
  /// In ru, this message translates to:
  /// **'Швейцария'**
  String get dnsJurisdictionCh;

  /// No description provided for @dnsJurisdictionCy.
  ///
  /// In ru, this message translates to:
  /// **'Кипр'**
  String get dnsJurisdictionCy;

  /// No description provided for @dnsJurisdictionCa.
  ///
  /// In ru, this message translates to:
  /// **'Канада'**
  String get dnsJurisdictionCa;

  /// No description provided for @dnsJurisdictionEu.
  ///
  /// In ru, this message translates to:
  /// **'Евросоюз'**
  String get dnsJurisdictionEu;

  /// No description provided for @dnsJurisdictionGr.
  ///
  /// In ru, this message translates to:
  /// **'Греция'**
  String get dnsJurisdictionGr;

  /// No description provided for @dnsJurisdictionRu.
  ///
  /// In ru, this message translates to:
  /// **'Россия'**
  String get dnsJurisdictionRu;

  /// No description provided for @dnsJurisdictionAt.
  ///
  /// In ru, this message translates to:
  /// **'Австрия'**
  String get dnsJurisdictionAt;

  /// No description provided for @dnsJurisdictionDk.
  ///
  /// In ru, this message translates to:
  /// **'Дания'**
  String get dnsJurisdictionDk;

  /// No description provided for @dnsJurisdictionDe.
  ///
  /// In ru, this message translates to:
  /// **'Германия'**
  String get dnsJurisdictionDe;

  /// No description provided for @dnsJurisdictionRuEu.
  ///
  /// In ru, this message translates to:
  /// **'Россия / ЕС'**
  String get dnsJurisdictionRuEu;

  /// No description provided for @dnsJurisdictionOwn.
  ///
  /// In ru, this message translates to:
  /// **'Свой'**
  String get dnsJurisdictionOwn;

  /// No description provided for @dnsSubscriptionPresentOverridden.
  ///
  /// In ru, this message translates to:
  /// **'В подписке есть свой DNS ({name}), но сейчас используется ваш выбор.'**
  String dnsSubscriptionPresentOverridden(String name);

  /// No description provided for @dnsSubscriptionPresentActive.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас используется DNS из подписки ({name}). Переключите режим выше, чтобы выбрать свой.'**
  String dnsSubscriptionPresentActive(String name);

  /// No description provided for @dnsConflictTitle.
  ///
  /// In ru, this message translates to:
  /// **'Чей DNS главнее'**
  String get dnsConflictTitle;

  /// No description provided for @dnsConflictAlwaysUser.
  ///
  /// In ru, this message translates to:
  /// **'Мой выбор'**
  String get dnsConflictAlwaysUser;

  /// No description provided for @dnsConflictAlwaysUserHint.
  ///
  /// In ru, this message translates to:
  /// **'Всегда используется сервер, выбранный ниже'**
  String get dnsConflictAlwaysUserHint;

  /// No description provided for @dnsConflictSubscriptionFirst.
  ///
  /// In ru, this message translates to:
  /// **'Из подписки'**
  String get dnsConflictSubscriptionFirst;

  /// No description provided for @dnsConflictSubscriptionFirstHint.
  ///
  /// In ru, this message translates to:
  /// **'Если подписка даёт свой DNS — используется он, иначе выбранный ниже'**
  String get dnsConflictSubscriptionFirstHint;

  /// No description provided for @dnsCategoryAll.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get dnsCategoryAll;

  /// No description provided for @dnsCategoryGeneral.
  ///
  /// In ru, this message translates to:
  /// **'Быстрые'**
  String get dnsCategoryGeneral;

  /// No description provided for @dnsCategoryAdblock.
  ///
  /// In ru, this message translates to:
  /// **'Без рекламы'**
  String get dnsCategoryAdblock;

  /// No description provided for @dnsCategorySecurity.
  ///
  /// In ru, this message translates to:
  /// **'Защита'**
  String get dnsCategorySecurity;

  /// No description provided for @dnsCategoryFamily.
  ///
  /// In ru, this message translates to:
  /// **'Семейные'**
  String get dnsCategoryFamily;

  /// No description provided for @dnsCategoryRegional.
  ///
  /// In ru, this message translates to:
  /// **'Независимые'**
  String get dnsCategoryRegional;

  /// No description provided for @dnsCategoryCustom.
  ///
  /// In ru, this message translates to:
  /// **'Свой / NextDNS'**
  String get dnsCategoryCustom;

  /// No description provided for @dnsBadgeNoLogs.
  ///
  /// In ru, this message translates to:
  /// **'Без логов'**
  String get dnsBadgeNoLogs;

  /// No description provided for @dnsBadgeAdBlock.
  ///
  /// In ru, this message translates to:
  /// **'Без рекламы'**
  String get dnsBadgeAdBlock;

  /// No description provided for @dnsBadgeSecurity.
  ///
  /// In ru, this message translates to:
  /// **'Антивирус'**
  String get dnsBadgeSecurity;

  /// No description provided for @dnsBadgeFamilySafe.
  ///
  /// In ru, this message translates to:
  /// **'18+ фильтр'**
  String get dnsBadgeFamilySafe;

  /// No description provided for @dnsBadgeFast.
  ///
  /// In ru, this message translates to:
  /// **'Быстрый'**
  String get dnsBadgeFast;

  /// No description provided for @dnsBadgeDnssec.
  ///
  /// In ru, this message translates to:
  /// **'Защита от подмены'**
  String get dnsBadgeDnssec;

  /// No description provided for @dnsBadgeCensorFree.
  ///
  /// In ru, this message translates to:
  /// **'Без фильтрации'**
  String get dnsBadgeCensorFree;

  /// No description provided for @dnsNextDnsIdLabel.
  ///
  /// In ru, this message translates to:
  /// **'ID профиля NextDNS'**
  String get dnsNextDnsIdLabel;

  /// No description provided for @dnsNextDnsIdHint.
  ///
  /// In ru, this message translates to:
  /// **'Например: a1b2c3 (из личного кабинета my.nextdns.io)'**
  String get dnsNextDnsIdHint;

  /// No description provided for @dnsNextDnsInvalidId.
  ///
  /// In ru, this message translates to:
  /// **'Введите корректный ID профиля NextDNS (4–24 латинских символа или цифры)'**
  String get dnsNextDnsInvalidId;

  /// No description provided for @dnsCustomAddressLabel.
  ///
  /// In ru, this message translates to:
  /// **'Адрес DNS (DoH / DoT / DoQ / IP)'**
  String get dnsCustomAddressLabel;

  /// No description provided for @dnsCustomAddressHint.
  ///
  /// In ru, this message translates to:
  /// **'https://dns.example.com/dns-query или tls://... или IP'**
  String get dnsCustomAddressHint;

  /// No description provided for @dnsCustomInvalidAddress.
  ///
  /// In ru, this message translates to:
  /// **'Укажите валидный адрес https://, tls://, quic://, h3:// или IPv4/IPv6'**
  String get dnsCustomInvalidAddress;

  /// No description provided for @dnsCustomApply.
  ///
  /// In ru, this message translates to:
  /// **'Применить'**
  String get dnsCustomApply;

  /// No description provided for @dnsProviderFromSubscription.
  ///
  /// In ru, this message translates to:
  /// **'DNS подписки'**
  String get dnsProviderFromSubscription;

  /// No description provided for @dnsVariantStandard.
  ///
  /// In ru, this message translates to:
  /// **'Стандартный'**
  String get dnsVariantStandard;

  /// No description provided for @dnsVariantDefault.
  ///
  /// In ru, this message translates to:
  /// **'По умолчанию'**
  String get dnsVariantDefault;

  /// No description provided for @dnsVariantUnfiltered.
  ///
  /// In ru, this message translates to:
  /// **'Без фильтрации'**
  String get dnsVariantUnfiltered;

  /// No description provided for @dnsVariantAdblock.
  ///
  /// In ru, this message translates to:
  /// **'Без рекламы'**
  String get dnsVariantAdblock;

  /// No description provided for @dnsVariantSecurity.
  ///
  /// In ru, this message translates to:
  /// **'Безопасный'**
  String get dnsVariantSecurity;

  /// No description provided for @dnsVariantFamily.
  ///
  /// In ru, this message translates to:
  /// **'Семейный'**
  String get dnsVariantFamily;

  /// No description provided for @dnsVariantAdult.
  ///
  /// In ru, this message translates to:
  /// **'Взрослый фильтр'**
  String get dnsVariantAdult;

  /// No description provided for @dnsVariantSecured.
  ///
  /// In ru, this message translates to:
  /// **'Защищённый'**
  String get dnsVariantSecured;

  /// No description provided for @dnsVariantEcs.
  ///
  /// In ru, this message translates to:
  /// **'Быстрый рядом с вами'**
  String get dnsVariantEcs;

  /// No description provided for @dnsVariantHome.
  ///
  /// In ru, this message translates to:
  /// **'Домашний'**
  String get dnsVariantHome;

  /// No description provided for @dnsVariantBasic.
  ///
  /// In ru, this message translates to:
  /// **'Базовый'**
  String get dnsVariantBasic;

  /// No description provided for @dnsVariantSafe.
  ///
  /// In ru, this message translates to:
  /// **'Безопасный'**
  String get dnsVariantSafe;

  /// No description provided for @dnsVariantProtective.
  ///
  /// In ru, this message translates to:
  /// **'Защитный (EU)'**
  String get dnsVariantProtective;

  /// No description provided for @dnsVariantProfile.
  ///
  /// In ru, this message translates to:
  /// **'Свой профиль'**
  String get dnsVariantProfile;

  /// No description provided for @dnsVariantCustom.
  ///
  /// In ru, this message translates to:
  /// **'Произвольный'**
  String get dnsVariantCustom;

  /// No description provided for @dnsDescCloudflareStandard.
  ///
  /// In ru, this message translates to:
  /// **'Очень быстрый, без фильтрации и логов.'**
  String get dnsDescCloudflareStandard;

  /// No description provided for @dnsDescAdguardUnfiltered.
  ///
  /// In ru, this message translates to:
  /// **'От AdGuard: быстрый и защищённый, без фильтрации.'**
  String get dnsDescAdguardUnfiltered;

  /// No description provided for @dnsDescGoogleDns.
  ///
  /// In ru, this message translates to:
  /// **'Быстрый DNS от Google с защитой от подмены адресов.'**
  String get dnsDescGoogleDns;

  /// No description provided for @dnsDescQuad9Unsecured.
  ///
  /// In ru, this message translates to:
  /// **'Швейцарский некоммерческий. Без блокировок и истории.'**
  String get dnsDescQuad9Unsecured;

  /// No description provided for @dnsDescControlDP0.
  ///
  /// In ru, this message translates to:
  /// **'Бесплатный DNS от Control D. Без фильтров и логов.'**
  String get dnsDescControlDP0;

  /// No description provided for @dnsDescDns4EuUnfiltered.
  ///
  /// In ru, this message translates to:
  /// **'Европейский независимый. Без фильтрации и истории.'**
  String get dnsDescDns4EuUnfiltered;

  /// No description provided for @dnsDescAdguardDefault.
  ///
  /// In ru, this message translates to:
  /// **'Режет рекламу и слежку во всех приложениях.'**
  String get dnsDescAdguardDefault;

  /// No description provided for @dnsDescControlDP2.
  ///
  /// In ru, this message translates to:
  /// **'Убирает рекламу, слежку и опасные сайты. Без регистрации.'**
  String get dnsDescControlDP2;

  /// No description provided for @dnsDescLibreDnsNoads.
  ///
  /// In ru, this message translates to:
  /// **'Независимый открытый DNS из Европы. Убирает рекламу и слежку.'**
  String get dnsDescLibreDnsNoads;

  /// No description provided for @dnsDescDns4EuNoads.
  ///
  /// In ru, this message translates to:
  /// **'Европейский: режет рекламу и защищает от угроз.'**
  String get dnsDescDns4EuNoads;

  /// No description provided for @dnsDescRethinkDns.
  ///
  /// In ru, this message translates to:
  /// **'Открытый приватный DNS. Режет рекламу и слежку.'**
  String get dnsDescRethinkDns;

  /// No description provided for @dnsDescQuad9Secured.
  ///
  /// In ru, this message translates to:
  /// **'Швейцарский некоммерческий. Ловит вирусы и обман.'**
  String get dnsDescQuad9Secured;

  /// No description provided for @dnsDescQuad9Ecs.
  ///
  /// In ru, this message translates to:
  /// **'Как Quad9 «Защищённый», но выбирает серверы ближе к вам.'**
  String get dnsDescQuad9Ecs;

  /// No description provided for @dnsDescCloudflareSecurity.
  ///
  /// In ru, this message translates to:
  /// **'Очень быстрый DNS. Сам блокирует вирусы и сайты-обманки.'**
  String get dnsDescCloudflareSecurity;

  /// No description provided for @dnsDescControlDP1.
  ///
  /// In ru, this message translates to:
  /// **'Бесплатный Control D. Закрывает опасные и заражённые сайты.'**
  String get dnsDescControlDP1;

  /// No description provided for @dnsDescOpenDnsHome.
  ///
  /// In ru, this message translates to:
  /// **'DNS от Cisco, проверенный годами. Защищает от обманок.'**
  String get dnsDescOpenDnsHome;

  /// No description provided for @dnsDescCleanBrowsingSecurity.
  ///
  /// In ru, this message translates to:
  /// **'Для безопасности: блокирует вирусы, майнеры и обманки.'**
  String get dnsDescCleanBrowsingSecurity;

  /// No description provided for @dnsDescDns4EuProtective.
  ///
  /// In ru, this message translates to:
  /// **'Европейский DNS с защитой от киберугроз.'**
  String get dnsDescDns4EuProtective;

  /// No description provided for @dnsDescYandexSafe.
  ///
  /// In ru, this message translates to:
  /// **'Быстрый в РФ и СНГ. Защищает от обманок и подделок.'**
  String get dnsDescYandexSafe;

  /// No description provided for @dnsDescAdguardFamily.
  ///
  /// In ru, this message translates to:
  /// **'Без рекламы и сайтов 18+, безопасный поиск для детей.'**
  String get dnsDescAdguardFamily;

  /// No description provided for @dnsDescCloudflareFamily.
  ///
  /// In ru, this message translates to:
  /// **'Блокирует опасные сайты и контент для взрослых.'**
  String get dnsDescCloudflareFamily;

  /// No description provided for @dnsDescCleanBrowsingFamily.
  ///
  /// In ru, this message translates to:
  /// **'Строгий фильтр: сайты 18+, прокси и безопасный поиск.'**
  String get dnsDescCleanBrowsingFamily;

  /// No description provided for @dnsDescCleanBrowsingAdult.
  ///
  /// In ru, this message translates to:
  /// **'Закрывает сайты 18+ и защищает от опасных сайтов.'**
  String get dnsDescCleanBrowsingAdult;

  /// No description provided for @dnsDescControlDFamily.
  ///
  /// In ru, this message translates to:
  /// **'Убирает рекламу, вирусы и сайты 18+.'**
  String get dnsDescControlDFamily;

  /// No description provided for @dnsDescOpenDnsFamily.
  ///
  /// In ru, this message translates to:
  /// **'Семейный DNS от Cisco: закрывает сайты 18+ и обманки.'**
  String get dnsDescOpenDnsFamily;

  /// No description provided for @dnsDescYandexFamily.
  ///
  /// In ru, this message translates to:
  /// **'Без рекламы и сайтов 18+, безопасный поиск для детей.'**
  String get dnsDescYandexFamily;

  /// No description provided for @dnsDescDigitaleGesellschaft.
  ///
  /// In ru, this message translates to:
  /// **'Некоммерческий из Швейцарии. Без логов и блокировок.'**
  String get dnsDescDigitaleGesellschaft;

  /// No description provided for @dnsDescAppliedPrivacy.
  ///
  /// In ru, this message translates to:
  /// **'Австрийский независимый DNS. Не фильтрует и не собирает данные.'**
  String get dnsDescAppliedPrivacy;

  /// No description provided for @dnsDescUncensoredDns.
  ///
  /// In ru, this message translates to:
  /// **'Датский независимый DNS. Без фильтрации и истории.'**
  String get dnsDescUncensoredDns;

  /// No description provided for @dnsDescDnsSb.
  ///
  /// In ru, this message translates to:
  /// **'Независимый проект: без логов и фильтрации.'**
  String get dnsDescDnsSb;

  /// No description provided for @dnsDescLibreDnsStandard.
  ///
  /// In ru, this message translates to:
  /// **'Европейский общественный DNS. Без фильтров и логов.'**
  String get dnsDescLibreDnsStandard;

  /// No description provided for @dnsDescYandexBasic.
  ///
  /// In ru, this message translates to:
  /// **'Быстрый DNS для России и СНГ. Ничего не фильтрует.'**
  String get dnsDescYandexBasic;

  /// No description provided for @dnsDescComssOne.
  ///
  /// In ru, this message translates to:
  /// **'Региональный DNS: режет рекламу и угрозы.'**
  String get dnsDescComssOne;

  /// No description provided for @dnsDescNextDns.
  ///
  /// In ru, this message translates to:
  /// **'Свой профиль: вставьте ID из my.nextdns.io.'**
  String get dnsDescNextDns;

  /// No description provided for @dnsDescCustom.
  ///
  /// In ru, this message translates to:
  /// **'Свой адрес: DoH, DoT, DoQ или IP.'**
  String get dnsDescCustom;

  /// No description provided for @commonClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get commonClose;

  /// No description provided for @trayShowWindow.
  ///
  /// In ru, this message translates to:
  /// **'Открыть Fetu'**
  String get trayShowWindow;

  /// No description provided for @trayQuit.
  ///
  /// In ru, this message translates to:
  /// **'Выйти'**
  String get trayQuit;

  /// No description provided for @settingsSectionDesktop.
  ///
  /// In ru, this message translates to:
  /// **'СИСТЕМА И АВТОЗАПУСК'**
  String get settingsSectionDesktop;

  /// No description provided for @settingsDesktopAutostartTitle.
  ///
  /// In ru, this message translates to:
  /// **'Автозапуск'**
  String get settingsDesktopAutostartTitle;

  /// No description provided for @settingsDesktopAutostartSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Старт при входе; закрытие — в трей'**
  String get settingsDesktopAutostartSubtitle;

  /// No description provided for @settingsDesktopAutostartFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось изменить автозапуск'**
  String get settingsDesktopAutostartFailed;

  /// No description provided for @actionClear.
  ///
  /// In ru, this message translates to:
  /// **'Очистить'**
  String get actionClear;

  /// No description provided for @subQrToggleTorch.
  ///
  /// In ru, this message translates to:
  /// **'Фонарик'**
  String get subQrToggleTorch;

  /// No description provided for @startupRecoveryTitle.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось загрузить хранилище'**
  String get startupRecoveryTitle;

  /// No description provided for @startupRecoverySubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Локальный файл настроек повреждён или заблокирован другим процессом.'**
  String get startupRecoverySubtitle;

  /// No description provided for @startupRecoveryErrorLabel.
  ///
  /// In ru, this message translates to:
  /// **'Технический код'**
  String get startupRecoveryErrorLabel;

  /// No description provided for @startupRecoveryRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить запуск'**
  String get startupRecoveryRetry;

  /// No description provided for @startupRecoveryReset.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить кэш настроек'**
  String get startupRecoveryReset;

  /// No description provided for @startupRecoveryResetNote.
  ///
  /// In ru, this message translates to:
  /// **'Подписки и ключи в защищённом хранилище сохранятся.'**
  String get startupRecoveryResetNote;

  /// No description provided for @diagnosticsCoreLogSection.
  ///
  /// In ru, this message translates to:
  /// **'Журнал событий'**
  String get diagnosticsCoreLogSection;

  /// No description provided for @diagnosticsCoreLogSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Без IP-адресов, доменов и ключей'**
  String get diagnosticsCoreLogSubtitle;

  /// No description provided for @diagnosticsStartupWarningsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Предупреждения запуска'**
  String get diagnosticsStartupWarningsTitle;

  /// No description provided for @diagnosticsCoreLogEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Событий и ошибок пока нет'**
  String get diagnosticsCoreLogEmpty;

  /// No description provided for @diagnosticsCoreLogRefresh.
  ///
  /// In ru, this message translates to:
  /// **'Обновить лог'**
  String get diagnosticsCoreLogRefresh;

  /// No description provided for @diagnosticsCoreLogCopy.
  ///
  /// In ru, this message translates to:
  /// **'Копировать лог'**
  String get diagnosticsCoreLogCopy;

  /// No description provided for @diagnosticsCoreLogCopied.
  ///
  /// In ru, this message translates to:
  /// **'Обезличенный лог скопирован'**
  String get diagnosticsCoreLogCopied;

  /// No description provided for @reportLineStartupWarnings.
  ///
  /// In ru, this message translates to:
  /// **'Предупреждения запуска: {warnings}'**
  String reportLineStartupWarnings(String warnings);

  /// No description provided for @reportSectionCoreLogs.
  ///
  /// In ru, this message translates to:
  /// **'Лог ядра (обезличенный):'**
  String get reportSectionCoreLogs;

  /// No description provided for @settingsUpdateCheckButton.
  ///
  /// In ru, this message translates to:
  /// **'Проверить обновления'**
  String get settingsUpdateCheckButton;

  /// No description provided for @settingsUpdateOpenPlay.
  ///
  /// In ru, this message translates to:
  /// **'Обновления в Google Play'**
  String get settingsUpdateOpenPlay;

  /// No description provided for @settingsUpdateChecking.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем версию…'**
  String get settingsUpdateChecking;

  /// No description provided for @settingsUpdateUpToDate.
  ///
  /// In ru, this message translates to:
  /// **'Установлена актуальная версия'**
  String get settingsUpdateUpToDate;

  /// No description provided for @settingsUpdateAvailable.
  ///
  /// In ru, this message translates to:
  /// **'Доступна версия {version}'**
  String settingsUpdateAvailable(String version);

  /// No description provided for @settingsUpdateDownload.
  ///
  /// In ru, this message translates to:
  /// **'Скачать обновление'**
  String get settingsUpdateDownload;

  /// No description provided for @settingsUpdateError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось проверить обновления'**
  String get settingsUpdateError;

  /// No description provided for @settingsUpdateOpenReleases.
  ///
  /// In ru, this message translates to:
  /// **'Открыть страницу релизов'**
  String get settingsUpdateOpenReleases;

  /// No description provided for @subTooltipCabinet.
  ///
  /// In ru, this message translates to:
  /// **'Кабинет и тариф'**
  String get subTooltipCabinet;

  /// No description provided for @subCabinetFallbackSummary.
  ///
  /// In ru, this message translates to:
  /// **'Сводка подписки'**
  String get subCabinetFallbackSummary;

  /// No description provided for @subCabinetNodesCount.
  ///
  /// In ru, this message translates to:
  /// **'Серверов в подписке: {count}'**
  String subCabinetNodesCount(int count);

  /// No description provided for @subTrafficResetAt.
  ///
  /// In ru, this message translates to:
  /// **'Сброс трафика {date}'**
  String subTrafficResetAt(String date);

  /// No description provided for @subManageDevicesAction.
  ///
  /// In ru, this message translates to:
  /// **'Устройства'**
  String get subManageDevicesAction;

  /// No description provided for @subRenewAction.
  ///
  /// In ru, this message translates to:
  /// **'Продлить'**
  String get subRenewAction;

  /// No description provided for @subOpenLinkFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть ссылку'**
  String get subOpenLinkFailed;

  /// No description provided for @settingsLanBypassTitle.
  ///
  /// In ru, this message translates to:
  /// **'Локальная сеть'**
  String get settingsLanBypassTitle;

  /// No description provided for @settingsLanBypassSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Роутер и принтер — напрямую, без VPN'**
  String get settingsLanBypassSubtitle;

  /// No description provided for @settingsIpv6Title.
  ///
  /// In ru, this message translates to:
  /// **'Новые адреса (IPv6)'**
  String get settingsIpv6Title;

  /// No description provided for @settingsIpv6Subtitle.
  ///
  /// In ru, this message translates to:
  /// **'Утечки IPv6 уже закрыты. Включайте, только если сайт не открывается'**
  String get settingsIpv6Subtitle;

  /// No description provided for @settingsIpv6LockedStrict.
  ///
  /// In ru, this message translates to:
  /// **'Отключено режимом «Максимум»'**
  String get settingsIpv6LockedStrict;

  /// No description provided for @settingsAutoConnectTitle.
  ///
  /// In ru, this message translates to:
  /// **'Автоподключение'**
  String get settingsAutoConnectTitle;

  /// No description provided for @settingsAutoConnectSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Подключать VPN сразу'**
  String get settingsAutoConnectSubtitle;

  /// No description provided for @settingsAutoConnectOff.
  ///
  /// In ru, this message translates to:
  /// **'Вручную'**
  String get settingsAutoConnectOff;

  /// No description provided for @settingsAutoConnectOnLaunchLabel.
  ///
  /// In ru, this message translates to:
  /// **'При запуске'**
  String get settingsAutoConnectOnLaunchLabel;

  /// No description provided for @settingsAutoConnectUntrustedLabel.
  ///
  /// In ru, this message translates to:
  /// **'Чужой Wi-Fi'**
  String get settingsAutoConnectUntrustedLabel;

  /// No description provided for @settingsAutoConnectBothLabel.
  ///
  /// In ru, this message translates to:
  /// **'Старт и Wi-Fi'**
  String get settingsAutoConnectBothLabel;

  /// No description provided for @settingsAutoConnectLaunchTitle.
  ///
  /// In ru, this message translates to:
  /// **'При запуске приложения'**
  String get settingsAutoConnectLaunchTitle;

  /// No description provided for @settingsAutoConnectLaunchHint.
  ///
  /// In ru, this message translates to:
  /// **'Сразу подключаться к последнему серверу'**
  String get settingsAutoConnectLaunchHint;

  /// No description provided for @settingsAutoConnectUntrustedTitle.
  ///
  /// In ru, this message translates to:
  /// **'В недоверенных Wi-Fi сетях'**
  String get settingsAutoConnectUntrustedTitle;

  /// No description provided for @settingsAutoConnectUntrustedHint.
  ///
  /// In ru, this message translates to:
  /// **'VPN включится в любом незнакомом Wi-Fi'**
  String get settingsAutoConnectUntrustedHint;

  /// No description provided for @networkRoamingTrustedHint.
  ///
  /// In ru, this message translates to:
  /// **'Не запускать автоподключение в этой сети ({name})'**
  String networkRoamingTrustedHint(String name);

  /// No description provided for @networkRoamingNoNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Сеть не определена'**
  String get networkRoamingNoNetwork;

  /// No description provided for @networkRoamingMtuTitle.
  ///
  /// In ru, this message translates to:
  /// **'Размер MTU'**
  String get networkRoamingMtuTitle;

  /// No description provided for @networkRoamingMtuValue.
  ///
  /// In ru, this message translates to:
  /// **'{mtu} байт'**
  String networkRoamingMtuValue(int mtu);

  /// No description provided for @networkRoamingMtuHint.
  ///
  /// In ru, this message translates to:
  /// **'Снизьте при зависании сайтов в мобильной сети'**
  String get networkRoamingMtuHint;

  /// No description provided for @settingsAppsSplitTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выбор приложений'**
  String get settingsAppsSplitTitle;

  /// No description provided for @settingsAppsSplitSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Какие приложения идут через VPN'**
  String get settingsAppsSplitSubtitle;

  /// No description provided for @settingsAppsSplitCount.
  ///
  /// In ru, this message translates to:
  /// **'Правил: {count}'**
  String settingsAppsSplitCount(int count);

  /// No description provided for @appsPickerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Приложения (Android)'**
  String get appsPickerTitle;

  /// No description provided for @appsPickerSearchHint.
  ///
  /// In ru, this message translates to:
  /// **'Поиск приложения…'**
  String get appsPickerSearchHint;

  /// No description provided for @appsPickerShowSystem.
  ///
  /// In ru, this message translates to:
  /// **'Системные'**
  String get appsPickerShowSystem;

  /// No description provided for @appsPickerLoading.
  ///
  /// In ru, this message translates to:
  /// **'Загружаем список приложений…'**
  String get appsPickerLoading;

  /// No description provided for @appsPickerEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено'**
  String get appsPickerEmpty;

  /// No description provided for @appsPickerStateDefault.
  ///
  /// In ru, this message translates to:
  /// **'По режиму'**
  String get appsPickerStateDefault;

  /// No description provided for @appsPickerActionProxy.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN'**
  String get appsPickerActionProxy;

  /// No description provided for @appsPickerActionDirect.
  ///
  /// In ru, this message translates to:
  /// **'Напрямую'**
  String get appsPickerActionDirect;

  /// No description provided for @appsPickerActionBlock.
  ///
  /// In ru, this message translates to:
  /// **'Блок'**
  String get appsPickerActionBlock;

  /// No description provided for @appsPickerActionServer.
  ///
  /// In ru, this message translates to:
  /// **'Через сервер'**
  String get appsPickerActionServer;

  /// No description provided for @appsPickerActionServerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Через сервер…'**
  String get appsPickerActionServerTitle;

  /// No description provided for @appsPickerActionServerHint.
  ///
  /// In ru, this message translates to:
  /// **'Всегда через выбранный сервер, отдельно от остального VPN'**
  String get appsPickerActionServerHint;

  /// No description provided for @appsPickerServerPickTitle.
  ///
  /// In ru, this message translates to:
  /// **'Через какой сервер?'**
  String get appsPickerServerPickTitle;

  /// No description provided for @appsPickerServerEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Нет серверов, которые можно закрепить. Добавьте или обновите подписку.'**
  String get appsPickerServerEmpty;

  /// No description provided for @appsPickerServerUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Сервер недоступен'**
  String get appsPickerServerUnavailable;

  /// No description provided for @appsPickerServerUnavailableHint.
  ///
  /// In ru, this message translates to:
  /// **'Узел пропал из подписки или не поддерживается. Приложение ждёт и не выходит в интернет, пока вы не выберете другой сервер.'**
  String get appsPickerServerUnavailableHint;

  /// No description provided for @appsPickerServerStrictHint.
  ///
  /// In ru, this message translates to:
  /// **'В режиме «Полная защита» выбор своего сервера не действует'**
  String get appsPickerServerStrictHint;

  /// No description provided for @appsPickerActionDefault.
  ///
  /// In ru, this message translates to:
  /// **'Сброс'**
  String get appsPickerActionDefault;

  /// No description provided for @appsPickerGooglePlayNote.
  ///
  /// In ru, this message translates to:
  /// **'Показаны приложения с выходом в сеть (совместимо с Google Play).'**
  String get appsPickerGooglePlayNote;

  /// No description provided for @strictIsolationTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Защита и приватность'**
  String get strictIsolationTooltip;

  /// No description provided for @settingsStrictIsolationTitle.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита'**
  String get settingsStrictIsolationTitle;

  /// No description provided for @settingsStrictIsolationSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Весь интернет — только через VPN. Включает все три защиты'**
  String get settingsStrictIsolationSubtitle;

  /// No description provided for @strictIsolationStatusActive.
  ///
  /// In ru, this message translates to:
  /// **'Активна'**
  String get strictIsolationStatusActive;

  /// No description provided for @strictIsolationStatusOff.
  ///
  /// In ru, this message translates to:
  /// **'Выкл'**
  String get strictIsolationStatusOff;

  /// No description provided for @strictIsolationToggleTitle.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита'**
  String get strictIsolationToggleTitle;

  /// No description provided for @strictIsolationToggleHint.
  ///
  /// In ru, this message translates to:
  /// **'Весь интернет идёт через VPN, без исключений'**
  String get strictIsolationToggleHint;

  /// No description provided for @strictIsolationNoticePendingHint.
  ///
  /// In ru, this message translates to:
  /// **'Защита сработает при подключении VPN.'**
  String get strictIsolationNoticePendingHint;

  /// No description provided for @strictIsolationNoticeOffHint.
  ///
  /// In ru, this message translates to:
  /// **'Снова действуют ваши правила маршрутизации.'**
  String get strictIsolationNoticeOffHint;

  /// No description provided for @strictIsolationBlockLanTitle.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть от устройств в Wi-Fi'**
  String get strictIsolationBlockLanTitle;

  /// No description provided for @strictIsolationBlockLanHint.
  ///
  /// In ru, this message translates to:
  /// **'Принтеры и ТВ не видны; интернет дома работает'**
  String get strictIsolationBlockLanHint;

  /// No description provided for @strictIsolationPinIpTitle.
  ///
  /// In ru, this message translates to:
  /// **'Следить за адресом'**
  String get strictIsolationPinIpTitle;

  /// No description provided for @strictIsolationPinIpHint.
  ///
  /// In ru, this message translates to:
  /// **'Остановит интернет, если сменится адрес или страна'**
  String get strictIsolationPinIpHint;

  /// No description provided for @strictIsolationStatusOffTitle.
  ///
  /// In ru, this message translates to:
  /// **'Обычная защита'**
  String get strictIsolationStatusOffTitle;

  /// No description provided for @strictIsolationStatusOffHint.
  ///
  /// In ru, this message translates to:
  /// **'Домашняя сеть и ваши правила работают как обычно'**
  String get strictIsolationStatusOffHint;

  /// No description provided for @protectionStatusKillSwitchTitle.
  ///
  /// In ru, this message translates to:
  /// **'Блокировка сети включена'**
  String get protectionStatusKillSwitchTitle;

  /// No description provided for @protectionStatusKillSwitchHint.
  ///
  /// In ru, this message translates to:
  /// **'Если VPN упадёт, интернет сразу остановится'**
  String get protectionStatusKillSwitchHint;

  /// No description provided for @protectionStatusKillSwitchHoldTitle.
  ///
  /// In ru, this message translates to:
  /// **'Интернет остановлен для защиты'**
  String get protectionStatusKillSwitchHoldTitle;

  /// No description provided for @protectionStatusKillSwitchHoldHint.
  ///
  /// In ru, this message translates to:
  /// **'VPN оборвался. Переподключитесь к серверу или отключите защиту ниже'**
  String get protectionStatusKillSwitchHoldHint;

  /// No description provided for @protectionSummaryNormal.
  ///
  /// In ru, this message translates to:
  /// **'Обычный режим'**
  String get protectionSummaryNormal;

  /// No description provided for @protectionSummaryStrict.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита'**
  String get protectionSummaryStrict;

  /// No description provided for @protectionSummaryIpv6Off.
  ///
  /// In ru, this message translates to:
  /// **'IPv6 выкл'**
  String get protectionSummaryIpv6Off;

  /// No description provided for @protectionSummaryIpv6On.
  ///
  /// In ru, this message translates to:
  /// **'IPv6 вкл'**
  String get protectionSummaryIpv6On;

  /// No description provided for @protectionEnvExitTitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверка адреса и окружения'**
  String get protectionEnvExitTitle;

  /// No description provided for @protectionEnvDisconnectedHint.
  ///
  /// In ru, this message translates to:
  /// **'Подключитесь к VPN, чтобы проверить внешний IP и окружение'**
  String get protectionEnvDisconnectedHint;

  /// No description provided for @protectionEnvConnectedHint.
  ///
  /// In ru, this message translates to:
  /// **'Тип IP, часовой пояс и язык устройства — нажмите для проверки'**
  String get protectionEnvConnectedHint;

  /// No description provided for @protectionEnvExitCheck.
  ///
  /// In ru, this message translates to:
  /// **'Проверить'**
  String get protectionEnvExitCheck;

  /// No description provided for @protectionEnvIpPinned.
  ///
  /// In ru, this message translates to:
  /// **'IP закреплён'**
  String get protectionEnvIpPinned;

  /// No description provided for @protectionEnvIpResidential.
  ///
  /// In ru, this message translates to:
  /// **'Домашний IP'**
  String get protectionEnvIpResidential;

  /// No description provided for @protectionEnvIpIsp.
  ///
  /// In ru, this message translates to:
  /// **'Провайдерский IP'**
  String get protectionEnvIpIsp;

  /// No description provided for @protectionEnvIpDatacenter.
  ///
  /// In ru, this message translates to:
  /// **'Дата-центр'**
  String get protectionEnvIpDatacenter;

  /// No description provided for @protectionEnvIpUnknown.
  ///
  /// In ru, this message translates to:
  /// **'Тип IP не указан'**
  String get protectionEnvIpUnknown;

  /// No description provided for @protectionEnvTzMatch.
  ///
  /// In ru, this message translates to:
  /// **'Пояс {offset} ✓'**
  String protectionEnvTzMatch(String offset);

  /// No description provided for @protectionEnvTzMismatch.
  ///
  /// In ru, this message translates to:
  /// **'Пояс {offset} ≠ {country}'**
  String protectionEnvTzMismatch(String offset, String country);

  /// No description provided for @protectionEnvLangMatch.
  ///
  /// In ru, this message translates to:
  /// **'Язык {lang} ✓'**
  String protectionEnvLangMatch(String lang);

  /// No description provided for @protectionEnvLangMismatch.
  ///
  /// In ru, this message translates to:
  /// **'Язык {lang} ≠ {country}'**
  String protectionEnvLangMismatch(String lang, String country);

  /// No description provided for @routingBypassLanStrictHint.
  ///
  /// In ru, this message translates to:
  /// **'Управляется в «Защита и приватность»'**
  String get routingBypassLanStrictHint;

  /// No description provided for @strictIsolationStatusWaitingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита готова'**
  String get strictIsolationStatusWaitingTitle;

  /// No description provided for @strictIsolationStatusWaitingHint.
  ///
  /// In ru, this message translates to:
  /// **'Подключитесь к VPN — защита включится сама'**
  String get strictIsolationStatusWaitingHint;

  /// No description provided for @strictIsolationStatusCheckingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем защиту…'**
  String get strictIsolationStatusCheckingTitle;

  /// No description provided for @strictIsolationStatusCheckingHint.
  ///
  /// In ru, this message translates to:
  /// **'Это займёт пару секунд'**
  String get strictIsolationStatusCheckingHint;

  /// No description provided for @strictIsolationStatusOkTitle.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита включена'**
  String get strictIsolationStatusOkTitle;

  /// No description provided for @strictIsolationStatusOkHint.
  ///
  /// In ru, this message translates to:
  /// **'Весь трафик через VPN · {exit}'**
  String strictIsolationStatusOkHint(String exit);

  /// No description provided for @strictIsolationStatusWarnTitle.
  ///
  /// In ru, this message translates to:
  /// **'Защита работает'**
  String get strictIsolationStatusWarnTitle;

  /// No description provided for @strictIsolationStatusWarnDeviceHint.
  ///
  /// In ru, this message translates to:
  /// **'Пояс или язык телефона отличаются от страны сервера — это не утечка'**
  String get strictIsolationStatusWarnDeviceHint;

  /// No description provided for @strictIsolationStatusWarnDatacenterHint.
  ///
  /// In ru, this message translates to:
  /// **'Сервер в дата-центре — редкие сайты могут чаще просить капчу'**
  String get strictIsolationStatusWarnDatacenterHint;

  /// No description provided for @strictIsolationStatusUnverifiedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита включена'**
  String get strictIsolationStatusUnverifiedTitle;

  /// No description provided for @strictIsolationStatusUnverifiedHint.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите, чтобы проверить ваш адрес в интернете'**
  String get strictIsolationStatusUnverifiedHint;

  /// No description provided for @strictIsolationStatusMismatchTitle.
  ///
  /// In ru, this message translates to:
  /// **'Адрес изменился'**
  String get strictIsolationStatusMismatchTitle;

  /// No description provided for @strictIsolationStatusMismatchHint.
  ///
  /// In ru, this message translates to:
  /// **'Интернет остановлен — подтвердите новый адрес'**
  String get strictIsolationStatusMismatchHint;

  /// No description provided for @strictIsolationStatusMismatchDisconnectedHint.
  ///
  /// In ru, this message translates to:
  /// **'Туннель остановлен — подтвердите новый адрес'**
  String get strictIsolationStatusMismatchDisconnectedHint;

  /// No description provided for @strictIsolationVerifyNow.
  ///
  /// In ru, this message translates to:
  /// **'Проверить ещё раз'**
  String get strictIsolationVerifyNow;

  /// No description provided for @strictIsolationMismatchTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ваш адрес в интернете изменился'**
  String get strictIsolationMismatchTitle;

  /// No description provided for @strictIsolationDismissBanner.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть уведомление'**
  String get strictIsolationDismissBanner;

  /// No description provided for @strictIsolationMismatchSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Было: {prev}, стало: {next}. Интернет на паузе, пока вы не подтвердите новый адрес.'**
  String strictIsolationMismatchSubtitle(String prev, String next);

  /// No description provided for @strictIsolationMismatchDisconnectedSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Было: {prev}, стало: {next}. Адрес изменился, поэтому VPN остановлен — подтвердите новый адрес.'**
  String strictIsolationMismatchDisconnectedSubtitle(String prev, String next);

  /// No description provided for @strictIsolationConfirmNewExit.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить новый адрес'**
  String get strictIsolationConfirmNewExit;

  /// No description provided for @cabinetStatusActive.
  ///
  /// In ru, this message translates to:
  /// **'Активна'**
  String get cabinetStatusActive;

  /// No description provided for @cabinetStatusExpired.
  ///
  /// In ru, this message translates to:
  /// **'Истекла'**
  String get cabinetStatusExpired;

  /// No description provided for @cabinetStatusTrial.
  ///
  /// In ru, this message translates to:
  /// **'Пробный период'**
  String get cabinetStatusTrial;

  /// No description provided for @cabinetStatusLimited.
  ///
  /// In ru, this message translates to:
  /// **'Ограничена'**
  String get cabinetStatusLimited;

  /// No description provided for @cabinetStatusDisabled.
  ///
  /// In ru, this message translates to:
  /// **'Отключена'**
  String get cabinetStatusDisabled;

  /// No description provided for @cabinetMetricTraffic.
  ///
  /// In ru, this message translates to:
  /// **'Трафик'**
  String get cabinetMetricTraffic;

  /// No description provided for @cabinetMetricDevices.
  ///
  /// In ru, this message translates to:
  /// **'Устройства'**
  String get cabinetMetricDevices;

  /// No description provided for @cabinetMetricExpires.
  ///
  /// In ru, this message translates to:
  /// **'Действует до'**
  String get cabinetMetricExpires;

  /// No description provided for @cabinetGroupCabinet.
  ///
  /// In ru, this message translates to:
  /// **'Кабинет и бот'**
  String get cabinetGroupCabinet;

  /// No description provided for @cabinetGroupSupport.
  ///
  /// In ru, this message translates to:
  /// **'Поддержка'**
  String get cabinetGroupSupport;

  /// No description provided for @cabinetGroupSocial.
  ///
  /// In ru, this message translates to:
  /// **'Мы в соцсетях'**
  String get cabinetGroupSocial;

  /// No description provided for @cabinetGroupDocs.
  ///
  /// In ru, this message translates to:
  /// **'Документы'**
  String get cabinetGroupDocs;

  /// No description provided for @cabinetGroupOther.
  ///
  /// In ru, this message translates to:
  /// **'Ссылки'**
  String get cabinetGroupOther;

  /// No description provided for @cabinetLinkConfirmTitle.
  ///
  /// In ru, this message translates to:
  /// **'Открыть сайт в браузере?'**
  String get cabinetLinkConfirmTitle;

  /// No description provided for @cabinetLinkConfirmBody.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка {host} откроется вне Fetu. Не вводите пароли и данные карты, если не уверены в сайте.'**
  String cabinetLinkConfirmBody(String host);

  /// No description provided for @cabinetLinkConfirmIdn.
  ///
  /// In ru, this message translates to:
  /// **'Внимание: в адресе необычные символы — сайт может имитировать другой.'**
  String get cabinetLinkConfirmIdn;

  /// No description provided for @cabinetLinkOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get cabinetLinkOpen;

  /// No description provided for @cabinetDevicesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Устройства'**
  String get cabinetDevicesTitle;

  /// No description provided for @cabinetDevicesEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Устройств пока нет'**
  String get cabinetDevicesEmpty;

  /// No description provided for @cabinetDevicesManage.
  ///
  /// In ru, this message translates to:
  /// **'Управление устройствами'**
  String get cabinetDevicesManage;

  /// No description provided for @cabinetDeviceCurrent.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство'**
  String get cabinetDeviceCurrent;

  /// No description provided for @cabinetDeviceLastSeen.
  ///
  /// In ru, this message translates to:
  /// **'Был в сети: {date}'**
  String cabinetDeviceLastSeen(String date);

  /// No description provided for @cabinetDeviceRename.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать'**
  String get cabinetDeviceRename;

  /// No description provided for @cabinetDeviceRenameTitle.
  ///
  /// In ru, this message translates to:
  /// **'Название устройства'**
  String get cabinetDeviceRenameTitle;

  /// No description provided for @cabinetDeviceRemove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get cabinetDeviceRemove;

  /// No description provided for @cabinetDeviceRemoveTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить устройство?'**
  String get cabinetDeviceRemoveTitle;

  /// No description provided for @cabinetDeviceRemoveBody.
  ///
  /// In ru, this message translates to:
  /// **'«{name}» потеряет доступ к VPN, а место в тарифе освободится.'**
  String cabinetDeviceRemoveBody(String name);

  /// No description provided for @cabinetDeviceAdd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить устройство'**
  String get cabinetDeviceAdd;

  /// No description provided for @cabinetDeviceAddHint.
  ///
  /// In ru, this message translates to:
  /// **'Создаст отдельный ключ для телевизора или другого устройства.'**
  String get cabinetDeviceAddHint;

  /// No description provided for @cabinetDeviceIssued.
  ///
  /// In ru, this message translates to:
  /// **'Ключ создан'**
  String get cabinetDeviceIssued;

  /// No description provided for @cabinetDeviceIssuedHint.
  ///
  /// In ru, this message translates to:
  /// **'Откройте эту ссылку подписки на новом устройстве и никому её не показывайте.'**
  String get cabinetDeviceIssuedHint;

  /// No description provided for @cabinetDeviceCopyLink.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать ссылку'**
  String get cabinetDeviceCopyLink;

  /// No description provided for @cabinetErrUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Сервис недоступен. Проверьте интернет и повторите.'**
  String get cabinetErrUnavailable;

  /// No description provided for @cabinetErrNotAllowed.
  ///
  /// In ru, this message translates to:
  /// **'Провайдер не разрешил это действие.'**
  String get cabinetErrNotAllowed;

  /// No description provided for @cabinetErrNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Устройство не найдено — обновите список.'**
  String get cabinetErrNotFound;

  /// No description provided for @cabinetErrRateLimited.
  ///
  /// In ru, this message translates to:
  /// **'Слишком много запросов. Подождите минуту.'**
  String get cabinetErrRateLimited;

  /// No description provided for @cabinetErrNoSlot.
  ///
  /// In ru, this message translates to:
  /// **'Все места тарифа заняты. Удалите ненужное устройство.'**
  String get cabinetErrNoSlot;

  /// No description provided for @cabinetErrInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Провайдер вернул неожиданный ответ.'**
  String get cabinetErrInvalid;

  /// No description provided for @cabinetDevicePickReplace.
  ///
  /// In ru, this message translates to:
  /// **'Все места тарифа заняты. Выберите устройство, место которого получит новое'**
  String get cabinetDevicePickReplace;

  /// No description provided for @cabinetDeviceReplace.
  ///
  /// In ru, this message translates to:
  /// **'Заменить'**
  String get cabinetDeviceReplace;

  /// No description provided for @cabinetTrafficLeft.
  ///
  /// In ru, this message translates to:
  /// **'Осталось {amount}'**
  String cabinetTrafficLeft(String amount);

  /// No description provided for @cabinetQuotaExhausted.
  ///
  /// In ru, this message translates to:
  /// **'Лимит исчерпан'**
  String get cabinetQuotaExhausted;

  /// No description provided for @cabinetDaysLeft.
  ///
  /// In ru, this message translates to:
  /// **'{days, plural, one{остался {days} день} few{осталось {days} дня} many{осталось {days} дней} other{осталось {days} дн.}}'**
  String cabinetDaysLeft(int days);

  /// No description provided for @cabinetExpiresToday.
  ///
  /// In ru, this message translates to:
  /// **'истекает сегодня'**
  String get cabinetExpiresToday;

  /// No description provided for @cabinetExpiredNote.
  ///
  /// In ru, this message translates to:
  /// **'истекла'**
  String get cabinetExpiredNote;

  /// No description provided for @routingStrictActiveTitle.
  ///
  /// In ru, this message translates to:
  /// **'Строгая защита активна'**
  String get routingStrictActiveTitle;

  /// No description provided for @routingStrictActiveBody.
  ///
  /// In ru, this message translates to:
  /// **'Весь трафик идёт только через VPN. Местные исключения временно на паузе — работает лишь блокировка рекламы.'**
  String get routingStrictActiveBody;

  /// No description provided for @routingSectionProviders.
  ///
  /// In ru, this message translates to:
  /// **'Правила сервисов'**
  String get routingSectionProviders;

  /// No description provided for @routingProviderAutoTitle.
  ///
  /// In ru, this message translates to:
  /// **'Авто (по активному VPN)'**
  String get routingProviderAutoTitle;

  /// No description provided for @routingProviderAutoDescActive.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас работают правила: {name}'**
  String routingProviderAutoDescActive(String name);

  /// No description provided for @routingProviderAutoDescEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Подхватывает правила того сервиса, к которому вы подключены'**
  String get routingProviderAutoDescEmpty;

  /// No description provided for @routingProviderBadgeActive.
  ///
  /// In ru, this message translates to:
  /// **'Активен'**
  String get routingProviderBadgeActive;

  /// No description provided for @routingProviderBadgePinned.
  ///
  /// In ru, this message translates to:
  /// **'Выбран вручную'**
  String get routingProviderBadgePinned;

  /// No description provided for @routingProviderPinAction.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать'**
  String get routingProviderPinAction;

  /// No description provided for @routingProviderDetailsLabel.
  ///
  /// In ru, this message translates to:
  /// **'Что внутри ({count})'**
  String routingProviderDetailsLabel(int count);

  /// No description provided for @routingProviderNoRulesDesc.
  ///
  /// In ru, this message translates to:
  /// **'Этот сервис не передаёт свои списки — работают готовые базы Fetu'**
  String get routingProviderNoRulesDesc;

  /// No description provided for @routingPackDownloadAction.
  ///
  /// In ru, this message translates to:
  /// **'Скачать'**
  String get routingPackDownloadAction;

  /// No description provided for @routingPackRefreshAction.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get routingPackRefreshAction;

  /// No description provided for @routingPackDeleteAction.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get routingPackDeleteAction;

  /// No description provided for @routingPackActionsTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Действия'**
  String get routingPackActionsTooltip;

  /// No description provided for @routingProviderSummaryReady.
  ///
  /// In ru, this message translates to:
  /// **'Список готов и используется'**
  String get routingProviderSummaryReady;

  /// No description provided for @routingProviderSummaryInline.
  ///
  /// In ru, this message translates to:
  /// **'Правила сервиса активны'**
  String get routingProviderSummaryInline;

  /// No description provided for @routingProviderSummaryPending.
  ///
  /// In ru, this message translates to:
  /// **'Загрузится при подключении VPN'**
  String get routingProviderSummaryPending;

  /// No description provided for @routingProviderSummaryLkg.
  ///
  /// In ru, this message translates to:
  /// **'Работает сохранённый список'**
  String get routingProviderSummaryLkg;

  /// No description provided for @routingProviderSummaryFailed.
  ///
  /// In ru, this message translates to:
  /// **'Загрузится при подключении VPN'**
  String get routingProviderSummaryFailed;

  /// No description provided for @routingProviderSummaryDisabled.
  ///
  /// In ru, this message translates to:
  /// **'Список этого сервиса выключен'**
  String get routingProviderSummaryDisabled;

  /// No description provided for @routingProviderRemoveTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Удалить список'**
  String get routingProviderRemoveTooltip;

  /// No description provided for @routingSectionGeoBases.
  ///
  /// In ru, this message translates to:
  /// **'Готовые списки · GitHub'**
  String get routingSectionGeoBases;

  /// No description provided for @routingGeoNeedVpnNote.
  ///
  /// In ru, this message translates to:
  /// **'Подключите VPN, чтобы скачать базу'**
  String get routingGeoNeedVpnNote;

  /// No description provided for @routingGeoSummaryReady.
  ///
  /// In ru, this message translates to:
  /// **'Скачано с GitHub: {ready} из {total}'**
  String routingGeoSummaryReady(int ready, int total);

  /// No description provided for @routingGeoSummaryNeedDownload.
  ///
  /// In ru, this message translates to:
  /// **'Загрузятся сами после подключения VPN'**
  String get routingGeoSummaryNeedDownload;

  /// No description provided for @routingGeoSummaryFailed.
  ///
  /// In ru, this message translates to:
  /// **'Подключите VPN, чтобы загрузить базы'**
  String get routingGeoSummaryFailed;

  /// No description provided for @routingGeoStatusReady.
  ///
  /// In ru, this message translates to:
  /// **'Скачано'**
  String get routingGeoStatusReady;

  /// No description provided for @routingGeoStatusLkg.
  ///
  /// In ru, this message translates to:
  /// **'Из кэша'**
  String get routingGeoStatusLkg;

  /// No description provided for @routingRegionSelectHint.
  ///
  /// In ru, this message translates to:
  /// **'Выберите страну, чтобы банки и местные сайты шли напрямую'**
  String get routingRegionSelectHint;

  /// No description provided for @routingPackRknTitle.
  ///
  /// In ru, this message translates to:
  /// **'Недоступные напрямую ресурсы — через VPN'**
  String get routingPackRknTitle;

  /// No description provided for @routingPackRknDesc.
  ///
  /// In ru, this message translates to:
  /// **'GitHub · RunetFreedom (реестр заблокированных сайтов)'**
  String get routingPackRknDesc;

  /// No description provided for @routingSectionBaseProtection.
  ///
  /// In ru, this message translates to:
  /// **'Базовая защита и сеть'**
  String get routingSectionBaseProtection;

  /// No description provided for @routingSectionCustomLists.
  ///
  /// In ru, this message translates to:
  /// **'Свои списки (.srs)'**
  String get routingSectionCustomLists;

  /// No description provided for @routingCustomAddBtn.
  ///
  /// In ru, this message translates to:
  /// **'Добавить ссылку на .srs'**
  String get routingCustomAddBtn;

  /// No description provided for @routingCustomSheetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Свой список правил (.srs)'**
  String get routingCustomSheetTitle;

  /// No description provided for @routingCustomSheetHint.
  ///
  /// In ru, this message translates to:
  /// **'Вставьте HTTPS-ссылку на файл .srs — например, из GitHub или от провайдера.'**
  String get routingCustomSheetHint;

  /// No description provided for @routingCustomUrlLabel.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка https://.../*.srs'**
  String get routingCustomUrlLabel;

  /// No description provided for @routingCustomNameLabel.
  ///
  /// In ru, this message translates to:
  /// **'Название (необязательно)'**
  String get routingCustomNameLabel;

  /// No description provided for @routingCustomNameHint.
  ///
  /// In ru, this message translates to:
  /// **'Например: Игры или Новости'**
  String get routingCustomNameHint;

  /// No description provided for @routingCustomActionLabel.
  ///
  /// In ru, this message translates to:
  /// **'Что делать с адресами из списка?'**
  String get routingCustomActionLabel;

  /// No description provided for @routingCustomActionHint.
  ///
  /// In ru, this message translates to:
  /// **'Файл .srs содержит только адреса — выберите, как открывать эти сайты:'**
  String get routingCustomActionHint;

  /// No description provided for @routingCustomActionProxyDesc.
  ///
  /// In ru, this message translates to:
  /// **'Для заблокированных сайтов, соцсетей и сервисов'**
  String get routingCustomActionProxyDesc;

  /// No description provided for @routingCustomActionDirectDesc.
  ///
  /// In ru, this message translates to:
  /// **'Для банков, российских сайтов и локальных сервисов'**
  String get routingCustomActionDirectDesc;

  /// No description provided for @routingCustomActionBlockDesc.
  ///
  /// In ru, this message translates to:
  /// **'Для списков рекламы, баннеров и трекеров'**
  String get routingCustomActionBlockDesc;

  /// No description provided for @routingCustomStatusPending.
  ///
  /// In ru, this message translates to:
  /// **'Загрузится при VPN'**
  String get routingCustomStatusPending;

  /// No description provided for @routingCustomSubmitBtn.
  ///
  /// In ru, this message translates to:
  /// **'Скачать и добавить'**
  String get routingCustomSubmitBtn;

  /// No description provided for @routingCustomPasteBtn.
  ///
  /// In ru, this message translates to:
  /// **'Вставить и добавить'**
  String get routingCustomPasteBtn;

  /// No description provided for @routingCustomErrEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Введите HTTPS-ссылку на файл .srs'**
  String get routingCustomErrEmpty;

  /// No description provided for @routingCustomErrHttps.
  ///
  /// In ru, this message translates to:
  /// **'Разрешены только безопасные ссылки https://'**
  String get routingCustomErrHttps;

  /// No description provided for @routingCustomErrDuplicate.
  ///
  /// In ru, this message translates to:
  /// **'Эта ссылка уже добавлена'**
  String get routingCustomErrDuplicate;

  /// No description provided for @routingCustomErrLimit.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут лимит своих списков'**
  String get routingCustomErrLimit;

  /// No description provided for @routingCustomSizeKb.
  ///
  /// In ru, this message translates to:
  /// **'{kb} КБ'**
  String routingCustomSizeKb(int kb);

  /// No description provided for @routingCustomRefreshTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Обновить файл'**
  String get routingCustomRefreshTooltip;

  /// No description provided for @routingCustomDeleteTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Удалить список'**
  String get routingCustomDeleteTooltip;

  /// No description provided for @routingRuleAlreadyViaVpn.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас и так через VPN'**
  String get routingRuleAlreadyViaVpn;

  /// No description provided for @routingRuleAlreadyDirect.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас и так напрямую'**
  String get routingRuleAlreadyDirect;

  /// No description provided for @routingAppsConfiguredSection.
  ///
  /// In ru, this message translates to:
  /// **'Настроенные'**
  String get routingAppsConfiguredSection;

  /// No description provided for @routingAppsCatalogSection.
  ///
  /// In ru, this message translates to:
  /// **'Все приложения'**
  String get routingAppsCatalogSection;

  /// No description provided for @routingAppsSystemSection.
  ///
  /// In ru, this message translates to:
  /// **'Системные компоненты'**
  String get routingAppsSystemSection;

  /// No description provided for @routingAppsSystemEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Скрытых системных компонентов с доступом в сеть нет'**
  String get routingAppsSystemEmpty;

  /// No description provided for @routingAppActionDefaultHint.
  ///
  /// In ru, this message translates to:
  /// **'Работает по выбранному режиму'**
  String get routingAppActionDefaultHint;

  /// No description provided for @routingAppActionDirectHint.
  ///
  /// In ru, this message translates to:
  /// **'Всегда напрямую, без VPN'**
  String get routingAppActionDirectHint;

  /// No description provided for @routingAppActionProxyHint.
  ///
  /// In ru, this message translates to:
  /// **'Всегда через VPN (даже местное)'**
  String get routingAppActionProxyHint;

  /// No description provided for @routingAppActionBlockHint.
  ///
  /// In ru, this message translates to:
  /// **'Запретить доступ в интернет'**
  String get routingAppActionBlockHint;

  /// No description provided for @routingAppActionServerHint.
  ///
  /// In ru, this message translates to:
  /// **'Всегда через выбранный сервер, отдельно от основного VPN'**
  String get routingAppActionServerHint;

  /// No description provided for @routingRuleUnavailableExit.
  ///
  /// In ru, this message translates to:
  /// **'Сервер недоступен'**
  String get routingRuleUnavailableExit;

  /// No description provided for @desktopAppsHintExcept.
  ///
  /// In ru, this message translates to:
  /// **'Выберите программу — её службы и все процессы из её папки пойдут по этому правилу.'**
  String get desktopAppsHintExcept;

  /// No description provided for @desktopAppsHintOnly.
  ///
  /// In ru, this message translates to:
  /// **'Отметьте программы, которые пойдут через VPN. Остальные работают напрямую.'**
  String get desktopAppsHintOnly;

  /// No description provided for @desktopAppsSearchHint.
  ///
  /// In ru, this message translates to:
  /// **'Поиск программы…'**
  String get desktopAppsSearchHint;

  /// No description provided for @desktopAppsShowRunning.
  ///
  /// In ru, this message translates to:
  /// **'Запущенные'**
  String get desktopAppsShowRunning;

  /// No description provided for @desktopAppsLoading.
  ///
  /// In ru, this message translates to:
  /// **'Ищем программы…'**
  String get desktopAppsLoading;

  /// No description provided for @desktopAppsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не найдено'**
  String get desktopAppsEmpty;

  /// No description provided for @desktopAppsEmptyRunning.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас нет запущенных программ с доступом в сеть'**
  String get desktopAppsEmptyRunning;

  /// No description provided for @desktopAppsCatalogSection.
  ///
  /// In ru, this message translates to:
  /// **'Программы'**
  String get desktopAppsCatalogSection;

  /// No description provided for @desktopAppsRunningSection.
  ///
  /// In ru, this message translates to:
  /// **'Запущенные сейчас'**
  String get desktopAppsRunningSection;

  /// No description provided for @desktopAppsProcessCount.
  ///
  /// In ru, this message translates to:
  /// **'Процессов: {count}'**
  String desktopAppsProcessCount(int count);

  /// No description provided for @desktopAppsMoreProcesses.
  ///
  /// In ru, this message translates to:
  /// **'+ ещё {count}'**
  String desktopAppsMoreProcesses(int count);

  /// No description provided for @desktopAppsRuleCovers.
  ///
  /// In ru, this message translates to:
  /// **'В правило войдёт'**
  String get desktopAppsRuleCovers;

  /// No description provided for @desktopAppsIncludeFolder.
  ///
  /// In ru, this message translates to:
  /// **'Все процессы из папки программы'**
  String get desktopAppsIncludeFolder;

  /// No description provided for @desktopAppsIncludeFolderHint.
  ///
  /// In ru, this message translates to:
  /// **'Службы, обновления и игры из папки программы'**
  String get desktopAppsIncludeFolderHint;

  /// No description provided for @desktopAppsRunningSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Запущено сейчас'**
  String get desktopAppsRunningSubtitle;

  /// No description provided for @steamDirectPresetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Steam и игры напрямую'**
  String get steamDirectPresetTitle;

  /// No description provided for @steamDirectPresetSubtitleApplyGames.
  ///
  /// In ru, this message translates to:
  /// **'Клиент, скачивание обновлений и игры из папок Steam пойдут без VPN.'**
  String get steamDirectPresetSubtitleApplyGames;

  /// No description provided for @steamDirectPresetSubtitleApplyClientOnly.
  ///
  /// In ru, this message translates to:
  /// **'Клиент и службы Steam пойдут без VPN. Папку игр определить не удалось — её можно добавить в правиле Steam ниже.'**
  String get steamDirectPresetSubtitleApplyClientOnly;

  /// No description provided for @steamDirectPresetSubtitleActiveGames.
  ///
  /// In ru, this message translates to:
  /// **'Клиент, обновления и игры из папок Steam идут мимо VPN.'**
  String get steamDirectPresetSubtitleActiveGames;

  /// No description provided for @steamDirectPresetSubtitleActiveClientOnly.
  ///
  /// In ru, this message translates to:
  /// **'Клиент Steam идёт мимо VPN. Папки игр в правило не входят.'**
  String get steamDirectPresetSubtitleActiveClientOnly;

  /// No description provided for @routingSitesCatalogSection.
  ///
  /// In ru, this message translates to:
  /// **'Популярные сайты'**
  String get routingSitesCatalogSection;

  /// No description provided for @routingSitesCustomSection.
  ///
  /// In ru, this message translates to:
  /// **'Новый сайт'**
  String get routingSitesCustomSection;

  /// No description provided for @routingSitesCatalogFooter.
  ///
  /// In ru, this message translates to:
  /// **'В поиске ещё {count}+ сайтов — введите название, домен или с опечаткой'**
  String routingSitesCatalogFooter(int count);

  /// No description provided for @routingSiteGroupSub.
  ///
  /// In ru, this message translates to:
  /// **'{domain} · {count} адр.'**
  String routingSiteGroupSub(String domain, int count);

  /// No description provided for @routingSiteActionDefaultHint.
  ///
  /// In ru, this message translates to:
  /// **'По выбранному режиму (убрать правило)'**
  String get routingSiteActionDefaultHint;

  /// No description provided for @routingSiteNoCatalogMatch.
  ///
  /// In ru, this message translates to:
  /// **'В каталоге не найдено — введите домен целиком (например, site.ru)'**
  String get routingSiteNoCatalogMatch;

  /// No description provided for @realDelaySuccess.
  ///
  /// In ru, this message translates to:
  /// **'Соединение работает'**
  String get realDelaySuccess;

  /// No description provided for @telemetryDetailsShow.
  ///
  /// In ru, this message translates to:
  /// **'Все параметры'**
  String get telemetryDetailsShow;

  /// No description provided for @telemetryDetailsHide.
  ///
  /// In ru, this message translates to:
  /// **'Свернуть'**
  String get telemetryDetailsHide;

  /// No description provided for @diagnosticsReportShow.
  ///
  /// In ru, this message translates to:
  /// **'Показать текст отчёта'**
  String get diagnosticsReportShow;

  /// No description provided for @diagnosticsReportHide.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть текст отчёта'**
  String get diagnosticsReportHide;

  /// No description provided for @diagnosticsLogShowAll.
  ///
  /// In ru, this message translates to:
  /// **'Показать все ({count})'**
  String diagnosticsLogShowAll(int count);

  /// No description provided for @diagnosticsLogCollapse.
  ///
  /// In ru, this message translates to:
  /// **'Свернуть журнал'**
  String get diagnosticsLogCollapse;

  /// No description provided for @diagnosticsLevelInfo.
  ///
  /// In ru, this message translates to:
  /// **'Инфо'**
  String get diagnosticsLevelInfo;

  /// No description provided for @diagnosticsLevelWarn.
  ///
  /// In ru, this message translates to:
  /// **'Предупреждение'**
  String get diagnosticsLevelWarn;

  /// No description provided for @diagnosticsLevelError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка'**
  String get diagnosticsLevelError;

  /// No description provided for @diagnosticsLevelFatal.
  ///
  /// In ru, this message translates to:
  /// **'Критично'**
  String get diagnosticsLevelFatal;

  /// No description provided for @diagnosticsSourceStartup.
  ///
  /// In ru, this message translates to:
  /// **'Запуск'**
  String get diagnosticsSourceStartup;

  /// No description provided for @diagnosticsSourceCore.
  ///
  /// In ru, this message translates to:
  /// **'Ядро'**
  String get diagnosticsSourceCore;

  /// No description provided for @diagnosticsSourceTunnel.
  ///
  /// In ru, this message translates to:
  /// **'Туннель'**
  String get diagnosticsSourceTunnel;

  /// No description provided for @diagnosticsSourceFailover.
  ///
  /// In ru, this message translates to:
  /// **'Резервные каналы'**
  String get diagnosticsSourceFailover;

  /// No description provided for @diagnosticsSourceFlutter.
  ///
  /// In ru, this message translates to:
  /// **'Интерфейс'**
  String get diagnosticsSourceFlutter;

  /// No description provided for @diagnosticsSourcePlatform.
  ///
  /// In ru, this message translates to:
  /// **'Платформа'**
  String get diagnosticsSourcePlatform;

  /// No description provided for @diagnosticsSourceZone.
  ///
  /// In ru, this message translates to:
  /// **'Ошибки приложения'**
  String get diagnosticsSourceZone;

  /// No description provided for @diagnosticsSourceStrictIsolation.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита'**
  String get diagnosticsSourceStrictIsolation;

  /// No description provided for @diagnosticsSourceAutoConnect.
  ///
  /// In ru, this message translates to:
  /// **'Автоподключение'**
  String get diagnosticsSourceAutoConnect;

  /// No description provided for @diagnosticsEventInitFailed.
  ///
  /// In ru, this message translates to:
  /// **'Компонент не запустился'**
  String get diagnosticsEventInitFailed;

  /// No description provided for @diagnosticsEventBootstrapFailed.
  ///
  /// In ru, this message translates to:
  /// **'Приложение не запустилось'**
  String get diagnosticsEventBootstrapFailed;

  /// No description provided for @diagnosticsEventTunnelConnected.
  ///
  /// In ru, this message translates to:
  /// **'Туннель подключён'**
  String get diagnosticsEventTunnelConnected;

  /// No description provided for @diagnosticsEventTunnelDisconnected.
  ///
  /// In ru, this message translates to:
  /// **'Туннель отключён'**
  String get diagnosticsEventTunnelDisconnected;

  /// No description provided for @diagnosticsEventTunnelError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка туннеля'**
  String get diagnosticsEventTunnelError;

  /// No description provided for @diagnosticsEventTunnel.
  ///
  /// In ru, this message translates to:
  /// **'Событие туннеля'**
  String get diagnosticsEventTunnel;

  /// No description provided for @diagnosticsEventChannelsExhausted.
  ///
  /// In ru, this message translates to:
  /// **'Все каналы недоступны'**
  String get diagnosticsEventChannelsExhausted;

  /// No description provided for @diagnosticsEventChannelSwitched.
  ///
  /// In ru, this message translates to:
  /// **'Переключение на резервный канал'**
  String get diagnosticsEventChannelSwitched;

  /// No description provided for @diagnosticsEventExitPinned.
  ///
  /// In ru, this message translates to:
  /// **'Выходной адрес закреплён'**
  String get diagnosticsEventExitPinned;

  /// No description provided for @diagnosticsEventExitConfirmed.
  ///
  /// In ru, this message translates to:
  /// **'Выходной адрес подтверждён'**
  String get diagnosticsEventExitConfirmed;

  /// No description provided for @diagnosticsEventExitChanged.
  ///
  /// In ru, this message translates to:
  /// **'Выходной адрес изменился'**
  String get diagnosticsEventExitChanged;

  /// No description provided for @diagnosticsEventAutoConnectStarted.
  ///
  /// In ru, this message translates to:
  /// **'Автоподключение запущено'**
  String get diagnosticsEventAutoConnectStarted;

  /// No description provided for @diagnosticsEventAutoConnectSkipped.
  ///
  /// In ru, this message translates to:
  /// **'Автоподключение пропущено'**
  String get diagnosticsEventAutoConnectSkipped;

  /// No description provided for @diagnosticsEventCoreEvent.
  ///
  /// In ru, this message translates to:
  /// **'Событие ядра'**
  String get diagnosticsEventCoreEvent;

  /// No description provided for @diagnosticsEventCoreWarning.
  ///
  /// In ru, this message translates to:
  /// **'Предупреждение ядра'**
  String get diagnosticsEventCoreWarning;

  /// No description provided for @diagnosticsEventCoreError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка ядра'**
  String get diagnosticsEventCoreError;

  /// No description provided for @diagnosticsEventCoreFatal.
  ///
  /// In ru, this message translates to:
  /// **'Критическая ошибка ядра'**
  String get diagnosticsEventCoreFatal;

  /// No description provided for @diagnosticsEventFrameworkError.
  ///
  /// In ru, this message translates to:
  /// **'Сбой интерфейса'**
  String get diagnosticsEventFrameworkError;

  /// No description provided for @diagnosticsEventPlatformError.
  ///
  /// In ru, this message translates to:
  /// **'Сбой платформы'**
  String get diagnosticsEventPlatformError;

  /// No description provided for @diagnosticsEventUnhandledError.
  ///
  /// In ru, this message translates to:
  /// **'Необработанная ошибка'**
  String get diagnosticsEventUnhandledError;

  /// No description provided for @aboutTechnicalTitle.
  ///
  /// In ru, this message translates to:
  /// **'Технические сведения'**
  String get aboutTechnicalTitle;

  /// No description provided for @aboutTechnicalSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Ядро и поддерживаемые протоколы'**
  String get aboutTechnicalSubtitle;

  /// No description provided for @insecureTlsBannerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверка TLS-сертификата ослаблена'**
  String get insecureTlsBannerTitle;

  /// No description provided for @insecureTlsBannerSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Для выбранного сервера отключена проверка сертификата. Трафик может быть перехвачен.'**
  String get insecureTlsBannerSubtitle;

  /// No description provided for @serverInsecureTlsTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Проверка TLS-сертификата отключена'**
  String get serverInsecureTlsTooltip;

  /// No description provided for @sensitiveContentUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Защита экрана недоступна. Содержимое скрыто, чтобы сохранить приватность.'**
  String get sensitiveContentUnavailable;

  /// No description provided for @sensitiveContentRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get sensitiveContentRetry;

  /// No description provided for @sensitiveContentCopyFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось безопасно скопировать — содержимое не попало в буфер.'**
  String get sensitiveContentCopyFailed;

  /// No description provided for @statusRestricted.
  ///
  /// In ru, this message translates to:
  /// **'Ограничение'**
  String get statusRestricted;

  /// No description provided for @homeErrorMore.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get homeErrorMore;

  /// No description provided for @homeErrorSheetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Что можно сделать'**
  String get homeErrorSheetTitle;

  /// No description provided for @homeErrorActionFixTitle.
  ///
  /// In ru, this message translates to:
  /// **'Починить автоматически'**
  String get homeErrorActionFixTitle;

  /// No description provided for @homeErrorActionFixSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Сам проверит сеть, другой протокол и DNS'**
  String get homeErrorActionFixSubtitle;

  /// No description provided for @homeErrorActionRetryTitle.
  ///
  /// In ru, this message translates to:
  /// **'Повторить попытку'**
  String get homeErrorActionRetryTitle;

  /// No description provided for @homeErrorActionRetrySubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Подключиться к тому же серверу ещё раз'**
  String get homeErrorActionRetrySubtitle;

  /// No description provided for @homeErrorActionCheckServersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверить все серверы'**
  String get homeErrorActionCheckServersTitle;

  /// No description provided for @homeErrorActionCheckServersSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Подсветит живые серверы зелёной точкой'**
  String get homeErrorActionCheckServersSubtitle;

  /// No description provided for @homeErrorActionDismissTitle.
  ///
  /// In ru, this message translates to:
  /// **'Понятно, закрыть'**
  String get homeErrorActionDismissTitle;

  /// No description provided for @homeErrorActionDismissSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть это сообщение'**
  String get homeErrorActionDismissSubtitle;

  /// No description provided for @homeErrorActionUnlockKillSwitch.
  ///
  /// In ru, this message translates to:
  /// **'Открыть сеть'**
  String get homeErrorActionUnlockKillSwitch;

  /// No description provided for @subStillLoading.
  ///
  /// In ru, this message translates to:
  /// **'Приложение ещё загружает данные. Попробуйте снова через секунду.'**
  String get subStillLoading;

  /// No description provided for @settingsCheckServersOnRefreshTitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверка серверов'**
  String get settingsCheckServersOnRefreshTitle;

  /// No description provided for @settingsCheckServersOnRefreshSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Показывать рабочие после обновления'**
  String get settingsCheckServersOnRefreshSubtitle;

  /// No description provided for @homeTourStepServer.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на любой сервер, чтобы включить VPN. Повторное нажатие выключит его.'**
  String get homeTourStepServer;

  /// No description provided for @homeTourStepProtocol.
  ///
  /// In ru, this message translates to:
  /// **'Здесь можно вручную выбрать другой протокол, если у сервера их несколько.'**
  String get homeTourStepProtocol;

  /// No description provided for @homeTourStepRefreshTouch.
  ///
  /// In ru, this message translates to:
  /// **'Потяните список вниз — обновим подписку и сразу проверим, какие серверы работают.'**
  String get homeTourStepRefreshTouch;

  /// No description provided for @homeTourStepRefreshDesktop.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите F5 (или Ctrl+R) — обновим список и сразу проверим, какие серверы работают.'**
  String get homeTourStepRefreshDesktop;

  /// No description provided for @homeTourNext.
  ///
  /// In ru, this message translates to:
  /// **'Далее'**
  String get homeTourNext;

  /// No description provided for @homeTourDone.
  ///
  /// In ru, this message translates to:
  /// **'Понятно'**
  String get homeTourDone;

  /// No description provided for @homeTourStepCounter.
  ///
  /// In ru, this message translates to:
  /// **'{current} из {total}'**
  String homeTourStepCounter(int current, int total);

  /// No description provided for @actionClose.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get actionClose;

  /// No description provided for @actionDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get actionDone;

  /// No description provided for @subShareAction.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get subShareAction;

  /// No description provided for @subShareSheetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться подписками'**
  String get subShareSheetTitle;

  /// No description provided for @subShareSheetHint.
  ///
  /// In ru, this message translates to:
  /// **'Отметьте нужных провайдеров и выберите способ.'**
  String get subShareSheetHint;

  /// No description provided for @subShareSelectAll.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get subShareSelectAll;

  /// No description provided for @subShareClearSelection.
  ///
  /// In ru, this message translates to:
  /// **'Снять'**
  String get subShareClearSelection;

  /// No description provided for @subSharePickAtLeastOne.
  ///
  /// In ru, this message translates to:
  /// **'Выберите хотя бы одного провайдера.'**
  String get subSharePickAtLeastOne;

  /// No description provided for @subShareDeviceTv.
  ///
  /// In ru, this message translates to:
  /// **'Телевизор'**
  String get subShareDeviceTv;

  /// No description provided for @subShareDeviceDesktop.
  ///
  /// In ru, this message translates to:
  /// **'Компьютер'**
  String get subShareDeviceDesktop;

  /// No description provided for @subShareDeviceTablet.
  ///
  /// In ru, this message translates to:
  /// **'Планшет'**
  String get subShareDeviceTablet;

  /// No description provided for @subShareDevicePhone.
  ///
  /// In ru, this message translates to:
  /// **'Телефон'**
  String get subShareDevicePhone;

  /// No description provided for @subShareSendTitleDesktop.
  ///
  /// In ru, this message translates to:
  /// **'Отправить на компьютер'**
  String get subShareSendTitleDesktop;

  /// No description provided for @subShareSendTitleTablet.
  ///
  /// In ru, this message translates to:
  /// **'Отправить на планшет'**
  String get subShareSendTitleTablet;

  /// No description provided for @subShareSendTitlePhone.
  ///
  /// In ru, this message translates to:
  /// **'Отправить на телефон'**
  String get subShareSendTitlePhone;

  /// No description provided for @subShareManualLink.
  ///
  /// In ru, this message translates to:
  /// **'Вставить ссылку вручную'**
  String get subShareManualLink;

  /// No description provided for @subShareBackToList.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать из списка'**
  String get subShareBackToList;

  /// No description provided for @subShareFromDevice.
  ///
  /// In ru, this message translates to:
  /// **'От «{device}»'**
  String subShareFromDevice(String device);

  /// No description provided for @subShareConnectedTo.
  ///
  /// In ru, this message translates to:
  /// **'Подключено: {device}'**
  String subShareConnectedTo(String device);

  /// No description provided for @subShareFreeSlots.
  ///
  /// In ru, this message translates to:
  /// **'Свободно мест: {count}'**
  String subShareFreeSlots(int count);

  /// No description provided for @subShareLimitHint.
  ///
  /// In ru, this message translates to:
  /// **'Часть подписок не поместится (лимит 9 провайдеров).'**
  String get subShareLimitHint;

  /// No description provided for @subShareWillUpdateBadge.
  ///
  /// In ru, this message translates to:
  /// **'Обновится'**
  String get subShareWillUpdateBadge;

  /// No description provided for @subShareNewKeyBadge.
  ///
  /// In ru, this message translates to:
  /// **'Отдельный ключ'**
  String get subShareNewKeyBadge;

  /// No description provided for @subShareSharedLinkBadge.
  ///
  /// In ru, this message translates to:
  /// **'Общая ссылка'**
  String get subShareSharedLinkBadge;

  /// No description provided for @subShareNearbyFound.
  ///
  /// In ru, this message translates to:
  /// **'Рядом: {device}'**
  String subShareNearbyFound(String device);

  /// No description provided for @subShareNearbySendAction.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите, чтобы отправить подписки'**
  String get subShareNearbySendAction;

  /// No description provided for @subShareNearbyReceiveAction.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите, чтобы принять подписки'**
  String get subShareNearbyReceiveAction;

  /// No description provided for @subShareScanReceiverButton.
  ///
  /// In ru, this message translates to:
  /// **'Сканировать QR устройства'**
  String get subShareScanReceiverButton;

  /// No description provided for @subShareShowQrButton.
  ///
  /// In ru, this message translates to:
  /// **'Показать QR раздачи'**
  String get subShareShowQrButton;

  /// No description provided for @subShareNotReceiverQr.
  ///
  /// In ru, this message translates to:
  /// **'Это не QR для приёма. Откройте «Принять с телефона» на другом устройстве.'**
  String get subShareNotReceiverQr;

  /// No description provided for @subSharePullTitle.
  ///
  /// In ru, this message translates to:
  /// **'Раздача подписок'**
  String get subSharePullTitle;

  /// No description provided for @subSharePullCount.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано: {count}'**
  String subSharePullCount(int count);

  /// No description provided for @subSharePullHint.
  ///
  /// In ru, this message translates to:
  /// **'Отсканируйте код другим устройством.'**
  String get subSharePullHint;

  /// No description provided for @subShareVisibleNearby.
  ///
  /// In ru, this message translates to:
  /// **'Также видно рядом в домашней Wi-Fi'**
  String get subShareVisibleNearby;

  /// No description provided for @subShareWindowsFirewallHint.
  ///
  /// In ru, this message translates to:
  /// **'Если не подключается — разрешите Fetu в брандмауэре Windows.'**
  String get subShareWindowsFirewallHint;

  /// No description provided for @subShareSwitchToReceive.
  ///
  /// In ru, this message translates to:
  /// **'Нет камеры? Показать QR'**
  String get subShareSwitchToReceive;

  /// No description provided for @subShareSwitchToScan.
  ///
  /// In ru, this message translates to:
  /// **'У меня есть камера — сканировать'**
  String get subShareSwitchToScan;

  /// No description provided for @subSharePickOnSenderHint.
  ///
  /// In ru, this message translates to:
  /// **'Выберите провайдеров на втором устройстве и нажмите «Отправить».'**
  String get subSharePickOnSenderHint;

  /// No description provided for @subShareSendingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отправляем подписки…'**
  String get subShareSendingTitle;

  /// No description provided for @subShareReceivingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Получаем подписки…'**
  String get subShareReceivingTitle;

  /// No description provided for @subShareDoneTitle.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get subShareDoneTitle;

  /// No description provided for @subShareStatusWaiting.
  ///
  /// In ru, this message translates to:
  /// **'Ждёт'**
  String get subShareStatusWaiting;

  /// No description provided for @subShareStatusLoading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка…'**
  String get subShareStatusLoading;

  /// No description provided for @subShareStatusAdded.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено'**
  String get subShareStatusAdded;

  /// No description provided for @subShareStatusUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Обновлено'**
  String get subShareStatusUpdated;

  /// No description provided for @subShareStatusLimit.
  ///
  /// In ru, this message translates to:
  /// **'Нет места'**
  String get subShareStatusLimit;

  /// No description provided for @subShareStatusFailed.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка'**
  String get subShareStatusFailed;

  /// No description provided for @subShareSasTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сверьте код'**
  String get subShareSasTitle;

  /// No description provided for @subShareSasHintSender.
  ///
  /// In ru, this message translates to:
  /// **'Если эти же 4 цифры на втором экране — подтвердите.'**
  String get subShareSasHintSender;

  /// No description provided for @subShareSasHintReceiver.
  ///
  /// In ru, this message translates to:
  /// **'Устройство «{device}» хочет подключиться. Сверьте код.'**
  String subShareSasHintReceiver(String device);

  /// No description provided for @subShareSasConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Код совпадает'**
  String get subShareSasConfirm;

  /// No description provided for @subShareSasApprove.
  ///
  /// In ru, this message translates to:
  /// **'Разрешить'**
  String get subShareSasApprove;

  /// No description provided for @subShareSasDeclined.
  ///
  /// In ru, this message translates to:
  /// **'Подключение отклонено на втором устройстве.'**
  String get subShareSasDeclined;

  /// No description provided for @subShareDiagOffline.
  ///
  /// In ru, this message translates to:
  /// **'Нет Wi-Fi или кабеля. Подключитесь к домашней сети.'**
  String get subShareDiagOffline;

  /// No description provided for @subShareDiagCellular.
  ///
  /// In ru, this message translates to:
  /// **'Телефон на мобильной сети. Включите Wi-Fi для отправки.'**
  String get subShareDiagCellular;

  /// No description provided for @subShareDiagIsolated.
  ///
  /// In ru, this message translates to:
  /// **'Сеть блокирует связь между устройствами. Проверьте один Wi-Fi, брандмауэр или отправьте файлом .fetu.'**
  String get subShareDiagIsolated;

  /// No description provided for @subBundleExportTitle.
  ///
  /// In ru, this message translates to:
  /// **'Файл-пакет .fetu'**
  String get subBundleExportTitle;

  /// No description provided for @subBundleExportHint.
  ///
  /// In ru, this message translates to:
  /// **'Зашифруем {count} подп. Передайте файл и код отдельно.'**
  String subBundleExportHint(int count);

  /// No description provided for @subBundleCodeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Код защиты'**
  String get subBundleCodeLabel;

  /// No description provided for @subBundleRegenerateCode.
  ///
  /// In ru, this message translates to:
  /// **'Новый код'**
  String get subBundleRegenerateCode;

  /// No description provided for @subBundleCodeCopied.
  ///
  /// In ru, this message translates to:
  /// **'Код скопирован'**
  String get subBundleCodeCopied;

  /// No description provided for @subBundleCodeTip.
  ///
  /// In ru, this message translates to:
  /// **'Без этого кода файл открыть нельзя.'**
  String get subBundleCodeTip;

  /// No description provided for @subBundleCodeTooShort.
  ///
  /// In ru, this message translates to:
  /// **'Минимум 8 символов.'**
  String get subBundleCodeTooShort;

  /// No description provided for @subBundleSaveButton.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить файлом .fetu'**
  String get subBundleSaveButton;

  /// No description provided for @subBundleSaved.
  ///
  /// In ru, this message translates to:
  /// **'Файл .fetu готов'**
  String get subBundleSaved;

  /// No description provided for @subBundleCreateFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось создать файл .fetu.'**
  String get subBundleCreateFailed;

  /// No description provided for @subBundleUnlockTitle.
  ///
  /// In ru, this message translates to:
  /// **'Защищённый файл .fetu'**
  String get subBundleUnlockTitle;

  /// No description provided for @subBundleUnlockHint.
  ///
  /// In ru, this message translates to:
  /// **'Введите код защиты, чтобы открыть подписки.'**
  String get subBundleUnlockHint;

  /// No description provided for @subBundleUnlockButton.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get subBundleUnlockButton;

  /// No description provided for @subBundleWrongCode.
  ///
  /// In ru, this message translates to:
  /// **'Неверный код или файл повреждён.'**
  String get subBundleWrongCode;

  /// No description provided for @subMultiFoundTitle.
  ///
  /// In ru, this message translates to:
  /// **'Найдено подписок: {count}'**
  String subMultiFoundTitle(int count);

  /// No description provided for @subMultiImportButton.
  ///
  /// In ru, this message translates to:
  /// **'Добавить ({count})'**
  String subMultiImportButton(int count);

  /// No description provided for @subErrorLimitReached.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут лимит (9 провайдеров). Удалите лишнего.'**
  String get subErrorLimitReached;

  /// No description provided for @subShareDiagVpn.
  ///
  /// In ru, this message translates to:
  /// **'Включён VPN — он может мешать обмену по Wi-Fi. Выключите его на минуту или сохраните файлом .fetu.'**
  String get subShareDiagVpn;

  /// No description provided for @subShareInterrupted.
  ///
  /// In ru, this message translates to:
  /// **'Связь прервалась. Попробуйте ещё раз или передайте файлом .fetu.'**
  String get subShareInterrupted;

  /// No description provided for @subShareSasTimeout.
  ///
  /// In ru, this message translates to:
  /// **'Время проверки истекло или связь прервалась.'**
  String get subShareSasTimeout;

  /// No description provided for @subShareStatusCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Отменено'**
  String get subShareStatusCancelled;

  /// No description provided for @subShareExpiredBadge.
  ///
  /// In ru, this message translates to:
  /// **'Истекла'**
  String get subShareExpiredBadge;

  /// No description provided for @subShareSendToDeviceButton.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get subShareSendToDeviceButton;

  /// No description provided for @subShareRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get subShareRetry;

  /// No description provided for @subShareReceiveMore.
  ///
  /// In ru, this message translates to:
  /// **'Принять ещё'**
  String get subShareReceiveMore;

  /// No description provided for @subShareConfirmBatchTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавить подписки?'**
  String get subShareConfirmBatchTitle;

  /// No description provided for @subShareConfirmBatchBody.
  ///
  /// In ru, this message translates to:
  /// **'От «{device}» получено подписок: {count}.'**
  String subShareConfirmBatchBody(String device, int count);

  /// No description provided for @subShareConfirmPublicHost.
  ///
  /// In ru, this message translates to:
  /// **'Адрес вне домашней сети: {address}. Всё равно подключиться?'**
  String subShareConfirmPublicHost(String address);

  /// No description provided for @subShareLookalikeShort.
  ///
  /// In ru, this message translates to:
  /// **'Подозрительный домен'**
  String get subShareLookalikeShort;

  /// No description provided for @subBundleSavedUnconfirmed.
  ///
  /// In ru, this message translates to:
  /// **'Передано системе. Отправьте код отдельно.'**
  String get subBundleSavedUnconfirmed;

  /// No description provided for @subBundleCodeReminder.
  ///
  /// In ru, this message translates to:
  /// **'Код файла: {code}'**
  String subBundleCodeReminder(String code);

  /// No description provided for @subBundleCustomPassHint.
  ///
  /// In ru, this message translates to:
  /// **'Можно оставить этот код или ввести свой пароль (8+ символов).'**
  String get subBundleCustomPassHint;

  /// No description provided for @subBundleShowCode.
  ///
  /// In ru, this message translates to:
  /// **'Показать код'**
  String get subBundleShowCode;

  /// No description provided for @subBundleHideCode.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть код'**
  String get subBundleHideCode;

  /// No description provided for @subBundleFileTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Файл слишком большой (лимит 256 КБ).'**
  String get subBundleFileTooLarge;

  /// No description provided for @subMultiImportSummary.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено: {added}, ошибок: {failed}'**
  String subMultiImportSummary(int added, int failed);

  /// No description provided for @subBundleUseCustomMode.
  ///
  /// In ru, this message translates to:
  /// **'Свой пароль (учитывать регистр)'**
  String get subBundleUseCustomMode;

  /// No description provided for @templateGroupSemantics.
  ///
  /// In ru, this message translates to:
  /// **'Шаблон защиты'**
  String get templateGroupSemantics;

  /// No description provided for @templateSmartShort.
  ///
  /// In ru, this message translates to:
  /// **'Местные напрямую'**
  String get templateSmartShort;

  /// No description provided for @templateMaxShort.
  ///
  /// In ru, this message translates to:
  /// **'Максимум'**
  String get templateMaxShort;

  /// No description provided for @templateListShort.
  ///
  /// In ru, this message translates to:
  /// **'Мой список'**
  String get templateListShort;

  /// No description provided for @templateSmartTitle.
  ///
  /// In ru, this message translates to:
  /// **'Местные напрямую'**
  String get templateSmartTitle;

  /// No description provided for @templateSmartDescActive.
  ///
  /// In ru, this message translates to:
  /// **'Банки и местные сайты напрямую, остальное через VPN.'**
  String get templateSmartDescActive;

  /// No description provided for @templateSmartDescPending.
  ///
  /// In ru, this message translates to:
  /// **'Включится при подключении: банки и местные сайты напрямую, остальное через VPN.'**
  String get templateSmartDescPending;

  /// No description provided for @templateMaxTitle.
  ///
  /// In ru, this message translates to:
  /// **'Полная защита'**
  String get templateMaxTitle;

  /// No description provided for @templateMaxDescActive.
  ///
  /// In ru, this message translates to:
  /// **'Весь интернет идёт только через VPN, без исключений и утечек.'**
  String get templateMaxDescActive;

  /// No description provided for @templateMaxDescPending.
  ///
  /// In ru, this message translates to:
  /// **'Включится при подключении: весь интернет только через VPN, без исключений.'**
  String get templateMaxDescPending;

  /// No description provided for @templateListTitle.
  ///
  /// In ru, this message translates to:
  /// **'Мой список'**
  String get templateListTitle;

  /// No description provided for @templateListDescActive.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN идут только выбранные вами сайты и приложения.'**
  String get templateListDescActive;

  /// No description provided for @templateListDescPending.
  ///
  /// In ru, this message translates to:
  /// **'Включится при подключении: через VPN пойдут только выбранные сайты и приложения.'**
  String get templateListDescPending;

  /// No description provided for @templateListEmptyHint.
  ///
  /// In ru, this message translates to:
  /// **'Список пока пуст — добавьте сайты или приложения в настройках маршрутизации, иначе через VPN ничего не пойдёт.'**
  String get templateListEmptyHint;

  /// No description provided for @templatePartialHint.
  ///
  /// In ru, this message translates to:
  /// **'Часть настроек не удалось изменить. Проверьте защиту и маршрутизацию.'**
  String get templatePartialHint;

  /// No description provided for @statusPaused.
  ///
  /// In ru, this message translates to:
  /// **'На паузе'**
  String get statusPaused;

  /// No description provided for @templateSmartNoticeActive.
  ///
  /// In ru, this message translates to:
  /// **'Банки и местные мимо VPN'**
  String get templateSmartNoticeActive;

  /// No description provided for @templateSmartNoticePending.
  ///
  /// In ru, this message translates to:
  /// **'Местные пойдут напрямую'**
  String get templateSmartNoticePending;

  /// No description provided for @templateMaxNoticeActive.
  ///
  /// In ru, this message translates to:
  /// **'Весь трафик через VPN'**
  String get templateMaxNoticeActive;

  /// No description provided for @templateMaxNoticePending.
  ///
  /// In ru, this message translates to:
  /// **'Всё пойдёт через VPN'**
  String get templateMaxNoticePending;

  /// No description provided for @templateListNoticeActive.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN только список'**
  String get templateListNoticeActive;

  /// No description provided for @templateListNoticePending.
  ///
  /// In ru, this message translates to:
  /// **'Пойдёт только ваш список'**
  String get templateListNoticePending;

  /// No description provided for @pauseActionContinue.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get pauseActionContinue;

  /// No description provided for @pauseActionOpenNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Открыть сеть'**
  String get pauseActionOpenNetwork;

  /// No description provided for @pauseActionDismiss.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть'**
  String get pauseActionDismiss;

  /// No description provided for @pauseActionReconnect.
  ///
  /// In ru, this message translates to:
  /// **'Подключить'**
  String get pauseActionReconnect;

  /// No description provided for @pauseMismatchActive.
  ///
  /// In ru, this message translates to:
  /// **'Адрес сменился — интернет на паузе.'**
  String get pauseMismatchActive;

  /// No description provided for @pauseMismatchDisconnected.
  ///
  /// In ru, this message translates to:
  /// **'Адрес сменился — подтвердите новый.'**
  String get pauseMismatchDisconnected;

  /// No description provided for @protectionShieldKillSwitchMaxHint.
  ///
  /// In ru, this message translates to:
  /// **'Включено режимом «Максимум»'**
  String get protectionShieldKillSwitchMaxHint;

  /// No description provided for @protectionPrivacyDetailsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Детали проверки'**
  String get protectionPrivacyDetailsTitle;

  /// No description provided for @protectionShieldModeSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Режим: {mode}'**
  String protectionShieldModeSubtitle(String mode);

  /// No description provided for @protectionSummaryCustom.
  ///
  /// In ru, this message translates to:
  /// **'Защита усилена'**
  String get protectionSummaryCustom;

  /// No description provided for @subActionRefreshHint.
  ///
  /// In ru, this message translates to:
  /// **'Загрузить свежий список серверов'**
  String get subActionRefreshHint;

  /// No description provided for @serverHealthCheckHint.
  ///
  /// In ru, this message translates to:
  /// **'Показать, какие серверы отвечают'**
  String get serverHealthCheckHint;

  /// No description provided for @subShareActionHint.
  ///
  /// In ru, this message translates to:
  /// **'Передать подписку на другое устройство'**
  String get subShareActionHint;

  /// No description provided for @subTooltipCabinetHint.
  ///
  /// In ru, this message translates to:
  /// **'Оплата, трафик и устройства'**
  String get subTooltipCabinetHint;

  /// No description provided for @subActionRemoveHint.
  ///
  /// In ru, this message translates to:
  /// **'Убрать провайдера с устройства'**
  String get subActionRemoveHint;

  /// No description provided for @settingsUpdateActionCheck.
  ///
  /// In ru, this message translates to:
  /// **'Проверить'**
  String get settingsUpdateActionCheck;

  /// No description provided for @settingsUpdateActionRetry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get settingsUpdateActionRetry;

  /// No description provided for @settingsUpdateDownloadShort.
  ///
  /// In ru, this message translates to:
  /// **'Скачать'**
  String get settingsUpdateDownloadShort;

  /// No description provided for @settingsUpdateTapToDownload.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите, чтобы скачать'**
  String get settingsUpdateTapToDownload;

  /// No description provided for @updateBannerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вышла версия {version}'**
  String updateBannerTitle(String version);

  /// No description provided for @updateBannerSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Доступно обновление приложения'**
  String get updateBannerSubtitle;

  /// No description provided for @updateBannerSubtitleVerified.
  ///
  /// In ru, this message translates to:
  /// **'Подпись проверена · можно обновиться'**
  String get updateBannerSubtitleVerified;

  /// No description provided for @updateBannerAction.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get updateBannerAction;

  /// No description provided for @updateBannerDismiss.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть уведомление об обновлении'**
  String get updateBannerDismiss;

  /// No description provided for @updateSheetTitle.
  ///
  /// In ru, this message translates to:
  /// **'Доступно обновление'**
  String get updateSheetTitle;

  /// No description provided for @updateSheetBody.
  ///
  /// In ru, this message translates to:
  /// **'Откроется официальная страница релиза — настройки и подписки сохранятся.'**
  String get updateSheetBody;

  /// No description provided for @updateSheetVerifiedBadge.
  ///
  /// In ru, this message translates to:
  /// **'Подпись метаданных проверена'**
  String get updateSheetVerifiedBadge;

  /// No description provided for @updateSheetFallbackNote.
  ///
  /// In ru, this message translates to:
  /// **'Скачайте файл для вашего устройства со страницы релиза GitHub.'**
  String get updateSheetFallbackNote;

  /// No description provided for @updateSheetLater.
  ///
  /// In ru, this message translates to:
  /// **'Позже'**
  String get updateSheetLater;

  /// No description provided for @settingsSignatureCopyTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать отпечаток'**
  String get settingsSignatureCopyTooltip;

  /// No description provided for @settingsSignatureCopied.
  ///
  /// In ru, this message translates to:
  /// **'Отпечаток скопирован'**
  String get settingsSignatureCopied;

  /// No description provided for @cabinetSettingsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Настройки устройства'**
  String get cabinetSettingsTitle;

  /// No description provided for @cabinetSettingsManagedNote.
  ///
  /// In ru, this message translates to:
  /// **'Списки и настройки DNS-защиты этого ключа задаёт администратор.'**
  String get cabinetSettingsManagedNote;

  /// No description provided for @cabinetSettingsUnavailableNote.
  ///
  /// In ru, this message translates to:
  /// **'Сервер пока не загрузил каталог списков — управление фильтрами недоступно.'**
  String get cabinetSettingsUnavailableNote;

  /// No description provided for @cabinetSettingsProtectionSection.
  ///
  /// In ru, this message translates to:
  /// **'Защита DNS и реклама'**
  String get cabinetSettingsProtectionSection;

  /// No description provided for @cabinetSettingsListsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Списки фильтрации'**
  String get cabinetSettingsListsTitle;

  /// No description provided for @cabinetSettingsAllowTitle.
  ///
  /// In ru, this message translates to:
  /// **'Не блокировать (исключения)'**
  String get cabinetSettingsAllowTitle;

  /// No description provided for @cabinetSettingsBlockTitle.
  ///
  /// In ru, this message translates to:
  /// **'Блокировать дополнительно'**
  String get cabinetSettingsBlockTitle;

  /// No description provided for @cabinetSettingsSaved.
  ///
  /// In ru, this message translates to:
  /// **'Сохранено. Изменения применятся за несколько секунд без переподключения VPN.'**
  String get cabinetSettingsSaved;

  /// No description provided for @cabinetSettingsTrafficTitle.
  ///
  /// In ru, this message translates to:
  /// **'Режим маршрута'**
  String get cabinetSettingsTrafficTitle;

  /// No description provided for @cabinetSettingsTrafficSmart.
  ///
  /// In ru, this message translates to:
  /// **'Умный'**
  String get cabinetSettingsTrafficSmart;

  /// No description provided for @cabinetSettingsTrafficFull.
  ///
  /// In ru, this message translates to:
  /// **'Полный'**
  String get cabinetSettingsTrafficFull;

  /// No description provided for @cabinetSettingsStrictDnsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Строгий DNS'**
  String get cabinetSettingsStrictDnsTitle;

  /// No description provided for @cabinetSettingsStrictDnsHint.
  ///
  /// In ru, this message translates to:
  /// **'Весь DNS идёт только через VPN'**
  String get cabinetSettingsStrictDnsHint;

  /// No description provided for @cabinetSettingsDomainHint.
  ///
  /// In ru, this message translates to:
  /// **'example.com'**
  String get cabinetSettingsDomainHint;

  /// No description provided for @cabinetSettingsAddDomain.
  ///
  /// In ru, this message translates to:
  /// **'Добавить домен'**
  String get cabinetSettingsAddDomain;

  /// No description provided for @cabinetSettingsDomainInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Введите имя домена, например example.com'**
  String get cabinetSettingsDomainInvalid;

  /// No description provided for @cabinetSettingsDomainLimit.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут предел числа доменов-исключений'**
  String get cabinetSettingsDomainLimit;

  /// No description provided for @cabinetErrManaged.
  ///
  /// In ru, this message translates to:
  /// **'Настройки защиты этого ключа задаёт администратор.'**
  String get cabinetErrManaged;

  /// No description provided for @cabinetErrListNotAllowed.
  ///
  /// In ru, this message translates to:
  /// **'Этот список недоступен по правилам провайдера.'**
  String get cabinetErrListNotAllowed;

  /// No description provided for @cabinetDeviceSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки устройства'**
  String get cabinetDeviceSettings;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
        'ar',
        'en',
        'fa',
        'kk',
        'ru',
        'tr',
        'ur'
      ].contains(locale.languageCode);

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
    case 'kk':
      return AppLocalizationsKk();
    case 'ru':
      return AppLocalizationsRu();
    case 'tr':
      return AppLocalizationsTr();
    case 'ur':
      return AppLocalizationsUr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
