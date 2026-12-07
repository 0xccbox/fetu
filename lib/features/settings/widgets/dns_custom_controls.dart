import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../models/dns_settings.dart';
import '../services/dns_catalog.dart';
import '../services/dns_l10n.dart';

/// Поле ввода для NextDNS Profile ID или собственного URL резолвера.
class DnsCustomInputBox extends StatelessWidget {
  /// Создаёт поле ввода DNS с кнопкой применения.
  const DnsCustomInputBox({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.onApply,
    this.errorText,
  });

  /// Контроллер редактируемого поля.
  final TextEditingController controller;

  /// Подпись поля.
  final String label;

  /// Пример значения внутри поля.
  final String hint;

  /// Текст ошибки валидации (если формат неверен).
  final String? errorText;

  /// Коллбэк применения введённого значения.
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stacked = AppBreakpoints.isCompact(screenWidth) || textScale >= 1.4;
    final field = DpadSingleLineFieldScope(
      controller: controller,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => onApply(),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          errorText: errorText,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
    final applyButton = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: FilledButton(
        onPressed: onApply,
        child: Text(l10n.dnsCustomApply),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                field,
                const SizedBox(height: 8),
                applyButton,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: field),
                const SizedBox(width: 8),
                applyButton,
              ],
            ),
    );
  }
}

/// Карточка выбора запасного DNS (авто-кросс-провайдер или ручной выбор).
class DnsFallbackSelectorCard extends StatelessWidget {
  /// Создаёт карточку выбора запасного DNS.
  const DnsFallbackSelectorCard({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  /// Текущие настройки DNS.
  final DnsSettings settings;

  /// Коллбэк смены запасного пресета (`null` — автоматический выбор).
  final ValueChanged<String?> onChanged;

  static const List<String> _fallbackCandidates = [
    'cloudflare_standard',
    'quad9_recommended',
    'adguard_default',
    'google_dns',
    'dns_sb',
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withOpacity(0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.dnsFallbackSectionTitle,
            style: AppTypography.labelMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.dnsFallbackAutoHint,
            style: AppTypography.caption.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: Text(l10n.dnsFallbackAutoOption),
                selected: settings.fallbackPresetId == null,
                onSelected: (_) => onChanged(null),
              ),
              for (final id in _fallbackCandidates)
                if (id != settings.presetId)
                  ChoiceChip(
                    label: Text(
                      DnsL10n.presetFullTitle(l10n, DnsCatalog.byId(id)),
                    ),
                    selected: settings.fallbackPresetId == id,
                    onSelected: (_) => onChanged(id),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
