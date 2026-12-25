import 'dart:async';
import 'dart:math' as math;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_error_action_pill.dart';
import 'connection_error_actions.dart';
import 'connection_error_actions_popover.dart';

/// Содержимое карточки ошибки: спокойный текст и компактные кнопки-капсулы.
///
/// Оформление повторяет минималистичные капсулы главного экрана («Сайт»,
/// «Бот», «Авто ▾»): главное действие стоит слева, а тихая кнопка «Ещё ▾» —
/// справа и открывает компактное мини-окно [showConnectionErrorActionsPopover]
/// ровно рядом с собой. Зона нажатия каждой кнопки не ниже 48 dp.
class ConnectionErrorBody extends StatelessWidget {
  /// Создаёт тело ошибки.
  const ConnectionErrorBody({
    super.key,
    required this.message,
    required this.offer,
    this.onRetry,
    this.onDismiss,
    this.onFix,
    this.fixBusy = false,
    this.onCheckServers,
    this.onUnlockKillSwitch,
  });

  /// Текст ошибки для человека.
  final String message;

  /// Какие действия показывать.
  final ConnectionErrorOffer offer;

  /// Повтор последней попытки.
  final VoidCallback? onRetry;

  /// Закрытие ошибки-подсказки.
  final VoidCallback? onDismiss;

  /// Запуск пошаговой починки.
  final VoidCallback? onFix;

  /// Идёт ли починка.
  final bool fixBusy;

  /// Запуск проверки доступности серверов.
  final VoidCallback? onCheckServers;

  /// Отключение и снятие удержания Kill Switch.
  final VoidCallback? onUnlockKillSwitch;

  static const double _hPad = 14;
  static const double _borderInset =
      2; // Border.all(width: 1.0) слева и справа.
  static const double _topPad = 12;
  // Прозрачная зона нажатия 48 dp добавляет ~8 dp воздуха сверху и снизу
  // вокруг самой капсулы (~32 dp), поэтому визуальные отступы получаются
  // симметричными: 12 сверху, ~10 между текстом и капсулами, ~12 снизу.
  static const double _bottomPad = 4;
  static const double _actionsGap = 2;
  static const double _actionSpacing = 8;
  static const int _maxMessageLines = 3;

  /// Стиль сообщения; общий для отрисовки и измерения.
  static TextStyle messageStyle(Color color) =>
      AppTypography.bodySmall.copyWith(
        color: color,
        height: 1.38,
      );

  /// Высота тела ошибки при ширине карточки [cardWidth].
  ///
  /// Используется [HomeHeaderGeometry], чтобы развёрнутая шапка точно
  /// вмещала сообщение и капсулы (включая перенос на узком экране).
  static double estimateHeight(
    BuildContext context, {
    required String message,
    required ConnectionErrorOffer offer,
    required double cardWidth,
  }) {
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final heightBehavior = DefaultTextHeightBehavior.maybeOf(context);
    final baseStyle = DefaultTextStyle.of(context).style;
    final contentWidth =
        (cardWidth - _borderInset - _hPad * 2).clamp(0.0, double.infinity);
    final painter = TextPainter(
      text: TextSpan(
        text: message,
        style: baseStyle.merge(messageStyle(AppColors.black)),
      ),
      textDirection: direction,
      locale: locale,
      textScaler: textScaler,
      textHeightBehavior: heightBehavior,
      maxLines: _maxMessageLines,
      ellipsis: '…',
    )..layout(maxWidth: contentWidth);
    final messageHeight = painter.height;
    painter.dispose();

    final buttons = _cardActionSpecs(context, offer);
    if (buttons.isEmpty) {
      return _topPad + messageHeight + _bottomPad + 8;
    }
    final actionStyle = baseStyle.merge(ConnectionErrorActionPill.textStyle());
    final widths = <double>[];
    var actionHeight = ConnectionErrorActionPill.touchHeight;
    for (final spec in buttons) {
      final width = _measurePillWidth(
        label: spec.label,
        hasIcon: spec.hasIcon,
        hasChevron: spec.hasChevron,
        actionStyle: actionStyle,
        direction: direction,
        locale: locale,
        textScaler: textScaler,
        heightBehavior: heightBehavior,
        onHeight: (h) {
          final pillHeight = math.max(
            ConnectionErrorActionPill.touchHeight,
            h + ConnectionErrorActionPill.vPad * 2,
          );
          if (pillHeight > actionHeight) actionHeight = pillHeight;
        },
      );
      widths.add(width.clamp(0.0, contentWidth));
    }
    var rows = 1;
    var rowWidth = 0.0;
    for (final width in widths) {
      final needed = rowWidth == 0 ? width : rowWidth + _actionSpacing + width;
      if (needed > contentWidth && rowWidth > 0) {
        rows++;
        rowWidth = width;
      } else {
        rowWidth = needed;
      }
    }
    final actionsHeight = rows * actionHeight;
    return _topPad + messageHeight + _actionsGap + actionsHeight + _bottomPad;
  }

