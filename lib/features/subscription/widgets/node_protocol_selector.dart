import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/server_node.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';

/// Выбор канала подключения для узла с несколькими протоколами.
///
/// «Авто» включает штатный failover, конкретный протокол ставит выбранный
/// канал первым, сохраняя остальные как резервные.
class NodeProtocolSelector extends StatelessWidget {
  /// Создаёт ряд чипов выбора протокола.
  const NodeProtocolSelector({
    super.key,
    required this.protocols,
    required this.selected,
    required this.onSelected,
    this.mode = UiExperienceMode.simple,
  });

  /// Поддерживаемые протоколы узла в порядке приоритета.
  final List<ProtocolType> protocols;

  /// Выбранный протокол; null — автоматический режим.
  final ProtocolType? selected;

  /// Сохраняет выбор; null возвращает автоматический режим.
  final ValueChanged<ProtocolType?>? onSelected;

  /// Режим интерфейса: в простом протоколы называются по-человечески.
  final UiExperienceMode mode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final action = onSelected;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Semantics(
        container: true,
        label: l10n.protocolSelectorLabel,
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _ProtocolChip(
              label: l10n.protocolAuto,
              hint: l10n.protocolAutoHint,
              selected: selected == null,
              onTap: action == null ? null : () => action(null),
            ),
            for (final protocol in protocols)
              _ProtocolChip(
                label: _labelFor(l10n, protocol),
                hint: protocol.isUdp
                    ? l10n.protocolUdpHint
                    : l10n.protocolTcpHint,
                selected: selected == protocol,
                onTap: action == null ? null : () => action(protocol),
              ),
          ],
        ),
      ),
    );
  }

  /// Человеческая метка в простом режиме и техническое имя в расширенном.
  String _labelFor(AppLocalizations l10n, ProtocolType protocol) {
    final label = UxTerminologyTranslator.protocolLabel(l10n, mode, protocol);
    if (mode == UiExperienceMode.advanced) return label;
    final duplicates = protocols.where(
      (candidate) =>
          UxTerminologyTranslator.protocolLabel(l10n, mode, candidate) == label,
    );
    return duplicates.length > 1 ? '$label (${protocol.displayName})' : label;
  }
}

class _ProtocolChip extends StatelessWidget {
  const _ProtocolChip({
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String hint;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(
          label,
          style: AppTypography.caption.copyWith(fontWeight: FontWeight.w600),
        ),
        selected: selected,
        showCheckmark: false,
        tooltip: hint,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onSelected: onTap == null ? null : (_) => onTap!(),
      );
}
