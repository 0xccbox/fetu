/// Сборка JSON-снимка сессии для нативного уведомления Android.
///
/// Уведомление о работе VPN живёт в foreground-сервисе и рисуется нативно
/// (RemoteViews), без запущенного Flutter. Поэтому все подписи приходят
/// сюда из словаря локализации один раз — при подключении и при смене узла.
library;

import 'dart:convert';

import '../../../core/utils/server_name.dart';
import '../../../l10n/app_localizations.dart';
import '../models/server_node.dart';
import '../models/tunnel_session_info.dart';

/// Сериализует данные узла и подписи уведомления в JSON для Platform Channel.
abstract final class TunnelNotificationPayload {
  const TunnelNotificationPayload._();

  /// Собирает JSON-строку для нативного уведомления.
  ///
  /// [node] — выбранный пользователем узел, [l10n] — активные переводы,
  /// [languageTag] — язык интерфейса (`ru`/`en`) для форматирования чисел.
  static String encode({
    required ServerNode node,
    required AppLocalizations l10n,
    required String languageTag,
  }) {
    final session = TunnelSessionInfo(
      nodeName: cleanServerName(node.name, fallback: node.address),
      protocolLabel: node.protocol.displayName,
    );
    return jsonEncode({
      'nodeName': session.nodeName,
      'protocolLabel': session.protocolLabel,
      'statusConnected': l10n.notificationStatusConnected,
      'statusConnecting': l10n.notificationStatusConnecting,
      'stopLabel': l10n.notificationStop,
      'speedUnit': l10n.notificationSpeedUnit,
      'languageTag': languageTag,
    });
  }
}
