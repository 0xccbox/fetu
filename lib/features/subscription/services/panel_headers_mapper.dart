/// Дашборд из стандартных заголовков и `#`-директив панелей подписок.
///
/// Remnawave, Marzban, 3x-UI, S-UI и другие панели уже отдают в HTTP-заголовках
/// (или в `#`-строках тела подписки) трафик, срок, ссылку на кабинет, поддержку
/// и объявление. Читая их, приложение показывает единый профиль и ссылки «из
/// коробки», без единой строки кода на стороне провайдера. Явный блок `cabinet`
/// всегда приоритетнее.
library;

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/security/safe_link_policy.dart';
import '../models/cabinet_content.dart';
import '../models/cabinet_dashboard.dart';
import '../models/cabinet_metric.dart';
import '../models/cabinet_text.dart';
import 'panel_body_metadata.dart';

/// Разбор заголовков и `#`-директив панели.
abstract final class PanelHeadersMapper {
  static const Map<String, String> _siteLabel = {
    'ru': 'Личный кабинет', // l10n:ignore: data
    'en': 'Account',
  };
  static const Map<String, String> _botLabel = {
    'ru': 'Бот', // l10n:ignore: data
    'en': 'Bot',
  };
  static const Map<String, String> _supportLabel = {
    'ru': 'Поддержка', // l10n:ignore: data
    'en': 'Support',
  };
  static const Map<String, String> _telegramLabel = {
    'ru': 'Telegram', // l10n:ignore: data
    'en': 'Telegram',
  };
  static const Map<String, String> _detailsLabel = {
    'ru': 'Подробнее', // l10n:ignore: data
    'en': 'Details',
  };
  static const Map<String, String> _genericLinkLabel = {
    'ru': 'Ссылка', // l10n:ignore: data
    'en': 'Link',
  };

  static const Set<String> _telegramHosts = {
    't.me',
    'telegram.me',
    'telegram.dog',
  };

  static final RegExp _inlineUrlPattern = RegExp(
    r'''(?:https://|tg://)[^\s<>()\[\]"']+''',
    caseSensitive: false,
  );
  static final RegExp _trailingPunctuation = RegExp(r'[.,;:!?)]+$');
  static final RegExp _decimalNumber = RegExp(r'^\d+(?:\.\d+)?$');
  static const int _maxUserInfoBytes = 9007199254740992; // 2^53 (~8192 ТБ)

  /// Базовые заголовки, документированные в примере `cabinet.panel-headers.md`.
  static const Set<String> knownHeaders = {
    'subscription-userinfo',
    'profile-web-page-url',
    'support-url',
    'announce',
    'profile-title',
  };

  /// Все HTTP-заголовки панели, которые сохраняются из ответа подписки.
  static const Set<String> capturedHeaders = {
    ...knownHeaders,
    'announce-url',
  };

