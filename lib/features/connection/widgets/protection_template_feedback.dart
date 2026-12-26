import 'dart:async';

import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/protection_template.dart';

/// Применяет выбранный шаблон [template] и при необходимости показывает уведомление.
Future<void> applyProtectionTemplateWithNotice(
  BuildContext context,
  ProtectionTemplateController controller,
  ProtectionTemplate template,
) async {
  final result = await controller.select(template);
  if (context.mounted &&
      (result.changed || result.partial || result.selectiveEmpty)) {
    showProtectionTemplateNotice(context, result);
  }
}

/// Показывает понятное микроуведомление после переключения шаблона на дашборде.
void showProtectionTemplateNotice(
  BuildContext context,
  ProtectionTemplateApplyResult result,
) {
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context)!;
  final title = switch (result.template) {
    ProtectionTemplate.smart => l10n.templateSmartTitle,
    ProtectionTemplate.maximum => l10n.templateMaxTitle,
    ProtectionTemplate.selective => l10n.templateListTitle,
  };

  if (result.partial) {
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: title,
        detail: l10n.templatePartialHint,
        tone: AppNoticeTone.warning,
        icon: Icons.warning_amber_rounded,
      ),
    );
    return;
  }

  if (result.selectiveEmpty) {
    AppNoticeHost.show(
      context,
      AppNoticeData(
        message: title,
        detail: l10n.templateListEmptyHint,
        tone: AppNoticeTone.warning,
        icon: Icons.checklist_rounded,
      ),
    );
    return;
  }

  // Показываем короткое микропояснение, ЧТО изменилось (без дубля названия
  // вкладки), чтобы оно легло в левый слот верхней шапки.
  final message = switch (result.template) {
    ProtectionTemplate.smart => result.tunnelActive
        ? l10n.templateSmartNoticeActive
        : l10n.templateSmartNoticePending,
    ProtectionTemplate.maximum => result.tunnelActive
        ? l10n.templateMaxNoticeActive
        : l10n.templateMaxNoticePending,
    ProtectionTemplate.selective => result.tunnelActive
        ? l10n.templateListNoticeActive
        : l10n.templateListNoticePending,
  };
  final icon = switch (result.template) {
    ProtectionTemplate.smart => Icons.public_rounded,
    ProtectionTemplate.maximum => Icons.verified_user_rounded,
    ProtectionTemplate.selective => Icons.checklist_rounded,
  };
  AppNoticeHost.show(
    context,
    AppNoticeData(
      message: message,
      tone: result.tunnelActive ? AppNoticeTone.success : AppNoticeTone.info,
      icon: icon,
    ),
  );
}
