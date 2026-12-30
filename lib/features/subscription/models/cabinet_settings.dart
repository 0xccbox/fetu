/// Настройки защиты ключа из Cabinet API (`GET/PATCH /devices/{id}/settings`).
library;

import 'package:meta/meta.dart';

import '../../../core/constants/cabinet_constants.dart';
import 'cabinet_device.dart';
import 'cabinet_text.dart';

part 'cabinet_settings_catalog.dart';

/// Индивидуальная защита DNS/реклама для одного ключа.
@immutable
class ProtectionSettings {
  /// Создаёт настройки.
  const ProtectionSettings({
    this.preset = '',
    this.lists = const <String>[],
    this.listsSet = false,
    this.adsLevel = 'normal',
    this.child = false,
    this.allowDomains = const <String>[],
    this.blockDomains = const <String>[],
  });

  /// Выбранный шаблон (может быть пустым у старых ключей).
  final String preset;

  /// Явно выбранные списки.
  final List<String> lists;

  /// Списки заданы явно (иначе работают умолчания по уровню рекламы).
  final bool listsSet;

  /// Уровень блокировки рекламы: `normal` или `aggressive`.
  final String adsLevel;

  /// Детский режим (дополнительно блокирует взрослый контент).
  final bool child;

  /// Домены, которые не нужно блокировать.
  final List<String> allowDomains;

  /// Домены, которые нужно блокировать.
  final List<String> blockDomains;

  /// Пустой ли пресет/списки — защита ещё не настроена на ключе.
  bool get isConfigured => preset.isNotEmpty || listsSet || lists.isNotEmpty;

