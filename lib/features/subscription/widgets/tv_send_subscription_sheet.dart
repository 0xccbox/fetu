import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/providers_controller.dart';
import '../services/device_key_issuer.dart';
import '../services/subscription_url_policy.dart';
import '../services/tv_share_protocol.dart';
import '../services/tv_share_transport.dart';
import '../services/vpn_subscription_url.dart';

/// Функция отправки URL на ТВ (переопределяется в тестах).
typedef TvUrlSenderFn = Future<void> Function({
  required TvShareEndpoint endpoint,
  required String subscriptionUrl,
});

/// Открывает шторку выбора и отправки подписки с телефона на ТВ.
Future<bool> showTvSendSubscriptionSheet(
  BuildContext context, {
  required TvShareEndpoint endpoint,
  TvUrlSenderFn? sender,
  DeviceKeyIssuer? issuer,
}) async {
  final sent = await showAppSheet<bool>(
    context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FetuSensitiveContent(
      child: TvSendSubscriptionSheet(
        endpoint: endpoint,
        sender: sender,
        issuer: issuer,
      ),
    ),
  );
  return sent ?? false;
}

/// Шторка подтверждения отправки подписки (или отдельного ключа) на телевизор.
class TvSendSubscriptionSheet extends StatefulWidget {
  /// Создаёт шторку для точки подключения [endpoint].
  const TvSendSubscriptionSheet({
    super.key,
    required this.endpoint,
    this.sender,
    this.issuer,
  });

  /// Данные приёмника на телевизоре из QR-кода.
  final TvShareEndpoint endpoint;

  /// Опциональный отправитель для тестов.
  final TvUrlSenderFn? sender;

  /// Опциональный выдавальщик отдельных ключей (тесты).
  final DeviceKeyIssuer? issuer;

  @override
  State<TvSendSubscriptionSheet> createState() =>
      _TvSendSubscriptionSheetState();
}

