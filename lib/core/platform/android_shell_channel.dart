/// Platform channel «оболочки» Android: всё, что не относится к самому туннелю.
///
/// Быстрые действия (плитка, ярлыки, виджет, кнопка «Авто» в шторке),
/// живые данные уведомления (качество канала, сообщение о failover),
/// состояние разрешения на уведомления и добавление плитки.
/// На остальных платформах канала нет — все методы безопасно ничего не делают.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../constants/notification_constants.dart';

/// Итог просьбы добавить плитку в быстрые настройки.
enum QuickTileResult {
  /// Плитка добавлена.
  added,

  /// Плитка уже была в быстрых настройках.
  already,

  /// Пользователь отказался.
  denied,

  /// Система не умеет добавлять плитку сама (Android < 13).
  unsupported,
}

/// Тонкая обёртка над каналом `com.fetu.app/shell`.
class AndroidShellChannel {
  /// Создаёт обёртку.
  ///
  /// [channel] — переопределение канала (только для тестов); по умолчанию
  /// канал создаётся только на Android.
  AndroidShellChannel({@visibleForTesting MethodChannel? channel})
      : _channel = channel ?? _defaultChannel() {
    _channel?.setMethodCallHandler(_onNativeCall);
  }

  final MethodChannel? _channel;
  final StreamController<String> _quickActions =
      StreamController<String>.broadcast();
  bool? _isTelevision;

  static MethodChannel? _defaultChannel() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    return const MethodChannel(NotificationConstants.shellChannelName);
  }

  /// Быстрые действия, пришедшие от нативного слоя (`connect` / `auto`).
  Stream<String> get quickActions => _quickActions.stream;

  Future<dynamic> _onNativeCall(MethodCall call) async {
    if (call.method == 'onQuickAction') {
      final name = call.arguments;
      if (name is String && !_quickActions.isClosed) _quickActions.add(name);
      return null;
    }
    throw MissingPluginException('Unknown method: ${call.method}');
  }

  /// Забирает быстрое действие, пришедшее до запуска Flutter (холодный старт).
  ///
  /// Первый вызов также сообщает нативному слою, что дальше действия можно
  /// отправлять напрямую через [quickActions].
  Future<String?> consumePendingQuickAction() =>
      _invoke<String>('consumePendingQuickAction');

  /// Сообщает, что быстрое действие выполнено: приложение, разбуженное
  /// плиткой или виджетом, сворачивается обратно.
  Future<void> finishQuickAction() => _invoke<void>('finishQuickAction');

  /// Передаёт уведомлению качество канала, задержку и сообщение (JSON).
  Future<void> updateTunnelLive(String json) =>
      _invoke<void>('updateTunnelLive', {'live': json});

  /// Разрешены ли уведомления (и не выключен ли канал шторки VPN).
  ///
  /// Вне Android возвращает `true`: показывать подсказку нечего.
  Future<bool> areNotificationsEnabled() async =>
      (await _invoke<bool>('areNotificationsEnabled')) ?? true;

  /// Открывает системные настройки уведомлений приложения (или конкретного канала).
  Future<bool> openNotificationSettings() async =>
      (await _invoke<bool>('openNotificationSettings')) ?? false;

  /// Просит системное разрешение на уведомления в один тап (если доступно)
  /// или сразу открывает настройки канала уведомлений VPN.
  Future<bool> requestOrOpenNotificationSettings() async =>
      (await _invoke<bool>('requestOrOpenNotificationSettings')) ??
      await openNotificationSettings();

  /// Добавлена ли плитка Fetu в быстрые настройки.
  Future<bool> isQuickTileAdded() async =>
      (await _invoke<bool>('isQuickTileAdded')) ?? false;

  /// Определяет, запущено ли приложение на Android TV (кешируется на сессию).
  Future<bool> isTelevision() async {
    final cached = _isTelevision;
    if (cached != null) return cached;
    final tv = (await _invoke<bool>('isTelevision')) ?? false;
    _isTelevision = tv;
    return tv;
  }

  /// Предлагает добавить плитку Fetu в быстрые настройки.
  Future<QuickTileResult> requestAddQuickTile() async {
    final raw = await _invoke<String>('requestAddQuickTile');
    return switch (raw) {
      'added' => QuickTileResult.added,
      'already' => QuickTileResult.already,
      'denied' => QuickTileResult.denied,
      _ => QuickTileResult.unsupported,
    };
  }

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) async {
    final channel = _channel;
    if (channel == null) return null;
    try {
      return await channel.invokeMethod<T>(method, args);
    } on PlatformException catch (error) {
      if (kDebugMode) {
        debugPrint('[AndroidShellChannel] $method: ${error.code}');
      }
      return null;
    } on MissingPluginException {
      // Нативный слой старой сборки — быстрые действия недоступны.
      return null;
    }
  }

  /// Закрывает поток быстрых действий.
  void dispose() => _quickActions.close();
}
