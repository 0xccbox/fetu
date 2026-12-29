/// Предложение провайдера по настройкам маршрутизации (аудит B46).
///
/// Если пользователь уже сохранил свои настройки, новые рекомендации из
/// подписки не применяются молча: они показываются на экране маршрутизации,
/// и пользователь сам решает, применить ли их.
library;

import 'package:meta/meta.dart';

import 'routing_mode.dart';

/// Набор рекомендованных провайдером параметров раздельного туннелирования.
@immutable
class ProviderRoutingSuggestion {
  /// Создаёт предложение; поля со значением `null` провайдер не задавал.
  const ProviderRoutingSuggestion({
    this.mode,
    this.regionCode,
    this.bypassLocalNetwork,
    this.splitDnsEnabled,
  });

  /// Рекомендованный режим маршрутизации.
  final RoutingMode? mode;

  /// Рекомендованный региональный пакет.
  final String? regionCode;

  /// Рекомендованный обход локальной сети.
  final bool? bypassLocalNetwork;

  /// Рекомендованный умный Split-DNS.
  final bool? splitDnsEnabled;

  /// Есть ли хоть одна рекомендация.
  bool get isEmpty =>
      mode == null &&
      regionCode == null &&
      bypassLocalNetwork == null &&
      splitDnsEnabled == null;

  /// Отпечаток рекомендаций: по нему повторная синхронизация не показывает
  /// ту же подсказку снова после того, как пользователь её отклонил.
  String get signature => '${mode?.name ?? ''}|${regionCode ?? ''}|'
      '${bypassLocalNetwork ?? ''}|${splitDnsEnabled ?? ''}';

  @override
  bool operator ==(Object other) =>
      other is ProviderRoutingSuggestion &&
      mode == other.mode &&
      regionCode == other.regionCode &&
      bypassLocalNetwork == other.bypassLocalNetwork &&
      splitDnsEnabled == other.splitDnsEnabled;

  @override
  int get hashCode =>
      Object.hash(mode, regionCode, bypassLocalNetwork, splitDnsEnabled);
}
