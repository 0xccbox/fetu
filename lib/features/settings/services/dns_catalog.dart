import '../models/dns_settings.dart';
import 'dns_catalog_presets.dart';

/// Кураторский каталог публичных DNS-серверов по базе знаний AdGuard DNS
/// («Known DNS providers») с проверенными DoH-точками и перекрёстным резервом.
abstract final class DnsCatalog {
  /// Полный упорядоченный список пресетов каталога.
  static const List<DnsPreset> presets = kDnsCatalogPresets;

  static final Map<String, DnsPreset> _byId = {
    for (final preset in presets) preset.id: preset,
  };

  /// Возвращает пресет по [id] или пресет по умолчанию, если [id] не найден.
  static DnsPreset byId(String id) =>
      _byId[id] ?? _byId[DnsSettings.defaultPresetId]!;

  /// Есть ли пресет с таким [id] в каталоге.
  static bool isKnownPresetId(String id) => _byId.containsKey(id);

  /// Пресет по умолчанию (`cloudflare_standard`).
  static DnsPreset get defaultPreset => byId(DnsSettings.defaultPresetId);

  /// Резервный пресет по умолчанию (`quad9_recommended`).
  static DnsPreset get defaultFallbackPreset => byId('quad9_recommended');

  /// Пресеты выбранной [category].
  static List<DnsPreset> forCategory(DnsCategory category) =>
      presets.where((p) => p.category == category).toList(growable: false);

  /// Порядок «Все»: сначала проверенные популярные, затем свои серверы,
  /// потом остальной каталог. Чтобы свой DNS не прятался в самом низу.
  static const List<String> _featuredIds = [
    'cloudflare_standard',
    'quad9_recommended',
    'adguard_default',
    DnsSettings.nextDnsPresetId,
    DnsSettings.customPresetId,
  ];

  /// Что показать во вкладке [category] (`null` — все пресеты).
  static List<DnsPreset> visibleFor(DnsCategory? category) {
    if (category != null) return forCategory(category);
    final featured = [for (final id in _featuredIds) byId(id)];
    final rest = presets.where((p) => !_featuredIds.contains(p.id));
    return [...featured, ...rest];
  }

  /// Безопасный перекрёстный резерв от другого провайдера для [primaryId].
  static DnsPreset automaticFallbackFor(String primaryId) {
    final preset = byId(primaryId);
    final suggestedId = preset.defaultFallbackId;
    if (suggestedId != null && suggestedId != primaryId) {
      return byId(suggestedId);
    }
    return primaryId == 'cloudflare_standard'
        ? defaultFallbackPreset
        : defaultPreset;
  }

  /// Проверяет и формирует конечную точку NextDNS по [profileId].
  static DnsEndpoint? nextDnsEndpoint(String? profileId) {
    if (profileId == null) return null;
    final clean = profileId.trim();
    if (!RegExp(r'^[A-Za-z0-9_-]{4,24}$').hasMatch(clean)) return null;
    return DnsEndpoint(rawAddress: 'https://dns.nextdns.io/$clean');
  }
}
