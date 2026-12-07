import 'package:flutter/foundation.dart';

import '../models/cabinet_device.dart';
import '../services/cabinet_api_client.dart';

/// Состояние экрана управления устройствами (Cabinet API).
///
/// Вся логика здесь, шторка только отображает состояние (правило 11).
class CabinetDevicesController extends ChangeNotifier {
  /// Создаёт контроллер для проверенного [client].
  CabinetDevicesController(this._client);

  final CabinetApiClient _client;

  CabinetDevices? _devices;
  bool _busy = false;
  CabinetApiFailure? _failure;
  String? _issuedUrl;
  bool _disposed = false;

  /// Загруженный список (null до первой загрузки).
  CabinetDevices? get devices => _devices;

  /// Идёт запрос.
  bool get busy => _busy;

  /// Последняя ошибка.
  CabinetApiFailure? get failure => _failure;

  /// Ссылка только что выданного устройства (показывается один раз).
  String? get issuedUrl => _issuedUrl;

  /// Забыть показанную ссылку выданного ключа.
  void clearIssued() {
    _issuedUrl = null;
    _notify();
  }

  /// Загружает список устройств.
  Future<void> load() => _run(() async {
        _devices = await _client.listDevices();
      });

  /// Переименовывает устройство и перезагружает список.
  Future<void> rename(String id, String name) => _run(() async {
        await _client.renameDevice(id, name);
        _devices = await _client.listDevices();
      });

  /// Удаляет устройство и перезагружает список.
  Future<void> remove(String id) => _run(() async {
        await _client.removeDevice(id);
        _devices = await _client.listDevices();
      });

  /// Выдаёт ключ новому устройству [name].
  ///
  /// [replaceDeviceId] — устройство, чьё место отдаётся новому, когда все
  /// места тарифа заняты (после ответа `no_free_slot`).
  Future<void> issue(
    String name,
    String idempotencyKey, {
    String? replaceDeviceId,
  }) =>
      _run(() async {
        _issuedUrl = await _client.issueDevice(
          name: name,
          idempotencyKey: idempotencyKey,
          replaceDeviceId: replaceDeviceId,
        );
        _devices = await _client.listDevices();
      });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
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
    _issuedUrl = null;
    super.dispose();
  }
}
