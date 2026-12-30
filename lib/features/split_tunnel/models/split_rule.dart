/// Иммутабельная модель правила раздельного туннелирования.
library;

import 'package:meta/meta.dart';

import 'rule_action.dart';
import 'rule_type.dart';

/// Правило маршрутизации трафика (Split Tunneling).
///
/// Совпавший с [pattern] трафик направляется согласно [action].
/// Порядок применения правил определяется их позицией в списке
/// контроллера — первое совпадение выигрывает.
@immutable
class SplitRule {
  /// Создаёт правило.
  const SplitRule({
    required this.id,
    required this.type,
    required this.pattern,
    required this.action,
    this.enabled = true,
    this.builtin = false,
    this.pathRegex,
    this.exitServerId,
  });

  /// Уникальный идентификатор правила.
  ///
  /// Пользовательские: `user:<timestamp>`;
  /// из пресетов: `preset:<setId>:<pattern>` (детерминированный).
  final String id;

  /// Тип сопоставления.
  final RuleType type;

  /// Паттерн (домен, CIDR, regex, GeoIP-код или пакет приложения).
  final String pattern;

  /// Разделитель многозначного [pattern] (запятые и пробелы).
  ///
  /// Один скомпилированный RegExp на всё приложение: список правил
  /// разбирается в горячих путях (сборка конфига, экраны правил).
  static final RegExp _valueSeparator = RegExp(r'[,\s]+');

  /// Разбивает многозначный [pattern] на значения без пустых элементов.
  static List<String> splitPattern(String pattern) => pattern
      .split(_valueSeparator)
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList(growable: false);

  /// Разбивает список имён процессов: разделитель только запятая.
  ///
  /// Имена файлов могут содержать пробелы (`My Game.exe`), поэтому общий
  /// [splitPattern] для них не подходит.
  static List<String> splitProcessNames(String pattern) => pattern
      .split(',')
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList(growable: false);

  /// Содержит ли устаревшие коды стран, которые ядро пропускает.
  bool get hasLegacyGeoIpCountries =>
      type == RuleType.geoip &&
      splitPattern(pattern).any((code) => code.toLowerCase() != 'private');

  /// Действие над совпавшим трафиком.
  final RuleAction action;

  /// Активно ли правило (выключенное не попадает в конфигурацию).
  final bool enabled;

  /// Правило пришло из предустановленного набора.
  final bool builtin;

  /// Маска папки программы для `process_path_regex` (только для [RuleType.process]).
  ///
  /// Покрывает все процессы из папки установки (службы, обновления, игры).
  final String? pathRegex;

  /// Идентификатор закреплённого сервера для действия `RuleAction.server`.
  ///
  /// Хранится только идентификатор узла: сами адреса и ключи остаются в
  /// защищённом хранилище подписок. Для остальных действий поле равно `null`.
  final String? exitServerId;

  /// Восстанавливает правило из JSON хранилища.
  factory SplitRule.fromJson(Map<String, dynamic> json) {
    String text(Object? value) => value is String ? value.trim() : '';
    final rawPath = text(json['path_regex']);
    final rawExit = text(json['exit_server_id']);
    var action = RuleAction.fromName(
      json['action'] is String ? json['action'] as String : null,
    );
    // Правило «через сервер» без привязки безопаснее считать обычным proxy:
    // так повреждённое хранилище не создаст несуществующий выход в ядре.
    if (action == RuleAction.server && rawExit.isEmpty) {
      action = RuleAction.proxy;
    }
    final exitServerId = action == RuleAction.server ? rawExit : '';
    return SplitRule(
      id: text(json['id']),
      type: RuleType.fromName(
        json['type'] is String ? json['type'] as String : null,
      ),
      pattern: text(json['pattern']),
      action: action,
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
      builtin: json['builtin'] is bool ? json['builtin'] as bool : false,
      pathRegex: rawPath.isEmpty ? null : rawPath,
      exitServerId: exitServerId.isEmpty ? null : exitServerId,
    );
  }

  /// Сериализует правило в JSON для хранилища.
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.singBoxKey,
        'pattern': pattern,
        'action': action.name,
        'enabled': enabled,
        'builtin': builtin,
        if (pathRegex != null && pathRegex!.isNotEmpty) 'path_regex': pathRegex,
        if (action == RuleAction.server &&
            exitServerId != null &&
            exitServerId!.isNotEmpty)
          'exit_server_id': exitServerId,
      };

  /// Копия правила с заменёнными полями.
  ///
  /// [clearPathRegex] явно убирает маску папки, если она была задана.
  /// [clearExitServerId] явно убирает привязку к серверу.
  SplitRule copyWith({
    String? id,
    RuleType? type,
    String? pattern,
    RuleAction? action,
    bool? enabled,
    bool? builtin,
    String? pathRegex,
    bool clearPathRegex = false,
    String? exitServerId,
    bool clearExitServerId = false,
  }) =>
      SplitRule(
        id: id ?? this.id,
        type: type ?? this.type,
        pattern: pattern ?? this.pattern,
        action: action ?? this.action,
        enabled: enabled ?? this.enabled,
        builtin: builtin ?? this.builtin,
        pathRegex: clearPathRegex ? null : (pathRegex ?? this.pathRegex),
        exitServerId:
            clearExitServerId ? null : (exitServerId ?? this.exitServerId),
      );

  @override
  bool operator ==(Object other) =>
      other is SplitRule &&
      other.id == id &&
      other.type == type &&
      other.pattern == pattern &&
      other.action == action &&
      other.enabled == enabled &&
      other.builtin == builtin &&
      other.pathRegex == pathRegex &&
      other.exitServerId == exitServerId;

  @override
  int get hashCode => Object.hash(
        id,
        type,
        pattern,
        action,
        enabled,
        builtin,
        pathRegex,
        exitServerId,
      );

  @override
  String toString() =>
      'SplitRule($id, ${type.singBoxKey} $pattern → ${action.outboundTag}'
      '${enabled ? '' : ', off'})';
}
