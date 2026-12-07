/// Единая политика безопасных ссылок из данных провайдера.
///
/// Ссылки в кабинете задаёт сторонний провайдер, а значит — потенциально
/// злоумышленник (скомпрометированная панель, подменённый ответ). Политика:
///  * пропускает только `https://` и узкий набор `tg://`-команд;
///  * отбрасывает `javascript:`, `intent:`, `file:`, `data:`, `http:`,
///    пользовательскую часть (`user@host`), IP-адреса, `localhost`,
///    внутренние зоны и ссылки с управляющими/невидимыми символами;
///  * делит ссылки на «доверенные» (домен самой подписки и известные
///    мессенджеры/соцсети) и «требующие подтверждения» — перед открытием
///    последних приложение показывает пользователю реальный домен.
///
/// Файл не зависит от Flutter и не обращается к сети.
library;

import 'package:meta/meta.dart';

import '../constants/cabinet_constants.dart';

/// Уровень доверия к ссылке.
enum LinkTrust {
  /// Домен совпадает с доменом подписки или это известный сервис.
  trusted,

  /// Домен чужой: перед открытием нужно показать его пользователю.
  needsConfirmation,
}

/// Ссылка, прошедшая проверку политики.
@immutable
class SafeLink {
  /// Создаёт проверенную ссылку.
  const SafeLink({
    required this.uri,
    required this.trust,
    required this.displayHost,
    this.isInternational = false,
  });

  /// Нормализованный адрес.
  final Uri uri;

  /// Уровень доверия.
  final LinkTrust trust;

  /// Домен для показа пользователю (для `tg://` — `Telegram`).
  final String displayHost;

  /// Домен содержит не-ASCII символы (риск визуальной подмены).
  final bool isInternational;

  /// Это deep-link в приложение Telegram.
  bool get isTelegramDeepLink => uri.scheme == 'tg';

  /// Нужен ли диалог подтверждения.
  bool get needsConfirmation => trust == LinkTrust.needsConfirmation;
}

/// Проверка и классификация ссылок провайдера.
abstract final class SafeLinkPolicy {
  /// Известные сервисы: ссылки на них открываются без подтверждения.
  static const Set<String> wellKnownHosts = {
    't.me',
    'telegram.me',
    'telegram.org',
    'telegram.dog',
    'vk.com',
    'vk.ru',
    'ok.ru',
    'max.ru',
    'discord.gg',
    'discord.com',
    'youtube.com',
    'youtu.be',
    'instagram.com',
    'facebook.com',
    'x.com',
    'twitter.com',
    'wa.me',
    'whatsapp.com',
    'viber.com',
    'github.com',
    'tiktok.com',
    'reddit.com',
  };

  /// Площадки с бесплатными поддоменами: «тот же сайт» только по точному хосту.
  static const Set<String> sharedHostingDomains = {
    'github.io',
    'workers.dev',
    'pages.dev',
    'vercel.app',
    'netlify.app',
    'herokuapp.com',
    'web.app',
    'firebaseapp.com',
    'ngrok-free.app',
    'ngrok.io',
    'duckdns.org',
    'nip.io',
    'sslip.io',
    'trycloudflare.com',
    'blogspot.com',
    'wordpress.com',
  };

  /// Служебные зоны, недопустимые для публичных ссылок.
  static const Set<String> _forbiddenZones = {
    'local',
    'localhost',
    'internal',
    'lan',
    'home',
    'corp',
    'arpa',
    'test',
    'invalid',
    'onion',
  };

  /// Разрешённые команды `tg://`.
  static const Set<String> _telegramActions = {'resolve', 'join'};

  /// Вторые уровни, после которых базовый домен — три метки (`example.co.uk`).
  static const Set<String> _secondLevels = {
    'co',
    'com',
    'org',
    'net',
    'gov',
    'edu',
    'ac',
  };

