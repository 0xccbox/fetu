import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../settings/screens/settings_screen.dart';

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
