import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../connection/models/exit_network_identity.dart';
import '../models/strict_isolation_status.dart';
import 'protection_environment_chips.dart';

/// Единая карточка статуса защиты вверху панели «Защита и приватность».
///
/// Показывает общий итог: блокировку Kill Switch, активную строгую изоляцию,
/// активный Kill Switch или спокойный обычный режим. При полной защите
/// дополнительно выводит детали окружения (тип IP, пояс, язык).
class StrictIsolationStatusCard extends StatelessWidget {
  /// Создаёт карточку для [status]; [onVerify] — запуск проверки по нажатию.
  const StrictIsolationStatusCard({
    super.key,
    required this.status,
    required this.onVerify,
    this.killSwitchActive = false,
    this.killSwitchHold = false,
    this.readiness,
    this.showEnvironmentChips = false,
    this.cascadeIndex = 0,
  });

  /// Текущий статус строгой изоляции.
  final StrictIsolationStatus status;

  /// Включён ли Kill Switch (учитывается, когда строгая изоляция выключена).
  final bool killSwitchActive;

  /// Заблокирована ли сейчас сеть удержанием Kill Switch.
  final bool killSwitchHold;

  /// Детальная сводка окружения.
  final EnvironmentReadiness? readiness;

  /// Показывать ли бейджи типа IP, пояса и языка.
  final bool showEnvironmentChips;

  /// Запуск проверки (null — карточка не нажимается).
  final VoidCallback? onVerify;

  /// Номер строки для каскадного появления.
  final int cascadeIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final view = _resolveView(
      l10n: l10n,
      brightness: theme.brightness,
      scheme: scheme,
    );
    final tappable = status.kind != StrictIsolationStatusKind.off &&
        status.canVerify &&
        onVerify != null;
    final chips = showEnvironmentChips &&
            status.kind != StrictIsolationStatusKind.off &&
            status.kind != StrictIsolationStatusKind.mismatch &&
            readiness != null
        ? readiness
        : null;

    final envLabels = chips == null
        ? const <String>[]
        : ProtectionEnvironmentChips.labelsFor(l10n, chips);

    final card = Semantics(
      container: true,
      button: tappable,
      liveRegion: true,
      label: [view.title, view.hint, ...envLabels].join('. '),
      onTapHint: tappable ? l10n.strictIsolationVerifyNow : null,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 4),
        child: AnimatedContainer(
          duration: AppMotion.resolve(context, AppMotion.standard),
          curve: AppMotion.standardCurve,
          decoration: BoxDecoration(
            color: view.tone.color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: view.tone.color.withValues(alpha: 0.28)),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _StatusBadge(tone: view.tone),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    view.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelMedium.copyWith(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    view.hint,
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
                        if (chips != null)
                          ProtectionEnvironmentChips(readiness: chips),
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

  ({String title, String hint, _Tone tone}) _resolveView({
    required AppLocalizations l10n,
    required Brightness brightness,
    required ColorScheme scheme,
  }) {
    if (killSwitchHold && status.kind != StrictIsolationStatusKind.mismatch) {
      return (
        title: l10n.protectionStatusKillSwitchHoldTitle,
        hint: l10n.protectionStatusKillSwitchHoldHint,
        tone: _Tone(
          AppColors.errorFor(brightness),
          Icons.gpp_maybe_rounded,
        ),
      );
    }
    if (status.kind == StrictIsolationStatusKind.off && killSwitchActive) {
      return (
        title: l10n.protectionStatusKillSwitchTitle,
        hint: l10n.protectionStatusKillSwitchHint,
        tone: _Tone(
          AppColors.brandFor(brightness),
          Icons.gpp_good_rounded,
        ),
      );
    }
    final texts = _textsFor(l10n, status, killSwitchHold: killSwitchHold);
    return (
      title: texts.title,
      hint: texts.hint,
      tone: _toneFor(status.kind, brightness, scheme),
    );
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
        // Заметки об окружении — не сбой защиты; показываем спокойно без тревоги.
        return _Tone(
          scheme.onSurfaceVariant,
          Icons.info_outline_rounded,
        );
      case StrictIsolationStatusKind.unverified:
        return _Tone(
          AppColors.brandFor(brightness),
          Icons.verified_user_rounded,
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
    StrictIsolationStatus status, {
    required bool killSwitchHold,
  }) {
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
          hint: killSwitchHold
              ? l10n.strictIsolationStatusMismatchHint
              : l10n.strictIsolationStatusMismatchDisconnectedHint,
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
      duration: AppMotion.resolve(context, AppMotion.standard),
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tone.color.withValues(alpha: 0.16),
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
