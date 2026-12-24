import 'package:material_ui/material_ui.dart';

import '../../../../core/di/sl.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/services/background_protection_service.dart';
import '../controllers/background_protection_controller.dart';
import 'settings_card.dart';
import 'settings_row.dart';
import 'settings_value_pill.dart';

/// Строки настроек Android для секции «Фоновая работа».
///
/// «Энергосбережение» показывает живой статус: если защита не включена, тап
/// сразу открывает системный диалог в одно нажатие; если включена — показывает
/// компактное мини-окно со статусом и кнопкой настроек батареи.
/// «Автозапуск» отображается только на устройствах с вендорским экраном.
class BackgroundProtectionRows extends StatefulWidget {
  /// Создаёт строки; [divider] разделяет пункты внутри карточки.
  const BackgroundProtectionRows({
    super.key,
    required this.divider,
    @visibleForTesting this.controller,
  });

  /// Разделитель между строками карточки.
  final Widget divider;

  /// Переопределение контроллера (только для тестов).
  final BackgroundProtectionController? controller;

  @override
  State<BackgroundProtectionRows> createState() =>
      _BackgroundProtectionRowsState();
}

class _BackgroundProtectionRowsState extends State<BackgroundProtectionRows>
    with WidgetsBindingObserver {
  late final BackgroundProtectionController _controller;
  late final bool _ownsController;
  final GlobalKey _batteryPillKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        BackgroundProtectionController(
          service: sl<BackgroundProtectionService>(),
        );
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

  void _onBatteryTap() {
    if (!_controller.isBatteryIgnored) {
      _controller.enableBatteryProtection();
      return;
    }
    final anchor = _batteryPillKey.currentContext;
    if (anchor == null) return;
    final l10n = AppLocalizations.of(anchor)!;
    showAnchoredPopover<void>(
      anchor,
      title: l10n.settingsBatteryProtectionTitle,
      estimatedHeight: PopoverMetrics.estimateHeight(2),
      builder: (popoverContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PopoverTile.info(
            icon: Icons.verified_user_outlined,
            title: l10n.settingsBatteryProtectionActiveInfo,
            value: l10n.settingsBatteryProtectionActiveValue,
            highlighted: true,
            cascadeIndex: 0,
          ),
          PopoverTile.action(
            icon: Icons.tune_rounded,
            title: l10n.settingsBatteryProtectionOpenSystem,
            autofocus: true,
            cascadeIndex: 1,
            onTap: () {
              Navigator.pop(popoverContext);
              _controller.openBatterySettings();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final batteryIgnored = _controller.isBatteryIgnored;
        final hasAutostart = _controller.hasVendorAutostart;
        return Column(
          children: [
            SettingsRow(
              leading: const SettingsIconBadge(
                icon: Icons.battery_saver_rounded,
              ),
              title: l10n.settingsBatteryProtectionTitle,
              subtitle: batteryIgnored
                  ? l10n.settingsBatteryProtectionOnSubtitle
                  : l10n.settingsBatteryProtectionOffSubtitle,
              trailing: ExcludeFocus(
                child: ExcludeSemantics(
                  child: SettingsValuePill(
                    key: _batteryPillKey,
                    label: batteryIgnored
                        ? l10n.settingsBatteryProtectionOn
                        : l10n.settingsBatteryProtectionEnable,
                    icon: batteryIgnored
                        ? Icons.expand_more_rounded
                        : Icons.chevron_right_rounded,
                    active: batteryIgnored,
                  ),
                ),
              ),
              onTap: _onBatteryTap,
            ),
            if (hasAutostart) ...[
              widget.divider,
              SettingsRow(
                leading: const SettingsIconBadge(
                  icon: Icons.rocket_launch_outlined,
                ),
                title: l10n.settingsAutostartTitle,
                subtitle: l10n.settingsAutostartSubtitle,
                trailing: ExcludeFocus(
                  child: ExcludeSemantics(
                    child: SettingsValuePill(
                      label: l10n.settingsAutostartConfigure,
                      icon: Icons.chevron_right_rounded,
                    ),
                  ),
                ),
                onTap: _controller.openAutostart,
              ),
            ],
          ],
        );
      },
    );
  }
}
