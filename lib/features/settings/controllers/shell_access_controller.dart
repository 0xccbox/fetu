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
  bool _disposed = false;

  /// Включены ли уведомления (иначе шторка VPN молча не показывается).
  bool get notificationsEnabled => _notificationsEnabled;

  /// Перечитывает состояние уведомлений (например, после возврата из настроек).
  Future<void> refresh() async {
    final enabled = await _shell.areNotificationsEnabled();
    if (_disposed || enabled == _notificationsEnabled) return;
    _notificationsEnabled = enabled;
    notifyListeners();
  }

  /// Открывает системные настройки уведомлений приложения.
  Future<bool> openNotificationSettings() => _shell.openNotificationSettings();

  /// Предлагает добавить плитку в быстрые настройки.
  Future<QuickTileResult> addQuickTile() => _shell.requestAddQuickTile();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