  /// Разбирает настройки из ответа сервера/JSON; `null` — защиты на ключе нет.
  static ProtectionSettings? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final preset = CabinetTextSanitizer.cleanId(
          raw['preset'],
          maxLength: CabinetConstants.maxIdLength,
        ) ??
        '';
    final ads = raw['ads_level'] == 'aggressive' ? 'aggressive' : 'normal';
    return ProtectionSettings(
      preset: preset,
      lists: _cleanList(raw['lists']),
      listsSet: CabinetTextSanitizer.flag(raw['lists_set'], fallback: false),
      adsLevel: ads,
      child: CabinetTextSanitizer.flag(raw['child'], fallback: false),
      allowDomains: _cleanDomains(raw['allow_domains']),
      blockDomains: _cleanDomains(raw['block_domains']),
    );
  }

  /// Копия с заменёнными полями.
  ProtectionSettings copyWith({
    String? preset,
    List<String>? lists,
    bool? listsSet,
    String? adsLevel,
    bool? child,
    List<String>? allowDomains,
    List<String>? blockDomains,
  }) =>
      ProtectionSettings(
        preset: preset ?? this.preset,
        lists: lists ?? this.lists,
        listsSet: listsSet ?? this.listsSet,
        adsLevel: adsLevel ?? this.adsLevel,
        child: child ?? this.child,
        allowDomains: allowDomains ?? this.allowDomains,
        blockDomains: blockDomains ?? this.blockDomains,
      );

  /// JSON для PATCH: только поля настроек, без служебных.
  Map<String, dynamic> toJson() => {
        if (preset.isNotEmpty) 'preset': preset,
        'lists': lists,
        'lists_set': listsSet,
        'ads_level': adsLevel,
        'child': child,
        'allow_domains': allowDomains,
        'block_domains': blockDomains,
      };

  /// Эффективные списки как в кабинете: явные или по уровню/детскому режиму.
  List<String> effectiveLists(ProtectionCatalog? catalog) {
    if (listsSet || lists.isNotEmpty) return [...lists]..sort();
    final listsCatalog = catalog?.lists ?? const <ProtectionList>[];
    if (listsCatalog.isEmpty) return const <String>[];
    final ids = <String>[];
    for (final l in listsCatalog) {
      if (l.mandatory || l.defaultOn) {
        ids.add(l.id);
      } else if (child && l.category == 'adult') {
        ids.add(l.id);
      } else if (adsLevel == 'aggressive' &&
          l.aggressiveDefault &&
          !l.mandatory) {
        ids.add(l.id);
      } else if (adsLevel == 'aggressive' &&
          l.category == 'ads' &&
          !l.mandatory) {
        ids.add(l.id);
      }
    }
    ids.sort();
    return ids;
  }

  /// Уровень рекламы, соответствующий выбранным спискам.
  static String deriveAdsLevel(
    Iterable<String> ids,
    ProtectionCatalog? catalog,
  ) {
    final picked = ids.toSet();
    final lists = catalog?.lists ?? const <ProtectionList>[];
    for (final l in lists) {
      if (picked.contains(l.id) &&
          (l.aggressiveDefault || l.risk == 'medium' || l.risk == 'high')) {
        return 'aggressive';
      }
    }
    return 'normal';
  }

  /// Применить шаблон [presetId], сохранив домены-исключения.
  ProtectionSettings withPreset(String presetId, ProtectionCatalog catalog) {
    ProtectionPreset? preset;
    for (final p in catalog.presets) {
      if (p.id == presetId) {
        preset = p;
        break;
      }
    }
    preset ??= catalog.presets.isEmpty ? null : catalog.presets.first;
    if (preset == null) return this;
    final sorted = [...preset.lists]..sort();
    return ProtectionSettings(
      preset: preset.id,
      lists: sorted,
      listsSet: true,
      adsLevel: deriveAdsLevel(sorted, catalog),
      child: preset.child,
      allowDomains: allowDomains,
      blockDomains: blockDomains,
    );
  }

  /// Переключить список [listId] и вернуть новые настройки.
  ProtectionSettings toggleList(
    String listId,
    ProtectionCatalog? catalog,
  ) {
    final next = <String>{...effectiveLists(catalog)};
    if (!next.remove(listId)) next.add(listId);
    final sorted = next.toList()..sort();
    final adultSelected = (catalog?.lists ?? const <ProtectionList>[])
        .any((l) => l.category == 'adult' && next.contains(l.id));
    final result = ProtectionSettings(
      preset: '',
      lists: sorted,
      listsSet: true,
      adsLevel: deriveAdsLevel(sorted, catalog),
      child: adultSelected,
      allowDomains: allowDomains,
      blockDomains: blockDomains,
    );
    return result.copyWith(
      preset: resolvePresetId(result, catalog),
    );
  }

  /// Совпадает ли набор списков с каким-то шаблоном; иначе `custom`.
  static String resolvePresetId(
    ProtectionSettings settings,
    ProtectionCatalog? catalog,
  ) {
    final lists = settings.effectiveLists(catalog);
    for (final preset in catalog?.presets ?? const <ProtectionPreset>[]) {
      final presetLists = [...preset.lists]..sort();
      if (preset.child == settings.child &&
          presetLists.length == lists.length &&
          _listEquals(presetLists, lists)) {
        return preset.id;
      }
    }
    return 'custom';
  }

  @override
  bool operator ==(Object other) =>
      other is ProtectionSettings &&
      other.preset == preset &&
      other.listsSet == listsSet &&
      other.adsLevel == adsLevel &&
      other.child == child &&
      _listEquals(other.lists, lists) &&
      _listEquals(other.allowDomains, allowDomains) &&
      _listEquals(other.blockDomains, blockDomains);

  @override
  int get hashCode => Object.hash(
        preset,
        Object.hashAll(lists),
        listsSet,
        adsLevel,
        child,
        Object.hashAll(allowDomains),
        Object.hashAll(blockDomains),
      );
}

/// Настройки ключа из `GET /devices/{id}/settings`.
@immutable
class CabinetDeviceSettings {
  /// Создаёт снимок настроек.
  const CabinetDeviceSettings({
    required this.device,
    this.policyVersion = 0,
    this.protection,
    this.trafficMode = 'smart',
    this.strictDns = false,
    this.protectionAvailable = false,
    this.protectionManaged = false,
    this.maxExceptionDomains = 500,
  });

