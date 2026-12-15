/// Сборка дашборда профиля из того, что прислал провайдер.
///
/// Приоритет источников:
///  1. явный блок `cabinet` (schema 1) — основной формат;
///  2. старые блоки `account`, `announcements`, `branding.links` (контракт v2);
///  3. заголовки панели (`Subscription-Userinfo` и др.) — см. [PanelHeadersMapper].
///
/// Баланс из старого `account.billing.balance_formatted` намеренно не
/// показывается: провайдер, которому он нужен, объявляет его плиткой
/// `type: "text"` в блоке `cabinet`.
library;

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/security/safe_link_policy.dart';
import '../models/cabinet_content.dart';
import '../models/cabinet_dashboard.dart';
import '../models/cabinet_metric.dart';
import '../models/cabinet_text.dart';
import '../models/provider_cabinet.dart';
import '../models/subscription.dart';
import '../models/subscription_branding.dart';

/// Строит [CabinetDashboard] для экрана профиля.
abstract final class CabinetDashboardResolver {
  // Подписи по умолчанию для ссылок из `branding` без собственного названия.
  static const Map<String, String> _siteLabel = {
    'ru': 'Сайт', // l10n:ignore: data
    'en': 'Website',
  };
  static const Map<String, String> _botLabel = {
    'ru': 'Бот', // l10n:ignore: data
    'en': 'Bot',
  };
  static const Map<String, String> _supportLabel = {
    'ru': 'Поддержка', // l10n:ignore: data
    'en': 'Support',
  };
  static const Map<String, String> _buyLabel = {
    'ru': 'Купить', // l10n:ignore: data
    'en': 'Buy',
  };

  /// Итоговый дашборд подписки; никогда не `null`.
  static CabinetDashboard resolve(Subscription subscription) {
    final explicit = subscription.cabinet?.dashboard;
    final brandingLinks = _brandingLinks(subscription.branding);
    if (explicit != null) {
      // Срок: из блока cabinet, иначе из самой подписки (expire_at).
      final expireAt = explicit.expireAt ?? subscription.expireAt;
      final needsLinks = explicit.links.isEmpty && brandingLinks.isNotEmpty;
      final expiredNow = expireAt != null && !expireAt.isAfter(DateTime.now());
      final currentCode = explicit.status?.code ?? '';
      final needsExpiredStatus = expiredNow &&
          !const {'expired', 'disabled', 'blocked', 'suspended', 'banned'}
              .contains(currentCode);
      if (!needsLinks && expireAt == explicit.expireAt && !needsExpiredStatus) {
        return explicit;
      }
      return CabinetDashboard(
        schema: explicit.schema,
        title: explicit.title,
        status: needsExpiredStatus
            ? const CabinetStatus(code: 'expired', tone: CabinetTone.danger)
            : explicit.status,
        expireAt: expireAt,
        metrics: explicit.metrics,
        messages: explicit.messages,
        links: needsLinks ? brandingLinks : explicit.links,
        actions: explicit.actions,
        api: explicit.api,
      );
    }
    return _fromLegacy(subscription, brandingLinks);
  }

  static CabinetDashboard _fromLegacy(
    Subscription subscription,
    List<CabinetLink> links,
  ) {
    final cabinet = subscription.cabinet;
    final account = cabinet?.account;
    final name = subscription.name.trim();
    final title = account != null && account.planName.trim().isNotEmpty
        ? account.planName
        : name;

    final metrics = <CabinetMetric>[];
    final actions = <CabinetAction>[];
    CabinetStatus? status;
    if (account != null) {
      final code = account.isExpired ? 'expired' : account.status.toLowerCase();
      status = CabinetStatus(
        code: code,
        label: LocalizedText.parse(
          account.status,
          maxLength: CabinetConstants.maxLabelLength,
        ),
        tone: CabinetStatus.toneForCode(code),
      );
      metrics.add(
        CabinetMetric(
          id: 'traffic',
          type: CabinetMetricType.traffic,
          used: account.traffic.usedBytes,
          limit: account.traffic.limitBytes,
          resetAt: account.traffic.resetAt,
        ),
      );
      if (account.devices.maxLimit > 0 || account.devices.currentCount > 0) {
        metrics.add(
          CabinetMetric(
            id: 'devices',
            type: CabinetMetricType.devices,
            used: account.devices.currentCount,
            limit: account.devices.maxLimit,
          ),
        );
      }
      _addUrlAction(
        actions,
        id: 'devices',
        url: account.devices.manageUrl,
        label: const {'ru': 'Устройства', 'en': 'Devices'}, // l10n:ignore: data
        icon: 'devices',
      );
      _addUrlAction(
        actions,
        id: 'renew',
        url: account.billing.renewUrl,
        label: const {'ru': 'Продлить', 'en': 'Renew'}, // l10n:ignore: data
        icon: 'renew',
        primary: true,
      );
    }

    return CabinetDashboard(
      title: title.isEmpty
          ? null
          : LocalizedText.parse(
              title,
              maxLength: CabinetConstants.maxLabelLength,
            ),
      status: status,
      expireAt: account?.expireAt ?? subscription.expireAt,
      metrics: List.unmodifiable(metrics),
      messages: List.unmodifiable(_announcements(cabinet)),
      links: links,
      actions: List.unmodifiable(actions),
    );
  }