  static double _measurePillWidth({
    required String label,
    required bool hasIcon,
    required bool hasChevron,
    required TextStyle actionStyle,
    required TextDirection direction,
    required Locale? locale,
    required TextScaler textScaler,
    required TextHeightBehavior? heightBehavior,
    void Function(double labelHeight)? onHeight,
  }) {
    final labelPainter = TextPainter(
      text: TextSpan(text: label, style: actionStyle),
      textDirection: direction,
      locale: locale,
      textScaler: textScaler,
      textHeightBehavior: heightBehavior,
      maxLines: 1,
    )..layout();
    onHeight?.call(labelPainter.height);
    final width = ConnectionErrorActionPill.hPad * 2 +
        (hasIcon
            ? ConnectionErrorActionPill.iconSize +
                ConnectionErrorActionPill.iconGap
            : 0) +
        (hasChevron
            ? ConnectionErrorActionPill.chevronSize +
                ConnectionErrorActionPill.chevronGap
            : 0) +
        labelPainter.width +
        6;
    labelPainter.dispose();
    return width;
  }

  static List<({String label, bool hasIcon, bool hasChevron})> _cardActionSpecs(
    BuildContext context,
    ConnectionErrorOffer offer,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final primary = switch (offer.primaryAction) {
      ConnectionErrorPrimaryAction.none => null,
      ConnectionErrorPrimaryAction.fix => (
          label: l10n.homeFix,
          hasIcon: true,
          hasChevron: false,
        ),
      ConnectionErrorPrimaryAction.retry => (
          label: l10n.homeRetry,
          hasIcon: true,
          hasChevron: false,
        ),
      ConnectionErrorPrimaryAction.unlockKillSwitch => (
          label: l10n.homeErrorActionUnlockKillSwitch,
          hasIcon: true,
          hasChevron: false,
        ),
      ConnectionErrorPrimaryAction.dismiss => (
          label: l10n.homeConnectHintGotIt,
          hasIcon: false,
          hasChevron: false,
        ),
    };
    return [
      if (primary != null) primary,
      if (offer.showsMore)
        (label: l10n.homeErrorMore, hasIcon: false, hasChevron: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final effFix = offer.fix && onFix != null;
    final effRetry = offer.retry && onRetry != null;
    final effCheck = offer.checkServers && onCheckServers != null;
    final effDismiss = offer.dismiss && onDismiss != null;
    final effectiveActionCount = (effFix ? 1 : 0) +
        (effRetry ? 1 : 0) +
        (effCheck ? 1 : 0) +
        (effDismiss ? 1 : 0) +
        (offer.unlockKillSwitch && onUnlockKillSwitch != null ? 1 : 0);
    final showsMore = offer.showsMore && effectiveActionCount > 1;
    final primaryAction = _buildPrimaryPill(l10n);
    final moreAction = showsMore
        ? Builder(
            builder: (anchorContext) => ConnectionErrorActionPill(
              label: l10n.homeErrorMore,
              trailingIcon: Icons.keyboard_arrow_down_rounded,
              // Пока идёт починка, не даём открыть меню и запустить второе
              // действие поверх активной последовательности шагов.
              onPressed: fixBusy
                  ? null
                  : () => unawaited(
                        showConnectionErrorActionsPopover(
                          anchorContext,
                          message: message,
                          offer: offer,
                          onFix: effFix ? onFix : null,
                          onRetry: effRetry ? onRetry : null,
                          onCheckServers: effCheck ? onCheckServers : null,
                          onDismiss: effDismiss ? onDismiss : null,
                        ),
                      ),
            ),
          )
        : null;
    final bottom = (primaryAction == null && moreAction == null)
        ? _bottomPad + 8
        : _bottomPad;
    return Padding(
      padding: EdgeInsets.fromLTRB(_hPad, _topPad, _hPad, bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Text(
              message,
              maxLines: _maxMessageLines,
              overflow: TextOverflow.ellipsis,
              style: messageStyle(scheme.onSurface),
            ),
          ),
          if (primaryAction != null || moreAction != null) ...[
            const SizedBox(height: _actionsGap),
            _ActionRow(
              primary: primaryAction,
              more: moreAction,
              specs: _cardActionSpecs(context, offer),
            ),
          ],
        ],
      ),
    );
  }

