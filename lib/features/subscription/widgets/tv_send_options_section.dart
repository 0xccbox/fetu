/// Вспомогательные секции шторки отправки: подтверждение внешнего адреса и `hk_`.
library;

import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../controllers/tv_send_session_controller.dart';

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

/// Настройки выпуска отдельного ключа `hk_` и замены занятого слота тарифа.
class TvSendOwnKeyOptions extends StatelessWidget {
  /// Создаёт секцию опций отдельного ключа.
  const TvSendOwnKeyOptions({
    super.key,
    required this.controller,
    required this.nameController,
    required this.onNameEdited,
  });

  /// Контроллер текущей сессии отправки.
  final TvSendSessionController controller;

  /// Контроллер имени принимающего устройства.
  final TextEditingController nameController;

  /// Отмечает ручную правку имени, чтобы `hello.name` не перезаписал ввод.
  final VoidCallback onNameEdited;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        FocusHighlightBox(
          borderRadius: BorderRadius.circular(12),
          child: CheckboxListTile(
            value: controller.issueNew,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: brand,
            title: Text(
              l10n.subTvIssueNewTitle,
              style: AppTypography.labelMedium,
            ),
            subtitle: Text(
              l10n.subTvIssueNewHint,
              style: AppTypography.caption
                  .copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            onChanged: controller.sending
                ? null
                : (v) => controller.setIssueNew(v ?? true),
          ),
        ),
        if (controller.issueNew)
          DpadSingleLineFieldScope(
            controller: nameController,
            child: TextField(
              controller: nameController,
              enabled: !controller.sending,
              maxLength: 40,
              onChanged: (_) => onNameEdited(),
              decoration: InputDecoration(
                labelText: l10n.subTvDeviceNameLabel,
                hintText: l10n.subTvDeviceNameHint,
              ),
            ),
          ),
        if (controller.issueNew && controller.replaceable.isNotEmpty) ...[
          Text(l10n.subTvPickReplace, style: AppTypography.labelMedium),
          RadioGroup<int>(
            groupValue: controller.replaceId,
            onChanged: (value) {
              if (!controller.sending) controller.setReplaceId(value);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final device in controller.replaceable)
                  RadioListTile<int>(
                    value: device.id,
                    enabled: !controller.sending,
                    contentPadding: EdgeInsets.zero,
                    activeColor: brand,
                    title: Text(device.alias, style: AppTypography.bodySmall),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
