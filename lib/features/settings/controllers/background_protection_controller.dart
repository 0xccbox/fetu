/// Состояние и действия секции «Фоновая работа» для экрана настроек.
library;

import 'package:flutter/foundation.dart';

import '../../connection/services/background_protection_service.dart';

/// Управляет состоянием защиты от энергосбережения и автозапуска.
class BackgroundProtectionController extends ChangeNotifier {
  /// Создаёт контроллер поверх [BackgroundProtectionService].
  BackgroundProtectionController({
    required BackgroundProtectionService service,
  }) : _service = service;

  final BackgroundProtectionService _service;
  bool _batteryIgnored = false;
  bool _hasVendorAutostart = false;
  bool _disposed = false;

  /// Исключено ли приложение из оптимизации батареи системой.
  bool get isBatteryIgnored => _batteryIgnored;

  /// Есть ли на устройстве вендорский экран автозапуска.
  bool get hasVendorAutostart => _hasVendorAutostart;

  /// Перечитывает статус оптимизации батареи и наличие вендорского автозапуска.
  Future<void> refresh() async {
    final results = await Future.wait<bool>([
      _service.isBatteryOptimizationIgnored(),
      _service.hasVendorAutostartSettings(),
    ]);
    final ignored = results[0];
    final hasAutostart = results[1];
    if (_disposed) return;
    if (ignored == _batteryIgnored && hasAutostart == _hasVendorAutostart) {
      return;
    }
    _batteryIgnored = ignored;
    _hasVendorAutostart = hasAutostart;
    notifyListeners();
  }

  /// Открывает прямой системный диалог исключения из энергосбережения.
  Future<bool> enableBatteryProtection() async {
    final result = await _service.requestIgnoreBatteryOptimizations();
    await refresh();
    return result;
  }

  /// Открывает настройки батареи для приложения Fetu.
  Future<bool> openBatterySettings() => _service.openAppBatterySettings();

  /// Открывает экран автозапуска производителя.
  Future<void> openAutostart() => _service.openVendorAutostartSettings();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
