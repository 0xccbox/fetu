import 'package:meta/meta.dart';

import '../../settings/models/dns_settings.dart';

/// DNS-рекомендация, переданная провайдером в подписке или URI.
@immutable
class SubscriptionDnsConfig {
  /// Создаёт DNS-конфигурацию подписки.
  const SubscriptionDnsConfig({
    required this.primary,
    this.fallback,
    this.label,
  });

  /// Основной DNS-адрес подписки (DoH/DoT/DoQ/IP).
  final String primary;

  /// Опциональный резервный DNS-адрес подписки.
  final String? fallback;

  /// Необязательное читаемое название (например, «Provider SmartDNS»).
  final String? label;

  /// Разобранный основной адрес, либо `null` если строка невалидна.
  DnsEndpoint? get parsedPrimary => DnsEndpoint.tryParse(primary);

  /// Разобранный резервный адрес, либо `null` если отсутствует/невалиден.
  DnsEndpoint? get parsedFallback =>
      fallback == null ? null : DnsEndpoint.tryParse(fallback!);

  /// Разбирает блок `features.dns` из JSON подписки.
  static SubscriptionDnsConfig? fromJson(dynamic raw) {
    if (raw is String) {
      final cleaned = raw.trim();
      if (cleaned.isEmpty || DnsEndpoint.tryParse(cleaned) == null) {
        return null;
      }
      return SubscriptionDnsConfig(primary: cleaned);
    }
    if (raw is! Map) return null;
    final map = raw.cast<String, dynamic>();
    final primary = (map['primary'] as String?)?.trim() ??
        (map['doh'] as String?)?.trim() ??
        (map['server'] as String?)?.trim() ??
        '';
    if (primary.isEmpty || DnsEndpoint.tryParse(primary) == null) return null;
    final fallbackRaw = (map['fallback'] as String?)?.trim() ??
        (map['backup'] as String?)?.trim();
    final fallback = (fallbackRaw != null &&
            fallbackRaw.isNotEmpty &&
            DnsEndpoint.tryParse(fallbackRaw) != null)
        ? fallbackRaw
        : null;
    final labelRaw =
        (map['label'] as String?)?.trim() ?? (map['name'] as String?)?.trim();
    final label = (labelRaw != null && labelRaw.isNotEmpty) ? labelRaw : null;
    return SubscriptionDnsConfig(
      primary: primary,
      fallback: fallback,
      label: label,
    );
  }

  /// Сериализует DNS-блок обратно в JSON-карту.
  Map<String, dynamic> toJson() => {
        'primary': primary,
        if (fallback != null) 'fallback': fallback,
        if (label != null) 'label': label,
      };

  @override
  bool operator ==(Object other) =>
      other is SubscriptionDnsConfig &&
      other.primary == primary &&
      other.fallback == fallback &&
      other.label == label;

  @override
  int get hashCode => Object.hash(primary, fallback, label);
}
