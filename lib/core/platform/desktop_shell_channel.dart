/// Platform channel для интеграции с настольными ОС (трей, окно, автозапуск).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../constants/desktop_constants.dart';

/// Действия пользователя из меню системного трея.
enum DesktopTrayAction {
  /// Показать и активировать главное окно.
  show,

  /// Подключить или отключить VPN из трея.
  toggle,

  /// Полностью завершить приложение.
  quit,
}

/// Тонкая обёртка над каналом `com.fetu.app/desktop_shell`.
///
/// На мобильных платформах и в Web канал не создаётся — все вызовы безопасны.
class DesktopShellChannel {
  /// Создаёт канал; [channel] переопределяется в тестах.
  DesktopShellChannel({@visibleForTesting MethodChannel? channel})
      : _channel = channel ?? _defaultChannel() {
    _channel?.setMethodCallHandler(_onNativeCall);
  }

  final MethodChannel? _channel;
  final _trayActions = StreamController<DesktopTrayAction>.broadcast();
  bool _disposed = false;

  /// Поддерживает ли текущая платформа desktop shell интеграцию.
  static bool get isDesktopPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static MethodChannel? _defaultChannel() => isDesktopPlatform
      ? const MethodChannel(DesktopConstants.shellChannelName)
      : null;

  /// Поток событий от системного трея.
  Stream<DesktopTrayAction> get trayActions => _trayActions.stream;

  Future<dynamic> _onNativeCall(MethodCall call) async {
    if (call.method == 'onTrayAction') {
      final action = switch (call.arguments) {
        'show' => DesktopTrayAction.show,
        'toggle' => DesktopTrayAction.toggle,
        'quit' => DesktopTrayAction.quit,
        _ => null,
      };
      if (action != null && !_trayActions.isClosed) {
        _trayActions.add(action);
      }
      return null;
    }
    throw MissingPluginException('Unknown method: ${call.method}');
  }

  /// Обновляет заголовок, подсказку и локализованные пункты меню системного трея.
  Future<void> updateTrayState({
    required String statusLabel,
    required String showLabel,
    required String toggleLabel,
    required String quitLabel,
    required bool canToggle,
  }) =>
      _invoke<void>('updateTrayState', {
        'statusLabel': statusLabel,
        'showLabel': showLabel,
        'toggleLabel': toggleLabel,
        'quitLabel': quitLabel,
        'canToggle': canToggle,
      });

  /// Проверяет, включён ли автозапуск приложения при входе в систему.
  Future<bool> isAutostartEnabled() async =>
      (await _invoke<bool>('isAutostartEnabled')) ?? false;

  /// Включает или выключает автозапуск приложения при входе в систему.
  Future<bool> setAutostartEnabled(bool enabled) async =>
      (await _invoke<bool>('setAutostartEnabled', {'enabled': enabled})) ??
      false;

  /// Разворачивает и выводит главное окно на передний план.
  Future<void> showWindow() => _invoke<void>('showWindow');

  /// Подтверждает нативной оболочке завершение работы после очистки ресурсов.
  Future<void> confirmQuit() => _invoke<void>('confirmQuit');

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) async {
    final channel = _channel;
    if (channel == null || _disposed) return null;
    try {
      return await channel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Освобождает поток событий и отключает обработчик канала.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _channel?.setMethodCallHandler(null);
    _trayActions.close();
  }
}
