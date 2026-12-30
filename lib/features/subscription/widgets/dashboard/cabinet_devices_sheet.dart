import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/cabinet_constants.dart';
import '../../../../design_system/components/anchored_popover.dart';
import '../../../../design_system/components/app_notice.dart';
import '../../../../design_system/components/app_sheet.dart';
import '../../../../design_system/components/focus_highlight_box.dart';
import '../../../../design_system/components/popover_tile.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../controllers/cabinet_devices_controller.dart';
import '../../models/cabinet_api_config.dart';
import '../../models/cabinet_device.dart';
import '../../services/cabinet_api_client.dart';
import '../../services/device_key_issuer.dart';
import 'cabinet_settings_sheet.dart';

part 'cabinet_devices_sheet_parts.dart';

/// Открывает шторку управления устройствами через Cabinet API провайдера.
Future<void> showCabinetDevicesSheet(
  BuildContext context, {
  required CabinetApiClient client,
  required CabinetApiConfig config,
  String? subscriptionUrl,
}) {
  return showAppSheet<void>(
    context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.palette.surface,
    builder: (_) => _DevicesSheet(
      controller: CabinetDevicesController(client)..load(),
      config: config,
      subscriptionUrl: subscriptionUrl,
    ),
  );
}

class _DevicesSheet extends StatefulWidget {
  const _DevicesSheet({
    required this.controller,
    required this.config,
    this.subscriptionUrl,
  });

  final CabinetDevicesController controller;
  final CabinetApiConfig config;
  final String? subscriptionUrl;

  @override
  State<_DevicesSheet> createState() => _DevicesSheetState();
}

class _DevicesSheetState extends State<_DevicesSheet> {
  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  static String _error(AppLocalizations l10n, CabinetApiFailure failure) =>
      switch (failure) {
        CabinetApiFailure.unavailable => l10n.cabinetErrUnavailable,
        CabinetApiFailure.notAllowed => l10n.cabinetErrNotAllowed,
        CabinetApiFailure.notFound => l10n.cabinetErrNotFound,
        CabinetApiFailure.noFreeSlot => l10n.cabinetErrNoSlot,
        CabinetApiFailure.rateLimited => l10n.cabinetErrRateLimited,
        CabinetApiFailure.invalidResponse => l10n.cabinetErrInvalid,
        CabinetApiFailure.managedByAdmin => l10n.cabinetErrManaged,
        CabinetApiFailure.listNotAllowed => l10n.cabinetErrListNotAllowed,
      };

