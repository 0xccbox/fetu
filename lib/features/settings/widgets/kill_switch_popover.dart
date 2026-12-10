import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/di/modules/strict_isolation_coordinator.dart';
import '../../../../core/di/modules/system_lockdown_controller.dart';
import '../../../../core/platform/vpn_lockdown_state.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/settings_controller.dart';
import '../models/ui_experience_mode.dart';

/// Открывает мини-окно настройки Kill Switch рядом с [anchor].
///
/// Переключатель меняется на месте, а ниже — честный статус системной
/// блокировки Android: переживает ли защита убийство процесса приложения.
Future<void> showKillSwitchPopover(BuildContext anchor) {
  final l10n = AppLocalizations.of(anchor)!;
  SystemLockdownController? lockdown;
  try {
    lockdown = anchor.read<SystemLockdownController>();
  } catch (_) {}
  // Статус системной блокировки меняется только в настройках Android —
  // перечитываем его при каждом открытии окна.
  unawaited(lockdown?.refresh());

  var tiles = 1; // тумблер блокировки
  if (lockdown != null) {
    tiles += 1; // системная блокировка Android
    if (lockdown.breaksAppBypass) tiles += 1;
  }
  tiles += 1; // удержание строгой изоляцией / поддержка Kill Switch
  final estimatedHeight = PopoverMetrics.estimateHeight(
    tiles,
    extraHintLines: 11, // пояснения тумблера и системной строки
  );

  return showAnchoredPopover<void>(
    anchor,
    title: l10n.settingsKillSwitchTitle,
    estimatedHeight: estimatedHeight,
    builder: (_) => const _KillSwitchOptions(),
  );
}

/// Переключатель защиты от утечек; окно остаётся открытым для наглядности.
class _KillSwitchOptions extends StatelessWidget {
  const _KillSwitchOptions();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsController>();
    StrictIsolationCoordinator? strict;
    try {
      strict = context.watch<StrictIsolationCoordinator>();
    } catch (_) {}
    SystemLockdownController? lockdown;
    try {
      lockdown = context.watch<SystemLockdownController>();
    } catch (_) {}
    final ksSupported = strict?.isKillSwitchSupported ?? true;
    final String hint;
    if (settings.killSwitchChangeInProgress) {
      hint = l10n.settingsKillSwitchChangePending;
    } else if (settings.killSwitchChangeFailed) {
      hint = l10n.settingsKillSwitchChangeFailed;
    } else {
      hint = settings.mode == UiExperienceMode.advanced
          ? l10n.settingsKillSwitchToggleHintAdvanced
          : l10n.settingsKillSwitchToggleHintSimple;
    }
    final system = lockdown?.state;

    var cascade = 0;
    final tiles = <Widget>[
      PopoverTile.toggle(
        icon: Icons.gpp_good_outlined,
        title: l10n.settingsKillSwitchToggleTitle,
        hint: hint,
        value: settings.killSwitchEnabled,
        autofocus: true,
        cascadeIndex: cascade++,
        onChanged:
            settings.killSwitchChangeInProgress ? null : settings.setKillSwitch,
      ),
    ];
    if (settings.strictIsolationEnabled) {
      tiles.add(
        PopoverTile.info(
          icon: Icons.verified_user_outlined,
          title: l10n.settingsKillSwitchForcedTitle,
          value: l10n.settingsKillSwitchForcedValue,
          highlighted: true,
          cascadeIndex: cascade++,
        ),
      );
    }
    final lockdownController = lockdown;
    if (lockdownController != null && system != null) {
      tiles.add(_systemTile(l10n, lockdownController, system, cascade++));
    }
    if (lockdownController != null && lockdownController.breaksAppBypass) {
      tiles.add(
        PopoverTile.info(
          icon: Icons.warning_amber_outlined,
          title: l10n.settingsKillSwitchSystemAppBypassTitle,
          value: l10n.settingsKillSwitchSystemAppBypassValue,
          cascadeIndex: cascade++,
        ),
      );
    }
    if (!ksSupported) {
      tiles.add(
        PopoverTile.info(
          icon: Icons.gpp_maybe_outlined,
          title: l10n.strictIsolationNoKillSwitchTitle,
          value: l10n.strictIsolationNoKillSwitchValue,
          highlighted: false,
          cascadeIndex: cascade++,
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: tiles,
    );
  }

  /// Строка системной блокировки: статус + переход в настройки Android.
  Widget _systemTile(
    AppLocalizations l10n,
    SystemLockdownController lockdown,
    VpnLockdownState system,
    int cascade,
  ) =>
      PopoverTile.action(
        icon: system.lockdown
            ? Icons.admin_panel_settings_outlined
            : Icons.phone_android_outlined,
        title: l10n.settingsKillSwitchSystemTitle,
        hint: system.lockdown
            ? l10n.settingsKillSwitchSystemHintLocked
            : system.alwaysOn
                ? l10n.settingsKillSwitchSystemHintAlwaysOn
                : l10n.settingsKillSwitchSystemHintOff,
        onTap: () {
          unawaited(lockdown.openSettings());
        },
        cascadeIndex: cascade,
      );
}
