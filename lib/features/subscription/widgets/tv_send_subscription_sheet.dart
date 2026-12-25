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
import 'package:provider/provider.dart';

import '../controllers/providers_controller.dart';
import '../controllers/tv_send_session_controller.dart';
import '../models/share_models.dart';
import '../services/device_key_issuer.dart';
import '../services/lan_share_session.dart';
import '../services/share_provider_labels.dart';
import '../services/subscription_url_policy.dart';
import '../services/tv_share_protocol.dart';
import '../services/vpn_subscription_url.dart';
import 'bundle_passphrase_sheet.dart';
import 'share_device_icon.dart';
import 'share_provider_tile.dart';
import 'tv_send_options_section.dart';

export '../controllers/tv_send_session_controller.dart' show TvUrlSenderFn;

/// Открывает живую шторку выбора провайдеров и отправки на ТВ/ПК/телефон.
Future<bool> showTvSendSubscriptionSheet(
  BuildContext context, {
  TvShareEndpoint? endpoint,
  NearbyShareDevice? nearbyDevice,
  Set<String>? initialSelectedIds,
  TvUrlSenderFn? sender,
  Future<EncryptedShareSession> Function()? sessionConnector,
  DeviceKeyIssuer? issuer,
}) async {
  assert(endpoint != null || nearbyDevice != null);
  final sent = await showAppSheet<bool>(
    context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => FetuSensitiveContent(
      child: TvSendSubscriptionSheet(
        endpoint: endpoint,
        nearbyDevice: nearbyDevice,
        initialSelectedIds: initialSelectedIds,
        sender: sender,
        sessionConnector: sessionConnector,
        issuer: issuer,
      ),
    ),
  );
  return sent ?? false;
}

/// Тонкая шторка отправки одного или нескольких провайдеров по `FTV2` / v1.
class TvSendSubscriptionSheet extends StatefulWidget {
  /// Создаёт шторку для [endpoint] (QR) или [nearbyDevice] (автопоиск рядом).
  const TvSendSubscriptionSheet({
    super.key,
    this.endpoint,
    this.nearbyDevice,
    this.initialSelectedIds,
    this.sender,
    this.sessionConnector,
    this.issuer,
  });

  /// Данные приёмника из QR-кода.
  final TvShareEndpoint? endpoint;

  /// Найденное в домашней сети устройство.
  final NearbyShareDevice? nearbyDevice;

  /// Предварительно отмеченные ID провайдеров.
  final Set<String>? initialSelectedIds;

  /// Опциональный отправитель для тестов и старого режима v1.
  final TvUrlSenderFn? sender;

  /// Опциональный поставщик открытой сессии `FTV2` (для widget-тестов).
  final Future<EncryptedShareSession> Function()? sessionConnector;

  /// Опциональный клиент выдачи отдельных ключей.
  final DeviceKeyIssuer? issuer;

  @override
  State<TvSendSubscriptionSheet> createState() =>
      _TvSendSubscriptionSheetState();
}

class _TvSendSubscriptionSheetState extends State<TvSendSubscriptionSheet> {
  final _customController = TextEditingController();
  final _nameController = TextEditingController();
  TvSendSessionController? _controller;
  String? _lastPeerName;
  bool _userEditedName = false;
  String? _savedBundleCode;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final l10n = AppLocalizations.of(context)!;
    final isTv = sl.isRegistered<AndroidShellChannel>() &&
        (sl<AndroidShellChannel>().cachedIsTelevision ?? false);
    final myKind = DeviceRoleInfo.resolveKind(
      capabilities: PlatformCapabilities.current(),
      isTelevision: isTv,
      shortestSide: MediaQuery.sizeOf(context).shortestSide,
    );
    final targetKind = widget.endpoint?.deviceKind ??
        widget.nearbyDevice?.kind ??
        ShareDeviceKind.tv;
    _nameController.text = shareDeviceDefaultName(l10n, targetKind);

