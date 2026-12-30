import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/cabinet_constants.dart';
import '../../../../design_system/components/app_sheet.dart';
import '../../../../design_system/components/app_switch.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';
import '../../controllers/cabinet_settings_controller.dart';
import '../../models/cabinet_api_config.dart';
import '../../models/cabinet_settings.dart';
import '../../services/cabinet_api_client.dart';

/// Открывает шторку настроек ключа (защита DNS/реклама, режим маршрута, строгий DNS).
Future<void> showCabinetSettingsSheet(
  BuildContext context, {
  required CabinetApiClient client,
  required String deviceId,
  required CabinetApiConfig config,
}) {
  return showAppSheet<void>(
    context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.palette.surface,
    builder: (_) => CabinetSettingsSheet(
      controller: CabinetSettingsController(client, deviceId: deviceId)..load(),
      config: config,
    ),
  );
}

/// Шторка настроек одного ключа.
class CabinetSettingsSheet extends StatefulWidget {
  /// Создаёт шторку.
  const CabinetSettingsSheet({
    super.key,
    required this.controller,
    required this.config,
  });

  /// Контроллер состояния.
  final CabinetSettingsController controller;

  /// Аргументы Cabinet API (какие возможности заявлены).
  final CabinetApiConfig config;

  @override
  State<CabinetSettingsSheet> createState() => _CabinetSettingsSheetState();
}

class _CabinetSettingsSheetState extends State<CabinetSettingsSheet> {
  final _allowController = TextEditingController();
  final _blockController = TextEditingController();

  @override
  void dispose() {
    _allowController.dispose();
    _blockController.dispose();
    widget.controller.dispose();
    super.dispose();
  }

  String _errorText(AppLocalizations l10n, CabinetApiFailure failure) =>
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

