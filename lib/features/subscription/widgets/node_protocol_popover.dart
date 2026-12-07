import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/server_node.dart' show ProtocolType;

/// Результат выбора в окошке: обёртка отличает «Авто» (null) от закрытия.
typedef ProtocolChoice = ({ProtocolType? protocol});

/// Показывает компактное окошко выбора канала рядом с бейджем [anchor].
///
/// Тонкая обёртка над [showAnchoredPopover]: «Авто» и по строке на каждый
/// протокол узла. Возвращает выбор пользователя или null, если окошко
/// закрыто без выбора.
Future<ProtocolChoice?> showNodeProtocolPopover(
  BuildContext anchor, {
  required String nodeName,
  required List<ProtocolType> protocols,
  required ProtocolType? selected,
  required ProtocolType? actual,
}) {
  final l10n = AppLocalizations.of(anchor)!;
  final hasSelectedProtocol = selected != null && protocols.contains(selected);
  return showAnchoredPopover<ProtocolChoice>(
    anchor,
    title: l10n.protocolSelectorLabel,
    subtitle: nodeName,
    estimatedHeight: PopoverMetrics.estimateHeight(protocols.length + 1),
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopoverTile.option(
          icon: Icons.auto_awesome_rounded,
          title: l10n.protocolAuto,
          hint: l10n.protocolAutoHint,
          tag: actual == null ? l10n.protocolMenuCurrent : null,
          checked: selected == null,
          autofocus: selected == null || !hasSelectedProtocol,
          cascadeIndex: 0,
          onTap: () => Navigator.pop<ProtocolChoice>(
            context,
            (protocol: null),
          ),
        ),
        for (var i = 0; i < protocols.length; i++)
          PopoverTile.option(
            icon:
                protocols[i].isUdp ? Icons.bolt_rounded : Icons.shield_rounded,
            title: protocols[i].displayName,
            hint: protocols[i].isUdp
                ? l10n.protocolUdpHint
                : l10n.protocolTcpHint,
            tag: actual == protocols[i] ? l10n.protocolMenuCurrent : null,
            checked: selected == protocols[i],
            autofocus: selected == protocols[i],
            cascadeIndex: i + 1,
            onTap: () => Navigator.pop<ProtocolChoice>(
              context,
              (protocol: protocols[i]),
            ),
          ),
      ],
    ),
  );
}
