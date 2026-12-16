/// Наведение порядка в дашборде профиля перед показом.
///
/// Провайдеры часто присылают одно и то же в нескольких местах: ссылка на
/// кабинет есть и в сообщении, и в ярлыках, и в кнопке «Продлить». Здесь такие
/// повторы убираются, а плитки раскладываются по ролям. Данные провайдера не
/// меняются — это только слой представления.
library;

import '../../../core/constants/cabinet_constants.dart';
import '../models/cabinet_content.dart';
import '../models/cabinet_dashboard.dart';
import '../models/cabinet_metric.dart';
import '../models/cabinet_shortcut.dart';
import '../models/provider_cabinet.dart';

/// Плитки, разложенные по ролям: три главных показателя и остальные.
class CabinetMetricLayout {
  /// Создаёт раскладку.
  const CabinetMetricLayout({
    this.traffic,
    this.devices,
    this.date,
    this.extras = const <CabinetMetric>[],
  });

  /// Общий трафик тарифа.
  final CabinetMetric? traffic;

  /// Устройства.
  final CabinetMetric? devices;

  /// Дата окончания.
  final CabinetMetric? date;

  /// Всё остальное: лимиты по группам серверов, текстовые плитки.
  final List<CabinetMetric> extras;

  /// Есть ли хотя бы один главный показатель.
  bool get hasStats => traffic != null || devices != null || date != null;
}

/// Подготовка дашборда профиля к показу.
abstract final class CabinetDashboardTidy {
  /// Дашборд без повторов: ярлыки не дублируют кнопки, а кнопка сообщения не
  /// ведёт туда же, куда уже ведёт ярлык или кнопка.
  static CabinetDashboard forProfile(CabinetDashboard dashboard) {
    final actionUrls = [
      for (final action in dashboard.actions)
        if (action.url != null) action.url!,
    ];
    final actionKeys = {for (final url in actionUrls) _pageKey(url)};
    final groups = CabinetConstants.linkGroups.toList();
    final links = [
      for (final link in dashboard.links)
        if (!actionKeys.contains(_pageKey(link.url))) link,
    ]..sort(
        (a, b) => _groupIndex(groups, a.group) - _groupIndex(groups, b.group),
      );

    final coveredSites = <String>{
      for (final link in links) _siteKey(link.url),
      for (final url in actionUrls) _siteKey(url),
    };
    final messages = [
      for (final message in dashboard.messages)
        _cleanedMessage(
          message.action != null &&
                  coveredSites.contains(_siteKey(message.action!.url))
              ? _withoutAction(message)
              : message,
        ),
    ];

    return CabinetDashboard(
      schema: dashboard.schema,
      title: dashboard.title,
      status: dashboard.status,
      expireAt: dashboard.expireAt,
      metrics: dashboard.metrics,
      messages: List.unmodifiable(messages),
      links: List.unmodifiable(links),
      actions: dashboard.actions,
      api: dashboard.api,
    );
  }

  /// Иконки ссылок и кнопок, которые ведут на оплату, а не в кабинет.
  static const Set<String> _paymentIcons = {'card', 'pay', 'wallet', 'renew'};

