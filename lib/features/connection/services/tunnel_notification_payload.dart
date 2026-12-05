/// Сборка JSON-снимка сессии для нативного уведомления Android.
///
/// Уведомление о работе VPN живёт в foreground-сервисе и рисуется нативно
/// (RemoteViews), без запущенного Flutter. Поэтому все подписи приходят
/// сюда из словаря локализации один раз — при подключении и при смене узла.
library;

import 'dart:convert';

import '../../../core/utils/server_name.dart';
import '../../../l10n/app_localizations.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import '../models/server_node.dart';
import '../models/tunnel_session_info.dart';

/// Сериализует данные узла и подписи уведомления в JSON для Platform Channel.
abstract final class TunnelNotificationPayload {
  const TunnelNotificationPayload._();

  /// Собирает JSON-строку для нативного уведомления.
  ///
  /// [node] — выбранный пользователем узел, [l10n] — активные переводы,
  /// [languageTag] — язык интерфейса (`ru`/`en`) для форматирования чисел,
  /// [isAuto] — канал выбирается автоматически (в шторке будет «Авто»),
  /// [mode] — режим интерфейса: в простом режиме вместо названия протокола
  /// показывается человеческое описание («Умный доступ», правило 33).
  static String encode({
    required ServerNode node,
    required AppLocalizations l10n,
    required String languageTag,
    bool isAuto = true,
    UiExperienceMode mode = UiExperienceMode.advanced,
  }) {
    final session = TunnelSessionInfo(
      nodeName: cleanServerName(node.name, fallback: node.address),
      protocolLabel: UxTerminologyTranslator.protocolLabel(
        l10n,
        mode,
        node.protocol,
      ),
      countryCode: _normalizeCountry(node.countryCode),
      isAuto: isAuto,
    );
    return jsonEncode({
      'nodeName': session.nodeName,
      'protocolLabel': session.protocolLabel,
      'statusConnected': l10n.notificationStatusConnected,
      'statusConnecting': l10n.notificationStatusConnecting,
      'stopLabel': l10n.notificationStop,
      'speedUnit': l10n.notificationSpeedUnit,
      'languageTag': languageTag,
      'countryCode': session.countryCode,
      'autoLabel': session.isAuto ? l10n.protocolAuto : '',
      'byteUnits': l10n.notificationByteUnits,
      'pingUnit': l10n.notificationPingUnit,
      'qualityDegraded': l10n.notificationQualityDegraded,
      'qualityBad': l10n.notificationQualityBad,
      'autoButtonLabel': l10n.protocolAuto,
    });
  }

  /// Двухбуквенный ISO-код в верхнем регистре; заглушки вроде `??` → пусто.
  static String _normalizeCountry(String raw) {
    final code = raw.trim().toUpperCase();
    return RegExp(r'^[A-Z]{2}$').hasMatch(code) ? code : '';
  }
}
