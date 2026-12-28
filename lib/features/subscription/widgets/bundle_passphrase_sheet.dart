/// Шторка создания или расшифровки защищённого файла-пакета `.fetu`.
library;

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/share_models.dart';
import '../services/subscription_bundle_codec.dart';

/// Открывает шторку создания `.fetu` и возвращает зашифрованный текст + код (или null).
Future<({String contents, String code})?> showBundleExportSheet(
  BuildContext context, {
  required List<ShareItemPayload> items,
}) =>
    showAppSheet<({String contents, String code})>(
      context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BundleExportSheet(items: items),
    );

/// Открывает шторку ввода кода и расшифровки файла `.fetu`.
Future<DecryptedSubscriptionBundle?> showBundleUnlockSheet(
  BuildContext context, {
  required String rawBundle,
}) =>
    showAppSheet<DecryptedSubscriptionBundle>(
      context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _BundleUnlockSheet(rawBundle: rawBundle),
    );

class _BundleExportSheet extends StatefulWidget {
  const _BundleExportSheet({required this.items});

  final List<ShareItemPayload> items;

  @override
  State<_BundleExportSheet> createState() => _BundleExportSheetState();
}

class _BundleExportSheetState extends State<_BundleExportSheet> {
  late final TextEditingController _codeController;
  bool _saving = false;
  bool _customPassword = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _codeController = TextEditingController(
      text: SubscriptionBundleCodec.formatCodeForDisplay(
        SubscriptionBundleCodec.generateNumericCode(),
      ),
    );
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _regenerate() {
    setState(() {
      _customPassword = false;
      _codeController.text = SubscriptionBundleCodec.formatCodeForDisplay(
        SubscriptionBundleCodec.generateNumericCode(),
      );
      _error = null;
    });
  }

  Future<void> _copyCode() async {
    final l10n = AppLocalizations.of(context)!;
    final clean = _customPassword
        ? SubscriptionBundleCodec.cleanCustomPassphrase(_codeController.text)
        : SubscriptionBundleCodec.normalizePassphrase(_codeController.text);
    if (clean.isEmpty) return;
    await copySensitiveText(clean);
    if (!mounted) return;
    AppNoticeHost.show(
      context,
      AppNoticeData(message: l10n.subBundleCodeCopied),
    );
  }

  Future<void> _encryptAndReturn() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context)!;
    final clean = _customPassword
        ? SubscriptionBundleCodec.cleanCustomPassphrase(_codeController.text)
        : SubscriptionBundleCodec.normalizePassphrase(_codeController.text);
    if (clean.runes.length < SubscriptionConstants.bundleMinPassphraseLength) {
      setState(() => _error = l10n.subBundleCodeTooShort);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final contents = await SubscriptionBundleCodec.encrypt(
        items: widget.items,
        passphrase: clean,
        isGeneratedCode: !_customPassword,
      );
      if (!mounted) return;
      final displayCode = _customPassword
          ? clean
          : SubscriptionBundleCodec.formatCodeForDisplay(clean);
      Navigator.of(context).pop((contents: contents, code: displayCode));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = l10n.subBundleCreateFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.subBundleExportTitle, style: AppTypography.h3),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.subBundleExportHint(widget.items.length),
            style: AppTypography.bodySmall
                .copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          DpadSingleLineFieldScope(
            controller: _codeController,
            child: TextField(
              controller: _codeController,
              enabled: !_saving,
              autocorrect: false,
              enableSuggestions: false,
              textAlign: TextAlign.center,
              style: (_customPassword
                      ? AppTypography.bodyMedium
                      : AppTypography.h3)
                  .copyWith(
                fontFamily: AppTypography.monoFamily,
                letterSpacing: _customPassword ? 0.5 : 1.5,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'[\r\n\t]')),
              ],
              decoration: InputDecoration(
                labelText: l10n.subBundleCodeLabel,
                errorText: _error,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
          ),
          const SizedBox(height: 8),
          // Кнопки вынесены под поле: на узких экранах (320 dp) 12-значный код не обрезается.
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: _saving ? null : _regenerate,
                icon: Icon(Icons.refresh_rounded, size: 18, color: brand),
                label: Text(l10n.subBundleRegenerateCode),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: _saving ? null : _copyCode,
                icon: Icon(Icons.copy_rounded, size: 18, color: brand),
                label: Text(l10n.subTooltipCopy),
              ),
            ],
          ),
          FocusHighlightBox(
            borderRadius: BorderRadius.circular(12),
            child: CheckboxListTile(
              value: _customPassword,
              enabled: !_saving,
              activeColor: brand,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                l10n.subBundleUseCustomMode,
                style: AppTypography.bodySmall,
              ),
              onChanged: (v) => setState(() {
                _customPassword = v ?? false;
                _error = null;
                if (_customPassword) {
                  _codeController.clear();
                } else {
                  _codeController.text =
                      SubscriptionBundleCodec.formatCodeForDisplay(
                    SubscriptionBundleCodec.generateNumericCode(),
                  );
                }
              }),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.subBundleCodeTip,
            style: AppTypography.caption
                .copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 52),
              shape: const StadiumBorder(),
            ),
            onPressed: _saving ? null : _encryptAndReturn,
            icon: _saving
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.onPrimary,
                    ),
                  )
                : const Icon(Icons.lock_outline_rounded, size: 20),
            label: Text(l10n.subBundleSaveButton),
          ),
        ],
      ),
    );
  }
}

