import 'dart:async';
import 'dart:math' as math;

import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/tv_share_transport.dart';

/// Фабрика запуска приёмника (переопределяется в тестах).
typedef TvReceiverStarter = Future<TvShareReceiver> Function();

/// Показывает диалог с QR-кодом на экране телевизора и возвращает полученный URL.
Future<String?> showTvQrReceiveDialog(
  BuildContext context, {
  TvReceiverStarter? starter,
}) =>
    showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (_) => FetuSensitiveContent(
        child: TvQrReceiveDialog(starter: starter),
      ),
    );

/// Диалог приёма подписки с телефона по QR-коду на экране телевизора.
class TvQrReceiveDialog extends StatefulWidget {
  /// Создаёт диалог.
  const TvQrReceiveDialog({super.key, this.starter});

  /// Опциональный провайдер приёмника для тестов.
  final TvReceiverStarter? starter;

  @override
  State<TvQrReceiveDialog> createState() => _TvQrReceiveDialogState();
}

class _TvQrReceiveDialogState extends State<TvQrReceiveDialog> {
  TvShareReceiver? _receiver;
  String? _qrPayload;
  String? _error;
  bool _starting = true;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    unawaited(_startReceiver());
  }

  @override
  void dispose() {
    unawaited(_receiver?.close());
    super.dispose();
  }

  Future<void> _startReceiver() async {
    try {
      final receiver = await (widget.starter ?? TvShareReceiver.start)();
      if (!mounted) {
        await receiver.close();
        return;
      }
      setState(() {
        _receiver = receiver;
        _qrPayload = receiver.qrPayload;
        _starting = false;
      });
      final receivedUrl = await receiver.waitForUrl();
      if (mounted) {
        Navigator.of(context).pop<String>(receivedUrl);
      }
    } on TvShareException catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      setState(() {
        _starting = false;
        _error = e.kind == TvShareErrorKind.noLocalNetwork
            ? l10n.subTvReceiveNoNetwork
            : l10n.subErrorNetwork;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = AppLocalizations.of(context)!.subTvReceiveNoNetwork;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final width = MediaQuery.sizeOf(context).width;
    final narrow = AppBreakpoints.isCompact(width);
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: narrow ? 16 : 40,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            narrow ? 18 : 24,
            20,
            narrow ? 18 : 24,
            16,
          ),
          child: Column(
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
              const SizedBox(height: 16),
              if (_starting)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: CircularProgressIndicator(),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.errorFor(theme.brightness),
                    ),
                  ),
                )
              else if (_qrPayload != null) ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    final available = constraints.maxWidth.isFinite
                        ? constraints.maxWidth - 32
                        : 200.0;
                    final qrSize = math.max(120.0, math.min(200.0, available));
                    return Semantics(
                      image: true,
                      label: l10n.subTvReceiveTitle,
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
                            data: _qrPayload!,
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
                const SizedBox(height: 16),
                Text(
                  l10n.subTvReceiveHint,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall
                      .copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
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
              ],
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  autofocus: true,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.actionCancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
