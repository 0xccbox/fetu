import 'package:url_launcher/url_launcher.dart';

/// Открывает [url] во внешнем приложении, только если схема — `https`.
///
/// Небезопасные и некорректные ссылки молча игнорируются.
Future<void> openExternalHttps(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
