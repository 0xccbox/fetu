import 'dart:async';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/core/platform/subscription_file_channel.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/subscription_url_policy.dart';
import '../services/subscription_url_rules.dart';
import '../services/vpn_subscription_url.dart';
import 'subscription_qr_flow.dart';

/// Общая форма ввода ссылки подписки со вставкой из буфера, загрузкой и QR.
///
/// Используется как на пустом стартовом экране (единое окно без лишней шторки),
/// так и внутри шторки добавления дополнительной подписки.
/// На телефоне показывает «Сканировать QR-код», на телевизоре — «Поделиться с ТВ».
class SubscriptionUrlForm extends StatefulWidget {
  /// Создаёт форму; [onSubmit] возвращает локализованную ошибку или null.
  const SubscriptionUrlForm({
    super.key,
    required this.onSubmit,
    this.onSentToTv,
    this.tvModeOverride,
    this.qrAction,
    this.enabled = true,
  });

  /// Колбэк загрузки подписки по очищенному и проверенному URL.
  final Future<String?> Function(String url) onSubmit;

  /// Колбэк после успешной отправки подписки с телефона на ТВ (закрыть шторку).
  final VoidCallback? onSentToTv;

  /// Переопределение режима ТВ/телефон (для тестов).
  final bool? tvModeOverride;

  /// Переопределение обработчика QR-кнопки (для тестов).
  final Future<SubscriptionQrOutcome> Function(
    BuildContext context, {
    required bool tvMode,
  })? qrAction;

  /// Доступна ли форма для ввода и отправки.
  final bool enabled;

  @override
  State<SubscriptionUrlForm> createState() => _SubscriptionUrlFormState();
}

class _SubscriptionUrlFormState extends State<SubscriptionUrlForm> {
  final _urlController = TextEditingController();
  final FocusNode _primaryActionFocus = FocusNode(
    debugLabel: 'SubscriptionUrlForm.primary',
  );
  final FocusNode _tvShareFocus = FocusNode(
    debugLabel: 'SubscriptionUrlForm.tvShare',
  );
  String? _urlError;
  bool _submitting = false;
  bool _tvResolved = false;
  late bool _tvMode;

  @override
  void initState() {
    super.initState();
    final override = widget.tvModeOverride;
    if (override != null) {
      _tvMode = override;
      _tvResolved = true;
      return;
    }
    final cached = _cachedTvMode();
    if (cached != null) {
      _tvMode = cached;
      _tvResolved = true;
    } else {
      _tvMode = false;
      unawaited(_resolveTvMode());
    }
  }

  /// Синхронно берёт уже известный признак ТВ, чтобы первый фокус сразу
  /// встал на «Поделиться с ТВ», а не на «Вставить из буфера».
  bool? _cachedTvMode() {
    final capabilities = PlatformCapabilities.current();
    if (capabilities.isWeb) return false;
    if (!capabilities.isAndroid) {
      return !(capabilities.isIOS || capabilities.isMacOS);
    }
    if (sl.isRegistered<AndroidShellChannel>()) {
      return sl<AndroidShellChannel>().cachedIsTelevision;
    }
    return null;
  }

