/// Проброс данных узла в системное уведомление о работе VPN.
library;

import 'dart:async';

import '../../../core/platform/vpn_method_channel.dart';
import '../models/connection_state.dart';
import '../models/server_node.dart';

/// Поставщик JSON-снимка сессии для системного уведомления.
typedef NotificationSessionProvider = String Function(ServerNode node);

/// Передаёт уведомлению имя узла и подпись протокола.
///
/// Уведомление рисуется нативно и живёт отдельно от туннеля, поэтому
/// сбой канала уведомления не должен ломать подключение — ошибки
/// подавляются, а не пробрасываются в сервис подключения.
class TunnelNotificationBridge {
  /// Создаёт мост; без [channel] или [provider] вызовы становятся no-op.
  TunnelNotificationBridge({
    VpnMethodChannel? channel,
    NotificationSessionProvider? provider,
  })  : _channel = channel,
        _provider = provider;

  final VpnMethodChannel? _channel;
  final NotificationSessionProvider? _provider;
  StreamSubscription<ConnectionState>? _verificationSub;

  /// Отправляет снимок сессии для [node].
  Future<void> push(ServerNode? node) async {
    final channel = _channel;
    final provider = _provider;
    if (channel == null || provider == null || node == null) return;
    try {
      await channel.updateNotificationSession(provider(node));
    } catch (_) {
      // Подпись уведомления — вспомогательный слой, туннель важнее.
    }
  }

  /// Сообщает Android о проверке трафика после поднятия TUN.
  ///
  /// Системные поверхности не должны писать «VPN активен», пока Dart ещё
  /// держит `connecting` и проверяет реальный трафик.
  StreamSubscription<ConnectionState> watchTrafficVerification(
    Stream<ConnectionState> states,
  ) {
    return _verificationSub = states.listen((state) {
      final channel = _channel;
      if (channel == null) return;
      unawaited(
        channel.setTrafficVerificationPending(
          state == ConnectionState.connecting,
        ),
      );
    });
  }

  /// Прекращает слежение за проверкой трафика.
  void dispose() {
    unawaited(_verificationSub?.cancel());
    _verificationSub = null;
  }
}