  Future<String?> _askName(String title, {String initial = ''}) =>
      showDialog<String>(
        context: context,
        builder: (_) => _NameDialog(title: title, initial: initial),
      );
  Future<void> _rename(CabinetDevice device) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await _askName(l10n.cabinetDeviceRename, initial: device.name);
    if (name == null || name.isEmpty || name == device.name) return;
    await widget.controller.rename(device.id, name);
  }

  Future<void> _openSettings(CabinetDevice device) async {
    final client = CabinetApiClient.create(
      config: widget.config,
      subscriptionUrl: widget.subscriptionUrl,
    );
    if (client == null) return;
    await showCabinetSettingsSheet(
      context,
      client: client,
      deviceId: device.id,
      config: widget.config,
    );
    if (!mounted) return;
    await widget.controller.load();
  }

  Future<void> _remove(CabinetDevice device) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.cabinetDeviceRemoveTitle),
        content: Text(l10n.cabinetDeviceRemoveBody(device.name)),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.cabinetDeviceRemove),
          ),
        ],
      ),
    );
    if (ok == true) await widget.controller.remove(device.id);
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context)!;
    final name = await _askName(l10n.cabinetDeviceAdd);
    if (name == null || name.isEmpty) return;
    final controller = widget.controller;
    await controller.issue(name, DeviceKeyIssuer.newIdempotencyKey());
    // Все места заняты: предлагаем выбрать устройство для замены и повторяем.
    if (controller.failure != CabinetApiFailure.noFreeSlot ||
        !widget.config.supports('devices.remove') ||
        !mounted) {
      return;
    }
    final replaceId = await _pickReplacement();
    if (replaceId == null) return;
    await controller.issue(
      name,
      DeviceKeyIssuer.newIdempotencyKey(),
      replaceDeviceId: replaceId,
    );
  }

  /// Диалог выбора устройства, место которого получит новое; `null` — отмена.
  Future<String?> _pickReplacement() {
    final l10n = AppLocalizations.of(context)!;
    final devices = widget.controller.devices?.devices
            .where((d) => !d.isCurrent)
            .toList() ??
        const <CabinetDevice>[];
    if (devices.isEmpty) return Future<String?>.value();
    String? selected;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l10n.cabinetDevicePickReplace),
          content: SingleChildScrollView(
            child: RadioGroup<String>(
              groupValue: selected,
              onChanged: (value) => setState(() => selected = value),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final device in devices)
                    FocusHighlightBox(
                      borderRadius: BorderRadius.circular(12),
                      child: RadioListTile<String>(
                        value: device.id,
                        title: Text(device.name),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.of(dialogContext).pop(selected),
              child: Text(l10n.cabinetDeviceReplace),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final data = controller.devices;
        final failure = controller.failure;
        final issued = controller.issuedUrl;
        final locale = Localizations.localeOf(context).toLanguageTag();
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      data == null || data.limit <= 0
                          ? l10n.cabinetDevicesTitle
                          : '${l10n.cabinetDevicesTitle} · '
                              '${data.devices.length} / ${data.limit}',
                      style:
                          AppTypography.h4.copyWith(color: palette.textPrimary),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              if (controller.busy) const LinearProgressIndicator(minHeight: 3),
              if (failure != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _error(l10n, failure),
                    style: AppTypography.bodySmall
                        .copyWith(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              if (issued != null)
                _IssuedBox(url: issued, onDone: controller.clearIssued),
              if (data != null && data.devices.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(l10n.cabinetDevicesEmpty),
                ),
              if (data != null)
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final device in data.devices)
                        _DeviceTile(
                          device: device,
                          lastSeen: device.lastSeen == null
                              ? null
                              : l10n.cabinetDeviceLastSeen(
                                  DateFormat.yMd(locale)
                                      .format(device.lastSeen!.toLocal()),
                                ),
                          enabled: !controller.busy,
                          canRename: widget.config.supports('devices.rename'),
                          canRemove: widget.config.supports('devices.remove'),
                          canSettings: widget.config.canManageSettings &&
                              widget.config.supports('protection.catalog'),
                          onSettings: () => _openSettings(device),
                          onRename: () => _rename(device),
                          onRemove: () => _remove(device),
                        ),
                    ],
                  ),
                ),
              if (data == null && failure != null)
                TextButton(
                  onPressed: controller.load,
                  child: Text(l10n.homeRetry),
                ),
              if (widget.config.supports('devices.issue') && data != null) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: controller.busy ? null : _add,
                    icon: const Icon(Icons.add),
                    label: Text(l10n.cabinetDeviceAdd),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l10n.cabinetDeviceAddHint,
                    style: AppTypography.caption
                        .copyWith(color: palette.textSecondary),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.device,
    required this.lastSeen,
    required this.enabled,
    required this.canRename,
    required this.canRemove,
    required this.canSettings,
    required this.onRename,
    required this.onRemove,
    required this.onSettings,
  });

  final CabinetDevice device;
  final String? lastSeen;
  final bool enabled;
  final bool canRename;
  final bool canRemove;
  final bool canSettings;
  final VoidCallback onRename;
  final VoidCallback onRemove;
  final VoidCallback onSettings;

  static IconData _icon(CabinetDeviceKind kind) => switch (kind) {
        CabinetDeviceKind.phone => Icons.smartphone_outlined,
        CabinetDeviceKind.tablet => Icons.tablet_outlined,
        CabinetDeviceKind.pc => Icons.computer_outlined,
        CabinetDeviceKind.tv => Icons.tv_outlined,
        CabinetDeviceKind.other => Icons.devices_other_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final subtitle = [
      if (device.isCurrent) l10n.cabinetDeviceCurrent,
      if (lastSeen != null) lastSeen!,
    ].join(' · ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(_icon(device.kind)),
      title: Text(device.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: !canRename && !canRemove && !canSettings
          ? null
          : Builder(
              builder: (btnContext) => FocusHighlightBox(
                borderRadius: BorderRadius.circular(12),
                child: IconButton(
                  tooltip: device.name,
                  onPressed: !enabled
                      ? null
                      : () async {
                          final chosen =
                              await showAnchoredPopover<VoidCallback>(
                            btnContext,
                            title: device.name,
                            estimatedHeight: PopoverMetrics.estimateHeight(
                              (canRename ? 1 : 0) +
                                  (canRemove ? 1 : 0) +
                                  (canSettings ? 1 : 0),
                            ),
                            builder: (popoverContext) => Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (canSettings)
                                  PopoverTile.action(
                                    icon: Icons.tune_rounded,
                                    title: l10n.cabinetDeviceSettings,
                                    showChevron: false,
                                    autofocus: true,
                                    cascadeIndex: 0,
                                    onTap: () => Navigator.pop(
                                      popoverContext,
                                      onSettings,
                                    ),
                                  ),
                                if (canRename)
                                  PopoverTile.action(
                                    icon: Icons.edit_outlined,
                                    title: l10n.cabinetDeviceRename,
                                    showChevron: false,
                                    autofocus: !canSettings,
                                    cascadeIndex: canSettings ? 1 : 0,
                                    onTap: () => Navigator.pop(
                                      popoverContext,
                                      onRename,
                                    ),
                                  ),
                                if (canRemove)
                                  PopoverTile.action(
                                    icon: Icons.delete_outline_rounded,
                                    title: l10n.cabinetDeviceRemove,
                                    destructive: true,
                                    showChevron: false,
                                    autofocus: !canSettings && !canRename,
                                    cascadeIndex: (canSettings ? 1 : 0) +
                                        (canRename ? 1 : 0),
                                    onTap: () => Navigator.pop(
                                      popoverContext,
                                      onRemove,
                                    ),
                                  ),
                              ],
                            ),
                          );
                          chosen?.call();
                        },
                  icon: const Icon(Icons.more_vert_rounded, size: 20),
                  style: const ButtonStyle(
                    side: WidgetStatePropertyAll(BorderSide.none),
                    minimumSize: WidgetStatePropertyAll(Size(48, 48)),
                  ),
                ),
              ),
            ),
    );
  }
}
