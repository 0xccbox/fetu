import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/node_channel.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';

/// Результат выбора в окошке: обёртка отличает «Авто» (null) от закрытия.
typedef ProtocolChoice = ({NodeChannel? channel});

/// Показывает компактное окошко выбора канала рядом с бейджем [anchor].
///
/// Тонкая обёртка над [showAnchoredPopover]: «Авто» и по строке на каждый
/// канал узла (протокол + транспорт). Возвращает выбор пользователя или
/// null, если окошко закрыто без выбора.
Future<ProtocolChoice?> showNodeProtocolPopover(
  BuildContext anchor, {
  required String nodeName,
  required List<NodeChannel> channels,
  required NodeChannel? selected,
  required NodeChannel? actual,
  UiExperienceMode mode = UiExperienceMode.simple,
}) {
  final l10n = AppLocalizations.of(anchor)!;
  final hasSelectedChannel =
      selected != null && channels.any((c) => c.key == selected.key);
  final labels = _resolveLabels(l10n, mode, channels);
  return showAnchoredPopover<ProtocolChoice>(
    anchor,
    title: l10n.protocolSelectorLabel,
    subtitle: nodeName,
    estimatedHeight: PopoverMetrics.estimateHeight(channels.length + 1),
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.option(
          icon: Icons.auto_awesome_rounded,
          title: l10n.protocolAuto,
          hint: l10n.protocolAutoHint,
          tag: actual == null && selected == null
              ? l10n.protocolMenuCurrent
              : null,
          checked: selected == null,
          autofocus: selected == null || !hasSelectedChannel,
          cascadeIndex: 0,
          onTap: () => Navigator.pop<ProtocolChoice>(
            context,
            (channel: null),
          ),
        ),
        for (var i = 0; i < channels.length; i++)
          PopoverTile.option(
            icon: channels[i].isUdp ? Icons.bolt_rounded : Icons.shield_rounded,
            title: labels[i],
            hint:
                channels[i].isUdp ? l10n.protocolUdpHint : l10n.protocolTcpHint,
            tag: actual?.key == channels[i].key
                ? l10n.protocolMenuCurrent
                : null,
            checked: selected?.key == channels[i].key,
            autofocus: selected?.key == channels[i].key,
            cascadeIndex: i + 1,
            onTap: () => Navigator.pop<ProtocolChoice>(
              context,
              (channel: channels[i]),
            ),
          ),
      ],
    ),
  );
}

List<String> _resolveLabels(
  AppLocalizations l10n,
  UiExperienceMode mode,
  List<NodeChannel> channels,
) {
  final raw = [
    for (final channel in channels)
      UxTerminologyTranslator.channelLabel(l10n, mode, channel),
  ];
  final counts = <String, int>{};
  for (final label in raw) {
    counts[label] = (counts[label] ?? 0) + 1;
  }
  final seen = <String, int>{};
  return [
    for (final label in raw)
      if ((counts[label] ?? 0) > 1)
        '$label · ${seen.update(label, (v) => v + 1, ifAbsent: () => 1)}'
      else
        label,
  ];
}
