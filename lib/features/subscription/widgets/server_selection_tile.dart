import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/subscription_node.dart';
import 'server_location.dart';

/// Положение строки в списке: определяет, рисовать ли разделитель под ней.
enum ServerRowPosition {
  /// Первая строка списка.
  first,

  /// Строка в середине списка.
  middle,

  /// Последняя строка списка.
  last,

  /// Единственная строка.
  only;

  /// Радиус подсветки активной строки.
  static const double radius = 14;

  /// Рисовать ли разделитель под строкой.
  bool get hasDivider =>
      this == ServerRowPosition.first || this == ServerRowPosition.middle;

  /// Положение строки [index] в списке из [count] элементов.
  static ServerRowPosition of(int index, int count) {
    if (count <= 1) return ServerRowPosition.only;
    if (index == 0) return ServerRowPosition.first;
    return index == count - 1
        ? ServerRowPosition.last
        : ServerRowPosition.middle;
  }
}

/// Строка сервера: флаг, название и состояние соединения.
///
/// Тап подключает сервер; у активного сервера тап отключает туннель.
/// Строки лежат прямо на фоне экрана без общей карточки: «карточкой»
/// становится только активная или подключаемая строка (мягкая подсветка),
/// остальные разделены тонкой линией. Наведение, нажатие и рамка фокуса
/// рисуются едино для всей строки целиком (включая хвостовую пилюлю выбора
/// протокола), чтобы строка и кнопка канала не распадались на два отдельных
/// виджета на ПК и ТВ.
class ServerSelectionTile extends StatefulWidget {
  /// Создаёт кликабельную строку или индикатор текущего соединения.
  const ServerSelectionTile({
    super.key,
    required this.node,
    required this.active,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.focusNode,
    this.busy = false,
    this.displayName,
    this.trailing,
    this.trailingLabel,
    this.current = false,
    this.position = ServerRowPosition.middle,
  });

  /// Узел из текущей подписки.
  final SubscriptionNode node;

  /// Туннель установлен на этом узле.
  final bool active;

  /// Узел подключается прямо сейчас.
  final bool selected;

  /// Подключает или отключает узел; null при переходном состоянии туннеля.
  final VoidCallback? onTap;

  /// Дополнительная подпись после названия узла.
  final String? subtitle;

  /// Опциональный фокус для перехода с панели статуса.
  final FocusNode? focusNode;

  /// Идёт live-переключение этого узла.
  final bool busy;

  /// Готовое отображаемое имя; null — берётся из узла.
  final String? displayName;

  /// Хвостовой виджет строки (выбор канала, если есть из чего выбирать).
  final Widget? trailing;

  /// Тихая правая подпись канала у одноканального узла (внутри кликабельной строки).
  final String? trailingLabel;

  /// Узел сейчас используется умным выбором: тихая метка «Текущий» без
  /// активной подсветки и без смены действия тапа.
  final bool current;

  /// Положение строки в списке.
  final ServerRowPosition position;

  @override
  State<ServerSelectionTile> createState() => _ServerSelectionTileState();
}

class _ServerSelectionTileState extends State<ServerSelectionTile> {
  FocusNode? _ownedFocusNode;
  bool _hovered = false;
  bool _pressed = false;

