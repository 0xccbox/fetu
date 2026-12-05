/// Доступ к «оболочке» Android: уведомления шторки и плитка быстрых настроек.
library;

import 'package:flutter/foundation.dart';

import '../../../core/platform/android_shell_channel.dart';

/// Состояние и действия строк настроек «Уведомления» и «Плитка в шторке».
class ShellAccessController extends ChangeNotifier {
  /// Создаёт контроллер поверх канала «оболочки».
  ShellAccessController({required AndroidShellChannel shell}) : _shell = shell;

  final AndroidShellChannel _shell;
  bool _notificationsEnabled = true;
  bool _quickTileAdded = false;
  bool _disposed = false;

  /// Включены ли уведомления (иначе шторка VPN молча не показывается).
  bool get notificationsEnabled => _notificationsEnabled;

  /// Добавлена ли плитка Fetu в быстрые настройки шторки.
  bool get quickTileAdded => _quickTileAdded;

  /// Перечитывает состояние уведомлений и плитки (например, после возврата из настроек).
  Future<void> refresh() async {
    final results = await Future.wait<bool>([
      _shell.areNotificationsEnabled(),
      _shell.isQuickTileAdded(),
    ]);
    final enabled = results[0];
    final tileAdded = results[1];
    if (_disposed) return;
    if (enabled == _notificationsEnabled && tileAdded == _quickTileAdded) {
      return;
    }
    _notificationsEnabled = enabled;
    _quickTileAdded = tileAdded;
    notifyListeners();
  }

  /// Открывает системные настройки уведомлений приложения.
  Future<bool> openNotificationSettings() => _shell.openNotificationSettings();

  /// Запрашивает разрешение на уведомления в 1 тап либо открывает настройки канала.
  Future<bool> openOrRequestNotifications() async {
    final result = await _shell.requestOrOpenNotificationSettings();
    await refresh();
    return result;
  }

  /// Предлагает добавить плитку в быстрые настройки и обновляет её статус.
  Future<QuickTileResult> addQuickTile() async {
    final result = await _shell.requestAddQuickTile();
    if (!_disposed &&
        (result == QuickTileResult.added ||
            result == QuickTileResult.already) &&
        !_quickTileAdded) {
      _quickTileAdded = true;
      notifyListeners();
    }
    return result;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