  /// Устройство (ключ), к которому относятся настройки.
  final CabinetDevice device;

  /// Версия политики (растёт при правке через кабинет).
  final int policyVersion;

  /// Защита DNS/реклама, если включена на ключе.
  final ProtectionSettings? protection;

  /// Режим маршрута: `smart` или `full`.
  final String trafficMode;

  /// Строгий DNS (полный туннель для DNS).
  final bool strictDns;

  /// Доступен ли каталог защиты на сервере.
  final bool protectionAvailable;

  /// Защиту задаёт администратор (менять нельзя).
  final bool protectionManaged;

  /// Максимум доменов-исключений, который примет сервер.
  final int maxExceptionDomains;

  /// Разбирает ответ `GET /devices/{id}/settings`.
  static CabinetDeviceSettings fromJson(Map<String, dynamic> json) {
    final rawDevice = json['device'];
    final device = CabinetDevice.fromJson(rawDevice) ??
        const CabinetDevice(id: '0', name: '');
    final version = json['policy_version'];
    final max = json['max_exception_domains'];
    return CabinetDeviceSettings(
      device: device,
      policyVersion: version is int ? version : 0,
      protection: ProtectionSettings.fromJson(json['protection']),
      trafficMode: json['traffic_mode'] == 'full' ? 'full' : 'smart',
      strictDns: CabinetTextSanitizer.flag(json['strict_dns'], fallback: false),
      protectionAvailable: CabinetTextSanitizer.flag(
        json['protection_available'],
        fallback: false,
      ),
      protectionManaged: CabinetTextSanitizer.flag(
        json['protection_managed'],
        fallback: false,
      ),
      maxExceptionDomains:
          max is int && max >= 0 ? max : CabinetConstants.maxExceptionDomains,
    );
  }
}

/// Ответ `GET /protection/catalog`.
@immutable
class CabinetProtectionCatalog {
  /// Создаёт ответ каталога.
  const CabinetProtectionCatalog({
    required this.available,
    required this.managed,
    this.catalog,
  });

  /// Каталог доступен на сервере.
  final bool available;

  /// Настройки защищены администратором.
  final bool managed;

  /// Шаблоны и списки.
  final ProtectionCatalog? catalog;

  /// Разбирает ответ `GET /protection/catalog`.
  static CabinetProtectionCatalog fromJson(Map<String, dynamic> json) {
    final rawCatalog = json['catalog'];
    return CabinetProtectionCatalog(
      available: CabinetTextSanitizer.flag(json['available'], fallback: false),
      managed: CabinetTextSanitizer.flag(json['managed'], fallback: false),
      catalog: rawCatalog is Map<String, dynamic>
          ? ProtectionCatalog.fromJson(rawCatalog)
          : null,
    );
  }
}

List<String> _cleanList(Object? raw) {
  final out = <String>{};
  if (raw is List) {
    for (final item in raw) {
      final id = CabinetTextSanitizer.cleanId(
        item,
        maxLength: CabinetConstants.maxIdLength,
      );
      if (id != null) out.add(id);
      if (out.length >= CabinetConstants.maxProtectionEntries) break;
    }
  }
  return List.unmodifiable(out);
}

List<String> _cleanDomains(Object? raw) {
  final out = <String>{};
  if (raw is List) {
    for (final item in raw) {
      final text = CabinetTextSanitizer.clean(
        item,
        maxLength: CabinetConstants.maxExceptionDomainLength,
      );
      if (text == null) continue;
      final domain = text
          .toLowerCase()
          .replaceAll(RegExp(r'^\+\.|^domain:'), '')
          .replaceAll(RegExp(r'\.+$'), '');
      if (domain.isEmpty || domain.contains(RegExp(r'[\s/\\@:?#]'))) continue;
      if (!domain.contains('.')) continue;
      out.add(domain);
      if (out.length >= CabinetConstants.maxExceptionDomains) break;
    }
  }
  return List.unmodifiable(out);
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
