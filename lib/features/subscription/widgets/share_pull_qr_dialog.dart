/// Диалог раздачи выбранных провайдеров по QR (`m=pull`) и автопоиску рядом.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../controllers/share_sender_controller.dart';
import '../models/share_models.dart';
import '../services/tv_share_transport.dart';
import 'share_device_icon.dart';

/// Открывает диалог раздачи [items] через QR и автопоиск рядом.
Future<void> showSharePullQrDialog(
  BuildContext context, {
  required List<ShareItemPayload> items,
  Future<TvShareReceiver> Function()? starter,
}) =>
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => FetuSensitiveContent(
        child: SharePullQrDialog(items: items, starter: starter),
      ),
    );

/// Диалог, показывающий одноразовый QR раздачи выбранных провайдеров.
class SharePullQrDialog extends StatefulWidget {
  /// Создаёт диалог.
  const SharePullQrDialog({
    super.key,
    required this.items,
    this.starter,
  });

  /// Провайдеры для передачи сканирующему устройству.
  final List<ShareItemPayload> items;

  /// Переопределение запуска сервера (тесты).
  final Future<TvShareReceiver> Function()? starter;

  @override
  State<SharePullQrDialog> createState() => _SharePullQrDialogState();
}

class _SharePullQrDialogState extends State<SharePullQrDialog> {
  SharePullHostController? _controller;
  bool _isTv = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final l10n = AppLocalizations.of(context)!;
    _isTv = sl.isRegistered<AndroidShellChannel>() &&
        (sl<AndroidShellChannel>().cachedIsTelevision ?? false);
    final kind = DeviceRoleInfo.resolveKind(
      capabilities: PlatformCapabilities.current(),
      isTelevision: _isTv,
      shortestSide: MediaQuery.sizeOf(context).shortestSide,
    );
    final controller = SharePullHostController(
      deviceName: shareDeviceDefaultName(l10n, kind),
      deviceKind: kind,
      selectedItems: widget.items,
      starter: widget.starter,
      enableDiscovery: widget.starter == null,
    );
    _controller = controller;
    unawaited(controller.start());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final narrow = AppBreakpoints.isCompact(MediaQuery.sizeOf(context).width);
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: narrow ? 16 : 36,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: _isTv ? 480 : 380),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            narrow ? 18 : 24,
            20,
            narrow ? 18 : 24,
            16,
          ),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => AnimatedSwitcher(
              duration: AppMotion.fast,
              child: switch (controller.stage) {
                PullShareStage.starting => const Padding(
                    key: ValueKey('pull-start'),
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                PullShareStage.error =>
                  _errorBody(context, controller, l10n, theme),
                PullShareStage.verifySas => ShareSasCodeView(
                    key: const ValueKey('pull-sas'),
                    code: controller.sasCode ?? '',
                    title: l10n.subShareSasTitle,
                    hint: l10n.subShareSasHintReceiver(
                      controller.peerName.isEmpty
                          ? shareDeviceDefaultName(l10n, controller.peerKind)
                          : controller.peerName,
                    ),
                    confirmLabel: l10n.subShareSasApprove,
                    cancelLabel: l10n.actionCancel,
                    waitingRemote: controller.waitingSasApproval,
                    onConfirm: () => unawaited(controller.approveSas()),
                    onCancel: () => unawaited(controller.rejectSas()),
                  ),
                PullShareStage.waiting => _waitingBody(
                    context,
                    controller,
                    l10n,
                    theme,
                    brand,
                  ),
                PullShareStage.sending ||
                PullShareStage.done ||
                PullShareStage.interrupted =>
                  _progressBody(context, controller, l10n, theme),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _errorBody(
    BuildContext context,
    SharePullHostController controller,
    AppLocalizations l10n,
    ThemeData theme,
  ) =>
      Column(
        key: const ValueKey('pull-err'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.subSharePullTitle, style: AppTypography.h3),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.subTvReceiveNoNetwork,
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall
                .copyWith(color: AppColors.errorFor(theme.brightness)),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton(
                autofocus: true,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => unawaited(controller.retry()),
                child: Text(l10n.subShareRetry),
              ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.actionClose),
              ),
            ],
          ),
        ],
      );

  Widget _waitingBody(
    BuildContext context,
    SharePullHostController controller,
    AppLocalizations l10n,
    ThemeData theme,
    Color brand,
  ) =>
      Column(
        key: const ValueKey('pull-wait'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.subSharePullTitle,
              textAlign: TextAlign.center,
              style: AppTypography.h3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            l10n.subSharePullCount(widget.items.length),
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: brand),
          ),
          const SizedBox(height: 14),
          if (controller.qrPayload != null)
            LayoutBuilder(
              builder: (context, constraints) {
                final cap = _isTv ? 280.0 : 200.0;
                final available = constraints.maxWidth.isFinite
                    ? constraints.maxWidth - 32
                    : cap;
                final qrSize = math.max(120.0, math.min(cap, available));
                return Semantics(
                  image: true,
                  label: l10n.subSharePullTitle,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: qrSize,
                      child: QrImageView(
                        data: controller.qrPayload!,
                        version: QrVersions.auto,
                        size: qrSize,
                        backgroundColor: AppColors.white,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: AppColors.lightTextPrimary,
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 14),
          Text(
            l10n.subSharePullHint,
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall
                .copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.wifi_tethering_rounded, size: 14, color: brand),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  l10n.subShareVisibleNearby,
                  style: AppTypography.caption.copyWith(color: brand),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              autofocus: true,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.actionCancel),
            ),
          ),
        ],
      );

  Widget _progressBody(
    BuildContext context,
    SharePullHostController controller,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final interrupted = controller.stage == PullShareStage.interrupted;
    final done = controller.stage == PullShareStage.done;
    return Column(
      key: const ValueKey('pull-prog'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            done ? l10n.subShareDoneTitle : l10n.subShareSendingTitle,
            textAlign: TextAlign.center,
            style: AppTypography.h3,
          ),
        ),
        if (interrupted) ...[
          const SizedBox(height: 8),
          Text(
            l10n.subShareInterrupted,
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall
                .copyWith(color: AppColors.warningFor(theme.brightness)),
          ),
        ],
        const SizedBox(height: 14),
        for (final item in widget.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.name.isEmpty ? l10n.subDefaultTitle : item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelMedium,
                  ),
                ),
                const SizedBox(width: 8),
                ShareStatusChip(
                  status: controller.statusOf(item.id),
                  errorCode: controller.errorCodeOf(item.id),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        if (interrupted) ...[
          FilledButton(
            autofocus: true,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
            ),
            onPressed: () => unawaited(controller.retry()),
            child: Text(l10n.subShareRetry),
          ),
          const SizedBox(height: 6),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.actionClose),
          ),
        ] else
          FilledButton(
            autofocus: true,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(done ? l10n.actionDone : l10n.actionClose),
          ),
      ],
    );
  }
}
