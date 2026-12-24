/// Каталог умных сервисов с CDN-доменами, русско-английскими алиасами и очисткой URL.
///
/// Объединяет 330+ легитимных российских и мировых сайтов (банки, госсервисы,
/// маркетплейсы, соцсети, ИИ, игры) с нечётким поиском по раскладке и опечаткам
/// из [SmartSearchMatcher].
library;

import 'package:meta/meta.dart';

import '../models/rule_action.dart';
import 'domain_matcher.dart';
import 'smart_search_matcher.dart';

part 'smart_services_global_life.dart';
part 'smart_services_global_media.dart';
part 'smart_services_global_work.dart';
part 'smart_services_cn.dart';
part 'smart_services_ir.dart';
part 'smart_services_ru_banks.dart';
part 'smart_services_ru_media.dart';
part 'smart_services_ru_shops.dart';

/// Популярный сервис с набором всех связанных доменов и CDN.
@immutable
class SmartService {
  /// Создаёт описание сервиса.
  const SmartService({
    required this.id,
    required this.name,
    required this.domains,
    this.aliases = const <String>[],
    this.packageHints = const <String>[],
    this.suggestedAction = RuleAction.proxy,
  });

  /// Стабильный идентификатор сервиса (`youtube`, `sberbank`, `chatgpt`...).
  final String id;

  /// Отображаемое имя бренда.
  final String name;

  /// Основной и вспомогательные CDN-домены сервиса.
  final List<String> domains;

  /// Поисковые синонимы и сокращения на русском и английском.
  final List<String> aliases;

  /// Известные Android package ID для обогащения поиска приложений.
  final List<String> packageHints;

  /// Подсказка направления по умолчанию (для баннеров/ориентира).
  final RuleAction suggestedAction;
}

/// Сервис распознавания ссылок, очистки доменов и умного поиска сервисов.
class SmartServiceCatalog {
  const SmartServiceCatalog._();

  static const List<String> _featuredIds = <String>[
    'youtube',
    'instagram',
    'telegram',
    'chatgpt',
    'discord',
    'sberbank',
    'tbank',
    'gosuslugi',
    'wildberries',
    'ozon',
    'vk',
    'yandex',
    'kinopoisk',
    'tiktok',
    'spotify',
    'steam',
  ];

  /// Полный объединённый каталог всех сервисов (RU + Global).
  static final List<SmartService> all = List<SmartService>.unmodifiable(
    <SmartService>[
      ..._globalMediaAndGames,
      ..._globalAiAndDev,
      ..._globalLifeAndTools,
      ..._ruBanksGovAndTelecom,
      ..._ruShopsAndServices,
      ..._ruMediaWorkAndEdu,
      ..._irServices,
      ..._cnServices,
    ],
  );

  static final Map<String, SmartService> _byId = <String, SmartService>{
    for (final service in all) service.id: service,
  };

  /// Индекс доменов для быстрого поиска сервиса по домену за O(число меток).
  static final Map<String, SmartService> _domainIndex = _buildDomainIndex();

  /// Индекс Android package ID → сервис для двуязычного поиска в «Приложениях».
  static final Map<String, SmartService> _packageIndex = _buildPackageIndex();

  /// Индекс популярности [featured] для приоритета при равных баллах поиска.
  static final Map<String, int> _featuredRank = <String, int>{
    for (var i = 0; i < _featuredIds.length; i++) _featuredIds[i]: i,
  };

  /// Популярные сервисы для показа на вкладке «Сайты» до ввода запроса.
  static final List<SmartService> featured = List<SmartService>.unmodifiable([
    for (final id in _featuredIds)
      if (_byId[id] != null) _byId[id]!,
  ]);

  static Map<String, SmartService> _buildDomainIndex() {
    final map = <String, SmartService>{};
    for (final service in all) {
      for (final d in service.domains) {
        map.putIfAbsent(d.toLowerCase(), () => service);
      }
    }
    return map;
  }