  Widget? _buildPrimaryPill(AppLocalizations l10n) =>
      switch (offer.primaryAction) {
        ConnectionErrorPrimaryAction.none => null,
        ConnectionErrorPrimaryAction.fix => ConnectionErrorActionPill(
            primary: true,
            icon: Icons.build_outlined,
            label: l10n.homeFix,
            semanticLabel: fixBusy
                ? '${l10n.homeFix}: ${l10n.homeFixStepStatusRunning}'
                : null,
            onPressed: fixBusy ? null : onFix,
            busy: fixBusy,
          ),
        ConnectionErrorPrimaryAction.retry => ConnectionErrorActionPill(
            primary: true,
            icon: Icons.refresh_rounded,
            label: l10n.homeRetry,
            onPressed: onRetry,
          ),
        ConnectionErrorPrimaryAction.unlockKillSwitch =>
          ConnectionErrorActionPill(
            primary: true,
            icon: Icons.lock_open_rounded,
            label: l10n.homeErrorActionUnlockKillSwitch,
            onPressed: onUnlockKillSwitch,
          ),
        ConnectionErrorPrimaryAction.dismiss => ConnectionErrorActionPill(
            primary: true,
            label: l10n.homeConnectHintGotIt,
            onPressed: onDismiss,
          ),
      };
}

/// Размещает главную капсулу слева и «Ещё ▾» справа, а при узкой ширине
/// или крупном шрифте переносит их через [Wrap] без обрезки.
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.primary,
    required this.more,
    required this.specs,
  });

  final Widget? primary;
  final Widget? more;
  final List<({String label, bool hasIcon, bool hasChevron})> specs;

  @override
  Widget build(BuildContext context) {
    final p = primary;
    final m = more;
    if (p == null || m == null) {
      return p ?? m ?? const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final direction = Directionality.of(context);
        final locale = Localizations.maybeLocaleOf(context);
        final textScaler = MediaQuery.textScalerOf(context);
        final heightBehavior = DefaultTextHeightBehavior.maybeOf(context);
        final actionStyle = DefaultTextStyle.of(context)
            .style
            .merge(ConnectionErrorActionPill.textStyle());
        var total = ConnectionErrorBody._actionSpacing;
        for (final spec in specs) {
          total += ConnectionErrorBody._measurePillWidth(
            label: spec.label,
            hasIcon: spec.hasIcon,
            hasChevron: spec.hasChevron,
            actionStyle: actionStyle,
            direction: direction,
            locale: locale,
            textScaler: textScaler,
            heightBehavior: heightBehavior,
          );
        }
        if (total <= constraints.maxWidth) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [p, m],
          );
        }
        return Wrap(
          spacing: ConnectionErrorBody._actionSpacing,
          children: [p, m],
        );
      },
    );
  }
}
