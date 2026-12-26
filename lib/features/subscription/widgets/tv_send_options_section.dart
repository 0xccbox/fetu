/// Вспомогательные секции шторки отправки: подтверждение внешнего адреса и `hk_`.
library;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/tv_send_session_controller.dart';
import '../models/share_models.dart';
import 'share_device_icon.dart';

/// Блокирующее подтверждение, если в `fetu://tv` указан адрес вне домашней сети.
class TvSendPublicHostGate extends StatelessWidget {
  /// Создаёт экран подтверждения.
  const TvSendPublicHostGate({
    super.key,
    required this.hostsDisplay,
    required this.onCancel,
    required this.onConfirm,
    this.title,
  });

  /// Необязательный заголовок (по умолчанию «Отправка»).
  final String? title;

  /// Все адреса цели (включая запасные/внешние из `hs`).
  final String hostsDisplay;

  /// Закрыть шторку без подключения.
  final VoidCallback onCancel;

  /// Подтвердить подключение к внешнему адресу.
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return SingleChildScrollView(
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
          Semantics(
            header: true,
            child: Text(title ?? l10n.subTvSendTitle, style: AppTypography.h3),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.subShareConfirmPublicHost(hostsDisplay),
            style: AppTypography.bodySmall
                .copyWith(color: theme.colorScheme.error),
          ),
          const SizedBox(height: 16),
          FilledButton(
            autofocus: true,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              shape: const StadiumBorder(),
            ),
            onPressed: onCancel,
            child: Text(l10n.actionCancel),
          ),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: onConfirm,
            child: Text(l10n.subShareSasApprove),
          ),
        ],
      ),
    );
  }
}

/// Выбор устройства для замены, когда все места тарифа уже заняты.
///
/// Выпуск отдельного ключа `hk_` выполняется автоматически без галочки и
/// поля имени; этот блок появляется только при ответе сервера `no_free_slot`.
class TvSendReplaceSlotSection extends StatelessWidget {
  /// Создаёт секцию выбора устройства для замены.
  const TvSendReplaceSlotSection({
    super.key,
    required this.controller,
  });

  /// Контроллер текущей сессии отправки.
  final TvSendSessionController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final palette = context.palette;
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        decoration: BoxDecoration(
          color: palette.surfaceVariant.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.subTvPickReplace,
              style: AppTypography.labelMedium.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            RadioGroup<int>(
              groupValue: controller.replaceId,
              onChanged: (value) {
                if (!controller.sending) controller.setReplaceId(value);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final device in controller.replaceable)
                    FocusHighlightBox(
                      borderRadius: BorderRadius.circular(10),
                      child: RadioListTile<int>(
                        value: device.id,
                        enabled: !controller.sending,
                        contentPadding: EdgeInsets.zero,
                        activeColor: brand,
                        title: Text(
                          device.alias,
                          style: AppTypography.bodySmall.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Компактная плашка статуса цели («Подключено: Телевизор» / «Компьютер»).
class TvSendTargetStatusPill extends StatelessWidget {
  /// Создаёт плашку состояния подключения к устройству.
  const TvSendTargetStatusPill({
    super.key,
    required this.kind,
    required this.label,
    required this.connected,
  });

  /// Тип устройства для иконки до подключения.
  final ShareDeviceKind kind;

  /// Отображаемая строка.
  final String label;

  /// Подключена ли живая сессия.
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brand = AppColors.brandFor(Theme.of(context).brightness);
    final fg = connected ? brand : palette.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: connected
            ? brand.withValues(alpha: 0.12)
            : palette.surfaceVariant.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (connected)
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: brand, shape: BoxShape.circle),
            )
          else
            Icon(shareDeviceIcon(kind), size: 14, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