    final controller = TvSendSessionController(
      options: _collectOptions(),
      localName: shareDeviceDefaultName(l10n, myKind),
      localKind: myKind,
      endpoint: widget.endpoint,
      nearbyDevice: widget.nearbyDevice,
      initialSelectedIds: widget.initialSelectedIds,
      sender: widget.sender,
      sessionConnector: widget.sessionConnector,
      issuer: widget.issuer,
    );
    controller.addListener(_syncRemoteName);
    _controller = controller;
    unawaited(controller.connectIfLive());
  }

  void _syncRemoteName() {
    if (_userEditedName || _lastPeerName != null) return;
    final name = _controller?.remoteHello?.name.trim() ?? '';
    if (name.isNotEmpty) {
      _lastPeerName = name;
      _nameController.text = name;
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_syncRemoteName);
    _controller?.dispose();
    _customController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  List<ShareableProvider> _collectOptions() {
    try {
      return collectShareableProviders(context.read<ProvidersController>());
    } catch (_) {
      return const <ShareableProvider>[];
    }
  }

  String _errorMessage(AppLocalizations l10n, TvSendSessionController c) =>
      switch (c.error!) {
        TvSendError.emptyUrl => l10n.subUrlEmpty,
        TvSendError.invalidScheme => l10n.subUrlScheme,
        TvSendError.noneSelected => l10n.subSharePickAtLeastOne,
        TvSendError.noFreeSlot => l10n.subTvNoFreeSlot,
        TvSendError.pickReplace => l10n.subTvPickReplace,
        TvSendError.issueNotAllowed => l10n.subTvIssueNotAllowed,
        TvSendError.issueUnavailable => l10n.subTvIssueUnavailable,
        TvSendError.rejected => l10n.subTvSendRejected,
        TvSendError.sasDeclined => l10n.subShareSasDeclined,
        TvSendError.sasTimeout => l10n.subShareSasTimeout,
        TvSendError.network => shareNetworkDiagnosisMessage(l10n, c.diagnosis),
      };

  Future<void> _pasteCustom() async {
    final url = await SubscriptionUrlPolicy.readFromClipboard();
    if (!mounted) return;
    if (url == null) {
      AppNoticeHost.show(
        context,
        AppNoticeData(
          message: AppLocalizations.of(context)!.subClipboardEmpty,
          tone: AppNoticeTone.warning,
        ),
      );
      return;
    }
    _controller!.setCustomMode(true);
    _customController.text = url;
  }

  Future<void> _send() async {
    final closeAfter = await _controller!.send(
      customUrlRaw: _customController.text,
      deviceName: _nameController.text,
    );
    if (closeAfter && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _saveAsBundle() async {
    final l10n = AppLocalizations.of(context)!;
    final items = _controller!.selectedForBundle(_customController.text);
    if (items == null) return;
    final created = await showBundleExportSheet(context, items: items);
    if (created == null || !mounted) return;
    final status = await exportSubscriptionBundleFile(
      contents: created.contents,
    );
    if (!mounted) return;
    if (status == SubscriptionBundleExportStatus.cancelled) return;
    final ok = status != SubscriptionBundleExportStatus.failed;
    if (ok) setState(() => _savedBundleCode = created.code);
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: switch (status) {
          SubscriptionBundleExportStatus.saved => l10n.subBundleSaved,
          SubscriptionBundleExportStatus.unconfirmed =>
            l10n.subBundleSavedUnconfirmed,
          SubscriptionBundleExportStatus.failed => l10n.subBundleCreateFailed,
          SubscriptionBundleExportStatus.cancelled => '',
        },
        tone: ok ? AppNoticeTone.success : AppNoticeTone.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final targetKind = widget.endpoint?.deviceKind ??
        widget.nearbyDevice?.kind ??
        ShareDeviceKind.tv;
    final targetLabel = widget.endpoint?.allHostsDisplay ??
        (widget.nearbyDevice?.name.isNotEmpty == true
            ? widget.nearbyDevice!.name
            : shareDeviceDefaultName(l10n, targetKind));
    final sendLabel = targetKind == ShareDeviceKind.tv
        ? l10n.subTvSendButton
        : l10n.subShareSendToDeviceButton;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.needsPublicHostConfirm) {
          return TvSendPublicHostGate(
            hostsDisplay: widget.endpoint!.allHostsDisplay,
            onCancel: () => Navigator.of(context).pop(false),
            onConfirm: () => unawaited(controller.confirmPublicHost()),
          );
        }
        if (controller.sasCode != null) {
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
            child: ShareSasCodeView(
              code: controller.sasCode!,
              title: l10n.subShareSasTitle,
              hint: l10n.subShareSasHintSender,
              confirmLabel: l10n.subShareSasConfirm,
              cancelLabel: l10n.actionCancel,
              waitingRemote: controller.waitingSasApproval,
              onConfirm: () => unawaited(controller.confirmSas()),
              onCancel: () {
                unawaited(controller.cancelSas());
                Navigator.of(context).pop(false);
              },
            ),
          );
        }

        final allSelected = controller.options.isNotEmpty &&
            controller.selectedIds.length == controller.options.length;
        final hello = controller.remoteHello;
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child:
                            Text(l10n.subTvSendTitle, style: AppTypography.h3),
                      ),
                    ),
                    if (controller.options.length > 1)
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: controller.sending
                            ? null
                            : controller.toggleSelectAll,
                        child: Text(
                          allSelected
                              ? l10n.subShareClearSelection
                              : l10n.subShareSelectAll,
                        ),
                      ),
                  ],
                ),
                Text(
                  l10n.subTvSendHint,
                  style: AppTypography.bodySmall
                      .copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                Text(
                  hello != null
                      ? '${l10n.subShareConnectedTo(hello.name.isEmpty ? targetLabel : hello.name)} · ${l10n.subShareFreeSlots(hello.freeSlots)}'
                      : l10n.subTvTargetAddress(targetLabel),
                  style: AppTypography.caption.copyWith(
                    color: controller.sessionConnected
                        ? brand
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final provider in controller.options)
                          ShareProviderTile(
                            provider: provider,
                            selected: !controller.customMode &&
                                controller.selectedIds.contains(provider.id),
                            enabled: !controller.sending,
                            willUpdate: controller.willUpdate(provider),
                            status: controller.statusOf(provider.id),
                            errorCode: controller.errorCodeOf(provider.id),
                            onChanged: (checked) =>
                                controller.toggleProvider(provider.id, checked),
                          ),
                        if (controller.options.isNotEmpty)
                          FocusHighlightBox(
                            borderRadius: BorderRadius.circular(12),
                            child: CheckboxListTile(
                              value: controller.customMode,
                              enabled: !controller.sending,
                              activeColor: brand,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(
                                l10n.subTvSendOtherUrl,
                                style: AppTypography.labelMedium,
                              ),
                              onChanged: (v) =>
                                  controller.setCustomMode(v ?? false),
                            ),
                          ),
                        if (controller.customMode) ...[
                          const SizedBox(height: 6),
                          DpadSingleLineFieldScope(
                            controller: _customController,
                            child: TextField(
                              controller: _customController,
                              enabled: !controller.sending,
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
                                    onPressed: controller.sending
                                        ? null
                                        : _pasteCustom,
                                    icon: const Icon(
                                      Icons.content_paste_rounded,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ),
                              onChanged: (_) => controller.clearError(),
                            ),
                          ),
                        ],
                        if (controller.hasSelectedOwnKey)
                          TvSendOwnKeyOptions(
                            controller: controller,
                            nameController: _nameController,
                            onNameEdited: () => _userEditedName = true,
                          ),
                        if (_savedBundleCode != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            l10n.subBundleCodeReminder(_savedBundleCode!),
                            style: AppTypography.caption.copyWith(
                              fontFamily: AppTypography.monoFamily,
                              color: brand,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (controller.error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage(l10n, controller),
                    style: AppTypography.bodySmall
                        .copyWith(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 12),
                if (controller.didSendBatch) ...[
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 52),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l10n.actionDone),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    style:
                        TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    onPressed: controller.sending ? null : _send,
                    child: Text(sendLabel),
                  ),
                ] else ...[
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 52),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: controller.sending ? null : _send,
                    icon: controller.sending
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.colorScheme.onPrimary,
                            ),
                          )
                        : Icon(shareDeviceIcon(targetKind), size: 19),
                    label: Text(sendLabel),
                  ),
                  if (controller.error != null &&
                      controller.options.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: controller.sending ? null : _saveAsBundle,
                      icon: const Icon(Icons.lock_outline_rounded, size: 18),
                      label: Text(l10n.subBundleSaveButton),
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