  /// Три кнопки плашки профиля: веб-кабинет, поддержка, устройства.
  ///
  /// Ищутся среди ярлыков и кнопок провайдера [raw] (до [forProfile], иначе
  /// ярлык, совпавший адресом с кнопкой, пропал бы). Оплата, продление,
  /// соцсети и документы не попадают на плашку. Отсутствующая кнопка
  /// пропускается.
  static List<CabinetShortcut> shortcuts(CabinetDashboard raw) {
    final openUrlActions = [
      for (final a in raw.actions)
        if (a.type == CabinetActionType.openUrl && a.url != null) a,
    ];

    CabinetShortcut? fromLink(CabinetShortcutKind kind, CabinetLink? link) =>
        link == null
            ? null
            : CabinetShortcut(
                kind: kind,
                label: link.label,
                icon: link.icon,
                url: link.url,
              );

    CabinetShortcut? fromAction(CabinetShortcutKind kind, CabinetAction? a) =>
        a == null
            ? null
            : CabinetShortcut(
                kind: kind,
                label: a.label,
                icon: a.icon,
                url: a.type == CabinetActionType.openUrl ? a.url : null,
                action: a.type == CabinetActionType.api ? a : null,
              );

    bool isPayment(String id, String? icon) =>
        id == 'buy' || _paymentIcons.contains(icon);

    final cabinetLink = raw.links
        .where((l) => l.group == 'cabinet' && !isPayment(l.id, l.icon))
        .firstOrNull;
    final cabinetAction = openUrlActions
        .where(
          (a) =>
              const {'site', 'website', 'cabinet', 'account'}.contains(a.icon),
        )
        .firstOrNull;
    final supportLink =
        raw.links.where((l) => l.group == 'support').firstOrNull;
    final supportAction =
        openUrlActions.where((a) => a.icon == 'support').firstOrNull;
    final devicesAction = raw.actions
        .where(
          (a) =>
              a.type == CabinetActionType.api ||
              a.id == 'devices' ||
              a.icon == 'devices',
        )
        .firstOrNull;

    return [
      fromLink(CabinetShortcutKind.cabinet, cabinetLink) ??
          fromAction(CabinetShortcutKind.cabinet, cabinetAction),
      fromLink(CabinetShortcutKind.support, supportLink) ??
          fromAction(CabinetShortcutKind.support, supportAction),
      fromAction(CabinetShortcutKind.devices, devicesAction),
    ].whereType<CabinetShortcut>().toList(growable: false);
  }

  /// Карточки провайдера, которые стоит показывать: только действенные
  /// (с копируемым значением, например реферальным кодом). Справочные карточки
  /// вроде «Telegram-бот и веб-кабинет» повторяют ярлыки и скрываются.
  static List<ProviderCard> usefulCards(List<ProviderCard> cards) => [
        for (final card in cards)
          if (card.copyValue != null) card,
      ];

  /// Раскладывает плитки: первый общий трафик, устройства и дата идут в
  /// строку показателей, остальное — в [CabinetMetricLayout.extras].
  static CabinetMetricLayout layoutMetrics(List<CabinetMetric> metrics) {
    CabinetMetric? traffic;
    CabinetMetric? devices;
    CabinetMetric? date;
    final extras = <CabinetMetric>[];
    for (final metric in metrics) {
      switch (metric.type) {
        case CabinetMetricType.traffic
            when traffic == null &&
                metric.nodeIds.isEmpty &&
                metric.label == null:
          traffic = metric;
        case CabinetMetricType.devices when devices == null:
          devices = metric;
        case CabinetMetricType.date when date == null:
          date = metric;
        default:
          extras.add(metric);
      }
    }
    return CabinetMetricLayout(
      traffic: traffic,
      devices: devices,
      date: date,
      extras: List.unmodifiable(extras),
    );
  }

  static int _groupIndex(List<String> groups, String group) {
    final index = groups.indexOf(group);
    return index < 0 ? groups.length : index;
  }

  static CabinetMessage _withoutAction(CabinetMessage m) => CabinetMessage(
        id: m.id,
        title: m.title,
        text: m.text,
        tone: m.tone,
        placements: m.placements,
        dismissible: m.dismissible,
        expiresAt: m.expiresAt,
      );

  /// Убирает из текста сообщения техническую сводку профиля панели.
  ///
  /// Старые сохранённые подписки могли получить её до чистки при импорте,
  /// поэтому чистим и при показе.
  static CabinetMessage _cleanedMessage(CabinetMessage m) => CabinetMessage(
        id: m.id,
        title: m.title,
        text: m.text?.withoutAccountMetaLines(),
        tone: m.tone,
        placements: m.placements,
        dismissible: m.dismissible,
        expiresAt: m.expiresAt,
        action: m.action,
      );

  /// Страница: хост + путь без завершающих слэшей.
  static String _pageKey(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return url.toLowerCase();
    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    return '${uri.host.toLowerCase()}$path'.toLowerCase();
  }

  /// Сайт: хост; для мессенджеров, где всё на одном хосте, — ещё и имя
  /// канала/бота, чтобы бот и канал не считались одним и тем же.
  static String _siteKey(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return url.toLowerCase();
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    if (host == 't.me' || host == 'telegram.me') {
      final first = uri.pathSegments.isEmpty ? '' : uri.pathSegments.first;
      return '$host/${first.toLowerCase()}';
    }
    return host;
  }
}
