import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/security/safe_link_policy.dart';
import '../../subscription/models/cabinet_content.dart';
import '../../subscription/models/subscription.dart';
import '../../subscription/models/subscription_branding.dart';
import 'provider_quick_links.dart';

/// Сообщение провайдера над списком серверов и ссылки провайдера.
///
/// Всё содержимое задаёт провайдер (в `branding`, `cabinet` или заголовках
/// панели): нет текста — показываются только ссылки, нет ссылок — только
/// текст, нет ничего — блок скрыт. Длинное сообщение показывается тремя
/// строками с кнопкой «Ещё», чтобы не отодвигать список серверов.
class ProviderLinksBar extends StatefulWidget {
  /// Создаёт карточку с сообщением провайдера и его ссылками.
  const ProviderLinksBar({
    super.key,
    this.message,
    this.links = const [],
    this.trustedHosts = const <String>[],
  });

  /// Текст от VPN-сервиса; null, если провайдер его не задал.
  final String? message;

  /// Ссылки провайдера (сайт, бот, поддержка).
  final List<ProviderLink> links;

  /// Доверенные домены подписки (открываются без подтверждения).
  final Iterable<String> trustedHosts;

  /// Извлекает ссылки из всей подписки (`branding` + `cabinet.dashboard.links`).
  ///
  /// Сохраняет приоритет «Золотой триады» (Сайт → Бот → Поддержка → Telegram)
  /// и убирает дубликаты адресов даже при сторонних панелях (Remnawave, 3x-UI, S-UI).
  static List<ProviderLink> forSubscription(
    Subscription? subscription, {
    String languageCode = '',
  }) {
    if (subscription == null) return const [];
    final seen = <String>{};
    final result = <ProviderLink>[];

    void addIfUnique(ProviderLink link) {
      if (seen.add(_urlKey(link.uri))) {
        result.add(link);
      }
    }

    for (final link in forBranding(subscription.branding)) {
      addIfUnique(link);
    }

    final cabinetLinks =
        subscription.cabinet?.dashboard?.links ?? const <CabinetLink>[];
    if (cabinetLinks.isNotEmpty) {
      final ordered = [...cabinetLinks]
        ..sort((a, b) => _cabinetLinkRank(a).compareTo(_cabinetLinkRank(b)));
      for (final link in ordered) {
        final mapped = _fromCabinetLink(link, languageCode: languageCode);
        if (mapped != null) addIfUnique(mapped);
      }
    }
    return List.unmodifiable(_sortedByPriority(result));
  }

  /// Стабильная сортировка по «Золотой триаде»: Сайт → Бот → Поддержка →
  /// Telegram → прочие. Нужна, когда ссылки пришли из двух источников
  /// (`branding` и `cabinet.dashboard`): иначе кастомная ссылка из branding
  /// могла бы вытеснить поддержку из кабинета из первых трёх на главном экране.
  static List<ProviderLink> _sortedByPriority(List<ProviderLink> links) {
    final buckets = List.generate(5, (_) => <ProviderLink>[]);
    for (final link in links) {
      buckets[link._priority].add(link);
    }
    return [for (final bucket in buckets) ...bucket];
  }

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
      if (seen.add(_urlKey(uri))) {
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

  static final RegExp _trailingSlashes = RegExp(r'/+$');

  static String _urlKey(Uri uri) =>
      uri.toString().toLowerCase().replaceAll(_trailingSlashes, '');

  static int _cabinetLinkRank(CabinetLink link) {
    final icon = link.icon?.toLowerCase() ?? '';
    if (const {'site', 'website', 'cabinet', 'account'}.contains(icon)) {
      return 0;
    }
    if (icon == 'bot') return 1;
    if (link.group == 'support' ||
        const {'support', 'chat', 'faq', 'mail', 'phone'}.contains(icon)) {
      return 2;
    }
    if (icon == 'telegram') return 3;
    return 4;
  }

  static ProviderLink? _fromCabinetLink(
    CabinetLink link, {
    required String languageCode,
  }) {
    final uri = _webUri(link.url);
    if (uri == null) return null;
    final icon = link.icon?.toLowerCase() ?? '';
    final resolvedLabel = link.label.resolve(languageCode).trim();
    final englishLabel = link.label.values['en']?.trim();

    if (const {'site', 'website', 'cabinet', 'account'}.contains(icon)) {
      final useDefault = englishLabel == 'Account' || resolvedLabel.isEmpty;
      return ProviderLink._(
        uri,
        Icons.language_rounded,
        _LinkKind.website,
        useDefault ? null : resolvedLabel,
      );
    }
    if (icon == 'bot') {
      final useDefault = englishLabel == 'Bot' || resolvedLabel.isEmpty;
      return ProviderLink._(
        uri,
        Icons.smart_toy_outlined,
        _LinkKind.bot,
        useDefault ? null : resolvedLabel,
      );
    }
    if (link.group == 'support' ||
        const {'support', 'chat', 'faq', 'mail', 'phone'}.contains(icon)) {
      final useDefault = (icon == 'support' && englishLabel == 'Support') ||
          resolvedLabel.isEmpty;
      return ProviderLink._(
        uri,
        Icons.headset_mic_outlined,
        _LinkKind.support,
        useDefault ? null : resolvedLabel,
      );
    }
    if (icon == 'telegram') {
      final useDefault = englishLabel == 'Telegram' || resolvedLabel.isEmpty;
      return ProviderLink._(
        uri,
        Icons.send_rounded,
        _LinkKind.telegram,
        useDefault ? null : resolvedLabel,
      );
    }
    if (const {'card', 'pay', 'wallet', 'renew'}.contains(icon)) {
      return ProviderLink._(
        uri,
        Icons.shopping_bag_outlined,
        _LinkKind.custom,
        resolvedLabel.isEmpty ? null : resolvedLabel,
      );
    }
    return ProviderLink._(
      uri,
      Icons.link,
      _LinkKind.custom,
      resolvedLabel.isEmpty ? null : resolvedLabel,
    );
  }

  static Uri? _webUri(String? raw) => SafeLinkPolicy.evaluate(raw)?.uri;

  @override
  State<ProviderLinksBar> createState() => _ProviderLinksBarState();
}

class _ProviderLinksBarState extends State<ProviderLinksBar> {
  static const int _collapsedLines = 3;
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant ProviderLinksBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) _expanded = false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final text = widget.message?.trim();
    final hasText = text != null && text.isNotEmpty;
    final hasLinks = widget.links.isNotEmpty;
    if (!hasText && !hasLinks) return const SizedBox.shrink();

