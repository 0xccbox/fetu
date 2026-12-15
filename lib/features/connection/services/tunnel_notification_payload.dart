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
import '../models/node_channel.dart';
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
  /// [availableChannels] — точные каналы (протокол + транспорт); если заданы,
  /// имеют приоритет над [availableProtocols], чтобы XHTTP и TCP одного
  /// Reality не склеивались в один чип.
  static String encode({
    required ServerNode node,
    required AppLocalizations l10n,
    required String languageTag,
    bool isAuto = true,
    UiExperienceMode mode = UiExperienceMode.advanced,
    List<ProtocolType> availableProtocols = const <ProtocolType>[],
    List<ServerNode> availableChannels = const <ServerNode>[],
  }) {
    final nodeName = stripLeadingFlags(node.name);
    final channel = _channelOf(node);
    final session = TunnelSessionInfo(
      nodeName: nodeName.toLowerCase() == node.address.trim().toLowerCase()
          ? ''
          : nodeName,
      protocolLabel: channel == null
          ? UxTerminologyTranslator.protocolLabel(l10n, mode, node.protocol)
          : UxTerminologyTranslator.channelLabel(l10n, mode, channel),
      countryCode: _normalizeCountry(node.countryCode),
      isAuto: isAuto,
    );
    final options = _buildProtocolOptions(
      activeProtocol: node.protocol,
      activeChannelKey: node.effectiveChannelKey,
      availableProtocols: availableProtocols,
      availableChannels: availableChannels,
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

  /// Канал узла для подписи; null у старых узлов без явного канала.
  static NodeChannel? _channelOf(ServerNode node) {
    final key = node.channelKey?.trim();
    if (key == null || key.isEmpty) return null;
    return NodeChannel(
      protocol: node.protocol,
      key: key,
      label: NodeChannelKey.label(node.protocol, node.channelTransport),
      transport: node.channelTransport,
    );
  }

  /// Формирует список чипов переключения канала: «Авто» + доступные каналы.
  ///
  /// Если переданы точные [availableChannels], чипы строятся по ним: id — ключ
  /// канала (протокол + транспорт), поэтому XHTTP и TCP одного Reality не
  /// схлопываются. Без каналов работает прежний путь по [ProtocolType] —
  /// обратная совместимость со старыми сохранёнными уведомлениями.
  ///
  /// Порядок каналов фиксируется по приоритету протокола и ключу, чтобы кнопки
  /// в шторке не менялись местами после переключения. Если вариантов меньше
  /// двух — возвращает пустой список (переключать нечего).
  static List<Map<String, Object>> _buildProtocolOptions({
    required ProtocolType activeProtocol,
    required String activeChannelKey,
    required List<ProtocolType> availableProtocols,
    required List<ServerNode> availableChannels,
    required AppLocalizations l10n,
    required UiExperienceMode mode,
    required bool isAuto,
  }) {
    final items = <({String id, String label, bool active})>[];

    if (availableChannels.isNotEmpty) {
      final byKey = <String, ServerNode>{};
      for (final channel in availableChannels) {
        byKey.putIfAbsent(channel.effectiveChannelKey, () => channel);
      }
      if (byKey.length < 2) return const <Map<String, Object>>[];
      final ordered = byKey.values.toList()
        ..sort((a, b) {
          final byPriority = a.protocol.priority.compareTo(b.protocol.priority);
          if (byPriority != 0) return byPriority;
          return a.effectiveChannelKey.compareTo(b.effectiveChannelKey);
        });
      final compact = byKey.length >= _maxProtocolChips;
      final indexByLabel = <String, int>{};
      for (final candidate in ordered) {
        final channel = _channelOf(candidate) ??
            NodeChannel(
              protocol: candidate.protocol,
              key: candidate.effectiveChannelKey,
              label: candidate.protocol.displayName,
            );
        final label = _chipLabel(
          l10n: l10n,
          mode: mode,
          channel: channel,
          compact: compact,
        );
        final isActive =
            !isAuto && candidate.effectiveChannelKey == activeChannelKey;
        final existingIndex = indexByLabel[label];
        if (existingIndex != null) {
          // Если два канала дали одинаковую подпись, сохраняем активный канал.
          if (isActive && !items[existingIndex].active) {
            items[existingIndex] = (
              id: candidate.effectiveChannelKey,
              label: label,
              active: true,
            );
          }
          continue;
        }
        indexByLabel[label] = items.length;
        items.add(
          (
            id: candidate.effectiveChannelKey,
            label: label,
            active: isActive,
          ),
        );
      }
      if (items.length < 2) return const <Map<String, Object>>[];
      final visible = _pickVisible(items, (item) => item.active);
      return [
        {'id': 'auto', 'label': l10n.protocolAuto, 'active': isAuto},
        for (final item in visible)
          {'id': item.id, 'label': item.label, 'active': item.active},
      ];
    }

    final unique = <ProtocolType>[];
    for (final protocol in availableProtocols) {
      if (!unique.contains(protocol)) unique.add(protocol);
    }
    if (unique.length < 2) return const <Map<String, Object>>[];
    unique.sort((a, b) => a.priority.compareTo(b.priority));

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
      final selected = _pickVisible(
        unique,
        (protocol) => protocol == activeProtocol,
      );
      final compact = selected.length >= _maxProtocolChips;
      for (final protocol in selected) {
        items.add(
          (
            id: protocol.name,
            label: compact ? protocol.shortLabel : protocol.displayName,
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

  /// Компактная подпись чипа канала в уведомлении: при ≥3 чипов сокращаем имя
  /// протокола (`Reality · XHTTP`), чтобы чипы не обрезались в одну строку.
  static String _chipLabel({
    required AppLocalizations l10n,
    required UiExperienceMode mode,
    required NodeChannel channel,
    required bool compact,
  }) {
    if (compact) {
      final base = channel.protocol.shortLabel;
      final transport = channel.transport?.toUpperCase();
      return transport == null ? base : '$base · $transport';
    }
    return UxTerminologyTranslator.channelLabel(l10n, mode, channel);
  }

  /// Выбирает до [_maxProtocolChips] элементов, гарантируя видимость активного.
  static List<T> _pickVisible<T>(
    List<T> items,
    bool Function(T item) isActive,
  ) {
    if (items.length <= _maxProtocolChips) return items;
    final picked = items.take(_maxProtocolChips).toList(growable: true);
    if (!picked.any(isActive) && items.any(isActive)) {
      picked[_maxProtocolChips - 1] = items.firstWhere(isActive);
    }
    return picked;
  }

  /// Двухбуквенный ISO-код в верхнем регистре; заглушки вроде `??` → пусто.
  static String _normalizeCountry(String raw) {
    final code = raw.trim().toUpperCase();
    return RegExp(r'^[A-Z]{2}$').hasMatch(code) ? code : '';
  }
}