  static void _addUrlAction(
    List<CabinetAction> out, {
    required String id,
    required String? url,
    required Map<String, String> label,
    required String icon,
    bool primary = false,
  }) {
    final link = SafeLinkPolicy.evaluate(url);
    if (link == null) return;
    out.add(
      CabinetAction(
        id: id,
        type: CabinetActionType.openUrl,
        label: LocalizedText(Map.unmodifiable(label)),
        icon: icon,
        primary: primary,
        url: link.uri.toString(),
      ),
    );
  }

  static List<CabinetMessage> _announcements(ProviderCabinet? cabinet) {
    if (cabinet == null) return const [];
    final result = <CabinetMessage>[];
    for (final a in cabinet.announcements) {
      if (result.length >= CabinetConstants.maxMessages) break;
      final title = LocalizedText.parse(
        a.title,
        maxLength: CabinetConstants.maxLabelLength,
      );
      final text = LocalizedText.parse(
        a.message,
        maxLength: CabinetConstants.maxMessageLength,
        multiline: true,
      );
      if (title == null && text == null) continue;
      final label = LocalizedText.parse(
        a.actionLabel,
        maxLength: CabinetConstants.maxLabelLength,
      );
      final link = SafeLinkPolicy.evaluate(a.actionUrl);
      result.add(
        CabinetMessage(
          id: CabinetTextSanitizer.cleanId(
                a.id,
                maxLength: CabinetConstants.maxIdLength,
              ) ??
              'announcement-${result.length}',
          title: title,
          text: text,
          tone: switch (a.type) {
            'warning' => CabinetTone.warning,
            'critical' => CabinetTone.danger,
            _ => CabinetTone.info,
          },
          dismissible: a.dismissible,
          expiresAt: a.expiresAt,
          action: label != null && link != null
              ? CabinetMessageAction(label: label, url: link.uri.toString())
              : null,
        ),
      );
    }
    return result;
  }

  /// Ярлыки из `branding.links` (сайт, бот, поддержка, Telegram, свои).
  static List<CabinetLink> _brandingLinks(SubscriptionBranding? b) {
    if (b == null) return const [];
    final result = <CabinetLink>[];
    final seen = <String>{};

    void add(
      String id,
      String? url,
      String icon,
      Object label, {
      String? group,
    }) {
      if (result.length >= CabinetConstants.maxLinks) return;
      final link = SafeLinkPolicy.evaluate(url);
      final text = LocalizedText.parse(
        label,
        maxLength: CabinetConstants.maxLabelLength,
      );
      if (link == null || text == null) return;
      final key =
          link.uri.toString().toLowerCase().replaceAll(RegExp(r'/+$'), '');
      if (!seen.add(key)) return;
      result.add(
        CabinetLink(
          id: id,
          label: text,
          url: link.uri.toString(),
          icon: icon,
          group: group ?? CabinetLink.groupForIcon(icon),
        ),
      );
    }

    add('site', b.websiteUrl, 'site', _siteLabel);
    add('bot', b.botUrl, 'bot', _botLabel);
    add('support', b.supportUrl, 'support', _supportLabel);
    add('telegram', b.telegramUrl, 'telegram', 'Telegram');
    add('buy', b.buyUrl, 'card', _buyLabel, group: 'cabinet');
    for (var i = 0; i < b.customLinks.length; i++) {
      final custom = b.customLinks[i];
      add(
        'custom-$i',
        custom.url,
        CabinetTextSanitizer.cleanId(custom.icon, maxLength: 32) ?? 'link',
        custom.label,
      );
    }
    return List.unmodifiable(result);
  }
}
