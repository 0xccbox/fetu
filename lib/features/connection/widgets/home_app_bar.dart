import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../../settings/screens/settings_screen.dart';

/// Верхняя панель главного экрана: заголовок, добавить подписку и настройки.
class HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Создаёт панель с опциональным названием провайдера.
  const HomeAppBar({super.key, this.title, this.onAddSubscription});

  /// Название приложения, указанное провайдером.
  final String? title;

  /// Быстрое добавление подписки из буфера обмена или по ссылке.
  final VoidCallback? onAddSubscription;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final providerTitle = title?.trim();

    void openSettings() => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
        );

    return AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      scrolledUnderElevation: 0,
      title: Text(
        providerTitle != null && providerTitle.isNotEmpty
            ? providerTitle
            : l10n.homeAppName,
        style: AppTypography.h3.copyWith(fontWeight: FontWeight.w700),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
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
    );
  }
}
