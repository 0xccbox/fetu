/// Настройки Cabinet API (`cabinet.api`): адрес и список возможностей.
library;

import 'package:meta/meta.dart';

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/security/safe_link_policy.dart';

/// Объявление провайдера: «у меня есть Cabinet API по такому адресу».
///
/// Это только заявка. Адрес проверяется ещё раз при каждом вызове — токен
/// отправляется только при совпадении схемы, хоста и порта с подпиской.
@immutable
class CabinetApiConfig {
  /// Создаёт настройки API.
  const CabinetApiConfig({
    required this.baseUrl,
    required this.capabilities,
    this.token,
  });

  /// Базовый адрес (`https://…/cabinet/v1`), без завершающего `/`.
  final String baseUrl;

  /// Заявленные возможности (только из `CabinetConstants.capabilities`).
  final Set<String> capabilities;

  /// Персональный токен кабинета; если нет — берётся токен из ссылки подписки.
  final String? token;

  /// Заявлена ли возможность.
  bool supports(String capability) => capabilities.contains(capability);

  /// Возможен ли экран управления устройствами.
  bool get canManageDevices => supports('devices.list');

  /// Можно ли менять настройки защиты DNS и режима маршрута устройства.
  bool get canManageSettings => supports('devices.settings');

  /// Можно ли получить каталог шаблонов и списков защиты.
  bool get canReadProtectionCatalog => supports('protection.catalog');

  /// Разбирает блок; `null`, если адрес небезопасен или возможностей нет.
  static CabinetApiConfig? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final link = SafeLinkPolicy.evaluate(raw['base_url']);
    if (link == null || link.isTelegramDeepLink || link.isInternational) {
      return null;
    }
    final capabilities = <String>{
      for (final item in (raw['capabilities'] is List
          ? raw['capabilities'] as List
          : const []))
        if (item is String && CabinetConstants.capabilities.contains(item))
          item,
    };
    if (capabilities.isEmpty) return null;
    final rawToken = raw['token'];
    final token = rawToken is String &&
            rawToken.length >= 8 &&
            rawToken.length <= 512 &&
            RegExp(r'^[A-Za-z0-9._~+/=\-]+$').hasMatch(rawToken)
        ? rawToken
        : null;
    return CabinetApiConfig(
      baseUrl: link.uri.toString().replaceAll(RegExp(r'/+$'), ''),
      capabilities: Set.unmodifiable(capabilities),
      token: token,
    );
  }

  /// JSON-форма.
  Map<String, dynamic> toJson() => {
        'base_url': baseUrl,
        'capabilities': capabilities.toList()..sort(),
        if (token != null) 'token': token,
      };
}
