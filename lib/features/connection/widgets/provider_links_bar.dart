import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../subscription/models/subscription_branding.dart';
import 'provider_quick_links.dart';

/// Сообщение провайдера над списком серверов и ссылки провайдера.
class ProviderLinksBar extends StatelessWidget {
  /// Создаёт карточку с сообщением провайдера и его ссылками.
  const ProviderLinksBar({
    super.key,
    this.message,
    this.links = const [],
  });

  /// Текст от VPN-сервиса; null, если провайдер его не задал.
  final String? message;

  /// Ссылки провайдера (сайт, бот, поддержка).
  final List<ProviderLink> links;

  /// Извлекает ссылки из брендинга; дубликаты адресов и не-HTTP(S) отсекаются.
  /// Приоритет «Золотой триады»: Сайт/Кабинет → Бот → Поддержка → Кастомные.
  static List<ProviderLink> forBranding(SubscriptionBranding? branding) {
    if (branding == null) return const [];
    final seen = <String>{};
    final result = <ProviderLink>[];

    void addLink(
      Uri? uri,
      IconData icon,
      _LinkKind kind, [
      String? customLabel,
    ]) {
      if (uri == null) return;
      final normalized =
          uri.toString().toLowerCase().replaceAll(RegExp(r'/+$'), '');
      if (seen.add(normalized)) {
        result.add(ProviderLink._(uri, icon, kind, customLabel));
      }
    }

    // 1. Сайт / Личный кабинет
    addLink(
      _webUri(branding.websiteUrl),
      Icons.language_rounded,
      _LinkKind.website,
    );

    // 2. Бот сервиса
    addLink(
      _webUri(branding.botUrl),
      Icons.smart_toy_outlined,
      _LinkKind.bot,
    );

    // 3. Поддержка
    addLink(
      _webUri(branding.supportUrl),
      Icons.headset_mic_outlined,
      _LinkKind.support,
    );

    // 4. Telegram-канал/аккаунт (если ещё не добавлен тот же адрес)
    addLink(
      _webUri(branding.telegramUrl),
      Icons.send_rounded,
      _LinkKind.telegram,
    );

    // 5. Покупка (если отдельный URL)
    addLink(
      _webUri(branding.buyUrl),
      Icons.shopping_bag_outlined,
      _LinkKind.custom,
    );

    // 6. Кастомные ссылки провайдера
    for (final custom in branding.customLinks) {
      addLink(
        _webUri(custom.url),
        Icons.link,
        _LinkKind.custom,
        custom.label.trim(),
      );
    }

    return List.unmodifiable(result);
  }

  static Uri? _webUri(String? raw) {
    final uri = Uri.tryParse(raw?.trim() ?? '');
    return uri != null &&
            (uri.isScheme('https') || uri.isScheme('http')) &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? uri
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = message?.trim();
    final hasText = text != null && text.isNotEmpty;
    final hasLinks = links.isNotEmpty;
    if (!hasText && !hasLinks) return const SizedBox.shrink();

    if (!hasText) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: ProviderQuickLinks(
          links: links,
          alignment: MainAxisAlignment.start,
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withOpacity(0.05),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              style: AppTypography.bodySmall.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            if (hasLinks) ...[
              const SizedBox(height: 12),
              ProviderQuickLinks(
                links: links,
                alignment: MainAxisAlignment.start,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Открывает ссылку провайдера во внешнем приложении.
///
/// При неудаче показывает локализованное сообщение без адреса в тексте
/// и без логирования (AGENTS.md правило 16).
Future<void> openProviderLink(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } on Exception catch (_) {
    // Не выводим URL или детали исключения плагина в лог.
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(AppLocalizations.of(context)!.homeLinkFailed)),
  );
}

enum _LinkKind { telegram, bot, website, support, custom }

/// Публичная ссылка, доступная в навигации провайдера.
@immutable
class ProviderLink {
  const ProviderLink._(this.uri, this.icon, this._kind, [this._customLabel]);

  /// Адрес публичной страницы.
  final Uri uri;

  /// Иконка действия.
  final IconData icon;
  final _LinkKind _kind;
  final String? _customLabel;

  /// Локализованная подпись, если провайдер не указал свою.
  String label(AppLocalizations l10n) => switch (_kind) {
        _LinkKind.telegram => l10n.homeProviderTelegram,
        _LinkKind.bot => l10n.homeProviderBot,
        _LinkKind.website => l10n.homeProviderWebsite,
        _LinkKind.support => l10n.homeProviderSupport,
        _LinkKind.custom => switch (_customLabel) {
            final label? when label.isNotEmpty => label,
            _ => l10n.homeProviderLink,
          },
      };
}
