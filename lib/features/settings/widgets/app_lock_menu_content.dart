import 'dart:async';

import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/widgets/app_lock_action_button.dart';
import 'package:fetu/features/settings/widgets/dns_filter_chip.dart';
import 'package:fetu/features/settings/widgets/settings_card.dart';
import 'package:fetu/features/settings/widgets/settings_row.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Содержимое меню настройки защиты входа (выбор режима и опции).
class AppLockMenuContent extends StatelessWidget {
  /// Создаёт меню для [controller].
  const AppLockMenuContent({
    super.key,
    required this.controller,
    required this.busy,
    required this.feedback,
    required this.onEnableDeviceAuth,
    required this.onDisableDeviceAuth,
    required this.onSwitchToPinFromDevice,
    required this.onSetPin,
    required this.onChangePin,
    required this.onDisablePin,
    required this.onToggleBiometricWithPin,
  });

  /// Контроллер блокировки.
  final AppLockController controller;

  /// Выполняется ли сейчас операция или системный запрос.
  final bool busy;

  /// Текст ошибки/статуса операции (если есть).
  final String? feedback;

  /// Включить режим «Отпечаток / блокировка телефона».
  final VoidCallback onEnableDeviceAuth;

  /// Выключить режим «Отпечаток / блокировка телефона».
  final VoidCallback onDisableDeviceAuth;

  /// Перейти из `deviceAuth` в режим собственного PIN.
  final VoidCallback onSwitchToPinFromDevice;

  /// Задать свой PIN впервые.
  final VoidCallback onSetPin;

  /// Изменить текущий PIN.
  final VoidCallback onChangePin;

  /// Выключить защиту по PIN.
  final VoidCallback onDisablePin;

