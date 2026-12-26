import 'dart:async';
import 'dart:math' as math;

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/device_role_info.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../controllers/providers_controller.dart';
import '../controllers/share_receiver_controller.dart';
import '../services/tv_share_transport.dart';
import 'share_device_icon.dart';
import 'subscription_actions.dart';

/// Фабрика запуска приёмника (переопределяется в тестах).
typedef TvReceiverStarter = Future<TvShareReceiver> Function();

/// Показывает живой диалог приёма подписок (QR + автопоиск рядом + SAS).
///
/// Возвращает одиночный URL для старого протокола v1 либо `null`, если пакет
/// v2 уже был напрямую добавлен в [ProvidersController] или диалог закрыт.
Future<String?> showTvQrReceiveDialog(
  BuildContext context, {
  TvReceiverStarter? starter,
}) =>
    showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => TvQrReceiveDialog(starter: starter),
    );

/// Диалог приёма подписки на экране телевизора, ПК или телефона без камеры.
class TvQrReceiveDialog extends StatefulWidget {
  /// Создаёт диалог.
  const TvQrReceiveDialog({super.key, this.starter});

  /// Опциональный провайдер приёмника для тестов.
  final TvReceiverStarter? starter;

  @override
  State<TvQrReceiveDialog> createState() => _TvQrReceiveDialogState();
}

class _TvQrReceiveDialogState extends State<TvQrReceiveDialog> {
  ShareReceiverController? _controller;
  bool _popped = false;
  bool _isTv = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final l10n = AppLocalizations.of(context)!;
    ProvidersController? providers;
    try {
      providers = context.read<ProvidersController>();
    } catch (_) {
      providers = null;
    }
    _isTv = sl.isRegistered<AndroidShellChannel>() &&
        (sl<AndroidShellChannel>().cachedIsTelevision ?? false);
    final kind = DeviceRoleInfo.resolveKind(
      capabilities: PlatformCapabilities.current(),
      isTelevision: _isTv,
      shortestSide: MediaQuery.sizeOf(context).shortestSide,
    );
    final controller = ShareReceiverController(
      deviceName: shareDeviceDefaultName(l10n, kind),
      deviceKind: kind,
      providers: providers,
      starter: widget.starter,
      onConfirmDisclosure: (items, peerLabel) => mounted
          ? confirmIncomingSubscriptionBatch(
              context,
              sourceLabel:
                  peerLabel.isEmpty ? l10n.subShareDevicePhone : peerLabel,
              items: items,
            )
          : Future.value(false),
      enableDiscovery: widget.starter == null,
    );
    controller.addListener(_onControllerChanged);
    _controller = controller;
    unawaited(controller.start());
  }

  void _onControllerChanged() {
    final legacyUrl = _controller?.legacyReceivedUrl;
    if (legacyUrl != null && !_popped && mounted) {
      _popped = true;
      Navigator.of(context).pop<String>(legacyUrl);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerChanged);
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
                ReceiveStage.starting => const Padding(
                    key: ValueKey('rx-start'),
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ReceiveStage.error =>
                  _buildError(context, controller, l10n, theme),
                ReceiveStage.verifySas => ShareSasCodeView(
                    key: const ValueKey('rx-sas'),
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
                ReceiveStage.connected =>
                  _buildConnected(context, controller, l10n, theme, brand),
                ReceiveStage.waiting => _buildWaiting(
                    context,
                    controller,
                    l10n,
                    brand,
                    horizontal: horizontal,
                    screenHeight: screen.height,
                  ),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildError(
    BuildContext context,
    ShareReceiverController controller,
    AppLocalizations l10n,
    ThemeData theme,
  ) =>
      Column(
        key: const ValueKey('rx-err'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.subTvReceiveTitle,
              textAlign: TextAlign.center,
              style: AppTypography.h3,
            ),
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

  Widget _buildWaiting(
    BuildContext context,
    ShareReceiverController controller,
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
            label: l10n.subTvReceiveTitle,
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
            l10n.subTvReceiveTitle,
            textAlign: horizontal ? TextAlign.start : TextAlign.center,
            style: AppTypography.h3.copyWith(color: palette.textPrimary),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.subTvReceiveHint,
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
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: brand,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n.subTvReceiveWaiting,
                  style: AppTypography.caption.copyWith(
                    color: brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (PlatformCapabilities.current().isWindows) ...[
          const SizedBox(height: 10),
          Text(
            l10n.subShareWindowsFirewallHint,
            textAlign: horizontal ? TextAlign.start : TextAlign.center,
            style: AppTypography.caption.copyWith(color: palette.textSecondary),
          ),
        ],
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
        key: const ValueKey('rx-wait'),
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
      key: const ValueKey('rx-wait'),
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

  Widget _buildConnected(
    BuildContext context,
    ShareReceiverController controller,
    AppLocalizations l10n,
    ThemeData theme,
    Color brand,
  ) {
    final palette = context.palette;
    final peer = controller.peerName.isEmpty
        ? shareDeviceDefaultName(l10n, controller.peerKind)
        : controller.peerName;
    return Column(
      key: const ValueKey('rx-conn'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(shareDeviceIcon(controller.peerKind), size: 20, color: brand),
            const SizedBox(width: 8),
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  l10n.subShareConnectedTo(peer),
                  style: AppTypography.h3.copyWith(color: palette.textPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (controller.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              l10n.subSharePickOnSenderHint,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall
                  .copyWith(color: palette.textSecondary),
            ),
          )
        else
          for (final item in controller.items)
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
                    status: item.status,
                    errorCode: item.errorCode,
                  ),
                ],
              ),
            ),
        const SizedBox(height: 16),
        FilledButton(
          autofocus: true,
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: controller.isReceivingBatch
              ? null
              : () => Navigator.of(context).pop(),
          child: Text(
            controller.hasImportedAny ? l10n.actionDone : l10n.actionClose,
          ),
        ),
        if (!controller.isReceivingBatch && controller.items.isNotEmpty) ...[
          const SizedBox(height: 6),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: controller.receiveMore,
            child: Text(l10n.subShareReceiveMore),
          ),
        ],
      ],
    );
  }
}
