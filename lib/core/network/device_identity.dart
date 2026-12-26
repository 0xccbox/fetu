/// Анонимный идентификатор установки приложения для провайдеров подписок.
///
/// Панели с лимитом устройств (HWID, Remnawave/Happ-совместимые) без
/// идентификатора устройства отдают заглушки вида «Приложение не
/// поддерживается». Здесь создаётся случайный ID, который не связан ни с
/// железом, ни с аккаунтом (AGENTS.md, правило 16): при удалении данных
/// приложения он просто пересоздаётся.
library;

import 'dart:io';
import 'dart:math';

import '../constants/subscription_constants.dart';
import '../diagnostics/core_event_log.dart';
import '../storage/key_value_storage.dart';

/// Поставщик анонимного ID установки и HWID-заголовков запроса подписки.
class DeviceIdentity {
  /// Создаёт поставщика.
  ///
  /// [storage] — хранилище для ID (без него ID живёт до перезапуска).
  /// [random] и [osName]/[osVersion] подменяются в тестах.
  DeviceIdentity({
    KeyValueStorage? storage,
    Random? random,
    String? osName,
    String? osVersion,
  })  : _storage = storage,
        _random = random ?? Random.secure(),
        _osName = osName,
        _osVersion = osVersion;

  final KeyValueStorage? _storage;
  final Random _random;
  final String? _osName;
  final String? _osVersion;
  String? _cachedId;
  Future<String>? _installIdInFlight;
  int _idEpoch = 0;
  Map<String, String>? _cachedStaticHeaders;
  static final RegExp _nonPrintable = RegExp(r'[^\x20-\x7E]');

  /// Возвращает сохранённый ID установки или создаёт новый.
  ///
  /// Параллельные вызовы делят один запрос чтения (`_installIdInFlight`):
  /// иначе несколько одновременных запросов подписки на старте или при сбое
  /// хранилища получили бы разные `x-hwid` и сожгли бы лишние слоты устройств.
  Future<String> installId() {
    final cached = _cachedId;
    if (cached != null) return Future<String>.value(cached);
    final existing = _installIdInFlight;
    if (existing != null) return existing;
    late final Future<String> flight;
    flight = _loadOrCreateInstallId(_idEpoch).whenComplete(() {
      // Сброс мог уже назначить новый общий запрос — не стираем его ссылку.
      if (identical(_installIdInFlight, flight)) {
        _installIdInFlight = null;
      }
    });
    _installIdInFlight = flight;
    return flight;
  }

  Future<String> _loadOrCreateInstallId(int epoch) async {
    final storage = _storage;
    var readFailed = false;
    var staleEpoch = false;
    if (storage != null) {
      try {
        final stored = await storage.read(
          key: SubscriptionConstants.deviceIdStorageKey,
        );
        // Сброс во время ожидания: выходим из try/catch и присоединяемся к
        // актуальному запросу, чтобы старый ответ не попал в кэш/хранилище.
        if (epoch != _idEpoch) {
          staleEpoch = true;
        } else if (stored != null && stored.trim().isNotEmpty) {
          _cachedId = stored.trim();
          return _cachedId!;
        }
      } on Object {
        if (epoch != _idEpoch) {
          staleEpoch = true;
        } else {
          // Хранилище временно недоступно — НЕ записываем новый ID поверх
          // возможного сохранённого HWID, чтобы не сжечь слот устройства у провайдера.
          readFailed = true;
          CoreEventLog.instance.recordSubsystemIssue('device_id_read_failed');
        }
      }
      if (staleEpoch) return installId();
    }

    final created = _generate();
    _cachedId = created;
    if (storage != null && !readFailed) {
      try {
        await storage.write(
          key: SubscriptionConstants.deviceIdStorageKey,
          value: created,
        );
      } on Object {
        // Не удалось сохранить — ID живёт до конца сессии в памяти.
        CoreEventLog.instance.recordSubsystemIssue('device_id_write_failed');
      }
    }
    if (epoch != _idEpoch) return installId();
    return created;
  }

  /// HWID-заголовки для запроса подписки.
  ///
  /// Постоянная часть (ОС, версия, модель) считается один раз за сессию:
  /// заголовки запрашиваются на каждую попытку загрузки подписки.
  Future<Map<String, String>> headers() async {
    final fixed = _cachedStaticHeaders ??= _buildStaticHeaders();
    return <String, String>{
      SubscriptionConstants.hwidHeader: await installId(),
      ...fixed,
    };
  }

  Map<String, String> _buildStaticHeaders() {
    final version = (_osVersion ?? Platform.operatingSystemVersion).trim();
    const limit = SubscriptionConstants.osVersionMaxLength;
    return <String, String>{
      SubscriptionConstants.deviceOsHeader: _osLabel(),
      if (version.isNotEmpty)
        SubscriptionConstants.osVersionHeader: _headerSafe(
          version.length > limit ? version.substring(0, limit) : version,
        ),
      SubscriptionConstants.deviceModelHeader:
          SubscriptionConstants.deviceModelLabel,
    };
  }

  String _osLabel() {
    final name = _osName ?? Platform.operatingSystem;
    return switch (name) {
      'android' => 'Android',
      'ios' => 'iOS',
      'windows' => 'Windows',
      'macos' => 'macOS',
      'linux' => 'Linux',
      _ => name,
    };
  }

  /// Оставляет только печатный ASCII: HTTP-заголовки не принимают прочее.
  static String _headerSafe(String value) =>
      value.replaceAll(_nonPrintable, '?');

  String _generate() {
    final bytes = List<int>.generate(
      SubscriptionConstants.deviceIdBytes,
      (_) => _random.nextInt(256),
    );
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Сбрасывает кэшированный идентификатор установки для перегенерации после сброса.
  void reset() {
    _idEpoch++;
    _installIdInFlight = null;
    _cachedId = null;
  }

  /// Забывает сохранённый ID и удаляет его из хранилища.
  Future<void> clearStored() async {
    reset();
    final storage = _storage;
    if (storage != null) {
      try {
        await storage.delete(key: SubscriptionConstants.deviceIdStorageKey);
      } catch (_) {
        // Новый ID будет создан при следующем запросе.
      }
    }
    // Пока шло удаление, параллельный installId() мог прочитать старый ID
    // и положить его в кэш — очищаем повторно уже после удаления.
    reset();
  }
}
