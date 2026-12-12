import 'package:flutter/material.dart';

import '../../../../core/constants/split_tunnel_constants.dart';
import '../../../../design_system/design_system.dart';

/// Заголовок блока на экране маршрутизации: капс, серый, с разрядкой.
class RoutingSectionHeader extends StatelessWidget {
  /// Создаёт заголовок.
  const RoutingSectionHeader(this.title, {super.key});

  /// Текст заголовка.
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 20, 6),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.caption.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          letterSpacing: 0.8,
        ),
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

/// Плашка с ошибкой операции — или спокойная подсказка ([isNotice]), когда
/// правило сохранено и объяснён следующий шаг: это не сбой, и красным его
/// показывать нельзя.
class RoutingErrorBanner extends StatelessWidget {
  /// Создаёт плашку с текстом [message].
  const RoutingErrorBanner({
    super.key,
    required this.message,
    this.isNotice = false,
  });

  /// Локализованный текст ошибки.
  final String message;

  /// Плашка — подсказка, а не ошибка: другой цвет и значок.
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
        color: color.withOpacity(
          SplitTunnelConstants.errorBannerBackgroundOpacity,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withOpacity(
            SplitTunnelConstants.errorBannerBorderOpacity,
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
