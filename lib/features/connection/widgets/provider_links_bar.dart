import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/security/safe_link_policy.dart';
import '../../subscription/models/subscription_branding.dart';
import 'provider_quick_links.dart';

/// Сообщение провайдера над списком серверов и ссылки провайдера.
///
/// Всё содержимое задаёт провайдер в подписке: нет текста — показываются
/// только ссылки, нет ссылок — только текст, нет ничего — блок скрыт.
class ProviderLinksBar extends StatefulWidget {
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

  /// Извлекает ссылки из брендинга; отсекает дубликаты и небезопасные адреса.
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

  static Uri? _webUri(String? raw) => SafeLinkPolicy.evaluate(raw)?.uri;

  @override
  State<ProviderLinksBar> createState() => _ProviderLinksBarState();
}

class _ProviderLinksBarState extends State<ProviderLinksBar> {
  /// Строк сообщения в свёрнутом виде; остальное раскрывается тапом.
  static const _collapsedLines = 3;

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = widget.message?.trim();
    final hasText = text != null && text.isNotEmpty;
    final hasLinks = widget.links.isNotEmpty;
    if (!hasText && !hasLinks) return const SizedBox.shrink();

    // Без плашки и рамки: сообщение и ссылки лежат прямо на фоне экрана,
    // чтобы не конкурировать со списком серверов.
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasText)
            _ProviderMessage(
              text: text,
              expanded: _expanded,
              maxLines: _collapsedLines,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 12.5,
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
              onToggle: () => setState(() => _expanded = !_expanded),
            ),
          if (hasLinks)
            ProviderQuickLinks(
              links: widget.links,
              alignment: MainAxisAlignment.start,
            ),
        ],
      ),
    );
  }
}

/// Сообщение провайдера: свёрнуто до [maxLines] строк, длинное раскрывается тапом.
///
/// Скринридер всегда получает полный текст.
class _ProviderMessage extends StatelessWidget {
  const _ProviderMessage({
    required this.text,
    required this.expanded,
    required this.maxLines,
    required this.style,
    required this.onToggle,
  });

  final String text;
  final bool expanded;
  final int maxLines;
  final TextStyle style;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          maxLines: maxLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();
        final body = AnimatedSize(
          duration: AppMotion.medium,
          alignment: Alignment.topCenter,
          child: Text(
            text,
            maxLines: expanded ? null : maxLines,
            overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: style,
          ),
        );
        if (!overflows) return body;
        return Semantics(
          label: text,
          button: true,
          excludeSemantics: true,
          onTap: onToggle,
          child: InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(8),
            child: body,
          ),
        );
      },
    );
  }
}

/// Открывает ссылку провайдера во внешнем приложении.
///
/// При неудаче показывает локализованное сообщение без адреса в тексте
/// и без логирования (AGENTS.md правило 16).
Future<void> openProviderLink(BuildContext context, Uri uri) async {
  final link = SafeLinkPolicy.evaluate(uri.toString());
  if (link == null) return;
  if (link.needsConfirmation) {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.cabinetLinkConfirmTitle),
        content: Text(l10n.cabinetLinkConfirmBody(link.uri.origin)),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.cabinetLinkOpen),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
  }
  try {
    if (await launchUrl(link.uri, mode: LaunchMode.externalApplication)) return;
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