  @override
  void didUpdateWidget(covariant SubscriptionUrlForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tvModeOverride != oldWidget.tvModeOverride &&
        widget.tvModeOverride != null) {
      _tvMode = widget.tvModeOverride!;
      _tvResolved = true;
    }
  }

  Future<void> _resolveTvMode() async {
    final tv = await shouldUseTvShareReceiver();
    if (!mounted) return;
    if (_tvResolved && tv == _tvMode) return;
    final wasResolved = _tvResolved;
    setState(() {
      _tvMode = tv;
      _tvResolved = true;
    });
    if (!wasResolved) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = FocusManager.instance.primaryFocus;
        if (current == null || current is FocusScopeNode) {
          (tv ? _tvShareFocus : _primaryActionFocus).requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _primaryActionFocus.dispose();
    _tvShareFocus.dispose();
    super.dispose();
  }

  /// Вставляет ссылку из буфера и сразу запускает загрузку; при неудаче показывает ошибку.
  Future<void> _pasteAndSubmit() async {
    if (!widget.enabled || _submitting) return;
    final url = await SubscriptionUrlPolicy.readFromClipboard();
    if (!mounted) return;
    if (url == null) {
      final l10n = AppLocalizations.of(context)!;
      setState(() => _urlError = l10n.subClipboardEmpty);
      return;
    }
    setState(() {
      _urlController.text = url;
      _urlError = null;
    });
    await _submit();
  }

  void _clearUrl() {
    _urlController.clear();
    if (_urlError != null) {
      setState(() => _urlError = null);
    }
  }

  Future<void> _pickSubscriptionFile() async {
    if (!widget.enabled || _submitting) return;
    final raw = await pickSubscriptionFileText();
    if (!mounted || raw == null) return;
    final url = SubscriptionUrlRules.extractLink(raw);
    if (url == null) {
      setState(() => _urlError = AppLocalizations.of(context)!.subFileInvalid);
      return;
    }
    setState(() {
      _urlController.text = url;
      _urlError = null;
    });
    await _submit();
  }

  Future<void> _handleQrAction() async {
    if (!widget.enabled || _submitting) return;
    final run = widget.qrAction ?? runSubscriptionQrAction;
    final outcome = await run(context, tvMode: _tvMode);
    if (!mounted) return;
    switch (outcome) {
      case SubscriptionQrUrl(:final url):
        setState(() {
          _urlController.text = url;
          _urlError = null;
        });
        await _submit();
      case SubscriptionQrSentToTv():
        widget.onSentToTv?.call();
      case SubscriptionQrCancelled(:final error):
        if (error != null) {
          setState(() => _urlError = error);
        }
    }
  }

  Future<void> _submit() async {
    if (!widget.enabled || _submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final url = VpnSubscriptionUrl.sanitizeUrl(_urlController.text);
    if (url.isEmpty) {
      setState(() => _urlError = l10n.subUrlEmpty);
      return;
    }
    if (!SubscriptionUrlPolicy.isAllowed(url)) {
      setState(() => _urlError = l10n.subUrlScheme);
      return;
    }
    setState(() {
      _urlError = null;
      _submitting = true;
    });
    final error = await widget.onSubmit(url);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (error != null) _urlError = error;
    });
  }

  @override
  Widget build(BuildContext context) =>
      FetuSensitiveContent(child: _buildForm(context));

  Widget _buildForm(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final interactive = widget.enabled && !_submitting;
    final fieldRadius = BorderRadius.circular(14);

    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _urlController,
        builder: (context, value, _) {
          final hasUrl = VpnSubscriptionUrl.sanitizeUrl(value.text).isNotEmpty;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DpadSingleLineFieldScope(
                controller: _urlController,
                child: TextField(
                  controller: _urlController,
                  enabled: interactive,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(
                      VpnSubscriptionUrl.controlCharsPattern,
                    ),
                  ],
                  decoration: InputDecoration(
                    labelText: l10n.subDialogFieldLabel,
                    hintText: l10n.subDialogFieldHint,
                    errorText: _urlError,
                    border: OutlineInputBorder(borderRadius: fieldRadius),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: fieldRadius,
                      borderSide: BorderSide(color: theme.colorScheme.outline),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: fieldRadius,
                      borderSide: BorderSide(color: brand, width: 2),
                    ),
                    suffixIconConstraints: const BoxConstraints(
                      minHeight: 48,
                      minWidth: 48,
                    ),
                    suffixIcon: hasUrl
                        ? FocusHighlightBox(
                            borderRadius: BorderRadius.circular(24),
                            child: IconButton(
                              focusColor: AppColors.transparent,
                              tooltip: l10n.actionClear,
                              onPressed: interactive ? _clearUrl : null,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : null,
                  ),
                  onChanged: (_) {
                    if (_urlError != null) setState(() => _urlError = null);
                  },
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                focusNode: _primaryActionFocus,
                autofocus: _tvResolved && !_tvMode,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                onPressed:
                    interactive ? (hasUrl ? _submit : _pasteAndSubmit) : null,
                icon: _submitting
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
                            ? Icons.download_rounded
                            : Icons.content_paste_rounded,
                        size: 19,
                      ),
                label: Text(
                  hasUrl ? l10n.subDialogLoad : l10n.subPasteAndLoad,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                focusNode: _tvShareFocus,
                autofocus: _tvResolved && _tvMode,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                onPressed: interactive ? _handleQrAction : null,
                icon: Icon(
                  _tvMode
                      ? Icons.qr_code_2_rounded
                      : Icons.qr_code_scanner_rounded,
                  size: 19,
                  color: brand,
                ),
                label: Text(
                  _tvMode ? l10n.subTvShareButton : l10n.subScanQrButton,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              if (PlatformCapabilities.current().isAndroid) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    shape: const StadiumBorder(),
                    side: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                  onPressed: interactive ? _pickSubscriptionFile : null,
                  icon: Icon(
                    Icons.folder_open_rounded,
                    size: 19,
                    color: brand,
                  ),
                  label: Text(
                    l10n.subFileButton,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