class _BundleUnlockSheet extends StatefulWidget {
  const _BundleUnlockSheet({required this.rawBundle});

  final String rawBundle;

  @override
  State<_BundleUnlockSheet> createState() => _BundleUnlockSheetState();
}

class _BundleUnlockSheetState extends State<_BundleUnlockSheet> {
  final _codeController = TextEditingController();
  bool _opening = false;
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_opening) return;
    final l10n = AppLocalizations.of(context)!;
    final raw = _codeController.text;
    final stripped = SubscriptionBundleCodec.cleanCustomPassphrase(raw);
    if (stripped.runes.length <
        SubscriptionConstants.bundleMinPassphraseLength) {
      setState(() => _error = l10n.subBundleCodeTooShort);
      return;
    }
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final decoded = await SubscriptionBundleCodec.decrypt(
        raw: widget.rawBundle,
        passphrase: raw,
      );
      if (!mounted) return;
      Navigator.of(context).pop<DecryptedSubscriptionBundle>(decoded);
    } on SubscriptionBundleException catch (e) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = switch (e.error) {
          SubscriptionBundleError.wrongPassphrase => l10n.subBundleWrongCode,
          SubscriptionBundleError.weakPassphrase => l10n.subBundleCodeTooShort,
          SubscriptionBundleError.tooLarge => l10n.subBundleFileTooLarge,
          SubscriptionBundleError.empty => l10n.subFileInvalid,
          SubscriptionBundleError.invalidFormat => l10n.subFileInvalid,
          SubscriptionBundleError.unsupportedParameters =>
            l10n.subBundleUnsupportedParameters,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = l10n.subFileInvalid;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.subBundleUnlockTitle, style: AppTypography.h3),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.subBundleUnlockHint,
            style: AppTypography.bodySmall
                .copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          DpadSingleLineFieldScope(
            controller: _codeController,
            child: TextField(
              controller: _codeController,
              autofocus: true,
              enabled: !_opening,
              obscureText: _obscure,
              enableSuggestions: false,
              autocorrect: false,
              textAlign: TextAlign.center,
              style: AppTypography.h3.copyWith(
                fontFamily: AppTypography.monoFamily,
                letterSpacing: 1.5,
              ),
              decoration: InputDecoration(
                labelText: l10n.subBundleCodeLabel,
                errorText: _error,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: IconButton(
                  tooltip: _obscure
                      ? l10n.subBundleShowCode
                      : l10n.subBundleHideCode,
                  onPressed: _opening
                      ? null
                      : () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                  ),
                ),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _unlock(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 52),
              shape: const StadiumBorder(),
            ),
            onPressed: _opening ? null : _unlock,
            child: _opening
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.onPrimary,
                    ),
                  )
                : Text(l10n.subBundleUnlockButton),
          ),
        ],
      ),
    );
  }
}
