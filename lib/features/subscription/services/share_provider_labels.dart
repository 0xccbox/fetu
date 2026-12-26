/// Собирает читаемые карточки провайдеров для отправки, раздачи и экспорта.
library;

import '../controllers/providers_controller.dart';
import '../controllers/subscription_controller.dart';
import '../models/share_countries.dart';
import '../models/share_models.dart';
import 'device_key_issuer.dart';
import 'subscription_url_rules.dart';

/// Преобразует список провайдеров в компактные [ShareableProvider] с понятными именами.
List<ShareableProvider> collectShareableProviders(
  ProvidersController providers, {
  String fallbackName = '',
}) {
  final result = <ShareableProvider>[];
  for (final controller in providers.all) {
    final item = shareableProviderOf(
      controller,
      isPrimary: identical(controller, providers.primary),
      fallbackName: fallbackName,
    );
    if (item != null) result.add(item);
  }
  return result;
}

/// Строит [ShareableProvider] для одного контроллера (или `null`, если URL пуст).
ShareableProvider? shareableProviderOf(
  SubscriptionController controller, {
  bool isPrimary = false,
  String fallbackName = '',
}) {
  final url = controller.subscriptionUrl?.trim() ?? '';
  if (url.isEmpty) return null;
  final sub = controller.subscription;
  final domain = SubscriptionUrlRules.displayHost(url);
  final rawName = _firstNonEmpty([
    sub?.branding?.appName,
    sub?.name,
    domain,
    fallbackName,
  ]);
  final name = rawName.toLowerCase() == 'fetu subscription' && domain.isNotEmpty
      ? domain
      : rawName;
  return ShareableProvider(
    id: controller.storageKey,
    name: name,
    url: url,
    domain: domain,
    serverCount: controller.nodes.length,
    countries: sanitizeShareCountries(controller.nodes.map((n) => n.country)),
    supportsDeviceKey: OwnKeyRef.tryParse(url) != null,
    isPrimary: isPrimary,
    isExpired: controller.isExpired,
  );
}

String _firstNonEmpty(List<String?> candidates) {
  for (final raw in candidates) {
    final trimmed = raw?.trim();
    if (trimmed != null && trimmed.isNotEmpty) return trimmed;
  }
  return '';
}
