import '../../subscription/models/subscription_dns.dart';
import '../models/dns_settings.dart';
import 'dns_catalog.dart';

/// Сервис разрешения эффективной DNS-пары (основной + резервный) из настроек
/// пользователя и необязательного DNS, присланного сторонней VPN-подпиской.
///
/// Обеспечивает два главных инварианта UX и безопасности:
/// 1. Всегда есть независимый резервный DNS-резолвер (`fallback != primary`),
///    чтобы блокировка или падение одного провайдера не ломали весь туннель.
/// 2. Явная политика приоритета ([DnsPreferenceMode]) гарантирует отсутствие
///    скрытых конфликтов между DNS пользователя и DNS в сторонних подписках.
abstract final class DnsResolutionService {
  /// Вычисляет активный [ResolvedDnsConfig] по [settings] и [subscriptionDns].
  static ResolvedDnsConfig resolve({
    required DnsSettings settings,
    SubscriptionDnsConfig? subscriptionDns,
  }) {
    final userPreset = DnsCatalog.byId(settings.presetId);
    final userPrimary = _resolveUserPrimary(settings, userPreset);
    final userFallback = _resolveFallback(settings, userPreset, userPrimary);

    final subPrimary = subscriptionDns?.parsedPrimary;
    final hasSubDns = subPrimary != null;

    if (hasSubDns &&
        settings.preferenceMode == DnsPreferenceMode.subscriptionFirst) {
      final subFallback = subscriptionDns!.parsedFallback;
      final effectiveFallback = (subFallback != null &&
              subFallback.rawAddress != subPrimary.rawAddress)
          ? subFallback
          : (userPrimary.rawAddress != subPrimary.rawAddress
              ? userPrimary
              : userFallback);
      return ResolvedDnsConfig(
        primary: subPrimary,
        fallback: effectiveFallback,
        source: DnsEffectiveSource.subscription,
        activePreset: userPreset,
        subscriptionDnsLabel: subscriptionDns.label ?? subPrimary.displayHost,
        subscriptionHasDns: true,
        isOverridingSubscription: false,
      );
    }

    final source = switch (userPreset.id) {
      DnsSettings.nextDnsPresetId
          when DnsCatalog.nextDnsEndpoint(settings.nextDnsProfileId) != null =>
        DnsEffectiveSource.userNextDns,
      DnsSettings.customPresetId
          when DnsEndpoint.tryParse(settings.customAddress ?? '') != null =>
        DnsEffectiveSource.userCustom,
      _ => DnsEffectiveSource.userPreset,
    };

    return ResolvedDnsConfig(
      primary: userPrimary,
      fallback: userFallback,
      source: source,
      activePreset: userPreset,
      subscriptionDnsLabel: subscriptionDns?.label ?? subPrimary?.displayHost,
      subscriptionHasDns: hasSubDns,
      isOverridingSubscription: hasSubDns,
    );
  }

  static DnsEndpoint _resolveUserPrimary(
    DnsSettings settings,
    DnsPreset preset,
  ) {
    if (preset.id == DnsSettings.nextDnsPresetId) {
      final endpoint = DnsCatalog.nextDnsEndpoint(settings.nextDnsProfileId);
      if (endpoint != null) return endpoint;
      return DnsCatalog.defaultPreset.primary;
    }
    if (preset.id == DnsSettings.customPresetId) {
      final parsed = DnsEndpoint.tryParse(settings.customAddress ?? '');
      if (parsed != null) return parsed;
      return DnsCatalog.defaultPreset.primary;
    }
    return preset.primary;
  }

  static DnsEndpoint _resolveFallback(
    DnsSettings settings,
    DnsPreset userPreset,
    DnsEndpoint userPrimary,
  ) {
    final chosenFallbackId = settings.fallbackPresetId;
    if (chosenFallbackId != null &&
        chosenFallbackId != userPreset.id &&
        chosenFallbackId != DnsSettings.customPresetId &&
        chosenFallbackId != DnsSettings.nextDnsPresetId) {
      final explicit = DnsCatalog.byId(chosenFallbackId);
      if (explicit.primary.rawAddress != userPrimary.rawAddress) {
        return explicit.primary;
      }
    }

    final autoFallback = DnsCatalog.automaticFallbackFor(userPreset.id);
    if (autoFallback.primary.rawAddress != userPrimary.rawAddress) {
      return autoFallback.primary;
    }
    return DnsCatalog.defaultFallbackPreset.primary;
  }
}
