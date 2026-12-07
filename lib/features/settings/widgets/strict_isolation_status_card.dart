import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../models/strict_isolation_status.dart';

/// Одна понятная карточка статуса строгой изоляции вверху мини-окна.
///
/// Вместо «выход туннеля» и «окружение» показывает простой итог: всё работает,
/// есть нюанс или нужно подключиться. Нажатие запускает повторную проверку.
class StrictIsolationStatusCard extends StatelessWidget {
  /// Создаёт карточку для [status]; [onVerify] — запуск проверки по нажатию.
  const StrictIsolationStatusCard({
    super.key,
    required this.status,
    required this.onVerify,
    this.cascadeIndex = 0,
  });

  /// Текущий статус защиты.
  final StrictIsolationStatus status;

  /// Запуск проверки (null — карточка не нажимается).
  final VoidCallback? onVerify;

  /// Номер строки для каскадного появления.
  final int cascadeIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tone = _toneFor(status.kind, theme.brightness, scheme);
    final texts = _textsFor(l10n, status);
    final tappable = status.canVerify && onVerify != null;

    final card = Semantics(
      container: true,
      button: tappable,
      liveRegion: true,
      label: '${texts.title}. ${texts.hint}',
      onTapHint: tappable ? l10n.strictIsolationVerifyNow : null,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 4),
        child: AnimatedContainer(
          duration: AppMotion.standard,
          curve: AppMotion.standardCurve,
          decoration: BoxDecoration(
            color: tone.color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: tone.color.withOpacity(0.28)),
          ),
          child: FocusHighlightBox(
            borderRadius: BorderRadius.circular(13),
            child: Material(
              color: AppColors.transparent,
              borderRadius: BorderRadius.circular(13),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                focusColor: AppColors.transparent,
                onTap: tappable
                    ? () {
                        HapticFeedback.selectionClick();
                        onVerify!();
                      }
                    : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: PopoverMetrics.tileHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        _StatusBadge(tone: tone),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                texts.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMedium.copyWith(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                texts.hint,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySmall.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (tappable) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.refresh_rounded,
                            size: 20,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return PopoverCascade(index: cascadeIndex, child: card);
  }

  static _Tone _toneFor(
    StrictIsolationStatusKind kind,
    Brightness brightness,
    ColorScheme scheme,
  ) {
    switch (kind) {
      case StrictIsolationStatusKind.ok:
        return _Tone(
          AppColors.brandFor(brightness),
          Icons.check_circle_rounded,
        );
      case StrictIsolationStatusKind.warning:
        return _Tone(
          AppColors.warningFor(brightness),
          Icons.info_outline_rounded,
        );
      case StrictIsolationStatusKind.unverified:
        return _Tone(
          AppColors.warningFor(brightness),
          Icons.help_outline_rounded,
        );
      case StrictIsolationStatusKind.mismatch:
        return _Tone(
          AppColors.errorFor(brightness),
          Icons.error_outline_rounded,
        );
      case StrictIsolationStatusKind.checking:
        return _Tone(
          AppColors.brandFor(brightness),
          Icons.shield_outlined,
          busy: true,
        );
      case StrictIsolationStatusKind.waiting:
        return _Tone(scheme.onSurfaceVariant, Icons.hourglass_empty_rounded);
      case StrictIsolationStatusKind.off:
        return _Tone(scheme.onSurfaceVariant, Icons.shield_outlined);
    }
  }

  static ({String title, String hint}) _textsFor(
    AppLocalizations l10n,
    StrictIsolationStatus status,
  ) {
    switch (status.kind) {
      case StrictIsolationStatusKind.off:
        return (
          title: l10n.strictIsolationStatusOffTitle,
          hint: l10n.strictIsolationStatusOffHint,
        );
      case StrictIsolationStatusKind.waiting:
        return (
          title: l10n.strictIsolationStatusWaitingTitle,
          hint: l10n.strictIsolationStatusWaitingHint,
        );
      case StrictIsolationStatusKind.checking:
        return (
          title: l10n.strictIsolationStatusCheckingTitle,
          hint: l10n.strictIsolationStatusCheckingHint,
        );
      case StrictIsolationStatusKind.ok:
        return (
          title: l10n.strictIsolationStatusOkTitle,
          hint: l10n.strictIsolationStatusOkHint(status.exitLabel ?? ''),
        );
      case StrictIsolationStatusKind.warning:
        return (
          title: l10n.strictIsolationStatusWarnTitle,
          hint: status.warning == StrictIsolationWarning.datacenter
              ? l10n.strictIsolationStatusWarnDatacenterHint
              : l10n.strictIsolationStatusWarnDeviceHint,
        );
      case StrictIsolationStatusKind.unverified:
        return (
          title: l10n.strictIsolationStatusUnverifiedTitle,
          hint: l10n.strictIsolationStatusUnverifiedHint,
        );
      case StrictIsolationStatusKind.mismatch:
        return (
          title: l10n.strictIsolationStatusMismatchTitle,
          hint: l10n.strictIsolationStatusMismatchHint,
        );
    }
  }
}

/// Цвет и значок состояния; [busy] заменяет значок спиннером.
class _Tone {
  const _Tone(this.color, this.icon, {this.busy = false});

  final Color color;
  final IconData icon;
  final bool busy;
}

/// Круглый значок статуса: иконка либо спиннер во время проверки.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.tone});

  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppMotion.standard,
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tone.color.withOpacity(0.16),
      ),
      child: Center(
        child: tone.busy
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: tone.color,
                ),
              )
            : Icon(tone.icon, size: 20, color: tone.color),
      ),
    );
  }
}
