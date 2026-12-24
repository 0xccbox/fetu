import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/split_tunnel_constants.dart';

/// Мягкая карточка раздела маршрутизации со скруглением и тонкой рамкой.
class RoutingSurfaceCard extends StatelessWidget {
  /// Создаёт карточку.
  const RoutingSurfaceCard({
    super.key,
    required this.child,
    this.borderColor,
    this.borderRadius = 18,
  });

  /// Содержимое карточки.
  final Widget child;

  /// Опциональный цвет рамки (например, акцент для активного сервиса).
  final Color? borderColor;

  /// Радиус скругления углов.
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: BorderSide(
            color: borderColor ?? theme.dividerColor.withValues(alpha: 0.35),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// Квадратный скруглённый бейдж иконки для строк маршрутизации.
class RoutingIconBadge extends StatelessWidget {
  /// Создаёт бейдж иконки.
  const RoutingIconBadge({
    super.key,
    required this.icon,
    this.active = false,
    this.size = 18,
  });

  /// Иконка.
  final IconData icon;

  /// Подсвечивается ли бренд-акцентом.
  final bool active;

  /// Размер иконки.
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    return AnimatedContainer(
      duration: AppMotion.resolve(context, AppMotion.standard),
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active
            ? brand.withValues(alpha: 0.14)
            : theme.colorScheme.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        color: active ? brand : theme.colorScheme.onSurfaceVariant,
        size: size,
      ),
    );
  }
}

/// Заголовок блока на экране маршрутизации: спокойный верхний регистр с опциональным действием справа.
class RoutingSectionHeader extends StatelessWidget {
  /// Создаёт заголовок.
  const RoutingSectionHeader(this.title, {super.key, this.trailing});

  /// Текст заголовка.
  final String title;

  /// Опциональная кнопка или бейдж справа от заголовка.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final label = Text(
      title.toUpperCase(),
      style: AppTypography.caption.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w600,
      ),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(24, 18, 16, 6),
      child: trailing == null
          ? label
          : Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [label, trailing!],
            ),
    );
  }
}

/// Серая пояснительная строка: что делает текущий блок в выбранном режиме.
class RoutingHint extends StatelessWidget {
  /// Создаёт подсказку.
  const RoutingHint(this.text, {super.key});

  /// Текст подсказки.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 10),
      child: Text(
        text,
        style: AppTypography.caption.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Мягкая информационная карточка строгой изоляции.
class StrictIsolationRoutingBanner extends StatelessWidget {
  /// Создаёт баннер строгой изоляции.
  const StrictIsolationRoutingBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: brand.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: brand.withValues(alpha: 0.28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const RoutingIconBadge(
              icon: Icons.verified_user_rounded,
              active: true,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.routingStrictActiveTitle,
                    style: AppTypography.labelMedium.copyWith(
                      color: context.palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.routingStrictActiveBody,
                    style: AppTypography.caption.copyWith(
                      color: context.palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Мягкий цветной бейдж-пилюля (для статуса геофайла, активного провайдера и т.п.).
class RoutingStatusPill extends StatelessWidget {
  /// Создаёт пилюлю статуса.
  const RoutingStatusPill({
    super.key,
    required this.label,
    this.tone = RoutingPillTone.neutral,
    this.icon,
  });

  /// Короткий текст внутри пилюли.
  final String label;

  /// Цветовая интонация.
  final RoutingPillTone tone;

  /// Опциональная иконка слева.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final Color fg;
    final Color bg;
    switch (tone) {
      case RoutingPillTone.positive:
        fg = AppColors.brandFor(brightness);
        bg = fg.withValues(alpha: 0.12);
      case RoutingPillTone.warning:
        fg = AppColors.warningFor(brightness);
        bg = fg.withValues(alpha: 0.14);
      case RoutingPillTone.error:
        fg = AppColors.errorFor(brightness);
        bg = fg.withValues(alpha: 0.12);
      case RoutingPillTone.neutral:
        fg = theme.colorScheme.onSurfaceVariant;
        bg = theme.colorScheme.onSurface.withValues(alpha: 0.07);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Цветовые варианты [RoutingStatusPill].
enum RoutingPillTone { neutral, positive, warning, error }

/// Плашка с ошибкой операции или спокойной подсказкой ([isNotice]).
class RoutingErrorBanner extends StatelessWidget {
  /// Создаёт плашку с текстом [message].
  const RoutingErrorBanner({
    super.key,
    required this.message,
    this.isNotice = false,
  });

  /// Локализованный текст ошибки.
  final String message;

  /// Плашка — подсказка, а не ошибка.
  final bool isNotice;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final color =
        isNotice ? AppColors.warningFor(brightness) : AppColors.statusError;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(
          alpha: SplitTunnelConstants.errorBannerBackgroundOpacity,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: color.withValues(
            alpha: SplitTunnelConstants.errorBannerBorderOpacity,
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isNotice ? Icons.info_outline : Icons.error_outline,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySmall.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Пустое состояние списка.
class RoutingEmptyHint extends StatelessWidget {
  /// Создаёт пустое состояние с текстом [message].
  const RoutingEmptyHint({super.key, required this.message});

  /// Текст.
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: AppTypography.bodySmall.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
