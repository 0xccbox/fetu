import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'connection_error_actions.dart';

/// Содержимое карточки ошибки: сообщение и действия под ним.
///
/// Кнопки идут слева направо и переносятся на следующую строку, а не
/// сбиваются в правый угол. Высота этой раскладки измеряется той же логикой,
/// что и высота закреплённой шапки ([estimateHeight]), поэтому карточка не
/// обрезается при сворачивании и крупном шрифте.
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

  static const double _startPad = 14;
  static const double _endPad = 12;
  static const double _topPad = 8;
  static const double _bottomPad = 10;
  static const double _iconSize = 16;
  static const double _iconGap = 8;
  static const double _actionsGap = 8;
  static const double _actionHeight = 48;
  static const double _actionSpacing = 6;
  static const double _actionRunSpacing = 2;
  static const double _actionHPad = 14;
  static const double _actionIconSize = 18;
  static const double _actionIconGap = 8;
  static const int _maxMessageLines = 3;

  /// Стиль сообщения; общий для отрисовки и измерения.
  static TextStyle messageStyle(Color color) =>
      AppTypography.bodySmall.copyWith(
        color: color,
        height: 1.35,
      );

  /// Стиль подписей кнопок; общий для отрисовки и измерения.
  static TextStyle actionTextStyle() => AppTypography.labelLarge.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.2,
      );

  /// Высота тела ошибки при ширине карточки [cardWidth].
  ///
  /// Используется [HomeHeaderGeometry], чтобы развёрнутая шапка точно
  /// вмещала сообщение и перенесённые кнопки.
  static double estimateHeight(
    BuildContext context, {
    required String message,
    required ConnectionErrorOffer offer,
    required double cardWidth,
  }) {
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final contentWidth =
        (cardWidth - _startPad - _endPad).clamp(0.0, double.infinity);
    final messageWidth =
        (contentWidth - _iconSize - _iconGap).clamp(0.0, double.infinity);
    final painter = TextPainter(
      text: TextSpan(text: message, style: messageStyle(AppColors.black)),
      textDirection: direction,
      textScaler: textScaler,
      maxLines: _maxMessageLines,
      ellipsis: '…',
    )..layout(maxWidth: messageWidth);
    final messageHeight = painter.height;
    painter.dispose();
    final messageBlock = messageHeight > _iconSize ? messageHeight : _iconSize;

    if (!offer.hasActions) {
      return _topPad + messageBlock + _bottomPad;
    }
    final actionStyle = actionTextStyle();
    final widths = <double>[];
    var actionHeight = _actionHeight;
    for (final (label, hasIcon) in _actionLabels(context, offer)) {
      final labelPainter = TextPainter(
        text: TextSpan(text: label, style: actionStyle),
        textDirection: direction,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      // На очень крупных системных шрифтах подпись кнопки выше 48 dp —
      // высота строки действий должна вырасти вместе с ней.
      if (labelPainter.height > actionHeight) {
        actionHeight = labelPainter.height;
      }
      final width = _actionHPad * 2 +
          (hasIcon ? _actionIconSize + _actionIconGap : 0) +
          labelPainter.width +
          8;
      labelPainter.dispose();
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
    final actionsHeight = rows * actionHeight + (rows - 1) * _actionRunSpacing;
    return _topPad + messageBlock + _actionsGap + actionsHeight + _bottomPad;
  }

  static List<(String, bool)> _actionLabels(
    BuildContext context,
    ConnectionErrorOffer offer,
  ) {
    final l10n = AppLocalizations.of(context)!;
    return [
      if (offer.retry) (l10n.homeRetry, true),
      if (offer.fix) (l10n.homeFix, true),
      if (offer.checkServers) (l10n.serverHealthCheckAction, true),
      if (offer.dismiss) (l10n.homeConnectHintGotIt, false),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final actions = <Widget>[
      if (offer.retry)
        _ErrorActionButton(
          primary: true,
          icon: Icons.refresh_rounded,
          label: l10n.homeRetry,
          onPressed: onRetry,
        ),
      if (offer.fix)
        _ErrorActionButton(
          icon: Icons.build_outlined,
          label: l10n.homeFix,
          onPressed: onFix,
          busy: fixBusy,
        ),
      if (offer.checkServers)
        _ErrorActionButton(
          icon: Icons.fact_check_outlined,
          label: l10n.serverHealthCheckAction,
          onPressed: onCheckServers,
        ),
      if (offer.dismiss)
        _ErrorActionButton(
          label: l10n.homeConnectHintGotIt,
          onPressed: onDismiss,
        ),
    ];
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(_startPad, _topPad, _endPad, _bottomPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: ExcludeSemantics(
                  child: Icon(
                    Icons.error_outline_rounded,
                    size: _iconSize,
                    color: scheme.error,
                  ),
                ),
              ),
              const SizedBox(width: _iconGap),
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    message,
                    maxLines: _maxMessageLines,
                    overflow: TextOverflow.ellipsis,
                    style: messageStyle(scheme.error),
                  ),
                ),
              ),
            ],
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: _actionsGap),
            Wrap(
              spacing: _actionSpacing,
              runSpacing: _actionRunSpacing,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

class _ErrorActionButton extends StatelessWidget {
  const _ErrorActionButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final leading = busy
        ? SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: primary ? null : scheme.onSurfaceVariant,
            ),
          )
        : icon == null
            ? null
            : Icon(icon, size: 18);
    final content = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading,
            const SizedBox(width: 8),
          ],
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: ConnectionErrorBody.actionTextStyle(),
          ),
        ],
      ),
    );
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 14),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
    if (primary) {
      return FilledButton(
        onPressed: onPressed,
        style: style,
        child: content,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: style.copyWith(
        foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
      ),
      child: content,
    );
  }
}
