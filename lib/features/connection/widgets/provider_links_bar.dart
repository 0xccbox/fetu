import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../subscription/models/subscription_branding.dart';

/// Сообщение и ссылки провайдера над действиями подписки.
class ProviderLinksBar extends StatelessWidget {
  /// Создаёт карточку с полным сообщением и проверенными ссылками.
  const ProviderLinksBar({super.key, required this.links, this.message});

  /// Доступные ссылки на страницы провайдера.
  final List<ProviderLink> links;

  /// Текст от VPN-сервиса; null, если провайдер его не задал.
  final String? message;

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

  Future<void> _open(BuildContext context, Uri uri) async {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final text = message?.trim();
    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.accentCool.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (text != null && text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Text(
                text,
                style: AppTypography.bodyMedium.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (links.isNotEmpty) _buildLinks(context, l10n, theme),
        ],
      ),
    );
  }

  Widget _buildLinks(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    const visibleCount = 3;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final link in links.take(visibleCount))
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => _open(context, link.uri),
              icon: Icon(link.icon, size: 18),
              label: Text(link.label(l10n), style: AppTypography.labelSmall),
            ),
          if (links.length > visibleCount)
            PopupMenuButton<ProviderLink>(
              tooltip: l10n.homeMoreLinks,
              padding: const EdgeInsets.all(12),
              icon: const Icon(Icons.more_horiz, size: 24),
              onSelected: (link) => _open(context, link.uri),
              itemBuilder: (_) => [
                for (final link in links.skip(visibleCount))
                  PopupMenuItem(value: link, child: Text(link.label(l10n))),
              ],
            ),
        ],
      ),
    );
  }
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