    final messageStyle = AppTypography.bodySmall.copyWith(
      fontSize: 13,
      color: theme.colorScheme.onSurfaceVariant,
      height: 1.45,
    );

    // Без плашки и рамки: сообщение и ссылки лежат прямо на фоне экрана,
    // чтобы не конкурировать со списком серверов.
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasText)
            Padding(
              padding: EdgeInsets.only(bottom: hasLinks ? 12 : 0),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final painter = TextPainter(
                    text: TextSpan(text: text, style: messageStyle),
                    maxLines: _collapsedLines,
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    locale: Localizations.maybeLocaleOf(context),
                  )..layout(maxWidth: constraints.maxWidth);
                  final overflows = painter.didExceedMaxLines;
                  painter.dispose();
                  if (!overflows) {
                    return Text(text, style: messageStyle);
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text,
                        style: messageStyle,
                        maxLines: _expanded ? null : _collapsedLines,
                        overflow: _expanded
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                      ),
                      TextButton(
                        onPressed: () => setState(() => _expanded = !_expanded),
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.onSurfaceVariant,
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          tapTargetSize: MaterialTapTargetSize.padded,
                        ),
                        child: Text(
                          _expanded
                              ? l10n.homeProviderMessageLess
                              : l10n.homeProviderMessageMore,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          if (hasLinks)
            ProviderQuickLinks(
              links: widget.links,
              trustedHosts: widget.trustedHosts,
            ),
        ],
      ),
    );
  }
}

/// Открывает ссылку провайдера во внешнем приложении.
///
/// При неудаче показывает локализованное сообщение без адреса в тексте
/// и без логирования (AGENTS.md правило 16).
Future<void> openProviderLink(
  BuildContext context,
  Uri uri, {
  Iterable<String> trustedHosts = const <String>[],
}) async {
  final link = SafeLinkPolicy.evaluate(
    uri.toString(),
    trustedHosts: trustedHosts,
  );
  if (link == null) return;
  if (link.needsConfirmation) {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.cabinetLinkConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              link.displayHost,
              style: AppTypography.labelMedium.copyWith(
                color: dialogContext.palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.cabinetLinkConfirmBody(link.displayHost)),
            if (link.isInternational) ...[
              const SizedBox(height: 8),
              Text(l10n.cabinetLinkConfirmIdn),
            ],
          ],
        ),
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

  /// Приоритет ссылки для «Золотой триады» (меньше — важнее).
  int get _priority => switch (_kind) {
        _LinkKind.website => 0,
        _LinkKind.bot => 1,
        _LinkKind.support => 2,
        _LinkKind.telegram => 3,
        _LinkKind.custom => 4,
      };

  /// Локализованная подпись, если провайдер не указал свою.
  String label(AppLocalizations l10n) {
    final custom = _customLabel;
    if (custom != null && custom.isNotEmpty) return custom;
    return switch (_kind) {
      _LinkKind.telegram => l10n.homeProviderTelegram,
      _LinkKind.bot => l10n.homeProviderBot,
      _LinkKind.website => l10n.homeProviderWebsite,
      _LinkKind.support => l10n.homeProviderSupport,
      _LinkKind.custom => l10n.homeProviderLink,
    };
  }
}
