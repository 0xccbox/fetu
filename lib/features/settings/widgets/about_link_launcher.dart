import 'package:url_launcher/url_launcher.dart';

/// Открывает [url] во внешнем приложении, только если схема — `https`.
///
/// Небезопасные, некорректные и не поддерживаемые устройством ссылки
/// игнорируются без падения приложения.
Future<void> openExternalHttps(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    // На устройствах без браузера (часть Android TV / Linux) открытие недоступно.
  }
}
