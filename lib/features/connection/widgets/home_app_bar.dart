import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../settings/screens/settings_screen.dart';
import '../../settings/widgets/strict_isolation_popover.dart';

/// Верхняя панель главного экрана: без заголовка, только действия.
///
/// Название сервиса показывается один раз — над списком серверов, оттуда,
/// откуда оно приходит (из подписки провайдера).
class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Создаёт панель действий без заголовка.
  const HomeAppBar({super.key, this.onAddSubscription});

  /// Быстрое добавление подписки из буфера обмена или по ссылке.
  final VoidCallback? onAddSubscription;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    var strictActive = false;
    var hasMismatch = false;
    try {
      strictActive = context.select<StrictIsolationCoordinator, bool>(
        (c) => c.isEnabled,
      );
      hasMismatch = context.select<StrictIsolationCoordinator, bool>(
        (c) => c.ipMismatch != null,
      );
    } catch (_) {}

    final Color? shieldColor;
    if (hasMismatch) {
      shieldColor = AppColors.errorFor(brightness);
    } else if (strictActive) {
      shieldColor = AppColors.brandFor(brightness);
    } else {
      shieldColor = null;
    }

    void openSettings() => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
        );

    return AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      scrolledUnderElevation: 0,
      actions: [
        FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onAddSubscription != null)
                IconButton(
                  icon: const Icon(Icons.add_rounded),
                  tooltip: l10n.subAddButton,
                  onPressed: onAddSubscription,
                ),
              Builder(
                builder: (btnContext) => IconButton(
                  icon: Icon(
                    strictActive || hasMismatch
                        ? Icons.verified_user_rounded
                        : Icons.verified_user_outlined,
                    color: shieldColor,
                  ),
                  tooltip: l10n.strictIsolationTooltip,
                  onPressed: () => showStrictIsolationPopover(btnContext),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: l10n.homeTooltipSettings,
                onPressed: openSettings,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
