/// Дашборд из стандартных заголовков панелей подписок.
///
/// Remnawave, Marzban, 3x-UI и другие панели уже отдают в HTTP-заголовках
/// ответа подписки трафик, срок, ссылку на кабинет и объявление. Читая их,
/// приложение показывает базовый профиль «из коробки», без единой строки
/// кода на стороне провайдера. Явный блок `cabinet` всегда приоритетнее.
library;

import 'dart:convert';

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/security/safe_link_policy.dart';
import '../models/cabinet_content.dart';
import '../models/cabinet_dashboard.dart';
import '../models/cabinet_metric.dart';
import '../models/cabinet_text.dart';

/// Разбор заголовков панели.
abstract final class PanelHeadersMapper {
  static const Map<String, String> _siteLabel = {
    'ru': 'Личный кабинет', // l10n:ignore: data
    'en': 'Account',
  };
  static const Map<String, String> _supportLabel = {
    'ru': 'Поддержка', // l10n:ignore: data
    'en': 'Support',
  };

  /// Заголовки, которые вообще сохраняются из ответа подписки.
  static const Set<String> knownHeaders = {
    'subscription-userinfo',
    'profile-web-page-url',
    'support-url',
    'announce',
    'profile-title',
  };

  /// Строит дашборд из [headers] (ключи в нижнем регистре); `null`, если пусто.
  static CabinetDashboard? dashboardFrom(Map<String, String> headers) {
    final metrics = <CabinetMetric>[];
    DateTime? expireAt;

    final info = _parseUserInfo(headers['subscription-userinfo']);
    if (info != null) {
      final used = (info['upload'] ?? 0) + (info['download'] ?? 0);
      final total = info['total'] ?? 0;
      if (used > 0 || total > 0) {
        metrics.add(
          CabinetMetric(
            id: 'traffic',
            type: CabinetMetricType.traffic,
            used: used,
            limit: total,
          ),
        );
      }
      final expire = info['expire'] ?? 0;
      // Панели шлют секунды Unix; 0 — «бессрочно».
      if (expire > 0 && expire < 4102444800) {
        expireAt = DateTime.fromMillisecondsSinceEpoch(
          expire * 1000,
          isUtc: true,
        );
      }
    }

    final links = <CabinetLink>[];
    final siteUrl = headers['profile-web-page-url'];
    final supportUrl = headers['support-url'];
    _addLink(links, 'site', siteUrl, 'site', _siteLabel);
    _addLink(links, 'support', supportUrl, 'support', _supportLabel);

    final announce = _decodeAnnounce(headers['announce']);
    final messages = <CabinetMessage>[
      if (announce != null)
        CabinetMessage(
          id: 'panel-announce',
          text: LocalizedText.plain(announce),
        ),
    ];

    final title = LocalizedText.parse(
      _decodeAnnounce(headers['profile-title']),
      maxLength: CabinetConstants.maxLabelLength,
    );

    final dashboard = CabinetDashboard(
      title: title,
      expireAt: expireAt,
      metrics: List.unmodifiable(metrics),
      messages: List.unmodifiable(messages),
      links: List.unmodifiable(links),
    );
    return dashboard.isEmpty ? null : dashboard;
  }

  static void _addLink(
    List<CabinetLink> out,
    String id,
    String? url,
    String icon,
    Map<String, String> label,
  ) {
    final link = SafeLinkPolicy.evaluate(url);
    if (link == null) return;
    out.add(
      CabinetLink(
        id: id,
        label: LocalizedText(Map.unmodifiable(label)),
        url: link.uri.toString(),
        icon: icon,
        group: CabinetLink.groupForIcon(icon),
      ),
    );
  }

  /// `upload=0; download=123; total=456; expire=1700000000`.
  static Map<String, int>? _parseUserInfo(String? raw) {
    if (raw == null || raw.trim().isEmpty || raw.length > 512) return null;
    final result = <String, int>{};
    for (final part in raw.split(';')) {
      final pair = part.split('=');
      if (pair.length != 2) continue;
      final value = num.tryParse(pair[1].trim());
      if (value == null || !value.isFinite || value < 0) continue;
      result[pair[0].trim().toLowerCase()] = value.toInt();
    }
    return result.isEmpty ? null : result;
  }

  /// Текст заголовка: обычная строка или `base64:<данные>`.
  static String? _decodeAnnounce(String? raw) {
    final text = raw?.trim();
    if (text == null || text.isEmpty || text.length > 4096) return null;
    if (!text.toLowerCase().startsWith('base64:')) {
      return CabinetTextSanitizer.clean(
        text,
        maxLength: CabinetConstants.maxMessageLength,
        multiline: true,
      );
    }
    try {
      final bytes = base64.decode(base64.normalize(text.substring(7).trim()));
      return CabinetTextSanitizer.clean(
        utf8.decode(bytes),
        maxLength: CabinetConstants.maxMessageLength,
        multiline: true,
      );
    } on FormatException {
      return null;
    }
  }
}
