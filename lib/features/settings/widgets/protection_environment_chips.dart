import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/exit_network_identity.dart';

/// Компактные бейджи проверки окружения для расширенного режима защиты.
///
/// Показывают конкретные факты вместо абстрактного предупреждения:
/// закреплён ли IP, тип IP узла, совпадение часового пояса и языка устройства.
class ProtectionEnvironmentChips extends StatelessWidget {
  /// Создаёт ряд индикаторов по снимку [readiness].
  const ProtectionEnvironmentChips({super.key, required this.readiness});

  /// Сводка проверки окружения.
  final EnvironmentReadiness readiness;

  /// Список локализованных меток окружения (используется и в Semantics).
  static List<String> labelsFor(
    AppLocalizations l10n,
    EnvironmentReadiness readiness,
  ) =>
      _descriptors(l10n, readiness).map((d) => d.label).toList();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final brand = AppColors.brandFor(brightness);
    final warning = AppColors.warningFor(brightness);
    final neutral = scheme.onSurfaceVariant;

    final chips = [
      for (final d in _descriptors(l10n, readiness))
        _EnvChip(
          icon: d.icon,
          label: d.label,
          color: switch (d.tone) {
            _ChipTone.brand => brand,
            _ChipTone.warning => warning,
            _ChipTone.neutral => neutral,
          },
        ),
    ];

    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(spacing: 5, runSpacing: 5, children: chips),
    );
  }

  static List<({IconData icon, String label, _ChipTone tone})> _descriptors(
    AppLocalizations l10n,
    EnvironmentReadiness readiness,
  ) =>
      [
        if (readiness.isPinned)
          (
            icon: Icons.push_pin_outlined,
            label: l10n.protectionEnvIpPinned,
            tone: _ChipTone.brand,
          ),
        if (readiness.nodeIpKind != NodeIpKind.unknown)
          (
            icon: Icons.dns_outlined,
            label: _ipKindLabel(l10n, readiness.nodeIpKind),
            tone: switch (readiness.nodeIpKind) {
              NodeIpKind.residential || NodeIpKind.isp => _ChipTone.brand,
              NodeIpKind.datacenter => _ChipTone.warning,
              NodeIpKind.unknown => _ChipTone.neutral,
            },
          ),
        if (readiness.expectedCountryCode != null &&
            readiness.timezoneMatches != null)
          (
            icon: Icons.schedule_rounded,
            label: readiness.timezoneMatches!
                ? l10n.protectionEnvTzMatch(readiness.formattedUtcOffset)
                : l10n.protectionEnvTzMismatch(
                    readiness.formattedUtcOffset,
                    readiness.expectedCountryCode!,
                  ),
            tone: readiness.timezoneMatches!
                ? _ChipTone.brand
                : _ChipTone.warning,
          ),
        if (readiness.expectedCountryCode != null &&
            readiness.languageMatches != null)
          (
            icon: Icons.translate_rounded,
            label: readiness.languageMatches!
                ? l10n.protectionEnvLangMatch(readiness.deviceLanguageCode)
                : l10n.protectionEnvLangMismatch(
                    readiness.deviceLanguageCode,
                    readiness.expectedCountryCode!,
                  ),
            tone: readiness.languageMatches!
                ? _ChipTone.brand
                : _ChipTone.warning,
          ),
      ];

  static String _ipKindLabel(AppLocalizations l10n, NodeIpKind kind) =>
      switch (kind) {
        NodeIpKind.residential => l10n.protectionEnvIpResidential,
        NodeIpKind.isp => l10n.protectionEnvIpIsp,
        NodeIpKind.datacenter => l10n.protectionEnvIpDatacenter,
        NodeIpKind.unknown => l10n.protectionEnvIpUnknown,
      };
}

enum _ChipTone { brand, warning, neutral }

class _EnvChip extends StatelessWidget {
  const _EnvChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
