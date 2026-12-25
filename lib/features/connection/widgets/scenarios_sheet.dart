import 'dart:async';

import 'package:fetu/core/app/data_disclosure_dialog.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/scenario_controller.dart';
import '../models/connection_scenario.dart';
import 'scenario_card.dart';
import 'scenario_l10n.dart';

/// Итог закрытия шторки сценариев после применения.
@immutable
class ScenarioSheetOutcome {
  /// Создаёт итог применения.
  const ScenarioSheetOutcome({
    required this.scenario,
    required this.result,
  });

  /// Применённый сценарий.
  final ConnectionScenario scenario;

  /// Результат применения.
  final ScenarioApplyResult result;
}

/// Открывает нижнюю шторку «Сценарии».
///
/// Возвращает итог, если человек применил сценарий, либо null при закрытии.
Future<ScenarioSheetOutcome?> showScenariosSheet(
  BuildContext context,
  ScenarioController controller,
) =>
    showAppSheet<ScenarioSheetOutcome>(
      context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ScenariosSheet(controller: controller),
    );

class _ScenariosSheet extends StatefulWidget {
  const _ScenariosSheet({required this.controller});

  final ScenarioController controller;

  @override
  State<_ScenariosSheet> createState() => _ScenariosSheetState();
}

class _ScenariosSheetState extends State<_ScenariosSheet> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _apply(ConnectionScenario scenario) async {
    if (!widget.controller.selection.connection.state.isActive &&
        widget.controller.hasAvailableServers &&
        !await confirmAndroidVpnDisclosure(context)) {
      return;
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final result = await widget.controller.apply(scenario);
    if (!mounted) return;
    if (result.status == ScenarioApplyStatus.busy) {
      AppNoticeHost.show(
        context,
        AppNoticeData(
          message: l10n.scenariosBusyNotice,
          detail: l10n.scenariosBusyHint,
          tone: AppNoticeTone.info,
          icon: Icons.hourglass_top_rounded,
        ),
      );
      return;
    }
    Navigator.of(context).pop(
      ScenarioSheetOutcome(scenario: scenario, result: result),
    );
  }

  Future<void> _saveCurrent() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _ScenarioNameDialog(),
    );
    if (name == null || !mounted) return;
    final saved = await widget.controller.saveCurrent(name);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    if (saved == null) {
      AppNoticeHost.show(
        context,
        AppNoticeData(
          message:
              l10n.scenariosLimitReached(ConnectionScenario.maxCustomCount),
          tone: AppNoticeTone.warning,
          icon: Icons.info_outline_rounded,
        ),
      );
      return;
    }
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: l10n.scenariosSavedNotice(saved.customName ?? name),
        icon: Icons.bookmark_added_rounded,
      ),
    );
    final duration = AppMotion.resolve(context, AppMotion.standard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (position.maxScrollExtent <= position.pixels) return;
      unawaited(
        _scrollController.animateTo(
          position.maxScrollExtent,
          duration: duration,
          curve: AppMotion.standardCurve,
        ),
      );
    });
  }

  Future<void> _delete(ConnectionScenario scenario) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.scenariosDeleteTitle),
        content: Text(l10n.scenariosDeleteBody(scenario.title(l10n))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.subRemoveConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.controller.deleteCustom(scenario.id);
    if (!mounted) return;
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: l10n.scenariosDeletedNotice,
        tone: AppNoticeTone.info,
        icon: Icons.delete_outline_rounded,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final l10n = AppLocalizations.of(context)!;
            final builtIns = [
              for (final scenario in widget.controller.scenarios)
                if (!scenario.isCustom) scenario,
            ];
            final custom = widget.controller.customScenarios;
            final applyingId = widget.controller.applyingId;
            final canSave =
                widget.controller.canSaveCustom && applyingId == null;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l10n.scenariosSheetTitle, style: AppTypography.h3),
                      const SizedBox(height: 4),
                      Text(
                        l10n.scenariosSheetHint,
                        style: AppTypography.bodySmall.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final scenario in builtIns) ...[
                          ScenarioCard(
                            scenario: scenario,
                            active: widget.controller.isActive(scenario),
                            applying: applyingId == scenario.id,
                            enabled: applyingId == null,
                            onTap: () => _apply(scenario),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (custom.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              l10n.scenariosCustomSection,
                              style: AppTypography.labelMedium.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final scenario in custom) ...[
                            ScenarioCard(
                              scenario: scenario,
                              active: widget.controller.isActive(scenario),
                              applying: applyingId == scenario.id,
                              enabled: applyingId == null,
                              onTap: () => _apply(scenario),
                              onDelete: () => _delete(scenario),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    20 + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OutlinedButton.icon(
                        onPressed: canSave ? _saveCurrent : null,
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: Text(l10n.scenariosSaveCurrent),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      if (!widget.controller.canSaveCustom) ...[
                        const SizedBox(height: 8),
                        Text(
                          l10n.scenariosLimitReached(
                            ConnectionScenario.maxCustomCount,
                          ),
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ScenarioNameDialog extends StatefulWidget {
  const _ScenarioNameDialog();

  @override
  State<_ScenarioNameDialog> createState() => _ScenarioNameDialogState();
}

class _ScenarioNameDialogState extends State<_ScenarioNameDialog> {
  final _nameController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context)!;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.scenariosNameRequired);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l10n.scenariosSaveTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.scenariosSaveHint,
              style: AppTypography.bodySmall.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            DpadSingleLineFieldScope(
              controller: _nameController,
              child: TextField(
                controller: _nameController,
                autofocus: true,
                maxLength: ConnectionScenario.maxNameLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.scenariosNameLabel,
                  hintText: l10n.scenariosNameHint,
                  errorText: _error,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.actionSave),
        ),
      ],
    );
  }
}
