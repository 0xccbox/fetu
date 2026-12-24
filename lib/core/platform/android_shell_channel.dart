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
import 'platform_capabilities.dart';

/// Метаданные установленного приложения Android для Per-App Split Tunneling.
@immutable
class InstalledAppInfo {
  /// Создаёт запись приложения.
  const InstalledAppInfo({
    required this.packageName,
    required this.label,
    required this.isSystem,
  });

  /// Идентификатор пакета (`com.example.app`).
  final String packageName;

  /// Отображаемое название приложения.
  final String label;

  /// Является ли приложение системным.
  final bool isSystem;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InstalledAppInfo &&
          packageName == other.packageName &&
          label == other.label &&
          isSystem == other.isSystem;

  @override
  int get hashCode => Object.hash(packageName, label, isSystem);
}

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
    if (!PlatformCapabilities.current().supportsAndroidShell) return null;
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

  /// Сообщает итог быстрого действия: при успехе приложение, разбуженное
  /// плиткой или виджетом, сворачивается; при ошибке скрытый хост
  /// показывает обычный экран.
  Future<void> finishQuickAction({bool success = true}) =>
      _invoke<void>('finishQuickAction', {'success': success});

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

  /// Уже определённый признак Android TV; null — ещё не запрашивали.
  ///
  /// Нужен формам, которые выбирают стартовый фокус до первого кадра:
  /// `main()` запрашивает [isTelevision] заранее, поэтому на реальном ТВ
  /// значение уже готово синхронно.
  bool? get cachedIsTelevision => _isTelevision;

  /// Определяет, запущено ли приложение на Android TV (кешируется на сессию).
  Future<bool> isTelevision() async {
    final cached = _isTelevision;
    if (cached != null) return cached;
    final tv = await _invoke<bool>('isTelevision');
    // Ошибка/отсутствие ответа канала не должны навсегда закрепить «не ТВ»:
    // следующий запрос (например, после готовности нативной оболочки) повторит.
    if (tv == null) return false;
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

  /// Загружает список launcher-приложений с выходом в сеть (Android).
  Future<List<InstalledAppInfo>> getInstalledApps({
    bool includeSystem = false,
  }) async {
    final raw = await _invoke<List<dynamic>>(
      'getInstalledApps',
      {'includeSystem': includeSystem},
    );
    if (raw == null) return const <InstalledAppInfo>[];
    final apps = <InstalledAppInfo>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final pkg = entry['packageName'];
      final label = entry['label'];
      if (pkg is! String || pkg.isEmpty) continue;
      apps.add(
        InstalledAppInfo(
          packageName: pkg,
          label: label is String && label.isNotEmpty ? label : pkg,
          isSystem: entry['isSystem'] == true,
        ),
      );
    }
    return List.unmodifiable(apps);
  }

  /// Загружает PNG-иконку установленного приложения по [packageName].
  Future<Uint8List?> getAppIcon(String packageName) =>
      _invoke<Uint8List>('getAppIcon', {'packageName': packageName});

  /// Оператор и MCC-MNC текущей сотовой сети (если ОС разрешает без запроса прав).
  ///
  /// Нужны для разделения профилей операторов в памяти сетей и подсказок
  /// провайдера. При отказе ОС возвращает `null` — отпечаток остаётся
  /// обезличенным `cell:mobile`.
  Future<({String? carrier, String? mccMnc})?> getNetworkIdentity() async {
    final raw = await _invoke<Map<Object?, Object?>>('getNetworkIdentity');
    if (raw == null) return null;
    String? read(String key) {
      final value = raw[key];
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final carrier = read('carrier');
    final mccMnc = read('mccMnc');
    if (carrier == null && mccMnc == null) return null;
    return (carrier: carrier, mccMnc: mccMnc);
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