  static final RegExp _ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');
  static final RegExp _asciiLabel =
      RegExp(r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$');
  static final RegExp _unicodeLabel = RegExp(
    r'^[\p{L}\p{N}]([\p{L}\p{N}-]{0,61}[\p{L}\p{N}])?$',
    unicode: true,
  );
  static final RegExp _asciiTld =
      RegExp(r'^([a-z]{2,24}|xn--[a-z0-9-]{2,59})$');

  /// Управляющие, пробельные, bidi- и невидимые символы.
  static final RegExp _forbiddenChars = RegExp(
    '[\\u0000-\\u0020\\u007F-\\u00A0\\u200B-\\u200F\\u2028-\\u202F\\u2060-\\u206F\\uFEFF]',
  );

  /// Проверяет [raw] и возвращает ссылку с уровнем доверия или `null`.
  ///
  /// [trustedHosts] — хосты, с которых пользователь сам получил подписку
  /// (основной URL и резервные): ссылки на тот же сайт открываются без вопросов.
  static SafeLink? evaluate(
    Object? raw, {
    Iterable<String> trustedHosts = const <String>[],
  }) {
    final text = raw is String ? raw.trim() : null;
    if (text == null || text.isEmpty) return null;
    if (text.length > CabinetConstants.maxUrlLength) return null;
    if (_forbiddenChars.hasMatch(text)) return null;
    final uri = Uri.tryParse(text);
    if (uri == null) return null;

    if (uri.scheme == 'tg') return _telegram(uri);
    if (uri.scheme != 'https') return null;
    if (uri.userInfo.isNotEmpty) return null;

    final host = uri.host.toLowerCase();
    final international = _validPublicHost(host);
    if (international == null) return null;

    final trusted = !international &&
        (_isWellKnown(host) || _isTrustedHost(host, trustedHosts));
    return SafeLink(
      uri: uri.replace(host: host),
      trust: trusted ? LinkTrust.trusted : LinkTrust.needsConfirmation,
      displayHost: host,
      isInternational: international,
    );
  }

  /// Допустим ли [base] как адрес Cabinet API: только `https` и только
  /// домен самой подписки — токен пользователя нельзя отправлять на чужой сайт.
  static Uri? trustedApiBase(
    Object? raw, {
    required Iterable<String> trustedHosts,
  }) {
    final link = evaluate(raw, trustedHosts: trustedHosts);
    if (link == null || link.isTelegramDeepLink || link.isInternational) {
      return null;
    }
    final host = link.uri.host;
    if (!_isTrustedHost(host, trustedHosts)) return null;
    if (link.uri.hasQuery || link.uri.hasFragment) return null;
    return link.uri;
  }

  /// Базовый (регистрируемый) домен без полного списка публичных суффиксов.
  static String baseDomain(String host) {
    final labels = host.toLowerCase().split('.');
    if (labels.length <= 2) return labels.join('.');
    final last2 = labels.sublist(labels.length - 2).join('.');
    if (sharedHostingDomains.contains(last2)) return labels.join('.');
    final tld = labels.last;
    final second = labels[labels.length - 2];
    if (tld.length == 2 &&
        _secondLevels.contains(second) &&
        labels.length >= 3) {
      return labels.sublist(labels.length - 3).join('.');
    }
    return last2;
  }

  static SafeLink? _telegram(Uri uri) {
    if (!_telegramActions.contains(uri.host.toLowerCase())) return null;
    if (uri.userInfo.isNotEmpty || !uri.hasQuery) return null;
    return SafeLink(
      uri: uri,
      trust: LinkTrust.trusted,
      displayHost: 'Telegram',
    );
  }

  /// Возвращает `null` для недопустимого хоста, иначе — признак не-ASCII.
  static bool? _validPublicHost(String host) {
    if (host.isEmpty || host.length > 253 || host.contains(':')) return null;
    if (_ipv4.hasMatch(host)) return null;
    final labels = host.split('.');
    if (labels.length < 2) return null;
    if (_forbiddenZones.contains(labels.last)) return null;

    var international = false;
    for (final label in labels) {
      if (_asciiLabel.hasMatch(label)) continue;
      if (_unicodeLabel.hasMatch(label)) {
        international = true;
        continue;
      }
      return null;
    }
    if (!international && !_asciiTld.hasMatch(labels.last)) return null;
    if (labels.any((l) => l.startsWith('xn--'))) international = true;
    return international;
  }

  static bool _isWellKnown(String host) {
    for (final known in wellKnownHosts) {
      if (host == known || host.endsWith('.$known')) return true;
    }
    return false;
  }

  static bool _isTrustedHost(String host, Iterable<String> trustedHosts) {
    final base = baseDomain(host);
    for (final trusted in trustedHosts) {
      final t = trusted.trim().toLowerCase();
      if (t.isEmpty) continue;
      if (t == host || baseDomain(t) == base) return true;
    }
    return false;
  }
}
