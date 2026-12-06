import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../controllers/settings_controller.dart';
import '../models/subscription_keys.dart';
import 'settings_card.dart';

/// Секция управления ключами vpn://-подписки.
///
/// Ключи хранятся в secure-storage (правило 17); ввод — два
/// Base64-поля (проверка подписи и расшифровка).
class SubscriptionKeysSection extends StatefulWidget {
  /// Создаёт секцию.
  const SubscriptionKeysSection({super.key});

  @override
  State<SubscriptionKeysSection> createState() =>
      _SubscriptionKeysSectionState();
}

class _SubscriptionKeysSectionState extends State<SubscriptionKeysSection> {
  late final TextEditingController _verifyController;
  late final TextEditingController _decryptController;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _verifyController = TextEditingController();
    _decryptController = TextEditingController();
    // Ленивая загрузка: secure-storage читается только при открытии
    // настроек, чтобы не дёргать платформенный канал при старте приложения.
    _loadKeys();
  }

  Future<void> _loadKeys() async {
    final keys = await context.read<SettingsController>().loadKeys();
    if (!mounted) return;
    setState(() {
      _verifyController.text = keys.verifyKey ?? '';
      _decryptController.text = keys.decryptKey ?? '';
      _initialized = true;
    });
  }

  @override
  void dispose() {
    _verifyController.dispose();
    _decryptController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final controller = context.read<SettingsController>();
    final saved = await controller.saveKeys(
      SubscriptionKeys(
        verifyKey: _verifyController.text,
        decryptKey: _decryptController.text,
      ),
    );
    if (!mounted || !saved) return;
    _showMessage(AppLocalizations.of(context)!.settingsKeysSaved);
    await Navigator.of(context).maybePop();
  }

  Future<void> _clear() async {
    await context.read<SettingsController>().clearKeys();
    if (!mounted) return;
    setState(() {
      _verifyController.clear();
      _decryptController.clear();
    });
    _showMessage(AppLocalizations.of(context)!.settingsKeysCleared);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final controller = context.watch<SettingsController>();
    final scheme = theme.colorScheme;
    final errorColor = theme.brightness == Brightness.dark
        ? AppColors.statusError
        : AppColors.lightErrorText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsCard(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.settingsKeysHint,
                    style: AppTypography.caption.copyWith(
                      color: context.palette.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SettingsCard(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _verifyController,
                  enabled: _initialized,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l10n.settingsKeyVerifyLabel,
                    hintText: l10n.settingsKeyVerifyHint,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: context.palette.border),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _decryptController,
                  enabled: _initialized,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l10n.settingsKeyDecryptLabel,
                    hintText: l10n.settingsKeyDecryptHint,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: context.palette.border),
                    ),
                  ),
                ),
                if (controller.errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    controller.errorMessage!,
                    style: AppTypography.caption.copyWith(color: errorColor),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: _initialized ? _clear : null,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: Text(l10n.settingsKeysClear),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: _initialized ? _save : null,
                          icon: const Icon(Icons.key_rounded, size: 18),
                          label: Text(l10n.settingsKeysSave),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
