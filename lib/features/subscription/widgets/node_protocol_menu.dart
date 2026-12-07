import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/server_node.dart' show ProtocolType;
import 'node_protocol_popover.dart';

/// Бейдж выбора канала на строке сервера: матовая капсула вместо кнопки.
///
/// Показывает закреплённый протокол (с учётом failover), иначе всегда «Авто»;
/// активный в «Авто» канал выдаёт цвет бейджа и окошко выбора. Тап открывает компактное окошко [showNodeProtocolPopover] рядом с бейджем. Показывается
/// только в расширенном режиме UX у узлов с двумя и более каналами.
///
/// Индикатор live-переключения один — на строке сервера; во время
/// переключения бейдж отключается через `onSelected == null`.
class NodeProtocolMenu extends StatelessWidget {
  /// Создаёт бейдж выбора канала для узла.
  const NodeProtocolMenu({
    super.key,
    required this.nodeName,
    required this.protocols,
    required this.selected,
    this.actual,
    this.onSelected,
  });

  /// Название сервера для заголовка шторки.
  final String nodeName;

  /// Поддерживаемые протоколы узла в порядке приоритета.
  final List<ProtocolType> protocols;

  /// Закреплённый пользователем протокол; null — автоматический режим.
  final ProtocolType? selected;

  /// Протокол, которым узел фактически работает сейчас; null, если не активен.
  final ProtocolType? actual;

  /// Сохраняет выбор; null — выбор временно недоступен (переключение).
  final ValueChanged<ProtocolType?>? onSelected;

  Future<void> _open(BuildContext context) async {
    final choice = await showNodeProtocolPopover(
      context,
      nodeName: nodeName,
      protocols: protocols,
      selected: selected,
      actual: actual,
    );
    if (choice != null && choice.protocol != selected) {
      onSelected?.call(choice.protocol);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = onSelected != null;
    // Закреплённый протокол показываем фактическим (его мог сменить failover).
    // В режиме «Авто» бейдж всегда просто «Авто», как у остальных серверов:
    // фактический канал виден по цвету бейджа и в окошке выбора.
    final pinned = selected;
    final label =
        pinned != null ? (actual ?? pinned).displayName : l10n.protocolAuto;
    final tint = actual != null
        ? AppColors.brandFor(theme.brightness)
        : scheme.onSurfaceVariant;
    const pillRadius = BorderRadius.all(Radius.circular(10));
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxPillWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 140.0;
        return Semantics(
          button: true,
          enabled: enabled,
          label: '${l10n.protocolSelectorLabel}: $label',
          excludeSemantics: true,
          onTap: enabled ? () => _open(context) : null,
          child: FocusHighlightBox(
            borderRadius: pillRadius,
            child: Material(
              color: AppColors.transparent,
              borderRadius: pillRadius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                focusColor: AppColors.transparent,
                onTap: enabled ? () => _open(context) : null,
                borderRadius: pillRadius,
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxPillWidth),
                      child: Container(
                        padding:
                            const EdgeInsetsDirectional.fromSTEB(9, 3, 5, 3),
                        decoration: BoxDecoration(
                          color: scheme.onSurface
                              .withOpacity(enabled ? 0.07 : 0.04),
                          borderRadius: pillRadius,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.caption.copyWith(
                                  color: tint,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.unfold_more_rounded,
                              size: 15,
                              color: tint,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
