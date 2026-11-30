/// Каталог умных сервисов с CDN-доменами и очисткой URL.
///
/// Позволяет пользователю вставить любую ссылку (`https://m.youtube.com/watch?v=...`)
/// или набрать название сервиса («ютуб», «instagram», «chatgpt») — Fetu очистит
/// домен и автоматически предложит полную группу CDN-доменов сервиса, чтобы
/// медиа и видео не ломались.
library;

import 'package:meta/meta.dart';

import '../models/rule_action.dart';
import 'domain_matcher.dart';

/// Популярный сервис с набором всех связанных доменов и CDN.
@immutable
class SmartService {
  /// Создаёт описание сервиса.
  const SmartService({
    required this.id,
    required this.name,
    required this.domains,
    this.aliases = const <String>[],
    this.suggestedAction = RuleAction.proxy,
  });

  /// Стабильный идентификатор сервиса (`youtube`, `instagram`, `chatgpt`...).
  final String id;

  /// Отображаемое имя бренда (универсальное для всех языков).
  final String name;

  /// Все корневые домены и CDN сервиса.
  final List<String> domains;

  /// Поисковые алиасы на разных языках (в нижнем регистре).
  final List<String> aliases;

  /// Рекомендуемое действие по умолчанию.
  final RuleAction suggestedAction;
}

/// Сервис распознавания ссылок, очистки доменов и подбора CDN-групп.
class SmartServiceCatalog {
  const SmartServiceCatalog._();

  /// Каталог популярных сервисов и их CDN-доменов.
  static const List<SmartService> all = <SmartService>[
    SmartService(
      id: 'youtube',
      name: 'YouTube',
      aliases: ['ютуб', 'ютюб', 'yt', 'youtu'],
      domains: [
        'youtube.com',
        'youtu.be',
        'googlevideo.com',
        'ytimg.com',
        'ggpht.com',
        'youtubei.googleapis.com',
      ],
    ),
    SmartService(
      id: 'instagram',
      name: 'Instagram',
      aliases: ['инст', 'инста', 'инстаграм', 'ig'],
      domains: ['instagram.com', 'cdninstagram.com', 'fbcdn.net'],
    ),
    SmartService(
      id: 'chatgpt',
      name: 'ChatGPT / OpenAI',
      aliases: ['чатгпт', 'гпт', 'openai', 'gpt'],
      domains: [
        'chatgpt.com',
        'openai.com',
        'oaistatic.com',
        'oaiusercontent.com',
      ],
    ),
    SmartService(
      id: 'claude',
      name: 'Claude AI',
      aliases: ['клод', 'anthropic'],
      domains: ['claude.ai', 'anthropic.com'],
    ),
    SmartService(
      id: 'gemini',
      name: 'Google Gemini',
      aliases: ['джемини', 'гемини', 'bard'],
      domains: ['gemini.google.com', 'aistudio.google.com'],
    ),
    SmartService(
      id: 'discord',
      name: 'Discord',
      aliases: ['дискорд', 'дс'],
      domains: ['discord.com', 'discordapp.com', 'discord.gg', 'discord.media'],
    ),
    SmartService(
      id: 'x',
      name: 'X (Twitter)',
      aliases: ['твиттер', 'twitter'],
      domains: ['x.com', 'twitter.com', 'twimg.com', 't.co'],
    ),
    SmartService(
      id: 'telegram',
      name: 'Telegram',
      aliases: ['телеграм', 'телега', 'тг', 'tg'],
      domains: ['telegram.org', 't.me', 'telegra.ph', 'tdesktop.com'],
    ),
    SmartService(
      id: 'whatsapp',
      name: 'WhatsApp',
      aliases: ['ватсап', 'вотсап', 'wa'],
      domains: ['whatsapp.com', 'whatsapp.net', 'wa.me'],
    ),
    SmartService(
      id: 'netflix',
      name: 'Netflix',
      aliases: ['нетфликс'],
      domains: ['netflix.com', 'nflxvideo.net', 'nflximg.net', 'nflxso.net'],
    ),
    SmartService(
      id: 'spotify',
      name: 'Spotify',
      aliases: ['спотифай', 'споти'],
      domains: ['spotify.com', 'scdn.co', 'spotifycdn.com'],
    ),
    SmartService(
      id: 'tiktok',
      name: 'TikTok',
      aliases: ['тикток', 'тт'],
      domains: ['tiktok.com', 'tiktokcdn.com', 'tiktokv.com'],
    ),
    SmartService(
      id: 'twitch',
      name: 'Twitch',
      aliases: ['твич'],
      domains: ['twitch.tv', 'ttvnw.net', 'jtvnw.net'],
    ),
    SmartService(
      id: 'steam',
      name: 'Steam',
      aliases: ['стим'],
      domains: ['steampowered.com', 'steamcommunity.com', 'steamstatic.com'],
    ),
    SmartService(
      id: 'facebook',
      name: 'Facebook',
      aliases: ['фейсбук', 'fb'],
      domains: ['facebook.com', 'fb.com', 'fbcdn.net', 'messenger.com'],
    ),
    SmartService(
      id: 'github',
      name: 'GitHub',
      aliases: ['гитхаб'],
      domains: [
        'github.com',
        'githubusercontent.com',
        'githubassets.com',
        'github.io',
      ],
    ),
  ];

