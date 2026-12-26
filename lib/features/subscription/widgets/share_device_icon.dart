/// Тонкие визуальные хелперы для устройств и статусов обмена подписками.
library;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/share_models.dart';

/// Иконка для типа устройства (`tv`, `pc`, `tab`, `ph`).
IconData shareDeviceIcon(ShareDeviceKind kind) => switch (kind) {
      ShareDeviceKind.tv => Icons.tv_rounded,
      ShareDeviceKind.desktop => Icons.computer_rounded,
      ShareDeviceKind.tablet => Icons.tablet_mac_rounded,
      ShareDeviceKind.phone => Icons.smartphone_rounded,
    };

/// Короткое название устройства по умолчанию на языке пользователя.
String shareDeviceDefaultName(AppLocalizations l10n, ShareDeviceKind kind) =>
    switch (kind) {
      ShareDeviceKind.tv => l10n.subShareDeviceTv,
      ShareDeviceKind.desktop => l10n.subShareDeviceDesktop,
      ShareDeviceKind.tablet => l10n.subShareDeviceTablet,
      ShareDeviceKind.phone => l10n.subShareDevicePhone,
    };

/// Заголовок шторки отправки под реальный тип принимающего устройства.
String shareSendTitle(AppLocalizations l10n, ShareDeviceKind kind) =>
    switch (kind) {
      ShareDeviceKind.tv => l10n.subTvSendTitle,
      ShareDeviceKind.desktop => l10n.subShareSendTitleDesktop,
      ShareDeviceKind.tablet => l10n.subShareSendTitleTablet,
      ShareDeviceKind.phone => l10n.subShareSendTitlePhone,
    };

/// Короткий совет по факту диагностики локальной сети.
String shareNetworkDiagnosisMessage(
  AppLocalizations l10n,
  ShareNetworkDiagnosis diagnosis,
) =>
    switch (diagnosis) {
      ShareNetworkDiagnosis.offline => l10n.subShareDiagOffline,
      ShareNetworkDiagnosis.cellularOnly => l10n.subShareDiagCellular,
      ShareNetworkDiagnosis.vpnActive => l10n.subShareDiagVpn,
      ShareNetworkDiagnosis.isolatedOrFirewall => l10n.subShareDiagIsolated,
      ShareNetworkDiagnosis.unknown => l10n.subTvSendUnreachable,
    };

/// Маленькая спокойная строка статуса доставки одного провайдера.
class ShareStatusChip extends StatelessWidget {
  /// Создаёт чип статуса.
  const ShareStatusChip({super.key, required this.status, this.errorCode});

  /// Текущий статус провайдера.
  final ShareItemStatus status;

  /// Короткий код ошибки (например, `cancelled` для нейтральной отмены).
  final String? errorCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final isCancelled =
        status == ShareItemStatus.failed && errorCode == 'cancelled';
    final (label, color, icon) = isCancelled
        ? (
            l10n.subShareStatusCancelled,
            scheme.onSurfaceVariant,
            Icons.block_rounded,
          )
        : switch (status) {
            ShareItemStatus.pending => (
                l10n.subShareStatusWaiting,
                scheme.onSurfaceVariant,
                Icons.schedule_rounded,
              ),
            ShareItemStatus.loading => (
                l10n.subShareStatusLoading,
                AppColors.brandFor(brightness),
                Icons.sync_rounded,
              ),
            ShareItemStatus.added => (
                l10n.subShareStatusAdded,
                AppColors.brandFor(brightness),
                Icons.check_circle_rounded,
              ),
            ShareItemStatus.updated => (
                l10n.subShareStatusUpdated,
                AppColors.brandFor(brightness),
                Icons.check_circle_outline_rounded,
              ),
            ShareItemStatus.limitReached => (
                l10n.subShareStatusLimit,
                AppColors.warningFor(brightness),
                Icons.warning_amber_rounded,
              ),
            ShareItemStatus.failed => (
                l10n.subShareStatusFailed,
                AppColors.errorFor(brightness),
                Icons.error_outline_rounded,
              ),
          };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (status == ShareItemStatus.loading)
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 1.8, color: color),
          )
        else
          Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Компактная плашка с большим 4-значным кодом проверки (SAS).
class ShareSasCodeView extends StatelessWidget {
  /// Создаёт отображение 4-значного кода.
  const ShareSasCodeView({
    super.key,
    required this.code,
    required this.title,
    required this.hint,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.onConfirm,
    required this.onCancel,
    this.waitingRemote = false,
  });

  /// 4 цифры кода (пример: `4829`).
  final String code;

  /// Короткий заголовок (пример: «Сверьте код»).
  final String title;

  /// Короткая подсказка.
  final String hint;

  /// Подпись кнопки подтверждения.
  final String confirmLabel;

  /// Подпись кнопки отмены.
  final String cancelLabel;

  /// Колбэк подтверждения.
  final VoidCallback onConfirm;

  /// Колбэк отмены.
  final VoidCallback onCancel;

  /// Подтвердил ли уже локальный пользователь и ждёт второго экрана.
  final bool waitingRemote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final spaced = code.length == 4
        ? '${code.substring(0, 2)}  ${code.substring(2)}'
        : code;
    final spokenDigits = code.split('').join(' ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child:
              Text(title, textAlign: TextAlign.center, style: AppTypography.h3),
        ),
        const SizedBox(height: 6),
        Text(
          hint,
          textAlign: TextAlign.center,
          style: AppTypography.bodySmall
              .copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          decoration: BoxDecoration(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: brand.withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          child: Semantics(
            label: spokenDigits,
            excludeSemantics: true,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                spaced,
                textAlign: TextAlign.center,
                style: AppTypography.h1.copyWith(
                  fontFamily: AppTypography.monoFamily,
                  fontSize: 34,
                  letterSpacing: 4,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          autofocus: true,
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 52),
            shape: const StadiumBorder(),
          ),
          onPressed: waitingRemote ? null : onConfirm,
          child: waitingRemote
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.colorScheme.onPrimary,
                  ),
                )
              : Text(confirmLabel),
        ),
        const SizedBox(height: 8),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: onCancel,
          child: Text(cancelLabel),
        ),
      ],
    );
  }
}
