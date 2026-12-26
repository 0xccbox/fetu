/// Диалог раздачи выбранных провайдеров по QR (`m=pull`) и автопоиску рядом.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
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
      builder: (_) => SharePullQrDialog(items: items, starter: starter),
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
    final screen = MediaQuery.sizeOf(context);
    final horizontal = screen.width >= 600;
    final narrow = AppBreakpoints.isCompact(screen.width);
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: narrow ? 16 : 32,
        vertical: 16,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: horizontal ? 620 : 360,
          maxHeight: screen.height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(horizontal ? 24 : 20),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => AnimatedSwitcher(
              duration: AppMotion.fast,
              child: switch (controller.stage) {
                PullShareStage.starting => const Padding(
                    key: ValueKey('pull-start'),
                    padding: EdgeInsets.symmetric(vertical: 40),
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
                    brand,
                    horizontal: horizontal,
                    screenHeight: screen.height,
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
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              FilledButton(
                autofocus: true,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(112, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => unawaited(controller.retry()),
                child: Text(l10n.subShareRetry),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(112, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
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
    Color brand, {
    required bool horizontal,
    required double screenHeight,
  }) {
    final palette = context.palette;
    final qrDim = math
        .min(
          horizontal ? 216.0 : 196.0,
          screenHeight * (horizontal ? 0.44 : 0.34),
        )
        .clamp(124.0, 216.0);
    final qrCard = controller.qrPayload == null
        ? const SizedBox.shrink()
        : Semantics(
            image: true,
            label: l10n.subSharePullTitle,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.border),
              ),
              child: SizedBox.square(
                dimension: qrDim,
                child: QrImageView(
                  data: controller.qrPayload!,
                  version: QrVersions.auto,
                  size: qrDim,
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

    final info = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          horizontal ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.subSharePullTitle,
            textAlign: horizontal ? TextAlign.start : TextAlign.center,
            style: AppTypography.h3.copyWith(color: palette.textPrimary),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.subSharePullHint,
          textAlign: horizontal ? TextAlign.start : TextAlign.center,
          style: AppTypography.bodySmall.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: brand.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_tethering_rounded, size: 14, color: brand),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  l10n.subSharePullCount(widget.items.length),
                  style: AppTypography.caption.copyWith(
                    color: brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        OutlinedButton(
          autofocus: true,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(120, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
      ],
    );

    if (horizontal) {
      return Row(
        key: const ValueKey('pull-wait'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (controller.qrPayload != null) ...[
            qrCard,
            const SizedBox(width: 24),
          ],
          Expanded(child: info),
        ],
      );
    }
    return Column(
      key: const ValueKey('pull-wait'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (controller.qrPayload != null) ...[
          qrCard,
          const SizedBox(height: 16),
        ],
        info,
      ],
    );
  }

  Widget _progressBody(
    BuildContext context,
    SharePullHostController controller,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final palette = context.palette;
    final interrupted = controller.stage == PullShareStage.interrupted;
    final done = controller.stage == PullShareStage.done;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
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
            style: AppTypography.h3.copyWith(color: palette.textPrimary),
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
                    style: AppTypography.labelMedium.copyWith(
                      color: palette.textPrimary,
                    ),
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
        const SizedBox(height: 16),
        if (interrupted) ...[
          FilledButton(
            autofocus: true,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: shape,
            ),
            onPressed: () => unawaited(controller.retry()),
            child: Text(l10n.subShareRetry),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: shape,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.actionClose),
          ),
        ] else
          FilledButton(
            autofocus: true,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: shape,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(done ? l10n.actionDone : l10n.actionClose),
          ),
      ],
    );
  }
}
