import 'dart:async';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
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
    builder: (_) => TvSendSubscriptionSheet(
      endpoint: endpoint,
      nearbyDevice: nearbyDevice,
      initialSelectedIds: initialSelectedIds,
      sender: sender,
      sessionConnector: sessionConnector,
      issuer: issuer,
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
  TvSendSessionController? _controller;
  String? _savedBundleCode;

  ShareDeviceKind get _targetKind =>
      widget.endpoint?.deviceKind ??
      widget.nearbyDevice?.kind ??
      ShareDeviceKind.tv;

  String _targetName(AppLocalizations l10n, SharePeerHello? hello) {
    final fromHello = hello?.name.trim() ?? '';
    if (fromHello.isNotEmpty) return fromHello;
    final fromNearby = widget.nearbyDevice?.name.trim() ?? '';
    if (fromNearby.isNotEmpty) return fromNearby;
    final fromEndpoint = widget.endpoint?.deviceName.trim() ?? '';
    if (fromEndpoint.isNotEmpty) return fromEndpoint;
    return shareDeviceDefaultName(l10n, _targetKind);
  }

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
    _controller = controller;
    unawaited(controller.connectIfLive());
  }

  @override
  void dispose() {
    _controller?.dispose();
    _customController.dispose();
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
    final l10n = AppLocalizations.of(context)!;
    final closeAfter = await _controller!.send(
      customUrlRaw: _customController.text,
      deviceName: _targetName(l10n, _controller!.remoteHello),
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
    if (!mounted || status == SubscriptionBundleExportStatus.cancelled) return;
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
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;
    final brand = AppColors.brandFor(brightness);
    final errorColor = AppColors.errorFor(brightness);
    final sendLabel = _targetKind == ShareDeviceKind.tv
        ? l10n.subTvSendButton
        : l10n.subShareSendToDeviceButton;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final actionShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.needsPublicHostConfirm) {
          return TvSendPublicHostGate(
            title: shareSendTitle(l10n, _targetKind),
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
        final targetName = _targetName(l10n, controller.remoteHello);

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 18 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          shareSendTitle(l10n, _targetKind),
                          style: AppTypography.h3.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (controller.options.length > 1 && !controller.customMode)
                      FocusHighlightBox(
                        borderRadius: BorderRadius.circular(12),
                        child: TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ).copyWith(
                            side: const WidgetStatePropertyAll(BorderSide.none),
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
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TvSendTargetStatusPill(
                    kind: _targetKind,
                    label: controller.sessionConnected
                        ? l10n.subShareConnectedTo(targetName)
                        : targetName,
                    connected: controller.sessionConnected,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!controller.customMode)
                          for (final provider in controller.options)
                            ShareProviderTile(
                              provider: provider,
                              selected:
                                  controller.selectedIds.contains(provider.id),
                              enabled: !controller.sending,
                              willUpdate: controller.willUpdate(provider),
                              status: controller.statusOf(provider.id),
                              errorCode: controller.errorCodeOf(provider.id),
                              onChanged: (checked) => controller.toggleProvider(
                                provider.id,
                                checked,
                              ),
                            ),
                        if (controller.customMode)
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
                        if (controller.replaceable.isNotEmpty)
                          TvSendReplaceSlotSection(controller: controller),
                        if (_savedBundleCode != null) ...[
                          const SizedBox(height: 10),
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
                  const SizedBox(height: 10),
                  Text(
                    _errorMessage(l10n, controller),
                    style: AppTypography.bodySmall.copyWith(color: errorColor),
                  ),
                ],
                const SizedBox(height: 14),
                if (controller.didSendBatch) ...[
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 52),
                      shape: actionShape,
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l10n.actionDone),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: actionShape,
                    ),
                    onPressed: controller.sending ? null : _send,
                    child: Text(sendLabel),
                  ),
                ] else ...[
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 52),
                      shape: actionShape,
                    ),
                    onPressed: controller.sending ? null : _send,
                    icon: controller.sending
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onBrandFor(brightness),
                            ),
                          )
                        : Icon(shareDeviceIcon(_targetKind), size: 19),
                    label: Text(sendLabel),
                  ),
                  if (controller.options.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 44),
                        foregroundColor: palette.textSecondary,
                        shape: actionShape,
                      ),
                      onPressed: controller.sending
                          ? null
                          : () =>
                              controller.setCustomMode(!controller.customMode),
                      icon: Icon(
                        controller.customMode
                            ? Icons.list_rounded
                            : Icons.link_rounded,
                        size: 18,
                      ),
                      label: Text(
                        controller.customMode
                            ? l10n.subShareBackToList
                            : l10n.subShareManualLink,
                        style: AppTypography.labelMedium,
                      ),
                    ),
                  ],
                  if (controller.error != null &&
                      controller.options.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        shape: actionShape,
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