  /// Переключить отпечаток поверх собственного PIN.
  final ValueChanged<bool> onToggleBiometricWithPin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = controller.settings;
    final palette = context.palette;
    final isAndroid = PlatformCapabilities.current().supportsSensitiveContent;
    final brightness = Theme.of(context).brightness;
    final errorColor = AppColors.errorFor(brightness);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.appLockSheetIntroModes,
          style: AppTypography.bodySmall.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 14),
        if (feedback != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              feedback!,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium.copyWith(color: errorColor),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (!settings.enabled) ...[
          if (controller.canUseDeviceAuth) ...[
            _ModeOptionCard(
              icon: Icons.fingerprint_rounded,
              title: l10n.appLockModeDeviceTitle,
              subtitle: l10n.appLockModeDeviceSubtitle,
              highlighted: true,
              enabled: !busy,
              onTap: onEnableDeviceAuth,
            ),
            const SizedBox(height: 10),
          ],
          _ModeOptionCard(
            icon: Icons.pin_outlined,
            title: l10n.appLockModePinTitle,
            subtitle: l10n.appLockModePinSubtitle,
            highlighted: !controller.canUseDeviceAuth,
            enabled: !busy,
            onTap: onSetPin,
          ),
        ] else if (controller.isDeviceAuthActive) ...[
          _ActiveDeviceBanner(l10n: l10n),
          const SizedBox(height: 12),
          AppLockActionButton(
            loading: busy,
            icon: Icons.pin_outlined,
            label: l10n.appLockSwitchToPin,
            onPressed: busy ? null : onSwitchToPinFromDevice,
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: busy ? null : onDisableDeviceAuth,
            child: Text(l10n.appLockDeviceAuthDisable),
          ),
          const SizedBox(height: 8),
          _buildReturnDelayAndLockNow(context, l10n),
        ] else ...[
          AppLockActionButton(
            loading: busy,
            label: l10n.appLockChangePin,
            onPressed: busy ? null : onChangePin,
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: busy ? null : onDisablePin,
            child: Text(l10n.appLockDisablePin),
          ),
          if (controller.canUseStrongBiometric ||
              settings.biometricWithPin) ...[
            const SizedBox(height: 6),
            SettingsRow(
              leading: const SettingsIconBadge(
                icon: Icons.fingerprint_rounded,
              ),
              title: l10n.appLockBiometricToggleTitle,
              subtitle: l10n.appLockBiometricToggleSubtitle,
              enabled: !busy,
              toggled: settings.biometricWithPin,
              trailing: ExcludeFocus(
                child: ExcludeSemantics(
                  child: AppSwitch(
                    value: settings.biometricWithPin,
                    onChanged: busy ? null : onToggleBiometricWithPin,
                  ),
                ),
              ),
              onTap: busy
                  ? null
                  : () => onToggleBiometricWithPin(!settings.biometricWithPin),
            ),
          ],
          const SizedBox(height: 8),
          _buildReturnDelayAndLockNow(context, l10n),
        ],
        if (isAndroid) ...[
          const SizedBox(height: 8),
          SettingsRow(
            leading: const SettingsIconBadge(
              icon: Icons.visibility_off_outlined,
            ),
            title: l10n.appLockHideRecentsTitle,
            subtitle: l10n.appLockHideRecentsSubtitle,
            toggled: settings.hideInRecents,
            trailing: ExcludeFocus(
              child: ExcludeSemantics(
                child: AppSwitch(
                  value: settings.hideInRecents,
                  onChanged: (value) =>
                      unawaited(controller.setHideInRecents(value)),
                ),
              ),
            ),
            onTap: () => unawaited(
              controller.setHideInRecents(!settings.hideInRecents),
            ),
          ),
        ],
        if (controller.isPinActive) ...[
          const SizedBox(height: 12),
          Text(
            l10n.appLockForgotSettingsHint,
            style: AppTypography.caption.copyWith(color: palette.textSecondary),
          ),
        ],
      ],
    );
  }

  Widget _buildReturnDelayAndLockNow(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final settings = controller.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.appLockReturnDelayTitle,
          style: AppTypography.labelMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in AppLockReturnDelay.values)
              DnsFilterChip(
                label: _returnDelayLabel(l10n, value),
                selected: settings.returnDelay == value,
                onTap: () => unawaited(controller.setReturnDelay(value)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SettingsRow(
          leading: const SettingsIconBadge(icon: Icons.lock_clock_outlined),
          title: l10n.appLockLockNow,
          onTap: () {
            Navigator.of(context).maybePop();
            controller.lockNow();
          },
        ),
      ],
    );
  }

  String _returnDelayLabel(AppLocalizations l10n, AppLockReturnDelay value) =>
      switch (value) {
        AppLockReturnDelay.immediate => l10n.appLockReturnImmediate,
        AppLockReturnDelay.oneMinute => l10n.appLockReturn1m,
        AppLockReturnDelay.fiveMinutes => l10n.appLockReturn5m,
        AppLockReturnDelay.fifteenMinutes => l10n.appLockReturn15m,
      };
}

class _ModeOptionCard extends StatelessWidget {
  const _ModeOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.highlighted,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool highlighted;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final brand = AppColors.brandFor(brightness);
    final palette = context.palette;
    final radius = BorderRadius.circular(16);
    final bg = highlighted
        ? (isDark
            ? AppColors.brandContainerDark
            : AppColors.brandContainerLight)
        : palette.surfaceVariant.withValues(alpha: isDark ? 0.45 : 0.65);
    final borderColor =
        highlighted ? brand.withValues(alpha: 0.45) : palette.border;

    return FocusHighlightBox(
      borderRadius: radius,
      child: Material(
        color: bg,
        borderRadius: radius,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 24,
                  color: highlighted ? brand : palette.textPrimary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.labelLarge.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTypography.bodySmall.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: highlighted ? brand : palette.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveDeviceBanner extends StatelessWidget {
  const _ActiveDeviceBanner({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final brand = AppColors.brandFor(brightness);
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.brandContainerDark
            : AppColors.brandContainerLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: brand.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(Icons.fingerprint_rounded, size: 24, color: brand),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.appLockDeviceAuthActiveTitle,
                  style: AppTypography.labelMedium.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.appLockDeviceAuthActiveBody,
                  style: AppTypography.bodySmall.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
