import 'package:fetu/design_system/components/app_notice.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/sl.dart';
import '../../../../core/platform/android_shell_channel.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/shell_access_controller.dart';
import 'settings_card.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';

/// Строки настроек Android для секции «Уведомления и быстрый доступ».
///
/// «Уведомления» всегда кликабельны: если разрешение можно запросить в один
/// тап — показывает системный диалог, иначе открывает сразу настройки канала
/// шторки VPN. «Плитка в шторке» добавляет переключатель в быстрые настройки
/// и отображает текущий статус. Состояние перечитывается при возврате в приложение.
class ShellAccessRows extends StatefulWidget {
  /// Создаёт строки; [divider] разделяет их между собой.
  const ShellAccessRows({
    super.key,
    required this.divider,
    @visibleForTesting this.controller,
  });

  /// Разделитель между строками карточки.
  final Widget divider;

  /// Переопределение контроллера (только для тестов).
  final ShellAccessController? controller;

  @override
  State<ShellAccessRows> createState() => _ShellAccessRowsState();
}

class _ShellAccessRowsState extends State<ShellAccessRows>
    with WidgetsBindingObserver {
  late final ShellAccessController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        ShellAccessController(shell: sl<AndroidShellChannel>());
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
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Future<void> _addTile(AppLocalizations l10n) async {
    final result = await _controller.addQuickTile();
    if (!mounted) return;
    final message = switch (result) {
      QuickTileResult.added => l10n.settingsQuickTileAdded,
      QuickTileResult.already => l10n.settingsQuickTileAlreadyAdded,
      QuickTileResult.unsupported => l10n.settingsQuickTileManualHint,
      QuickTileResult.denied => null,
    };
    if (message == null) return;
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: message,
        tone: result == QuickTileResult.added
            ? AppNoticeTone.success
            : AppNoticeTone.info,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final enabled = _controller.notificationsEnabled;
        final tileAdded = _controller.quickTileAdded;
        return Column(
          children: [
            SettingsRow(
              leading: const SettingsIconBadge(
                icon: Icons.notifications_active_outlined,
              ),
              title: l10n.settingsNotificationsTitle,
              subtitle: l10n.settingsNotificationsSubtitle,
              trailing: ExcludeFocus(
                child: ExcludeSemantics(
                  child: SettingsValuePill(
                    label: enabled
                        ? l10n.settingsNotificationsOn
                        : l10n.settingsNotificationsEnable,
                    icon: Icons.chevron_right_rounded,
                    active: enabled,
                  ),
                ),
              ),
              onTap: _controller.openOrRequestNotifications,
            ),
            widget.divider,
            SettingsRow(
              leading: const SettingsIconBadge(
                icon: Icons.widgets_outlined,
              ),
              title: l10n.settingsQuickTileTitle,
              subtitle: l10n.settingsQuickTileSubtitle,
              trailing: ExcludeFocus(
                child: ExcludeSemantics(
                  child: SettingsValuePill(
                    label: tileAdded
                        ? l10n.settingsQuickTileDone
                        : l10n.settingsQuickTileAdd,
                    icon: tileAdded ? Icons.check_rounded : Icons.add_rounded,
                    active: tileAdded,
                  ),
                ),
              ),
              onTap: () => _addTile(l10n),
            ),
          ],
        );
      },
    );
  }
}
