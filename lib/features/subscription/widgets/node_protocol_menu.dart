import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../connection/models/node_channel.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../../settings/services/ux_terminology_translator.dart';
import 'node_protocol_popover.dart';

/// Бейдж выбора канала на строке сервера: матовая капсула вместо кнопки.
///
/// Показывает закреплённый канал (с учётом failover), иначе всегда «Авто»;
/// активный в «Авто» канал выдаёт цвет бейджа и окошко выбора. Тап открывает
/// компактное окошко [showNodeProtocolPopover] рядом с бейджем. Показывается
/// у узлов с двумя и более каналами в обоих режимах UX.
///
/// Индикатор live-переключения один — на строке сервера; во время
/// переключения бейдж отключается через `onSelected == null`.
class NodeProtocolMenu extends StatefulWidget {
  /// Создаёт бейдж выбора канала для узла.
  const NodeProtocolMenu({
    super.key,
    required this.nodeName,
    required this.channels,
    required this.selected,
    this.actual,
    this.mode = UiExperienceMode.simple,
    this.onSelected,
  });

  /// Название сервера для заголовка шторки.
  final String nodeName;

  /// Поддерживаемые каналы узла в порядке приоритета.
  final List<NodeChannel> channels;

  /// Закреплённый пользователем канал; null — автоматический режим.
  final NodeChannel? selected;

  /// Канал, которым узел фактически работает сейчас; null, если не активен.
  final NodeChannel? actual;

  /// Режим интерфейса для названия канала.
  final UiExperienceMode mode;

  /// Сохраняет выбор; null — выбор временно недоступен (переключение).
  final ValueChanged<NodeChannel?>? onSelected;

  @override
  State<NodeProtocolMenu> createState() => _NodeProtocolMenuState();
}

class _NodeProtocolMenuState extends State<NodeProtocolMenu> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'NodeProtocolMenu');
  bool _hovered = false;
  bool _pressed = false;

  @override
  void didUpdateWidget(covariant NodeProtocolMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onSelected == null && _pressed) {
      _pressed = false;
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  Future<void> _open(BuildContext context) async {
    final choice = await showNodeProtocolPopover(
      context,
      nodeName: widget.nodeName,
      channels: widget.channels,
      selected: widget.selected,
      actual: widget.actual,
      mode: widget.mode,
    );
    if (choice != null && choice.channel?.key != widget.selected?.key) {
      widget.onSelected?.call(choice.channel);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = widget.onSelected != null;
    // Закреплённый канал показываем фактическим (его мог сменить failover).
    // В режиме «Авто» бейдж всегда просто «Авто», как у остальных серверов:
    // фактический канал виден по цвету бейджа и в окошке выбора.
    final pinned = widget.selected;
    final label = pinned != null
        ? UxTerminologyTranslator.channelLabel(
            l10n,
            widget.mode,
            widget.actual ?? pinned,
          )
        : l10n.protocolAuto;
    final tint = widget.actual != null
        ? AppColors.brandFor(theme.brightness)
        : scheme.onSurfaceVariant;
    final pillAlpha = !enabled
        ? 0.04
        : _pressed
            ? 0.15
            : _hovered
                ? 0.12
                : 0.07;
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
          child: Material(
            color: AppColors.transparent,
            child: InkWell(
              focusNode: _focusNode,
              focusColor: AppColors.transparent,
              hoverColor: AppColors.transparent,
              highlightColor: AppColors.transparent,
              splashColor: AppColors.transparent,
              splashFactory: NoSplash.splashFactory,
              onTap: enabled ? () => _open(context) : null,
              onHover: _setHovered,
              onHighlightChanged: enabled ? _setPressed : null,
              borderRadius: pillRadius,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                // Row(min) сжимает зону нажатия до ширины капсулы: иначе
                // обёртка занимала всю ширину трейлинга и центрировала капсулу,
                // оставляя пустое поле справа от неё.
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxPillWidth),
                      child: FocusHighlightBox(
                        borderRadius: pillRadius,
                        observedFocusNode: _focusNode,
                        child: AnimatedContainer(
                          duration: AppMotion.fast,
                          curve: AppMotion.standardCurve,
                          padding:
                              const EdgeInsetsDirectional.fromSTEB(9, 3, 5, 3),
                          decoration: BoxDecoration(
                            color: scheme.onSurface.withOpacity(pillAlpha),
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
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
