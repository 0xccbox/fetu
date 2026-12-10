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
  /// показывается человеческое описание («Умный доступ», правило 33),
  /// [availableProtocols] — все доступные протоколы текущего узла для
  /// быстрого переключения прямо из развёрнутого уведомления.
  static String encode({
    required ServerNode node,
    required AppLocalizations l10n,
    required String languageTag,
    bool isAuto = true,
    UiExperienceMode mode = UiExperienceMode.advanced,
    List<ProtocolType> availableProtocols = const <ProtocolType>[],
  }) {
    final nodeName = stripLeadingFlags(node.name);
    final session = TunnelSessionInfo(
      nodeName: nodeName.toLowerCase() == node.address.trim().toLowerCase()
          ? ''
          : nodeName,
      protocolLabel: UxTerminologyTranslator.protocolLabel(
        l10n,
        mode,
        node.protocol,
      ),
      countryCode: _normalizeCountry(node.countryCode),
      isAuto: isAuto,
    );
    final options = _buildProtocolOptions(
      activeProtocol: node.protocol,
      availableProtocols: availableProtocols,
      l10n: l10n,
      mode: mode,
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
      'timeLabel': l10n.metricTime,
      'protocolOptions': options,
    });
  }

  /// Максимум протоколов рядом с «Авто» в строке чипов уведомления.
  static const int _maxProtocolChips = 3;

  /// Формирует список чипов переключения канала: «Авто» + доступные протоколы.
  ///
  /// Порядок протоколов фиксируется по [ProtocolType.priority], чтобы кнопки
  /// в шторке не менялись местами после переключения. Если вариантов меньше
  /// двух — возвращает пустой список (переключать нечего).
  static List<Map<String, Object>> _buildProtocolOptions({
    required ProtocolType activeProtocol,
    required List<ProtocolType> availableProtocols,
    required AppLocalizations l10n,
    required UiExperienceMode mode,
    required bool isAuto,
  }) {
    final unique = <ProtocolType>[];
    for (final protocol in availableProtocols) {
      if (!unique.contains(protocol)) unique.add(protocol);
    }
    if (unique.length < 2) return const <Map<String, Object>>[];
    unique.sort((a, b) => a.priority.compareTo(b.priority));

    final items = <({String id, String label, bool active})>[];
    if (mode == UiExperienceMode.simple) {
      final seenLabels = <String>{};
      final activeLabel =
          UxTerminologyTranslator.protocolLabel(l10n, mode, activeProtocol);
      for (final protocol in unique) {
        final label =
            UxTerminologyTranslator.protocolLabel(l10n, mode, protocol);
        if (!seenLabels.add(label)) continue;
        items.add(
          (
            id: protocol.name,
            label: label,
            active: !isAuto && label == activeLabel,
          ),
        );
      }
      if (items.length < 2) return const <Map<String, Object>>[];
    } else {
      final selected = _pickVisibleProtocols(unique, activeProtocol);
      final compact = selected.length >= _maxProtocolChips;
      for (final protocol in selected) {
        items.add(
          (
            id: protocol.name,
            label: compact ? _compactLabel(protocol) : protocol.displayName,
            active: !isAuto && protocol == activeProtocol,
          ),
        );
      }
    }

    return [
      {'id': 'auto', 'label': l10n.protocolAuto, 'active': isAuto},
      for (final item in items.take(_maxProtocolChips))
        {'id': item.id, 'label': item.label, 'active': item.active},
    ];
  }

  /// Выбирает до [_maxProtocolChips] протоколов, гарантируя видимость активного.
  static List<ProtocolType> _pickVisibleProtocols(
    List<ProtocolType> protocols,
    ProtocolType active,
  ) {
    if (protocols.length <= _maxProtocolChips) return protocols;
    final picked = protocols.take(_maxProtocolChips).toList(growable: true);
    if (!picked.contains(active) && protocols.contains(active)) {
      picked[_maxProtocolChips - 1] = active;
    }
    return picked;
  }

  static String _compactLabel(ProtocolType protocol) => switch (protocol) {
        ProtocolType.hysteria2 => 'HY2',
        ProtocolType.amneziaWg => 'AWG',
        ProtocolType.vlessReality => 'Reality',
        ProtocolType.anytls => 'AnyTLS',
        ProtocolType.naive => 'Naive',
        ProtocolType.mieru => 'Mieru',
        ProtocolType.shadowsocks => 'SS',
        ProtocolType.wireguard => 'WG',
        ProtocolType.vless => 'VLESS',
        ProtocolType.tuic => 'TUIC',
        ProtocolType.vmess => 'VMess',
        ProtocolType.shadowTls => 'STLS',
      };

  /// Двухбуквенный ISO-код в верхнем регистре; заглушки вроде `??` → пусто.
  static String _normalizeCountry(String raw) {
    final code = raw.trim().toUpperCase();
    return RegExp(r'^[A-Z]{2}$').hasMatch(code) ? code : '';
  }
}