  FocusNode get _rowFocusNode => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    _syncOwnedFocusNode();
  }

  @override
  void didUpdateWidget(covariant ServerSelectionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _syncOwnedFocusNode();
    }
    if (widget.onTap == null && _pressed) {
      _pressed = false;
    }
  }

  @override
  void dispose() {
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _syncOwnedFocusNode() {
    if (widget.focusNode != null) {
      _ownedFocusNode?.dispose();
      _ownedFocusNode = null;
    } else {
      _ownedFocusNode ??= FocusNode(debugLabel: 'ServerSelectionTile');
    }
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final brand = AppColors.brandFor(theme.brightness);
    final enabled = widget.onTap != null;
    final connecting = widget.selected && !widget.active;
    final highlighted = widget.active || connecting;
    final name = widget.displayName ?? serverDisplayName(widget.node);
    final detail = widget.subtitle?.trim();
    final baseFill = widget.active
        ? brand.withOpacity(0.12)
        : connecting
            ? brand.withOpacity(0.07)
            : AppColors.transparent;
    final overlay = !enabled
        ? null
        : _pressed
            ? scheme.onSurface.withOpacity(0.08)
            : _hovered
                ? scheme.onSurface.withOpacity(0.045)
                : null;
    final rowFill =
        overlay == null ? baseFill : Color.alphaBlend(overlay, baseFill);
    final status = widget.active
        ? l10n.homeServerActiveNoPing
        : connecting
            ? l10n.statusConnecting
            : widget.current
                ? l10n.homeServerCurrent
                : null;
    final radius = BorderRadius.circular(ServerRowPosition.radius);
    final directionalMedia = MediaQuery.of(context).copyWith(
      navigationMode: NavigationMode.directional,
    );

    return Semantics(
      selected: widget.active,
      button: enabled,
      hint: widget.active ? l10n.homeDisconnect : l10n.nodeConnect,
      child: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppPressScale(
              enabled: enabled,
              scale: 0.985,
              child: FocusHighlightBox(
                borderRadius: radius,
                observedFocusNode: _rowFocusNode,
                child: MouseRegion(
                  cursor: enabled
                      ? SystemMouseCursors.click
                      : SystemMouseCursors.basic,
                  onEnter: (_) => _setHovered(true),
                  onExit: (_) => _setHovered(false),
                  child: AnimatedContainer(
                    duration: AppMotion.resolve(context, AppMotion.fast),
                    curve: AppMotion.standardCurve,
                    decoration: BoxDecoration(
                      color: rowFill,
                      borderRadius: radius,
                    ),
                    child: Material(
                      color: AppColors.transparent,
                      borderRadius: radius,
                      clipBehavior: Clip.antiAlias,
                      child: MediaQuery(
                        data: directionalMedia,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final rowWidth = constraints.maxWidth.isFinite
                                ? constraints.maxWidth
                                : MediaQuery.sizeOf(context).width;
                            final maxTrailing = (rowWidth * 0.38).clamp(
                              0.0,
                              (rowWidth - 88.0).clamp(0.0, 152.0),
                            );
                            final rightLabel = widget.trailing == null
                                ? widget.trailingLabel?.trim()
                                : null;
                            return Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    focusNode: _rowFocusNode,
                                    focusColor: AppColors.transparent,
                                    hoverColor: AppColors.transparent,
                                    highlightColor: AppColors.transparent,
                                    splashColor: AppColors.transparent,
                                    splashFactory: NoSplash.splashFactory,
                                    borderRadius: radius,
                                    onTap: widget.onTap == null
                                        ? null
                                        : () {
                                            HapticFeedback.selectionClick();
                                            widget.onTap!();
                                          },
                                    onHighlightChanged:
                                        enabled ? _setPressed : null,
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(minHeight: 50),
                                      child: Padding(
                                        padding: const EdgeInsetsDirectional
                                            .fromSTEB(
                                          10,
                                          4,
                                          8,
                                          4,
                                        ),
                                        child: Row(
                                          children: [
                                            _FlagTile(
                                              country: widget.node.country,
                                              loading:
                                                  widget.busy || connecting,
                                              loadingColor: brand,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text.rich(
                                                    TextSpan(
                                                      text: name,
                                                      children: [
                                                        if (detail != null &&
                                                            detail.isNotEmpty)
                                                          TextSpan(
                                                            text:
                                                                '  ·  $detail',
                                                            style: AppTypography
                                                                .bodySmall
                                                                .copyWith(
                                                              color: scheme
                                                                  .onSurfaceVariant,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w400,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTypography
                                                        .labelMedium
                                                        .copyWith(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  if (status != null)
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                        top: 2,
                                                      ),
                                                      child: Text(
                                                        status,
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: AppTypography
                                                            .caption
                                                            .copyWith(
                                                          color: highlighted
                                                              ? brand
                                                              : scheme
                                                                  .onSurfaceVariant,
                                                          fontWeight:
                                                              highlighted
                                                                  ? FontWeight
                                                                      .w600
                                                                  : FontWeight
                                                                      .w500,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            if (rightLabel != null &&
                                                rightLabel.isNotEmpty)
                                              Padding(
                                                padding:
                                                    const EdgeInsetsDirectional
                                                        .fromSTEB(8, 0, 2, 0),
                                                child: ConstrainedBox(
                                                  constraints: BoxConstraints(
                                                    maxWidth: maxTrailing,
                                                  ),
                                                  child: Container(
                                                    height: 28,
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 10,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: scheme.onSurface
                                                          .withOpacity(0.06),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        12,
                                                      ),
                                                    ),
                                                    child: Align(
                                                      alignment:
                                                          Alignment.center,
                                                      widthFactor: 1,
                                                      child: Text(
                                                        rightLabel,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: AppTypography
                                                            .caption
                                                            .copyWith(
                                                          color: widget.active
                                                              ? brand
                                                              : scheme
                                                                  .onSurfaceVariant,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (widget.trailing != null)
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      end: 6,
                                    ),
                                    child: ConstrainedBox(
                                      constraints:
                                          BoxConstraints(maxWidth: maxTrailing),
                                      child: widget.trailing!,
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.position.hasDivider && !highlighted)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 58, end: 10),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: scheme.onSurface.withOpacity(0.10),
                ),
              )
            else if (widget.position.hasDivider)
              const SizedBox(height: 1),
          ],
        ),
      ),
    );
  }
}

/// Плитка с флагом страны без цветной обводки;
/// при подключении/переключении показывает компактный спиннер поверх флага,
/// чтобы правая часть строки не прыгала.
class _FlagTile extends StatelessWidget {
  const _FlagTile({
    required this.country,
    this.loading = false,
    this.loadingColor,
  });

  final String? country;
  final bool loading;
  final Color? loadingColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final flag = CountryFlag(country: country, size: 19);
    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.medium),
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: scheme.onSurface.withOpacity(0.05),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Center(
        child: loading
            ? Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(opacity: 0.22, child: flag),
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: loadingColor ?? scheme.primary,
                    ),
                  ),
                ],
              )
            : flag,
      ),
    );
  }
}
