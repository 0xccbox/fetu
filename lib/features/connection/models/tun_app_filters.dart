/// Фильтры приложений Android-туннеля (`VpnService.Builder`).
///
/// Ядро shoes маршрутизирует только по адресам/доменам/портам и не видит,
/// какому приложению принадлежит соединение. Поэтому правила «по
/// приложениям» для него применяет ОС: приложения из [includePackages]
/// направляются в VPN, остальные идут напрямую (или наоборот —
/// [excludePackages] исключается из VPN). Для sing-box фильтры всегда
/// пусты: правила по приложениям применяет само ядро.
library;

import 'package:flutter/foundation.dart';

@immutable
class TunAppFilters {
  /// Создаёт фильтры приложений.
  const TunAppFilters({
    this.includePackages = const <String>[],
    this.excludePackages = const <String>[],
  });

  /// Единственные приложения, чей трафик входит в VPN (режим selective).
  final List<String> includePackages;

  /// Приложения, исключённые из VPN (режимы global/smart).
  final List<String> excludePackages;

  /// Нет ли активных фильтров (TUN пропускает все приложения).
  bool get isEmpty => includePackages.isEmpty && excludePackages.isEmpty;

  /// Есть ли хотя бы один фильтр.
  bool get isNotEmpty => !isEmpty;

  @override
  bool operator ==(Object other) =>
      other is TunAppFilters &&
      _listEquals(other.includePackages, includePackages) &&
      _listEquals(other.excludePackages, excludePackages);

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(includePackages),
        Object.hashAllUnordered(excludePackages),
      );

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
