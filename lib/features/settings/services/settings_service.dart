/// Сервис чтения/записи настроек приложения.
///
/// Обёртка над [KeyValueStorage]: хранит режим интерфейса
/// ([UiExperienceMode]) и сообщает, выбирал ли пользователь режим
/// при первом запуске.
library;

import 'package:fetu/core/storage/key_value_storage.dart';

import '../../../core/constants/settings_constants.dart';
import '../models/app_language_mode.dart';
import '../models/subscription_auto_update_interval.dart';
import '../models/ui_experience_mode.dart';

/// Персистентное состояние настроек интерфейса.
class SettingsService {
  /// Создаёт сервис.
  ///
  /// [storage] — хранилище (опционально для тестов).
  SettingsService({KeyValueStorage? storage}) : _storage = storage;

  final KeyValueStorage? _storage;

  /// Загружает выбранный режим; null — режим ещё не выбран.
  ///
  /// Повреждённое значение трактуется как «не выбран»,
  /// чтобы не ломать запуск приложения.
  Future<UiExperienceMode?> loadMode() async {
    final storage = _storage;
    if (storage == null) return null;

    try {
      return UiExperienceMode.fromStorage(
        await storage.read(key: SettingsConstants.uiModeStorageKey),
      );
    } catch (_) {
      // Битая запись — считаем режим невыбранным; пользователь
      // увидит экран выбора и запишет корректное значение.
      return null;
    }
  }

  /// Сохраняет выбранный режим.
  Future<void> saveMode(UiExperienceMode mode) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      key: SettingsConstants.uiModeStorageKey,
      value: mode.storageName,
    );
  }

  /// Загружает выбранный язык; [AppLanguageMode.system] — следовать системе.
  ///
  /// Повреждённое значение не ломает запуск: возвращается системный режим.
  Future<AppLanguageMode> loadLanguage() async {
    final storage = _storage;
    if (storage == null) return AppLanguageMode.system;

    try {
      return AppLanguageMode.fromStorage(
        await storage.read(key: SettingsConstants.uiLanguageStorageKey),
      );
    } catch (_) {
      return AppLanguageMode.system;
    }
  }

  /// Сохраняет выбранный язык интерфейса.
  Future<void> saveLanguage(AppLanguageMode language) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      key: SettingsConstants.uiLanguageStorageKey,
      value: language.storageName,
    );
  }

  /// Загружает интервал автообновления подписок; по умолчанию — от сервиса.
  Future<SubscriptionAutoUpdateInterval> loadSubscriptionAutoUpdate() async {
    final storage = _storage;
    if (storage == null) return SubscriptionAutoUpdateInterval.auto;

    try {
      return SubscriptionAutoUpdateInterval.fromStorage(
        await storage.read(
          key: SettingsConstants.subscriptionAutoUpdateStorageKey,
        ),
      );
    } catch (_) {
      return SubscriptionAutoUpdateInterval.auto;
    }
  }

  /// Сохраняет интервал автообновления подписок.
  Future<void> saveSubscriptionAutoUpdate(
    SubscriptionAutoUpdateInterval interval,
  ) async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      key: SettingsConstants.subscriptionAutoUpdateStorageKey,
      value: interval.storageName,
    );
  }

  /// Показывалась ли пользователю подсказка «нажмите на сервер».
  ///
  /// Ошибка чтения трактуется как «показывалась», чтобы подсказка
  /// не появлялась снова при каждом запуске.
  Future<bool> loadConnectHintSeen() async {
    final storage = _storage;
    if (storage == null) return false;
    try {
      return await storage.read(
            key: SettingsConstants.connectHintSeenStorageKey,
          ) ==
          'true';
    } catch (_) {
      return true;
    }
  }

  /// Запоминает, что подсказка показана и больше не нужна.
  Future<void> saveConnectHintSeen() async {
    final storage = _storage;
    if (storage == null) return;
    await storage.write(
      key: SettingsConstants.connectHintSeenStorageKey,
      value: 'true',
    );
  }
}