  /// Строит дашборд из [headers] (ключи в нижнем регистре); `null`, если пусто.
  static CabinetDashboard? dashboardFrom(Map<String, String> headers) {
    final metrics = <CabinetMetric>[];
    DateTime? expireAt;
    CabinetStatus? status;

    final info = _parseUserInfo(headers['subscription-userinfo']);
    if (info != null) {
      final used = (info['upload'] ?? 0) + (info['download'] ?? 0);
      final total = info['total'] ?? 0;
      if (used > 0 ||
          total > 0 ||
          info.containsKey('total') ||
          info.containsKey('upload') ||
          info.containsKey('download')) {
        metrics.add(
          CabinetMetric(
            id: 'traffic',
            type: CabinetMetricType.traffic,
            used: used,
            limit: total,
          ),
        );
      }
      final expireSeconds = _normalizeEpochSeconds(info['expire'] ?? 0);
      if (expireSeconds != null) {
        expireAt = DateTime.fromMillisecondsSinceEpoch(
          expireSeconds * 1000,
          isUtc: true,
        );
      }
      status = _statusFromUserInfo(
        expireAt: expireAt,
        used: used,
        total: total,
      );
    }

    final links = <CabinetLink>[];
    final seenUrls = <String>{};
    final usedIds = <String>{};

    final siteUrl =
        PanelBodyMetadata.decodeUrlHeader(headers['profile-web-page-url']);
    final supportUrl =
        PanelBodyMetadata.decodeUrlHeader(headers['support-url']);
    final announceUrl =
        PanelBodyMetadata.decodeUrlHeader(headers['announce-url']);

    _addClassifiedWebLink(
      links,
      seenUrls: seenUrls,
      usedIds: usedIds,
      rawUrl: siteUrl,
    );
    _addLink(
      links,
      seenUrls: seenUrls,
      usedIds: usedIds,
      id: 'support',
      url: supportUrl,
      icon: 'support',
      label: _supportLabel,
    );

    final announceActionLink =
        announceUrl == null ? null : SafeLinkPolicy.evaluate(announceUrl);
    if (announceActionLink != null) {
      _addSmartLink(
        links,
        seenUrls: seenUrls,
        usedIds: usedIds,
        safeLink: announceActionLink,
        fallbackId: 'announce-link',
        fallbackIcon: 'info',
        fallbackLabel: _detailsLabel,
      );
    }

    final rawAnnounce = PanelBodyMetadata.decodeTextHeader(
      headers['announce'],
      multiline: true,
    );
    final cleanedAnnounce = rawAnnounce == null
        ? null
        : CabinetTextSanitizer.stripAccountMetaLines(rawAnnounce);
    final announce = cleanedAnnounce == null || cleanedAnnounce.isEmpty
        ? null
        : cleanedAnnounce;
    if (announce != null) {
      _extractInlineLinks(
        announce,
        out: links,
        seenUrls: seenUrls,
        usedIds: usedIds,
      );
    }

    final messages = <CabinetMessage>[
      if (announce != null)
        CabinetMessage(
          id: 'panel-announce',
          text: LocalizedText.plain(announce),
          action: announceActionLink == null
              ? null
              : CabinetMessageAction(
                  label: const LocalizedText(_detailsLabel),
                  url: announceActionLink.uri.toString(),
                ),
        ),
    ];

    final title = LocalizedText.parse(
      PanelBodyMetadata.decodeTextHeader(
        headers['profile-title'],
        multiline: false,
      ),
      maxLength: CabinetConstants.maxLabelLength,
    );

    final dashboard = CabinetDashboard(
      title: title,
      status: status,
      expireAt: expireAt,
      metrics: List.unmodifiable(metrics),
      messages: List.unmodifiable(messages),
      links: List.unmodifiable(links),
    );
    return dashboard.isEmpty ? null : dashboard;
  }

  static void _addClassifiedWebLink(
    List<CabinetLink> out, {
    required Set<String> seenUrls,
    required Set<String> usedIds,
    required String? rawUrl,
  }) {
    final link = SafeLinkPolicy.evaluate(rawUrl);
    if (link == null) return;
    if (_isTelegramBotUri(link.uri)) {
      _addEvaluatedLink(
        out,
        seenUrls: seenUrls,
        usedIds: usedIds,
        id: 'bot',
        link: link,
        icon: 'bot',
        label: _botLabel,
      );
      return;
    }
    _addEvaluatedLink(
      out,
      seenUrls: seenUrls,
      usedIds: usedIds,
      id: 'site',
      link: link,
      icon: 'site',
      label: _siteLabel,
    );
  }

  static void _addSmartLink(
    List<CabinetLink> out, {
    required Set<String> seenUrls,
    required Set<String> usedIds,
    required SafeLink safeLink,
    required String fallbackId,
    required String fallbackIcon,
    required Map<String, String> fallbackLabel,
    bool allowSiteFallback = true,
  }) {
    if (_isTelegramBotUri(safeLink.uri)) {
      _addEvaluatedLink(
        out,
        seenUrls: seenUrls,
        usedIds: usedIds,
        id: 'bot',
        link: safeLink,
        icon: 'bot',
        label: _botLabel,
      );
      return;
    }
    if (_isTelegramUri(safeLink.uri)) {
      _addEvaluatedLink(
        out,
        seenUrls: seenUrls,
        usedIds: usedIds,
        id: 'telegram',
        link: safeLink,
        icon: 'telegram',
        label: _telegramLabel,
      );
      return;
    }
    if (allowSiteFallback && !usedIds.contains('site')) {
      _addEvaluatedLink(
        out,
        seenUrls: seenUrls,
        usedIds: usedIds,
        id: 'site',
        link: safeLink,
        icon: 'site',
        label: _siteLabel,
      );
      return;
    }
    _addEvaluatedLink(
      out,
      seenUrls: seenUrls,
      usedIds: usedIds,
      id: fallbackId,
      link: safeLink,
      icon: fallbackIcon,
      label: fallbackLabel,
    );
  }

