import 'package:flutter/foundation.dart';

import '../models/cabinet_settings.dart';
import '../services/cabinet_api_client.dart';

/// Состояние экрана настроек ключа (Cabinet API `devices.settings`).
///
/// Вся логика здесь, шторка только отображает состояние и зовёт действия.
class CabinetSettingsController extends ChangeNotifier {
  /// Создаёт контроллер для проверенного [client].
  CabinetSettingsController(this._client, {required this.deviceId});

  final CabinetApiClient _client;

  /// Идентификатор устройства (ключа), чьи настройки открыты.
  final String deviceId;

  CabinetDeviceSettings? _settings;
  ProtectionCatalog? _catalog;
  bool _catalogManaged = false;
  ProtectionSettings? _draft;
  bool _busy = false;
  bool _loading = false;
  CabinetApiFailure? _failure;
  String? _savedNotice;
  bool _disposed = false;

  /// Текущий снимок настроек с сервера.
  CabinetDeviceSettings? get settings => _settings;

  /// Каталог списков и шаблонов (может быть недоступен).
  ProtectionCatalog? get catalog => _catalog;

  /// Каталог защищён администратором.
  bool get catalogManaged => _catalogManaged;

  /// Черновик защиты (изменения ещё не отправлены).
  ProtectionSettings? get draft => _draft ?? _settings?.protection;

  /// Идёт запрос.
  bool get busy => _busy;

  /// Идёт первичная загрузка.
  bool get loading => _loading;

  /// Последняя ошибка.
  CabinetApiFailure? get failure => _failure;

  /// Сохранение прошло (показывается один раз до следующего действия).
  String? get savedNotice => _savedNotice;

  /// Забыть уведомление о сохранении.
  void clearSavedNotice() {
    _savedNotice = null;
    _notify();
  }

  /// Есть ли несохранённые изменения защиты.
  bool get hasDraftChanges {
    final s = _settings;
    final d = draft;
    if (s == null || d == null) return false;
    return s.protection == null || d != s.protection;
  }

  /// Загружает настройки ключа и (если разрешено) каталог защиты.
  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    _failure = null;
    _notify();
    try {
      final settings = await _client.getDeviceSettings(deviceId);
      _settings = settings;
      _draft = null;
      try {
        final cat = await _client.protectionCatalog();
        _catalog = cat.catalog;
        _catalogManaged = cat.managed;
      } on CabinetApiException {
        // Каталог не обязателен: режимы маршрута и строгий DNS всё равно доступны.
        _catalog = null;
      }
    } on CabinetApiException catch (e) {
      _failure = e.failure;
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// Выбирает шаблон защиты [presetId] в черновике.
  void selectPreset(String presetId) {
    final base = draft ?? const ProtectionSettings();
    final cat = _catalog;
    if (cat == null) return;
    _draft = base.withPreset(presetId, cat);
    _savedNotice = null;
    _notify();
  }

  /// Переключает список [listId] в черновике.
  void toggleList(String listId) {
    _draft = (draft ?? const ProtectionSettings()).toggleList(listId, _catalog);
    _savedNotice = null;
    _notify();
  }

  /// Задаёт домены-исключения в черновике.
  void setExceptions({List<String>? allow, List<String>? block}) {
    final base = draft ?? const ProtectionSettings();
    _draft = base.copyWith(
      allowDomains: allow ?? base.allowDomains,
      blockDomains: block ?? base.blockDomains,
    );
    _savedNotice = null;
    _notify();
  }

  /// Сбрасывает черновик к сохранённому.
  void discardDraft() {
    _draft = null;
    _failure = null;
    _notify();
  }

  /// Отправляет черновик защиты на сервер.
  Future<void> saveProtection() async {
    final d = draft;
    if (_busy || d == null) return;
    await _run(() async {
      _settings = await _client.updateDeviceSettings(
        deviceId,
        protection: d,
      );
      _draft = null;
      _savedNotice = 'protection';
    });
  }

  /// Меняет режим маршрута ключа.
  Future<void> setTrafficMode(String mode) async {
    if (mode != 'smart' && mode != 'full') return;
    if (_busy) return;
    await _run(() async {
      _settings = await _client.updateDeviceSettings(
        deviceId,
        trafficMode: mode,
      );
    });
  }

  /// Включает или выключает строгий DNS.
  Future<void> setStrictDns(bool enabled) async {
    if (_busy) return;
    await _run(() async {
      _settings = await _client.updateDeviceSettings(
        deviceId,
        strictDns: enabled,
      );
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || _disposed) return;
    _busy = true;
    _failure = null;
    _notify();
    try {
      await action();
    } on CabinetApiException catch (e) {
      _failure = e.failure;
    } finally {
      _busy = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
