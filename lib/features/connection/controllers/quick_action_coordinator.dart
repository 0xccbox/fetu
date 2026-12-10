/// Быстрые действия вне приложения: плитка, ярлыки, виджет, кнопка «Авто».
library;

import 'dart:async';

import '../../../core/constants/notification_constants.dart';
import '../../../core/platform/android_shell_channel.dart';
import '../../subscription/controllers/providers_controller.dart';
import 'home_selection_controller.dart';

/// Выполняет быстрые действия, присланные нативным слоем.
///
/// Нативный слой не умеет собирать конфиг туннеля, поэтому плитка и виджет
/// будят приложение, а оно подключает последний выбранный сервер. После
/// успешного действия приложение, разбуженное быстрым действием,
/// сворачивается обратно; при ошибке остаётся на экране, чтобы пользователь
/// увидел причину.
class QuickActionCoordinator {
  /// Создаёт координатор.
  ///
  /// [readyTimeout] — сколько ждать загрузки серверов при холодном старте.
  QuickActionCoordinator({
    required AndroidShellChannel shell,
    required HomeSelectionController selection,
    required ProvidersController providers,
    Future<bool> Function()? confirmConnection,
    Duration readyTimeout = NotificationConstants.quickActionReadyTimeout,
  })  : _shell = shell,
        _selection = selection,
        _providers = providers,
        _confirmConnection = confirmConnection,
        _readyTimeout = readyTimeout;

  final AndroidShellChannel _shell;
  final HomeSelectionController _selection;
  final ProvidersController _providers;
  final Future<bool> Function()? _confirmConnection;
  final Duration _readyTimeout;

  StreamSubscription<String>? _subscription;
  bool _disposed = false;

  /// Начинает слушать быстрые действия и выполняет отложенное с холодного старта.
  Future<void> start() async {
    _subscription ??=
        _shell.quickActions.listen((name) => unawaited(handle(name)));
    final pending = await _shell.consumePendingQuickAction();
    if (pending != null) await handle(pending);
  }

  /// Выполняет быстрое действие [name] (`connect` / `auto` / `protocol:<id>`).
  Future<void> handle(String name) async {
    var success = false;
    try {
      if (name == NotificationConstants.quickActionConnect) {
        await _waitUntilReady();
        if (_disposed) return;
        success = await _selection.quickConnect(
          confirmConnection: _confirmConnection,
        );
      } else if (name == NotificationConstants.quickActionAuto) {
        await _waitUntilReady();
        if (_disposed) return;
        success = await _selection.quickSetAuto();
      } else if (name
          .startsWith(NotificationConstants.quickActionProtocolPrefix)) {
        final protocol = name.substring(
          NotificationConstants.quickActionProtocolPrefix.length,
        );
        await _waitUntilReady();
        if (_disposed) return;
        success = await _selection.quickSetProtocol(protocol);
      }
    } finally {
      if (success && !_disposed) await _shell.finishQuickAction();
    }
  }

  bool get _ready =>
      !_providers.isLoading &&
      _providers.all.any((c) => !c.isExpired && c.nodes.isNotEmpty);

  /// Ждёт, пока загрузятся провайдеры и серверы (холодный старт из плитки).
  Future<void> _waitUntilReady() async {
    if (_ready) return;
    final done = Completer<void>();
    void listener() {
      if (_ready && !done.isCompleted) done.complete();
    }

    _providers.addListener(listener);
    try {
      await done.future.timeout(_readyTimeout);
    } on TimeoutException {
      // Серверов нет или загрузка затянулась — пусть действие само решит.
    } finally {
      _providers.removeListener(listener);
    }
  }

  /// Останавливает прослушивание.
  Future<void> dispose() async {
    _disposed = true;
    await _subscription?.cancel();
  }
}
