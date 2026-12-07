/// Сообщения, ярлыки и кнопки дашборда (`cabinet.messages/links/actions`).
///
/// Все ссылки проходят `SafeLinkPolicy` ещё при разборе: небезопасная ссылка
/// просто отбрасывается вместе со своим элементом, до UI она не доходит.
library;

import 'package:meta/meta.dart';

import '../../../core/constants/cabinet_constants.dart';
import '../../../core/security/safe_link_policy.dart';
import 'cabinet_metric.dart';
import 'cabinet_text.dart';

/// Кнопка внутри сообщения.
@immutable
class CabinetMessageAction {
  /// Создаёт кнопку сообщения.
  const CabinetMessageAction({required this.label, required this.url});

  /// Подпись.
  final LocalizedText label;

  /// Проверенный адрес.
  final String url;

  /// JSON-форма.
  Map<String, dynamic> toJson() => {'label': label.toJson(), 'url': url};
}

/// Сообщение провайдера для главного экрана и/или профиля.
@immutable
class CabinetMessage {
  /// Создаёт сообщение.
  const CabinetMessage({
    required this.id,
    this.title,
    this.text,
    this.tone = CabinetTone.info,
    this.placements = const {'home', 'profile'},
    this.dismissible = true,
    this.expiresAt,
    this.action,
  });

  /// Идентификатор: по нему запоминается скрытие.
  final String id;

  /// Заголовок.
  final LocalizedText? title;

  /// Текст.
  final LocalizedText? text;

  /// Тон оформления.
  final CabinetTone tone;

  /// Где показывать: `home`, `profile`.
  final Set<String> placements;

  /// Можно ли скрыть.
  final bool dismissible;

  /// Дата, после которой сообщение не показывается.
  final DateTime? expiresAt;

  /// Кнопка-ссылка.
  final CabinetMessageAction? action;

  /// Истекло ли сообщение.
  bool get isExpired =>
      expiresAt != null && expiresAt!.isBefore(DateTime.now());

  /// Показывается ли в [placement].
  bool isFor(String placement) => placements.contains(placement);

  /// Разбирает сообщение; `null`, если нет ни заголовка, ни текста.
  static CabinetMessage? fromJson(Object? raw, int index) {
    if (raw is! Map) return null;
    final title = LocalizedText.parse(
      raw['title'],
      maxLength: CabinetConstants.maxLabelLength,
    );
    final text = LocalizedText.parse(
      raw['text'] ?? raw['message'],
      maxLength: CabinetConstants.maxMessageLength,
      multiline: true,
    );
    if (title == null && text == null) return null;

    final placements = <String>{
      for (final p in _asList(raw['placement']))
        if (p is String && CabinetConstants.placements.contains(p.trim()))
          p.trim(),
    };
    final actionRaw = raw['action'];
    CabinetMessageAction? action;
    if (actionRaw is Map) {
      final label = LocalizedText.parse(
        actionRaw['label'],
        maxLength: CabinetConstants.maxLabelLength,
      );
      final link = SafeLinkPolicy.evaluate(actionRaw['url']);
      if (label != null && link != null) {
        action = CabinetMessageAction(label: label, url: link.uri.toString());
      }
    }
    return CabinetMessage(
      id: CabinetTextSanitizer.cleanId(
            raw['id'],
            maxLength: CabinetConstants.maxIdLength,
          ) ??
          'message-$index',
      title: title,
      text: text,
      tone: CabinetTone.parse(raw['tone'], fallback: CabinetTone.info),
      placements: placements.isEmpty ? const {'home', 'profile'} : placements,
      dismissible:
          CabinetTextSanitizer.flag(raw['dismissible'], fallback: true),
      expiresAt: CabinetTextSanitizer.date(raw['expires_at']),
      action: action,
    );
  }

  /// JSON-форма.
  Map<String, dynamic> toJson() => {
        'id': id,
        if (title != null) 'title': title!.toJson(),
        if (text != null) 'text': text!.toJson(),
        'tone': tone.name,
        'placement': placements.toList()..sort(),
        'dismissible': dismissible,
        if (expiresAt != null) 'expires_at': expiresAt!.toIso8601String(),
        if (action != null) 'action': action!.toJson(),
      };
}

/// Ярлык-ссылка («Веб-кабинет», «Telegram-бот»).
@immutable
class CabinetLink {
  /// Создаёт ярлык.
  const CabinetLink({
    required this.id,
    required this.label,
    required this.url,
    required this.group,
    this.icon,
    this.subtitle,
  });

  /// Идентификатор.
  final String id;

  /// Подпись.
  final LocalizedText label;

  /// Подзаголовок.
  final LocalizedText? subtitle;

  /// Имя иконки из каталога.
  final String? icon;