  static Map<String, SmartService> _buildPackageIndex() {
    final map = <String, SmartService>{};
    for (final service in all) {
      for (final pkg in service.packageHints) {
        map.putIfAbsent(pkg.toLowerCase(), () => service);
      }
    }
    return map;
  }

  /// Извлекает чистый ASCII-домен из произвольного пользовательского ввода.
  ///
  /// Примеры: `https://m.youtube.com/watch?v=1` → `m.youtube.com`,
  /// `  *.Example.com:443/path ` → `example.com`.
  static String? extractCleanDomain(String rawInput) {
    var value = rawInput.trim();
    if (value.isEmpty) return null;

    final schemeIdx = value.indexOf('://');
    if (schemeIdx != -1) {
      value = value.substring(schemeIdx + 3);
    }

    // Сначала отрезаем путь, query и фрагмент, чтобы `@` в параметрах URL не ломал хост.
    for (final sep in const ['/', '?', '#']) {
      final idx = value.indexOf(sep);
      if (idx != -1) value = value.substring(0, idx);
    }

    final atIdx = value.indexOf('@');
    if (atIdx != -1) {
      value = value.substring(atIdx + 1);
    }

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
    if (!_cleanDomainRegex.hasMatch(value)) return null;
    final lastDot = value.lastIndexOf('.');
    if (lastDot == -1 ||
        !RegExp('[a-z]').hasMatch(value.substring(lastDot + 1))) {
      return null;
    }
    return value;
  }

  /// Ищет сервис, которому принадлежит [domain] (от точного совпадения к корню).
  static SmartService? findByDomain(String domain) {
    final clean = extractCleanDomain(domain);
    if (clean == null) return null;
    var candidate = clean;
    while (true) {
      final direct = _domainIndex[candidate];
      if (direct != null) return direct;
      final dot = candidate.indexOf('.');
      if (dot == -1) return null;
      candidate = candidate.substring(dot + 1);
    }
  }

  /// Поиск сервиса по [id].
  static SmartService? byId(String id) => _byId[id];

  /// Дополнительные поисковые алиасы для Android-приложения (по пакету или имени).
  static List<String> extraSearchTermsForApp(String packageName, String label) {
    final byPkg = _packageIndex[packageName.toLowerCase()];
    if (byPkg != null) {
      return [byPkg.name, ...byPkg.aliases, ...byPkg.domains];
    }
    final cleanLabel = label.trim().toLowerCase();
    if (cleanLabel.isEmpty) return const <String>[];
    for (final service in all) {
      if (service.name.toLowerCase() == cleanLabel ||
          service.id == cleanLabel) {
        return [...service.aliases, ...service.domains];
      }
    }
    return const <String>[];
  }

  /// Ищет сервисы по названию, алиасам, раскладке, фонетике, домену и опечаткам.
  static List<SmartService> search(String query, {int limit = 20}) {
    final prepared = SmartSearchMatcher.prepare(query);
    if (prepared.isEmpty) {
      return featured.take(limit).toList(growable: false);
    }

    final domainOwner = findByDomain(query);
    final scored = <({SmartService service, int score})>[];
    for (final service in all) {
      var score = SmartSearchMatcher.score(
        prepared,
        primaryTexts: [service.name, service.id, ...service.aliases],
        secondaryTexts: service.domains,
      );
      if (domainOwner?.id == service.id && score < 1200) {
        score = 1200;
      }
      if (score > 0) scored.add((service: service, score: score));
    }

    scored.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      if (cmp != 0) return cmp;
      final aRank = _featuredRank[a.service.id] ?? 9999;
      final bRank = _featuredRank[b.service.id] ?? 9999;
      if (aRank != bRank) return aRank.compareTo(bRank);
      final lenCmp = a.service.name.length.compareTo(b.service.name.length);
      return lenCmp != 0 ? lenCmp : a.service.name.compareTo(b.service.name);
    });

    return [
      for (var i = 0; i < scored.length && i < limit; i++) scored[i].service,
    ];
  }

  static final RegExp _cleanDomainRegex = RegExp(
    r'^[a-z0-9]([a-z0-9\-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9\-]*[a-z0-9])?)+$',
  );
}
