/// Открытие ссылок провайдера из кабинета: проверка и запуск во внешнем приложении.
library;

import 'package:url_launcher/url_launcher.dart';

import '../../../core/security/safe_link_policy.dart';

/// Проверяет и открывает ссылки кабинета.
///
/// Запуск — только во внешнем приложении/браузере (не во встроенном WebView),
/// поэтому страница провайдера не получает доступа к данным приложения.
class CabinetLinkOpener {
  /// Создаёт сервис; [launcher] подменяется в тестах.
  CabinetLinkOpener({Future<bool> Function(Uri uri)? launcher})
      : _launcher = launcher ?? _launchExternal;

  final Future<bool> Function(Uri uri) _launcher;

  /// Проверяет [url] политикой безопасности; `null` — ссылка недопустима.
  ///
  /// [trustedHosts] — домены подписки, открываемые без подтверждения.
  SafeLink? evaluate(String? url, {required Iterable<String> trustedHosts}) =>
      SafeLinkPolicy.evaluate(url, trustedHosts: trustedHosts);

  /// Открывает уже проверенную [link]; `false` при любой ошибке запуска.
  Future<bool> open(SafeLink link) async {
    try {
      return await _launcher(link.uri);
    } on Exception {
      // Адрес и детали ошибки плагина не логируются (правило 16).
      return false;
    }
  }

  static Future<bool> _launchExternal(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
