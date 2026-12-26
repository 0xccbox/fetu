import 'package:fetu/core/di/modules/strict_isolation_coordinator.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../settings/screens/settings_screen.dart';
import '../../settings/widgets/protection_popover.dart';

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
    var killSwitchActive = false;
    var killSwitchHold = false;
    try {
      strictActive = context.select<StrictIsolationCoordinator, bool>(
        (c) => c.isEnabled,
      );
      hasMismatch = context.select<StrictIsolationCoordinator, bool>(
        (c) => c.ipMismatch != null,
      );
      killSwitchActive = context.select<StrictIsolationCoordinator, bool>(
        (c) => c.effectiveKillSwitchEnabled,
      );
      killSwitchHold = context.select<StrictIsolationCoordinator, bool>(
        (c) => c.isKillSwitchHold,
      );
    } catch (_) {}

    final Color? shieldColor;
    final IconData shieldIcon;
    if (hasMismatch || killSwitchHold) {
      shieldColor = AppColors.warningFor(brightness);
      shieldIcon = Icons.pause_circle_outline_rounded;
    } else if (strictActive) {
      shieldColor = AppColors.brandFor(brightness);
      shieldIcon = Icons.verified_user_rounded;
    } else if (killSwitchActive) {
      shieldColor = AppColors.brandFor(brightness);
      shieldIcon = Icons.shield_rounded;
    } else {
      shieldColor = null;
      shieldIcon = Icons.shield_outlined;
    }

    void openSettings() => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
        );

    const iconButtonStyle = ButtonStyle(
      side: WidgetStatePropertyAll(BorderSide.none),
    );
    return AppBar(
      automaticallyImplyLeading: false,
      centerTitle: false,
      titleSpacing: 16,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      scrolledUnderElevation: 0,
      title: const AppNoticeHeaderSlot(),
      actions: [
        FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onAddSubscription != null)
                FocusHighlightBox(
                  borderRadius: BorderRadius.circular(24),
                  child: IconButton(
                    style: iconButtonStyle,
                    icon: const Icon(Icons.add_rounded),
                    tooltip: l10n.subAddButton,
                    onPressed: onAddSubscription,
                  ),
                ),
              Builder(
                builder: (btnContext) => FocusHighlightBox(
                  borderRadius: BorderRadius.circular(24),
                  child: IconButton(
                    style: iconButtonStyle,
                    icon: Icon(shieldIcon, color: shieldColor),
                    tooltip: l10n.strictIsolationTooltip,
                    onPressed: () => showProtectionPopover(btnContext),
                  ),
                ),
              ),
              FocusHighlightBox(
                borderRadius: BorderRadius.circular(24),
                child: IconButton(
                  style: iconButtonStyle,
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: l10n.homeTooltipSettings,
                  onPressed: openSettings,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
