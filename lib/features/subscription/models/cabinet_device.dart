/// Устройство аккаунта из Cabinet API (`GET /devices`).
library;

import 'package:meta/meta.dart';

import '../../../core/constants/cabinet_constants.dart';
import 'cabinet_text.dart';

/// Вид устройства (влияет только на иконку).
enum CabinetDeviceKind {
  /// Телефон.
  phone,

  /// Планшет.
  tablet,

  /// Компьютер.
  pc,

  /// Телевизор.
  tv,

  /// Прочее.
  other;

  /// Разбирает вид; неизвестное значение превращается в [other].
  static CabinetDeviceKind parse(Object? raw) => switch (raw) {
        'phone' => phone,
        'tablet' => tablet,
        'pc' || 'desktop' || 'laptop' => pc,
        'tv' => tv,
        _ => other,
      };
}

/// Устройство аккаунта.
@immutable
class CabinetDevice {
  /// Создаёт устройство.
  const CabinetDevice({
    required this.id,
    required this.name,
    this.kind = CabinetDeviceKind.other,
    this.lastSeen,
    this.isCurrent = false,
  });

  /// Идентификатор на стороне провайдера.
  final String id;

  /// Имя устройства.
  final String name;

  /// Вид.
  final CabinetDeviceKind kind;

  /// Последняя активность.
  final DateTime? lastSeen;

  /// Это устройство, с которого открыто приложение.
  final bool isCurrent;

  /// Разбирает устройство; `null` при отсутствии id.
  static CabinetDevice? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final rawId = raw['id'];
    final id = CabinetTextSanitizer.cleanId(
      rawId is num ? rawId.toInt().toString() : rawId,
      maxLength: CabinetConstants.maxIdLength,
    );
    if (id == null) return null;
    return CabinetDevice(
      id: id,
      name: CabinetTextSanitizer.clean(
            raw['name'],
            maxLength: CabinetConstants.maxDeviceNameLength,
          ) ??
          '#$id',
      kind: CabinetDeviceKind.parse(raw['kind']),
      lastSeen: CabinetTextSanitizer.date(raw['last_seen']),
      isCurrent: CabinetTextSanitizer.flag(raw['current'], fallback: false),
    );
  }
}

/// Список устройств и лимит тарифа.
@immutable
class CabinetDevices {
  /// Создаёт снимок списка.
  const CabinetDevices({required this.devices, this.limit = 0});

  /// Устройства.
  final List<CabinetDevice> devices;

  /// Лимит устройств (0 — без лимита).
  final int limit;

  /// Разбирает ответ `GET /devices`.
  static CabinetDevices fromJson(Map<String, dynamic> json) {
    final raw = json['devices'];
    final list = <CabinetDevice>[];
    if (raw is List) {
      for (final item in raw) {
        if (list.length >= CabinetConstants.maxDevices) break;
        final device = CabinetDevice.fromJson(item);
        if (device != null) list.add(device);
      }
    }
    final limit = json['limit'];
    return CabinetDevices(
      devices: List.unmodifiable(list),
      limit: limit is num && limit >= 0 ? limit.toInt() : 0,
    );
  }
}
