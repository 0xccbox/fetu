import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/server_node.dart' show ProtocolType;

/// Компактное меню выбора канала, раскрывающееся прямо на карточке узла.
///
/// «Язычок» справа на карточке показывает фактический канал активного
/// узла либо закреплённый протокол, иначе «Авто». Тап открывает
/// прикреплённое всплывающее меню с пунктами «Авто» и протоколами узла
/// (по [ProtocolType.displayName] с UDP/TCP-подсказкой). Показывается
/// только в расширенном режиме UX у узлов с двумя и более каналами.
///
/// Индикатор live-переключения узла остаётся один — на карточке
/// ([ServerSelectionTile]); во время переключения меню отключается
/// через `onSelected == null`.
class NodeProtocolMenu extends StatelessWidget {
  /// Создаёт меню выбора канала для узла.
  const NodeProtocolMenu({
    super.key,
    required this.protocols,
    required this.selected,
    this.actual,
    this.onSelected,
  });

  /// Поддерживаемые протоколы узла в порядке приоритета.
  final List<ProtocolType> protocols;

  /// Закреплённый пользователем протокол; null — автоматический режим.
  final ProtocolType? selected;

  /// Протокол, которым узел фактически работает прямо сейчас; null,
  /// если узел не активен.
  final ProtocolType? actual;

  /// Сохраняет выбор; null — выбор временно недоступен (переключение).
  final ValueChanged<ProtocolType?>? onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final action = onSelected;

    return PopupMenuButton<ProtocolType?>(
      tooltip: l10n.protocolSelectorLabel,
      initialValue: selected,
      position: PopupMenuPosition.under,
      enabled: action != null,
      onSelected: action?.call,
      constraints: const BoxConstraints(minWidth: 248),
      itemBuilder: (context) => [
        _item(
          value: null,
          label: l10n.protocolAuto,
          hint: l10n.protocolAutoHint,
          checked: selected == null,
          isActual: actual == null,
          l10n: l10n,
          scheme: scheme,
        ),
        for (final protocol in protocols)
          _item(
            value: protocol,
            label: protocol.displayName,
            hint: protocol.isUdp ? l10n.protocolUdpHint : l10n.protocolTcpHint,
            checked: selected == protocol,
            isActual: actual == protocol,
            l10n: l10n,
            scheme: scheme,
          ),
      ],
      child: _MenuTongue(
        label:
            actual?.displayName ?? selected?.displayName ?? l10n.protocolAuto,
        enabled: action != null,
        isActual: actual != null,
        scheme: scheme,
      ),
    );
  }

  PopupMenuItem<ProtocolType?> _item({
    required ProtocolType? value,
    required String label,
    required String hint,
    required bool checked,
    required bool isActual,
    required AppLocalizations l10n,
    required ColorScheme scheme,
  }) =>
      PopupMenuItem<ProtocolType?>(
        value: value,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 24,
              child: checked
                  ? Icon(Icons.check_rounded, size: 20, color: scheme.primary)
                  : null,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTypography.labelMedium),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      hint,
                      style: AppTypography.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (isActual)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  l10n.protocolMenuCurrent,
                  style: AppTypography.caption.copyWith(
                    color: scheme.primary,
                  ),
                ),
              ),
          ],
        ),
      );
}

/// «Язычок» карточки: компактная капсула с названием канала и стрелкой.
class _MenuTongue extends StatelessWidget {
  const _MenuTongue({
    required this.label,
    required this.enabled,
    required this.isActual,
    required this.scheme,
  });

  final String label;
  final bool enabled;
  final bool isActual;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) => Semantics(
        // Метка без флагов сливается с кнопкой PopupMenuButton:
        // скринридер объявляет канал один раз, без дублирования.
        label: label,
        child: SizedBox(
          height: 48,
          child: Center(
            child: Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer.withOpacity(
                  enabled ? 1.0 : 0.5,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 16,
                    color:
                        isActual ? scheme.primary : scheme.onSecondaryContainer,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