  /// Группа: `cabinet`, `support`, `social`, `docs`, `other`.
  final String group;

  /// Проверенный адрес.
  final String url;

  /// Разбирает ярлык; `null`, если нет подписи или ссылка небезопасна.
  static CabinetLink? fromJson(Object? raw, int index) {
    if (raw is! Map) return null;
    final label = LocalizedText.parse(
      raw['label'],
      maxLength: CabinetConstants.maxLabelLength,
    );
    final link = SafeLinkPolicy.evaluate(raw['url']);
    if (label == null || link == null) return null;
    final icon = CabinetTextSanitizer.cleanId(raw['icon'], maxLength: 32);
    final group = raw['group'] is String &&
            CabinetConstants.linkGroups.contains(raw['group'])
        ? raw['group'] as String
        : groupForIcon(icon);
    return CabinetLink(
      id: CabinetTextSanitizer.cleanId(
            raw['id'],
            maxLength: CabinetConstants.maxIdLength,
          ) ??
          'link-$index',
      label: label,
      subtitle: LocalizedText.parse(
        raw['subtitle'],
        maxLength: CabinetConstants.maxValueLength,
      ),
      icon: icon,
      group: group,
      url: link.uri.toString(),
    );
  }

  /// Группа по умолчанию, выведенная из иконки.
  static String groupForIcon(String? icon) => switch (icon) {
        'site' || 'website' || 'cabinet' || 'account' || 'bot' => 'cabinet',
        'support' || 'faq' || 'chat' || 'mail' || 'phone' => 'support',
        'telegram' ||
        'vk' ||
        'discord' ||
        'youtube' ||
        'instagram' ||
        'x' ||
        'whatsapp' ||
        'facebook' ||
        'github' =>
          'social',
        'doc' || 'terms' || 'privacy' => 'docs',
        _ => 'other',
      };

  /// JSON-форма.
  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label.toJson(),
        if (subtitle != null) 'subtitle': subtitle!.toJson(),
        if (icon != null) 'icon': icon,
        'group': group,
        'url': url,
      };
}

/// Тип кнопки-действия.
enum CabinetActionType {
  /// Открыть ссылку (оплата, кабинет) во внешнем браузере.
  openUrl,

  /// Вызов Cabinet API (сейчас — управление устройствами).
  api,
}

/// Кнопка на дашборде («Продлить», «Устройства»).
@immutable
class CabinetAction {
  /// Создаёт кнопку.
  const CabinetAction({
    required this.id,
    required this.type,
    required this.label,
    this.icon,
    this.primary = false,
    this.url,
    this.capability,
  });

  /// Идентификатор.
  final String id;

  /// Тип.
  final CabinetActionType type;

  /// Подпись.
  final LocalizedText label;

  /// Имя иконки.
  final String? icon;

  /// Акцентная кнопка (`style: primary`).
  final bool primary;

  /// Адрес для `open_url` (проверен политикой).
  final String? url;

  /// Возможность Cabinet API для `api`.
  final String? capability;

  /// Разбирает кнопку; `null`, если описание неполное или небезопасное.
  static CabinetAction? fromJson(Object? raw, int index) {
    if (raw is! Map) return null;
    final label = LocalizedText.parse(
      raw['label'],
      maxLength: CabinetConstants.maxLabelLength,
    );
    if (label == null) return null;
    final id = CabinetTextSanitizer.cleanId(
          raw['id'],
          maxLength: CabinetConstants.maxIdLength,
        ) ??
        'action-$index';
    final icon = CabinetTextSanitizer.cleanId(raw['icon'], maxLength: 32);
    final primary = raw['style'] == 'primary';

    switch (raw['type']) {
      case 'open_url':
        final link = SafeLinkPolicy.evaluate(raw['url']);
        if (link == null) return null;
        return CabinetAction(
          id: id,
          type: CabinetActionType.openUrl,
          label: label,
          icon: icon,
          primary: primary,
          url: link.uri.toString(),
        );
      case 'api':
        final capability = raw['capability'];
        // Сейчас кнопка api открывает только управление устройствами.
        if (capability != 'devices.list') return null;
        return CabinetAction(
          id: id,
          type: CabinetActionType.api,
          label: label,
          icon: icon,
          primary: primary,
          capability: capability,
        );
      default:
        return null;
    }
  }

  /// JSON-форма.
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type == CabinetActionType.openUrl ? 'open_url' : 'api',
        'label': label.toJson(),
        if (icon != null) 'icon': icon,
        if (primary) 'style': 'primary',
        if (url != null) 'url': url,
        if (capability != null) 'capability': capability,
      };
}

List<Object?> _asList(Object? raw) {
  if (raw is List) return raw;
  if (raw == null) return const [];
  return [raw];
}