  /// Извлекает чистый домен из произвольного пользовательского ввода.
  ///
  /// Примеры:
  /// - `https://www.YouTube.com/watch?v=123` → `youtube.com`
  /// - `m.vk.com/feed` → `m.vk.com` (а для известного сервиса — корневой домен)
  /// - `  *.Example.com:443/path ` → `example.com`
  /// Возвращает null, если ввод не похож на домен (например, пробелы/текст).
  static String? extractCleanDomain(String rawInput) {
    var value = rawInput.trim();
    if (value.isEmpty) return null;

    // Убираем схему, если пользователь вставил полный URL.
    final schemeIdx = value.indexOf('://');
    if (schemeIdx != -1) {
      value = value.substring(schemeIdx + 3);
    }

    // Убираем userinfo (user:pass@host).
    final atIdx = value.indexOf('@');
    final slashBeforeAt = value.indexOf('/');
    if (atIdx != -1 && (slashBeforeAt == -1 || atIdx < slashBeforeAt)) {
      value = value.substring(atIdx + 1);
    }

    // Обрезаем путь, query и фрагмент.
    for (final sep in const ['/', '?', '#']) {
      final idx = value.indexOf(sep);
      if (idx != -1) value = value.substring(0, idx);
    }

    // Обрезаем порт (host:443).
    final colonIdx = value.indexOf(':');
    if (colonIdx != -1) {
      value = value.substring(0, colonIdx);
    }

    value = DomainMatcher.normalize(value);
    while (value.startsWith('*.')) {
      value = value.substring(2);
    }
    if (value.startsWith('www.')) {
      value = value.substring(4);
    }
    if (value.isEmpty || value.contains(' ')) return null;

    // Домен должен содержать хотя бы одну точку и допустимые символы.
    if (!_cleanDomainRegex.hasMatch(value)) return null;
    return value;
  }

  /// Ищет сервис, которому принадлежит [domain] (или его поддомен).
  static SmartService? findByDomain(String domain) {
    final clean = extractCleanDomain(domain);
    if (clean == null) return null;
    for (final service in all) {
      for (final d in service.domains) {
        if (clean == d || clean.endsWith('.$d')) {
          return service;
        }
      }
    }
    return null;
  }

  /// Поиск сервиса по [id].
  static SmartService? byId(String id) {
    for (final service in all) {
      if (service.id == id) return service;
    }
    return null;
  }

  /// Ищет популярные сервисы по запросу пользователя (название, алиас, домен).
  static List<SmartService> search(String query, {int limit = 6}) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all.take(limit).toList(growable: false);

    final matches = <SmartService>[];
    for (final service in all) {
      final nameMatch = service.name.toLowerCase().contains(q);
      final aliasMatch = service.aliases.any((a) => a.contains(q));
      final domainMatch = service.domains.any((d) => d.contains(q));
      if (nameMatch || aliasMatch || domainMatch) {
        matches.add(service);
        if (matches.length >= limit) break;
      }
    }
    return matches;
  }

  static final RegExp _cleanDomainRegex = RegExp(
    r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?'
    r'(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$',
  );
}
