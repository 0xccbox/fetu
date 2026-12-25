import 'package:material_ui/material_ui.dart';

import '../../../../core/di/sl.dart';
import '../../../../core/platform/desktop_shell_channel.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/desktop_autostart_controller.dart';
import 'settings_card.dart';
import 'settings_row.dart';

/// Настройки поведения настольного приложения: автозапуск при входе в систему.
class DesktopIntegrationRows extends StatefulWidget {
  /// Создаёт строки; [controller] переопределяется только в тестах.
  const DesktopIntegrationRows({
    super.key,
    @visibleForTesting this.controller,
  });

  /// Опциональный контроллер для виджет-тестов.
  final DesktopAutostartController? controller;

  @override
  State<DesktopIntegrationRows> createState() => _DesktopIntegrationRowsState();
}

class _DesktopIntegrationRowsState extends State<DesktopIntegrationRows>
    with WidgetsBindingObserver {
  late final DesktopAutostartController _controller;
  late final bool _ownsController;
  DesktopShellChannel? _ownedShell;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      final shell = sl.isRegistered<DesktopShellChannel>()
          ? sl<DesktopShellChannel>()
          : (_ownedShell = DesktopShellChannel());
      _controller = DesktopAutostartController(shell: shell);
    }
    _controller.refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.refresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) _controller.dispose();
    _ownedShell?.dispose();
    super.dispose();
  }

  Future<void> _toggle(bool value) async {
    if (_controller.isBusy) return;
    final ok = await _controller.setEnabled(value);
    if (!ok && mounted) {
      final l10n = AppLocalizations.of(context)!;
      AppNoticeHost.show(
        context,
        AppNoticeData(
          message: l10n.settingsDesktopAutostartFailed,
          tone: AppNoticeTone.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final enabled = _controller.isEnabled;
        final busy = _controller.isBusy;
        return SettingsRow(
          leading: SettingsIconBadge(
            icon: Icons.rocket_launch_outlined,
            active: enabled,
          ),
          title: l10n.settingsDesktopAutostartTitle,
          subtitle: l10n.settingsDesktopAutostartSubtitle,
          toggled: enabled,
          enabled: !busy,
          trailing: ExcludeFocus(
            child: ExcludeSemantics(
              child: AppSwitch(
                value: enabled,
                enabled: !busy,
                onChanged: null,
              ),
            ),
          ),
          onTap: busy ? null : () => _toggle(!enabled),
        );
      },
    );
  }
}
