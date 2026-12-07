/// Контроллер ручной проверки обновлений приложения (ChangeNotifier).
library;

import 'package:flutter/foundation.dart';

import '../services/app_update_checker.dart';

/// Хранит статус проверки обновлений для экрана настроек и шторки «О приложении».
class AppUpdateController extends ChangeNotifier {
  /// Создаёт контроллер поверх [checker].
  AppUpdateController({AppUpdateChecker? checker})
      : _checker = checker ?? AppUpdateChecker();

  final AppUpdateChecker _checker;
  AppUpdateCheckResult _result = const AppUpdateCheckResult.idle();
  bool _disposed = false;

  /// Последний результат проверки.
  AppUpdateCheckResult get result => _result;

  /// Выполняется ли запрос прямо сейчас.
  bool get isChecking => _result.status == AppUpdateStatus.checking;

  /// Есть ли доступное обновление по итогам последней проверки.
  bool get hasUpdate => _result.status == AppUpdateStatus.available;

  /// Запускает проверку обновлений (защищено от параллельных вызовов).
  Future<AppUpdateCheckResult> checkNow() async {
    if (_disposed || isChecking) return _result;
    _result = AppUpdateCheckResult(
      status: AppUpdateStatus.checking,
      latestVersion: _result.latestVersion,
      releaseUrl: _result.releaseUrl,
      checkedAt: _result.checkedAt,
    );
    notifyListeners();
    final next = await _checker.checkLatest();
    if (_disposed) return next;
    _result = next;
    notifyListeners();
    return next;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
