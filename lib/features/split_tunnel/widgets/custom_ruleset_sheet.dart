import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';
import '../controllers/split_tunnel_controller.dart';
import '../models/custom_rule_set.dart';
import '../models/rule_action.dart';
import '../services/ruleset_catalog_helper.dart';
import 'rule_l10n.dart';

/// Открывает нижнюю шторку добавления собственной `.srs`-ссылки.
Future<void> showAddCustomRuleSetSheet(
  BuildContext context,
  SplitTunnelController controller,
) =>
    showAppSheet<void>(
      context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CustomRuleSetSheet(controller: controller),
    );

class _CustomRuleSetSheet extends StatefulWidget {
  const _CustomRuleSetSheet({required this.controller});

  final SplitTunnelController controller;

  @override
  State<_CustomRuleSetSheet> createState() => _CustomRuleSetSheetState();
}

class _CustomRuleSetSheetState extends State<_CustomRuleSetSheet> {
  final _urlController = TextEditingController();
  final _nameController = TextEditingController();
  RuleAction _action = RuleAction.proxy;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _urlController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pasteAndSubmit() async {
    if (_busy) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (raw.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      setState(() => _error = l10n.routingCustomErrEmpty);
      return;
    }
    setState(() {
      _urlController.text = raw;
      _error = null;
    });
    await _submit();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _error = null;
      _busy = true;
    });
    final url = _urlController.text;
    final name = _nameController.text;
    final err = await widget.controller.addCustomRuleSet(
      url: url,
      action: _action,
      name: name,
      isIpOnly: CustomRuleSet.looksIpOnly(url, name),
    );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = switch (err) {
          CustomRuleSetValidationError.emptyUrl => l10n.routingCustomErrEmpty,
          CustomRuleSetValidationError.invalidHttpsUrl =>
            l10n.routingCustomErrHttps,
          CustomRuleSetValidationError.duplicateUrl =>
            l10n.routingCustomErrDuplicate,
          CustomRuleSetValidationError.limitReached =>
            l10n.routingCustomErrLimit,
        };
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final radius = BorderRadius.circular(14);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _urlController,
        builder: (context, urlValue, _) {
          final hasUrl = urlValue.text.trim().isNotEmpty;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.routingCustomSheetTitle, style: AppTypography.h3),
              const SizedBox(height: 4),
              Text(
                l10n.routingCustomSheetHint,
                style: AppTypography.bodySmall.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              DpadSingleLineFieldScope(
                controller: _urlController,
                child: TextField(
                  controller: _urlController,
                  enabled: !_busy,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: l10n.routingCustomUrlLabel,
                    errorText: _error,
                    border: OutlineInputBorder(borderRadius: radius),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: radius,
                      borderSide: BorderSide(color: brand, width: 2),
                    ),
                  ),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                ),
              ),
              const SizedBox(height: 10),
              DpadSingleLineFieldScope(
                controller: _nameController,
                child: TextField(
                  controller: _nameController,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    labelText: l10n.routingCustomNameLabel,
                    hintText: l10n.routingCustomNameHint,
                    border: OutlineInputBorder(borderRadius: radius),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.routingCustomActionLabel,
                style: AppTypography.labelMedium.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.routingCustomActionHint,
                style: AppTypography.caption.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  borderRadius: radius,
                ),
                padding: const EdgeInsets.all(4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final action in RuleAction.values)
                      PopoverTile.option(
                        icon: _iconFor(action),
                        title: action.label(l10n),
                        hint: _descriptionFor(l10n, action),
                        checked: _action == action,
                        onTap: _busy
                            ? null
                            : () => setState(() => _action = action),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                onPressed: _busy ? null : (hasUrl ? _submit : _pasteAndSubmit),
                icon: _busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: theme.colorScheme.onPrimary,
                        ),
                      )
                    : Icon(
                        hasUrl
                            ? Icons.cloud_download_outlined
                            : Icons.content_paste_rounded,
                        size: 19,
                      ),
                label: Text(
                  hasUrl
                      ? l10n.routingCustomSubmitBtn
                      : l10n.routingCustomPasteBtn,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  static IconData _iconFor(RuleAction action) => switch (action) {
        RuleAction.proxy => Icons.vpn_lock_rounded,
        RuleAction.direct => Icons.bolt_rounded,
        RuleAction.block => Icons.gpp_good_rounded,
        RuleAction.server => Icons.dns_rounded,
      };

  static String _descriptionFor(AppLocalizations l10n, RuleAction action) =>
      switch (action) {
        RuleAction.proxy => l10n.routingCustomActionProxyDesc,
        RuleAction.direct => l10n.routingCustomActionDirectDesc,
        RuleAction.block => l10n.routingCustomActionBlockDesc,
        RuleAction.server => l10n.routingAppActionServerHint,
      };
}
