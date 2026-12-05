import 'package:flutter/material.dart';

import '../../../../core/di/sl.dart';
import '../../../../core/platform/android_shell_channel.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/shell_access_controller.dart';
import 'settings_card.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';

/// Строки настроек Android: «Уведомления» и «Плитка в шторке».
///
/// «Уведомления» показывает, включена ли шторка VPN, а при отказе даёт
/// кнопку открытия системных настроек. «Плитка» предлагает добавить
/// переключатель VPN в быстрые настройки. Состояние перечитывается при
/// возврате из системных настроек.
class ShellAccessRows extends StatefulWidget {
  /// Создаёт строки; [divider] разделяет их между собой и с соседями.
  const ShellAccessRows({super.key, required this.divider});

  /// Разделитель между строками карточки.
  final Widget divider;

  @override
  State<ShellAccessRows> createState() => _ShellAccessRowsState();
}

class _ShellAccessRowsState extends State<ShellAccessRows>
    with WidgetsBindingObserver {
  late final ShellAccessController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ShellAccessController(shell: sl<AndroidShellChannel>());
    WidgetsBinding.instance.addObserver(this);
    _controller.refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _controller.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addTile(AppLocalizations l10n) async {
    final result = await _controller.addQuickTile();
    if (!mounted) return;
    final message = switch (result) {
      QuickTileResult.added ||
      QuickTileResult.already =>
        l10n.settingsQuickTileAdded,
      QuickTileResult.unsupported => l10n.settingsQuickTileManualHint,
      QuickTileResult.denied => null,
    };
    if (message == null) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final enabled = _controller.notificationsEnabled;
        return Column(
          children: [
            widget.divider,
            SettingsRow(
              leading: const SettingsIconBadge(
                icon: Icons.notifications_active_outlined,
              ),
              title: l10n.settingsNotificationsTitle,
              subtitle: l10n.settingsNotificationsSubtitle,
              trailing: SettingsValuePill(
                label: enabled
                    ? l10n.settingsNotificationsOn
                    : l10n.settingsNotificationsEnable,
                icon: enabled ? null : Icons.chevron_right_rounded,
                active: enabled,
                onTap: enabled ? null : _controller.openNotificationSettings,
              ),
              onTap: enabled ? null : _controller.openNotificationSettings,
            ),
            widget.divider,
            SettingsRow(
              leading: const SettingsIconBadge(icon: Icons.widgets_outlined),
              title: l10n.settingsQuickTileTitle,
              subtitle: l10n.settingsQuickTileSubtitle,
              trailing: SettingsValuePill(
                label: l10n.settingsQuickTileAdd,
                icon: Icons.add_rounded,
                onTap: () => _addTile(l10n),
              ),
              onTap: () => _addTile(l10n),
            ),
          ],
        );
      },
    );
  }
}
