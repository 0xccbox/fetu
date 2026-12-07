import 'dart:async';

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/subscription_url_policy.dart';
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
  String? _urlError;
  bool _submitting = false;
  late bool _tvMode;

  @override
  void initState() {
    super.initState();
    _tvMode = widget.tvModeOverride ?? false;
    if (widget.tvModeOverride == null) {
      unawaited(_resolveTvMode());
    }
  }

  @override
  void didUpdateWidget(covariant SubscriptionUrlForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tvModeOverride != oldWidget.tvModeOverride &&
        widget.tvModeOverride != null) {
      _tvMode = widget.tvModeOverride!;
    }
  }

  Future<void> _resolveTvMode() async {
    final tv = await shouldUseTvShareReceiver();
    if (!mounted || tv == _tvMode) return;
    setState(() => _tvMode = tv);
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  /// Вставляет ссылку из буфера по нажатию; при неудаче показывает ошибку.
  Future<void> _pasteFromClipboard() async {
    final url = await SubscriptionUrlPolicy.readFromClipboard();
    if (!mounted) return;
    setState(() {
      if (url == null) {
        _urlError = AppLocalizations.of(context)!.subClipboardEmpty;
      } else {
        _urlController.text = url;
        _urlError = null;
      }
    });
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final interactive = widget.enabled && !_submitting;
    final fieldRadius = BorderRadius.circular(14);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final compactSuffix =
        AppBreakpoints.isCompact(screenWidth) || textScale >= 1.3;

    return FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Column(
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
                suffixIcon: compactSuffix
                    ? FocusHighlightBox(
                        borderRadius: BorderRadius.circular(24),
                        child: IconButton(
                          focusColor: AppColors.transparent,
                          tooltip: l10n.subPasteTooltip,
                          onPressed: interactive ? _pasteFromClipboard : null,
                          icon: Icon(
                            Icons.content_paste_rounded,
                            size: 20,
                            color: brand,
                          ),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: Tooltip(
                          message: l10n.subPasteTooltip,
                          child: Semantics(
                            button: true,
                            enabled: interactive,
                            label: l10n.subPasteTooltip,
                            excludeSemantics: true,
                            child: FocusHighlightBox(
                              borderRadius: BorderRadius.circular(10),
                              child: Material(
                                color: brand.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(10),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  focusColor: AppColors.transparent,
                                  onTap:
                                      interactive ? _pasteFromClipboard : null,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.content_paste_rounded,
                                          size: 16,
                                          color: brand,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          l10n.subPasteShort,
                                          style: AppTypography.caption.copyWith(
                                            color: brand,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
              onChanged: (_) {
                if (_urlError != null) setState(() => _urlError = null);
              },
              onSubmitted: (_) => _submit(),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            autofocus: !_tvMode,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 52),
              shape: const StadiumBorder(),
            ),
            onPressed: interactive ? _submit : null,
            icon: _submitting
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.onPrimary,
                    ),
                  )
                : const Icon(Icons.download_rounded),
            label: Text(l10n.subDialogLoad),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            autofocus: _tvMode,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            onPressed: interactive ? _handleQrAction : null,
            icon: Icon(
              _tvMode ? Icons.qr_code_2_rounded : Icons.qr_code_scanner_rounded,
              size: 19,
              color: brand,
            ),
            label: Text(
              _tvMode ? l10n.subTvShareButton : l10n.subScanQrButton,
            ),
          ),
        ],
      ),
    );
  }
}
