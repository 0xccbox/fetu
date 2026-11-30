import 'package:flutter/material.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import 'subscription_keys_section.dart';

/// Открывает нижнюю шторку управления криптографическими ключами подписки.
Future<void> showSubscriptionKeysSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const SubscriptionKeysSheet(),
  );
}

/// Содержимое шторки настройки ключей подписки (Ed25519 + AES-256).
class SubscriptionKeysSheet extends StatelessWidget {
  /// Создаёт шторку.
  const SubscriptionKeysSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(
                l10n.settingsSectionSubscriptionKeys,
                style: AppTypography.h3.copyWith(
                  color: textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Divider(
              height: 1,
              indent: 20,
              endIndent: 20,
              color: theme.dividerColor.withOpacity(0.3),
            ),
            const SubscriptionKeysSection(),
          ],
        ),
      ),
    );
  }
}