class _TvSendSubscriptionSheetState extends State<TvSendSubscriptionSheet> {
  final _customController = TextEditingController();
  final _nameController = TextEditingController();
  late final List<({String name, String url})> _options;
  late final DeviceKeyIssuer _issuer = widget.issuer ?? DeviceKeyIssuer();
  final String _idempotencyKey = DeviceKeyIssuer.newIdempotencyKey();
  int _selectedIndex = 0; // -1 = свой URL
  bool _sending = false;
  // Отдельный ключ из свободного места тарифа вместо копии своего ключа.
  bool _issueNew = true;
  List<ReplaceableDevice> _replaceable = const [];
  int? _replaceId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _options = _collectSubscriptions();
    if (_options.isEmpty) _selectedIndex = -1;
  }

  @override
  void dispose() {
    _customController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  /// Ключ выбранной подписки, если сервер умеет выдавать из него отдельные ключи.
  OwnKeyRef? get _ownKey =>
      _selectedIndex >= 0 && _selectedIndex < _options.length
          ? OwnKeyRef.tryParse(_options[_selectedIndex].url)
          : null;

  List<({String name, String url})> _collectSubscriptions() {
    ProvidersController? providers;
    try {
      providers = context.read<ProvidersController>();
    } catch (_) {
      return const [];
    }
    return [
      for (final controller in providers.all)
        if ((controller.subscriptionUrl ?? '').trim().isNotEmpty)
          (
            name: (controller.subscription?.name ?? '').trim(),
            url: controller.subscriptionUrl!.trim(),
          ),
    ];
  }

  Future<void> _pasteCustom() async {
    final url = await SubscriptionUrlPolicy.readFromClipboard();
    if (!mounted) return;
    setState(() {
      if (url == null) {
        _error = AppLocalizations.of(context)!.subClipboardEmpty;
      } else {
        _selectedIndex = -1;
        _customController.text = url;
        _error = null;
      }
    });
  }

  Future<void> _send() async {
    if (_sending) return;
    final l10n = AppLocalizations.of(context)!;
    var rawUrl = _selectedIndex >= 0
        ? _options[_selectedIndex].url
        : VpnSubscriptionUrl.sanitizeUrl(_customController.text);
    if (rawUrl.isEmpty) {
      setState(() => _error = l10n.subUrlEmpty);
      return;
    }
    if (!SubscriptionUrlPolicy.isAllowed(rawUrl)) {
      setState(() => _error = l10n.subUrlScheme);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final own = _ownKey;
    if (_issueNew && own != null) {
      if (_replaceable.isNotEmpty && _replaceId == null) {
        setState(() {
          _sending = false;
          _error = l10n.subTvPickReplace;
        });
        return;
      }
      try {
        final issued = await _issuer.issue(
          own: own,
          idempotencyKey: _idempotencyKey,
          deviceName: _nameController.text.trim(),
          replaceKeyId: _replaceId,
        );
        rawUrl = issued.url;
      } on DeviceKeyIssueException catch (e) {
        if (!mounted) return;
        setState(() {
          _sending = false;
          if (e.failure == DeviceKeyIssueFailure.noFreeSlot) {
            _replaceable = e.replaceable;
            _replaceId = null;
            _error = l10n.subTvNoFreeSlot;
          } else if (e.failure == DeviceKeyIssueFailure.notAllowed) {
            _error = l10n.subTvIssueNotAllowed;
          } else {
            _error = l10n.subTvIssueUnavailable;
          }
        });
        return;
      }
    }
    try {
      final send = widget.sender ?? TvShareSender.sendUrl;
      await send(endpoint: widget.endpoint, subscriptionUrl: rawUrl);
      if (mounted) Navigator.of(context).pop(true);
    } on TvShareException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.kind == TvShareErrorKind.rejected
            ? l10n.subTvSendRejected
            : l10n.subTvSendUnreachable;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = l10n.subTvSendUnreachable;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    return RadioGroup<int>(
      groupValue: _selectedIndex,
      onChanged: (value) {
        if (_sending) return;
        setState(() {
          _selectedIndex = value ?? _selectedIndex;
          _error = null;
        });
      },
      child: SingleChildScrollView(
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
            Text(l10n.subTvSendTitle, style: AppTypography.h3),
            const SizedBox(height: 4),
            Text(
              l10n.subTvSendHint,
              style: AppTypography.bodySmall
                  .copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.subTvTargetAddress(widget.endpoint.displayAddress),
              style: AppTypography.labelMedium,
            ),
            if (!widget.endpoint.isPrivateNetwork) ...[
              const SizedBox(height: 4),
              Text(
                l10n.subTvTargetPublicWarning,
                style: AppTypography.bodySmall
                    .copyWith(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            for (var i = 0; i < _options.length; i++)
              FocusHighlightBox(
                borderRadius: BorderRadius.circular(12),
                child: RadioListTile<int>(
                  autofocus: i == 0,
                  value: i,
                  enabled: !_sending,
                  contentPadding: EdgeInsets.zero,
                  activeColor: brand,
                  title: Text(
                    _options[i].name.isEmpty
                        ? l10n.subDefaultTitle
                        : _options[i].name,
                    style: AppTypography.labelMedium,
                  ),
                ),
              ),
            if (_options.isNotEmpty)
              FocusHighlightBox(
                borderRadius: BorderRadius.circular(12),
                child: RadioListTile<int>(
                  value: -1,
                  enabled: !_sending,
                  contentPadding: EdgeInsets.zero,
                  activeColor: brand,
                  title: Text(
                    l10n.subTvSendOtherUrl,
                    style: AppTypography.labelMedium,
                  ),
                ),
              ),
            if (_selectedIndex == -1) ...[
              const SizedBox(height: 6),
              DpadSingleLineFieldScope(
                controller: _customController,
                child: TextField(
                  controller: _customController,
                  enabled: !_sending,
                  keyboardType: TextInputType.url,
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
                    suffixIcon: Tooltip(
                      message: l10n.subPasteTooltip,
                      child: IconButton(
                        onPressed: _sending ? null : _pasteCustom,
                        icon: const Icon(Icons.content_paste_rounded, size: 18),
                      ),
                    ),
                  ),
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                ),
              ),
            ],
            if (_ownKey != null) ...[
              const SizedBox(height: 8),
              FocusHighlightBox(
                borderRadius: BorderRadius.circular(12),
                child: CheckboxListTile(
                  value: _issueNew,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: brand,
                  title: Text(
                    l10n.subTvIssueNewTitle,
                    style: AppTypography.labelMedium,
                  ),
                  subtitle: Text(
                    l10n.subTvIssueNewHint,
                    style: AppTypography.caption
                        .copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  onChanged: _sending
                      ? null
                      : (v) => setState(() {
                            _issueNew = v ?? true;
                            _replaceable = const [];
                            _replaceId = null;
                            _error = null;
                          }),
                ),
              ),
              if (_issueNew)
                DpadSingleLineFieldScope(
                  controller: _nameController,
                  child: TextField(
                    controller: _nameController,
                    enabled: !_sending,
                    maxLength: 40,
                    decoration: InputDecoration(
                      labelText: l10n.subTvDeviceNameLabel,
                      hintText: l10n.subTvDeviceNameHint,
                    ),
                  ),
                ),
              if (_issueNew && _replaceable.isNotEmpty) ...[
                Text(l10n.subTvPickReplace, style: AppTypography.labelMedium),
                RadioGroup<int>(
                  groupValue: _replaceId,
                  onChanged: (value) {
                    if (_sending) return;
                    setState(() {
                      _replaceId = value;
                      _error = null;
                    });
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final device in _replaceable)
                        FocusHighlightBox(
                          borderRadius: BorderRadius.circular(12),
                          child: RadioListTile<int>(
                            value: device.id,
                            enabled: !_sending,
                            contentPadding: EdgeInsets.zero,
                            activeColor: brand,
                            title: Text(
                              device.alias,
                              style: AppTypography.bodySmall,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ] else if (_options.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                l10n.subTvSendOneDeviceNote,
                style: AppTypography.caption
                    .copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: AppTypography.bodySmall
                    .copyWith(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 52),
                shape: const StadiumBorder(),
              ),
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.tv_rounded),
              label: Text(l10n.subTvSendButton),
            ),
          ],
        ),
      ),
    );
  }
}
