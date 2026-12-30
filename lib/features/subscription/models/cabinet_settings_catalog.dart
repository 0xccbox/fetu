part of 'cabinet_settings.dart';

/// Каталог шаблонов и списков, отданный провайдером для этого ключа.
@immutable
class ProtectionCatalog {
  /// Создаёт каталог.
  const ProtectionCatalog({
    required this.presets,
    required this.lists,
  });

  /// Шаблоны.
  final List<ProtectionPreset> presets;

  /// Доступные списки.
  final List<ProtectionList> lists;

  /// Разбирает ответ `GET /protection/catalog`.
  static ProtectionCatalog fromJson(Map<String, dynamic> json) {
    final presets = <ProtectionPreset>[];
    final rawPresets = json['presets'];
    if (rawPresets is List) {
      for (final item in rawPresets) {
        if (presets.length >= CabinetConstants.maxProtectionEntries) break;
        final preset = ProtectionPreset.fromJson(item);
        if (preset != null) presets.add(preset);
      }
    }
    final lists = <ProtectionList>[];
    final rawLists = json['lists'];
    if (rawLists is List) {
      for (final item in rawLists) {
        if (lists.length >= CabinetConstants.maxProtectionEntries) break;
        final list = ProtectionList.fromJson(item);
        if (list != null) lists.add(list);
      }
    }
    return ProtectionCatalog(
      presets: List.unmodifiable(presets),
      lists: List.unmodifiable(lists),
    );
  }
}

/// Шаблон DNS-фильтрации из каталога провайдера.
@immutable
class ProtectionPreset {
  /// Создаёт шаблон.
  const ProtectionPreset({
    required this.id,
    required this.name,
    this.description = '',
    this.risk = '',
    this.lists = const <String>[],
    this.child = false,
    this.recommended = false,
  });

  /// Идентификатор шаблона (`standard`, `family`, …).
  final String id;

  /// Название.
  final String name;

  /// Описание для пользователя.
  final String description;

  /// Оценка риска (`low`, `medium`, `high`).
  final String risk;

  /// Списки, входящие в шаблон.
  final List<String> lists;

  /// Шаблон для детских устройств.
  final bool child;

  /// Рекомендован провайдером.
  final bool recommended;

  /// Разбирает шаблон; `null`, если нет корректного id.
  static ProtectionPreset? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = CabinetTextSanitizer.cleanId(
      raw['id'],
      maxLength: CabinetConstants.maxIdLength,
    );
    if (id == null) return null;
    return ProtectionPreset(
      id: id,
      name: CabinetTextSanitizer.clean(
            raw['name'],
            maxLength: CabinetConstants.maxProtectionTextLength,
          ) ??
          id,
      description: CabinetTextSanitizer.clean(
            raw['description'],
            maxLength: CabinetConstants.maxProtectionTextLength,
          ) ??
          '',
      risk: switch (raw['risk']) {
        'low' || 'medium' || 'high' => raw['risk'] as String,
        _ => '',
      },
      lists: _cleanList(raw['lists']),
      child: CabinetTextSanitizer.flag(raw['child'], fallback: false),
      recommended:
          CabinetTextSanitizer.flag(raw['recommended'], fallback: false),
    );
  }
}

/// Подключаемый DNS-список из каталога провайдера.
@immutable
class ProtectionList {
  /// Создаёт описание списка.
  const ProtectionList({
    required this.id,
    required this.name,
    this.description = '',
    this.category = '',
    this.group = '',
    this.risk = '',
    this.recommended = false,
    this.defaultOn = false,
    this.aggressiveDefault = false,
    this.mandatory = false,
    this.entries = 0,
  });

  /// Идентификатор списка.
  final String id;

  /// Название.
  final String name;

  /// Описание.
  final String description;

  /// Категория (`ads`, `tracking`, …).
  final String category;

  /// Группа в интерфейсе.
  final String group;

  /// Риск.
  final String risk;

  /// Рекомендован.
  final bool recommended;

  /// Включён по умолчанию.
  final bool defaultOn;

  /// Включён в агрессивном режиме.
  final bool aggressiveDefault;

  /// Обязателен: выключить нельзя.
  final bool mandatory;

  /// Сколько записей в списке.
  final int entries;

  /// Разбирает список; `null` без корректного id.
  static ProtectionList? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = CabinetTextSanitizer.cleanId(
      raw['id'],
      maxLength: CabinetConstants.maxIdLength,
    );
    if (id == null) return null;
    final entries = raw['entries'];
    return ProtectionList(
      id: id,
      name: CabinetTextSanitizer.clean(
            raw['name'],
            maxLength: CabinetConstants.maxProtectionTextLength,
          ) ??
          id,
      description: CabinetTextSanitizer.clean(
            raw['description'],
            maxLength: CabinetConstants.maxProtectionTextLength,
          ) ??
          '',
      category: CabinetTextSanitizer.clean(
            raw['category'],
            maxLength: CabinetConstants.maxIdLength,
          ) ??
          '',
      group: CabinetTextSanitizer.clean(
            raw['group'],
            maxLength: CabinetConstants.maxIdLength,
          ) ??
          '',
      risk: switch (raw['risk']) {
        'low' || 'medium' || 'high' => raw['risk'] as String,
        _ => '',
      },
      recommended:
          CabinetTextSanitizer.flag(raw['recommended'], fallback: false),
      defaultOn: CabinetTextSanitizer.flag(raw['default_on'], fallback: false),
      aggressiveDefault:
          CabinetTextSanitizer.flag(raw['aggressive_default'], fallback: false),
      mandatory: CabinetTextSanitizer.flag(raw['mandatory'], fallback: false),
      entries: entries is int && entries >= 0 ? entries : 0,
    );
  }
}