  static void _extractInlineLinks(
    String announce, {
    required List<CabinetLink> out,
    required Set<String> seenUrls,
    required Set<String> usedIds,
  }) {
    for (final match in _inlineUrlPattern.allMatches(announce)) {
      if (out.length >= CabinetConstants.maxLinks) break;
      final candidate = match.group(0)!.replaceAll(_trailingPunctuation, '');
      final link = SafeLinkPolicy.evaluate(candidate);
      if (link == null) continue;
      _addSmartLink(
        out,
        seenUrls: seenUrls,
        usedIds: usedIds,
        safeLink: link,
        fallbackId: 'announce-inline-${out.length}',
        fallbackIcon: 'link',
        fallbackLabel: _genericLinkLabel,
        allowSiteFallback: false,
      );
    }
  }

  static void _addLink(
    List<CabinetLink> out, {
    required Set<String> seenUrls,
    required Set<String> usedIds,
    required String id,
    required String? url,
    required String icon,
    required Map<String, String> label,
  }) {
    final link = SafeLinkPolicy.evaluate(url);
    if (link == null) return;
    _addEvaluatedLink(
      out,
      seenUrls: seenUrls,
      usedIds: usedIds,
      id: id,
      link: link,
      icon: icon,
      label: label,
    );
  }

  static void _addEvaluatedLink(
    List<CabinetLink> out, {
    required Set<String> seenUrls,
    required Set<String> usedIds,
    required String id,
    required SafeLink link,
    required String icon,
    required Map<String, String> label,
  }) {
    if (out.length >= CabinetConstants.maxLinks) return;
    final urlString = link.uri.toString();
    final key = urlString.toLowerCase().replaceAll(RegExp(r'/+$'), '');
    if (!seenUrls.add(key)) return;
    final uniqueId = usedIds.add(id) ? id : '$id-${out.length}';
    usedIds.add(uniqueId);
    out.add(
      CabinetLink(
        id: uniqueId,
        label: LocalizedText(Map.unmodifiable(label)),
        url: urlString,
        icon: icon,
        group: CabinetLink.groupForIcon(icon),
      ),
    );
  }

  static bool _isTelegramUri(Uri uri) {
    if (uri.scheme == 'tg') return true;
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    return _telegramHosts.contains(host);
  }

  static bool _isTelegramBotUri(Uri uri) {
    if (uri.scheme == 'tg') {
      if (uri.host.toLowerCase() != 'resolve') return false;
      final domain = uri.queryParameters['domain']?.trim().toLowerCase() ?? '';
      return _isBotUsername(domain) ||
          uri.queryParameters.containsKey('start') ||
          uri.queryParameters.containsKey('startapp');
    }
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (!_telegramHosts.contains(host)) return false;
    final first = uri.pathSegments.isEmpty
        ? ''
        : uri.pathSegments.first.trim().toLowerCase();
    return _isBotUsername(first) ||
        uri.queryParameters.containsKey('start') ||
        uri.queryParameters.containsKey('startapp');
  }

  static bool _isBotUsername(String username) =>
      username.length > 3 && username.endsWith('bot');

  static int? _normalizeEpochSeconds(int raw) {
    if (raw <= 0) return null;
    if (raw < 4102444800) return raw;
    if (raw < 4102444800000) return raw ~/ 1000;
    return null;
  }

  static CabinetStatus _statusFromUserInfo({
    required DateTime? expireAt,
    required int used,
    required int total,
  }) {
    if (expireAt != null && !expireAt.isAfter(DateTime.now().toUtc())) {
      return const CabinetStatus(code: 'expired', tone: CabinetTone.danger);
    }
    if (total > 0 && used >= total) {
      return const CabinetStatus(code: 'limited', tone: CabinetTone.warning);
    }
    return const CabinetStatus(code: 'active', tone: CabinetTone.success);
  }

  /// `upload=0; download=123; total=456; expire=1700000000`.
  static Map<String, int>? _parseUserInfo(String? raw) {
    if (raw == null || raw.trim().isEmpty || raw.length > 512) return null;
    final result = <String, int>{};
    for (final part in raw.split(';')) {
      final pair = part.split('=');
      if (pair.length != 2) continue;
      final rawVal = pair[1].trim();
      if (!_decimalNumber.hasMatch(rawVal)) continue;
      final value = num.tryParse(rawVal);
      if (value == null || !value.isFinite || value < 0) continue;
      final capped =
          value > _maxUserInfoBytes ? _maxUserInfoBytes : value.toInt();
      result[pair[0].trim().toLowerCase()] = capped;
    }
    return result.isEmpty ? null : result;
  }
}
