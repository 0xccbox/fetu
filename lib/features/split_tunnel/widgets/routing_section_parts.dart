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

/// Красная плашка с ошибкой операции.
class RoutingErrorBanner extends StatelessWidget {
  /// Создаёт плашку с текстом [message].
  const RoutingErrorBanner({super.key, required this.message});

  /// Локализованный текст ошибки.
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.statusError
            .withOpacity(SplitTunnelConstants.errorBannerBackgroundOpacity),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.statusError
              .withOpacity(SplitTunnelConstants.errorBannerBorderOpacity),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.statusError),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.statusError,
              ),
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
