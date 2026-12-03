/// Нижняя шторка управления сетевыми профилями и умным роумингом.
library;

import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../settings/controllers/settings_controller.dart';
import '../../settings/models/ui_experience_mode.dart';
import '../controllers/network_roaming_controller.dart';
import '../models/network_kind.dart';
import '../models/network_profile.dart';
import '../models/network_snapshot.dart';

/// Открывает нижнюю шторку «Сети и роуминг».
Future<void> showNetworkRoamingSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const NetworkRoamingSheet(),
  );
}

/// Содержимое шторки управления сетями и роумингом.
class NetworkRoamingSheet extends StatelessWidget {
  /// Создаёт шторку.
  const NetworkRoamingSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final controller = context.watch<NetworkRoamingController>();
    final settings = context.watch<SettingsController>();
    final isAdvanced = settings.mode == UiExperienceMode.advanced;

    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                l10n.networkRoamingTitle,
                style: AppTypography.h3.copyWith(
                  color: textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _CurrentNetworkCard(
              snapshot: controller.currentSnapshot,
              isTrusted: controller.isCurrentNetworkTrusted,
              onToggleTrusted: () => controller.setTrusted(
                controller.currentSnapshot.fingerprint,
                !controller.isCurrentNetworkTrusted,
              ),
            ),
            const SizedBox(height: 12),
            _RoamingOptionsCard(
              isSmartEnabled: controller.isSmartRoamingEnabled,
              isStealthEnabled: controller.forceCellularStealth,
              onSmartChanged: controller.setSmartRoamingEnabled,
              onStealthChanged: controller.setForceCellularStealth,
            ),
            if (isAdvanced) ...[
              const SizedBox(height: 16),
              _AdvancedProfilesSection(
                profiles: controller.profiles,
                onClear: () async {
                  await controller.clearHistory();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l10n.networkRoamingHistoryCleared),
                      ),
                    );
                  }
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CurrentNetworkCard extends StatelessWidget {
  const _CurrentNetworkCard({
    required this.snapshot,
    required this.isTrusted,
    required this.onToggleTrusted,
  });

  final NetworkSnapshot snapshot;
  final bool isTrusted;
  final VoidCallback onToggleTrusted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final icon = snapshot.kind.isWifi
        ? Icons.wifi_rounded
        : (snapshot.kind.isCellular
            ? Icons.signal_cellular_alt_rounded
            : Icons.router_rounded);

    final accent =
        snapshot.kind.isCellular ? AppColors.accentWarm : AppColors.accentCool;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: accent.withOpacity(0.14),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _networkLabel(l10n, snapshot),
                      style: AppTypography.labelLarge.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.networkRoamingMtuLabel(snapshot.suggestedMtu),
                      style:
                          AppTypography.caption.copyWith(color: textSecondary),
                    ),
                  ],
                ),
              ),
              if (snapshot.kind.isWifi)
                TextButton.icon(
                  onPressed: onToggleTrusted,
                  icon: Icon(
                    isTrusted
                        ? Icons.check_circle_rounded
                        : Icons.add_circle_outline_rounded,
                    size: 16,
                    color: isTrusted ? AppColors.statusConnected : accent,
                  ),
                  label: Text(
                    isTrusted
                        ? l10n.networkRoamingIsTrusted
                        : l10n.networkRoamingMakeTrusted,
                    style: TextStyle(
                      color: isTrusted ? AppColors.statusConnected : accent,
                    ),
                  ),
                ),
            ],
          ),
          if (snapshot.isCaptivePortal) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.statusWarning.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.statusWarning.withOpacity(0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: AppColors.statusWarning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.networkRoamingCaptiveDetected,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.statusWarning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoamingOptionsCard extends StatelessWidget {
  const _RoamingOptionsCard({
    required this.isSmartEnabled,
    required this.isStealthEnabled,
    required this.onSmartChanged,
    required this.onStealthChanged,
  });

  final bool isSmartEnabled;
  final bool isStealthEnabled;
  final ValueChanged<bool> onSmartChanged;
  final ValueChanged<bool> onStealthChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          SwitchListTile(
            value: isSmartEnabled,
            onChanged: onSmartChanged,
            secondary: const Icon(
              Icons.wifi_protected_setup_rounded,
              color: AppColors.accentWarm,
            ),
            title: Text(
              l10n.networkRoamingSmartTitle,
              style: AppTypography.labelLarge.copyWith(color: textPrimary),
            ),
            subtitle: Text(
              l10n.networkRoamingSmartDesc,
              style: AppTypography.caption.copyWith(color: textSecondary),
            ),
          ),
          Divider(height: 1, indent: 56, color: border),
          SwitchListTile(
            value: isStealthEnabled,
            onChanged: onStealthChanged,
            secondary: const Icon(
              Icons.security_rounded,
              color: AppColors.accentCool,
            ),
            title: Text(
              l10n.networkRoamingCellularStealthTitle,
              style: AppTypography.labelLarge.copyWith(color: textPrimary),
            ),
            subtitle: Text(
              l10n.networkRoamingCellularStealthDesc,
              style: AppTypography.caption.copyWith(color: textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdvancedProfilesSection extends StatelessWidget {
  const _AdvancedProfilesSection({
    required this.profiles,
    required this.onClear,
  });

  final List<NetworkProfile> profiles;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.networkRoamingHistoryTitle.toUpperCase(),
              style: AppTypography.caption.copyWith(
                color: textSecondary,
                letterSpacing: 0.8,
              ),
            ),
            if (profiles.isNotEmpty)
              TextButton(
                onPressed: onClear,
                child: Text(
                  l10n.networkRoamingClearHistory,
                  style: const TextStyle(
                    color: AppColors.statusError,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        if (profiles.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              l10n.networkRoamingHistoryEmpty,
              style: AppTypography.bodySmall.copyWith(color: textSecondary),
            ),
          )
        else
          for (final p in profiles)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Icon(
                    p.kind.isWifi ? Icons.wifi : Icons.signal_cellular_alt,
                    size: 18,
                    color: textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _networkKindLabel(l10n, p.kind),
                          style: AppTypography.labelLarge
                              .copyWith(color: textPrimary),
                        ),
                        Text(
                          l10n.networkRoamingHistoryBest(
                            p.preferredProtocol?.displayName ?? '—',
                            p.stats.length,
                          ),
                          style: AppTypography.caption
                              .copyWith(color: textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// Подпись текущей сети: тип локализуется, SSID подставляется как данные.
String _networkLabel(AppLocalizations l10n, NetworkSnapshot snapshot) {
  if (snapshot.kind == NetworkKind.wifi) {
    final ssid = snapshot.ssid?.trim();
    if (ssid != null && ssid.isNotEmpty) {
      return l10n.networkKindWifiNamed(ssid);
    }
  }
  return _networkKindLabel(l10n, snapshot.kind);
}

/// Подпись сети только по типу (для истории, где SSID обезличен).
String _networkKindLabel(AppLocalizations l10n, NetworkKind kind) =>
    switch (kind) {
      NetworkKind.wifi => l10n.networkKindWifi,
      NetworkKind.cellular => l10n.networkKindCellular,
      NetworkKind.ethernet => l10n.networkKindEthernet,
      NetworkKind.other => l10n.networkKindOther,
      NetworkKind.none => l10n.networkKindNone,
    };
