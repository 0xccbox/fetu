import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../design_system/theme/app_colors.dart';
import '../../../../design_system/theme/app_palette.dart';
import '../../models/cabinet_metric.dart';
import '../../models/cabinet_text.dart';

/// Помощники отрисовки дашборда: текст по языку, иконки каталога, цвета тонов.
extension CabinetTextContext on BuildContext {
  /// Текст провайдера на языке интерфейса (пусто, если текста нет).
  String cabinetText(LocalizedText? text) =>
      text?.resolve(Localizations.localeOf(this).languageCode) ?? '';
}

/// Каталог иконок, которые провайдер может указать по имени.
///
/// Провайдер не присылает картинок и кода — только имя из этого списка.
/// Неизвестное имя превращается в обычную иконку ссылки.
IconData cabinetIcon(String? name, {IconData fallback = Icons.link_rounded}) =>
    switch (name) {
      'site' || 'website' || 'cabinet' || 'account' => Icons.language_rounded,
      'bot' => Icons.smart_toy_outlined,
      'support' || 'chat' => Icons.headset_mic_outlined,
      'faq' => Icons.help_outline_rounded,
      'mail' => Icons.mail_outline_rounded,
      'phone' => Icons.call_outlined,
      'telegram' => Icons.send_rounded,
      'vk' || 'discord' || 'whatsapp' || 'facebook' => Icons.forum_outlined,
      'youtube' => Icons.play_circle_outline_rounded,
      'instagram' => Icons.photo_camera_outlined,
      'x' => Icons.alternate_email_rounded,
      'github' => Icons.code_rounded,
      'doc' || 'terms' => Icons.description_outlined,
      'privacy' => Icons.privacy_tip_outlined,
      'gift' || 'referral' => Icons.card_giftcard_outlined,
      'wallet' || 'balance' => Icons.account_balance_wallet_outlined,
      'card' || 'pay' => Icons.credit_card_outlined,
      'renew' => Icons.autorenew_rounded,
      'devices' => Icons.devices_outlined,
      'traffic' => Icons.data_usage_outlined,
      'calendar' || 'date' => Icons.event_outlined,
      'shield' => Icons.shield_outlined,
      'star' => Icons.star_outline_rounded,
      'info' => Icons.info_outline_rounded,
      'download' => Icons.download_outlined,
      'tv' => Icons.tv_outlined,
      'key' => Icons.vpn_key_outlined,
      'magic' || 'whitelist' => Icons.auto_awesome_outlined,
      _ => fallback,
    };

/// Размер в байтах в человекочитаемом виде («1.5 ГБ», «20 МБ», «94 КБ»).
String formatCabinetBytes(AppLocalizations l10n, int bytes) {
  const kb = 1024;
  const mb = 1024 * 1024;
  const gb = 1024 * 1024 * 1024;
  if (bytes >= gb) {
    return '${(bytes / gb).toStringAsFixed(1)} ${l10n.unitGigabytes}';
  }
  if (bytes >= mb) {
    final value = bytes / mb;
    final digits = value >= 10 ? 0 : 1;
    return '${value.toStringAsFixed(digits)} ${l10n.unitMegabytes}';
  }
  if (bytes >= kb) {
    final value = bytes / kb;
    final digits = value >= 10 ? 0 : 1;
    return '${value.toStringAsFixed(digits)} ${l10n.unitKilobytes}';
  }
  return '$bytes ${l10n.unitBytes}';
}

/// Цвет тона из дизайн-системы.
Color cabinetToneColor(BuildContext context, CabinetTone tone) {
  final brightness = Theme.of(context).brightness;
  return switch (tone) {
    CabinetTone.success => AppColors.brandFor(brightness),
    CabinetTone.info => AppColors.infoFor(brightness),
    CabinetTone.warning => AppColors.warningFor(brightness),
    CabinetTone.danger => AppColors.errorFor(brightness),
    CabinetTone.neutral => context.palette.textSecondary,
  };
}
