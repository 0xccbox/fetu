/// Плашка с предложением провайдера и кнопками решения (аудит B46).
library;

import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/split_tunnel_constants.dart';
import '../../../design_system/design_system.dart';
import '../models/provider_routing_suggestion.dart';

/// Подсказка о новых настройках провайдера при уже сохранённых своих (B46).
class ProviderSuggestionBanner extends StatelessWidget {
  /// Создаёт плашку с рекомендацией [suggestion].
  const ProviderSuggestionBanner({
    super.key,
    required this.suggestion,
    required this.onApply,
    required this.onDismiss,
  });

  /// Что именно предлагает провайдер.
  final ProviderRoutingSuggestion suggestion;

  /// Пользователь согласился применить рекомендацию.
  final VoidCallback onApply;

  /// Пользователь оставил свои настройки.
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final color = AppColors.warningFor(brightness);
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.routingProviderSuggestionTitle,
                  style: AppTypography.bodySmall.copyWith(color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: onApply,
                child: Text(l10n.routingProviderSuggestionApply),
              ),
              TextButton(
                onPressed: onDismiss,
                child: Text(l10n.routingProviderSuggestionKeep),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