  void _addDomain({required bool allow}) {
    final l10n = AppLocalizations.of(context)!;
    final src = allow ? _allowController : _blockController;
    final raw = src.text.trim().toLowerCase();
    if (raw.isEmpty) return;
    final cleaned = raw
        .replaceAll(RegExp(r'^\+\.|^domain:'), '')
        .replaceAll(RegExp(r'\.+$'), '');
    final valid = cleaned.contains('.') &&
        cleaned.length <= CabinetConstants.maxExceptionDomainLength &&
        !cleaned.contains(RegExp(r'[\s/\\@:?#]'));
    if (!valid) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.cabinetSettingsDomainInvalid)),
      );
      return;
    }
    final current = widget.controller.draft ?? const ProtectionSettings();
    final total = current.allowDomains.length + current.blockDomains.length;
    if (!current.allowDomains.contains(cleaned) &&
        !current.blockDomains.contains(cleaned) &&
        total >= widget.controller.settings!.maxExceptionDomains) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.cabinetSettingsDomainLimit)),
      );
      return;
    }
    final allowList = allow
        ? ([...current.allowDomains, cleaned]..sort())
        : current.allowDomains;
    final blockList = allow
        ? current.blockDomains
        : ([...current.blockDomains, cleaned]..sort());
    widget.controller.setExceptions(allow: allowList, block: blockList);
    src.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final data = c.settings;
        final failure = c.failure;
        final draft = c.draft;
        final catalog = c.catalog;
        final managed = c.catalogManaged || (data?.protectionManaged ?? false);
        final canProtect = widget.config.canManageSettings &&
            (data?.protectionAvailable ?? false) &&
            !managed &&
            catalog != null &&
            catalog.presets.isNotEmpty;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.cabinetSettingsTitle,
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
              if (c.busy || c.loading)
                const LinearProgressIndicator(minHeight: 3),
              if (failure != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _errorText(l10n, failure),
                    style: AppTypography.bodySmall
                        .copyWith(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              if (data == null && c.loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (data == null && !c.loading && failure != null)
                TextButton(onPressed: c.load, child: Text(l10n.homeRetry)),
              if (data != null)
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          data.device.name,
                          style: AppTypography.bodySmall
                              .copyWith(color: palette.textSecondary),
                        ),
                        const SizedBox(height: 12),
                        if (managed)
                          _note(context, l10n.cabinetSettingsManagedNote),
                        if (!data.protectionAvailable)
                          _note(context, l10n.cabinetSettingsUnavailableNote),
                        if (data.protectionManaged && !c.catalogManaged)
                          _note(context, l10n.cabinetSettingsManagedNote),
                        if (canProtect && draft != null) ...[
                          Text(
                            l10n.cabinetSettingsProtectionSection,
                            style: AppTypography.labelMedium
                                .copyWith(color: palette.textPrimary),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final preset in catalog.presets)
                                ChoiceChip(
                                  label: Text(preset.name),
                                  selected: (draft.preset.isNotEmpty
                                          ? draft.preset
                                          : _activePreset(draft, catalog)) ==
                                      preset.id,
                                  onSelected: c.busy
                                      ? null
                                      : (_) => c.selectPreset(preset.id),
                                ),
                            ],
                          ),
                          if (catalog.lists.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              l10n.cabinetSettingsListsTitle,
                              style: AppTypography.bodySmall
                                  .copyWith(color: palette.textSecondary),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (final list in catalog.lists)
                                  FilterChip(
                                    label: Text(list.name),
                                    selected: draft
                                        .effectiveLists(catalog)
                                        .contains(list.id),
                                    onSelected: c.busy || list.mandatory
                                        ? null
                                        : (_) => c.toggleList(list.id),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          _domainEditor(
                            context,
                            l10n,
                            draft,
                            controller: _allowController,
                            title: l10n.cabinetSettingsAllowTitle,
                            domains: draft.allowDomains,
                            onAdd: () => _addDomain(allow: true),
                            onRemove: (domain) => c.setExceptions(
                              allow: draft.allowDomains
                                  .where((d) => d != domain)
                                  .toList(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _domainEditor(
                            context,
                            l10n,
                            draft,
                            controller: _blockController,
                            title: l10n.cabinetSettingsBlockTitle,
                            domains: draft.blockDomains,
                            onAdd: () => _addDomain(allow: false),
                            onRemove: (domain) => c.setExceptions(
                              block: draft.blockDomains
                                  .where((d) => d != domain)
                                  .toList(),
                            ),
                          ),
                          if (c.hasDraftChanges) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton(
                                    onPressed: c.busy ? null : c.saveProtection,
                                    child: Text(l10n.actionSave),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: c.busy ? null : c.discardDraft,
                                  child: Text(l10n.actionCancel),
                                ),
                              ],
                            ),
                          ],
                          if (c.savedNotice != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                l10n.cabinetSettingsSaved,
                                style: AppTypography.bodySmall.copyWith(
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                          const Divider(height: 28),
                        ],
                        Text(
                          l10n.cabinetSettingsTrafficTitle,
                          style: AppTypography.labelMedium
                              .copyWith(color: palette.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: [
                            ButtonSegment(
                              value: 'smart',
                              label: Text(l10n.cabinetSettingsTrafficSmart),
                            ),
                            ButtonSegment(
                              value: 'full',
                              label: Text(l10n.cabinetSettingsTrafficFull),
                            ),
                          ],
                          selected: {
                            data.trafficMode == 'full' ? 'full' : 'smart',
                          },
                          onSelectionChanged: c.busy
                              ? null
                              : (sel) => c.setTrafficMode(sel.first),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.cabinetSettingsStrictDnsTitle,
                                    style: AppTypography.labelMedium.copyWith(
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    l10n.cabinetSettingsStrictDnsHint,
                                    style: AppTypography.caption.copyWith(
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AppSwitch(
                              value: data.strictDns,
                              enabled: !c.busy,
                              onChanged: c.setStrictDns,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static String _activePreset(
    ProtectionSettings draft,
    ProtectionCatalog catalog,
  ) =>
      ProtectionSettings.resolvePresetId(draft, catalog);

  Widget _note(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: AppTypography.bodySmall
              .copyWith(color: context.palette.textSecondary),
        ),
      );

  Widget _domainEditor(
    BuildContext context,
    AppLocalizations l10n,
    ProtectionSettings draft, {
    required TextEditingController controller,
    required String title,
    required List<String> domains,
    required VoidCallback onAdd,
    required void Function(String domain) onRemove,
  }) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: AppTypography.bodySmall.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                enabled: !widget.controller.busy,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                onSubmitted: (_) => onAdd(),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l10n.cabinetSettingsDomainHint,
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: l10n.cabinetSettingsAddDomain,
              onPressed: widget.controller.busy ? null : onAdd,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        if (domains.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final domain in domains)
                InputChip(
                  label: Text(domain),
                  onDeleted:
                      widget.controller.busy ? null : () => onRemove(domain),
                ),
            ],
          ),
      ],
    );
  }
}
