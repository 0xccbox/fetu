import 'dart:async';

import 'package:fetu/core/di/modules/protection_template_controller.dart';
import 'package:fetu/design_system/components/app_refresh_indicator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/protection_template.dart';
import 'dashboard_template_bar.dart';
import 'home_connection_header.dart';
import 'home_header_geometry.dart';
import 'home_protection_banner.dart';
import 'protection_template_feedback.dart';

/// Мобильная лента главного экрана: мягкое обновление без «желе»-растяжения
/// и горизонтальный свайп для смены режима защиты даже поверх списка серверов.
class HomeMobileScroll extends StatelessWidget {
  /// Создаёт ленту главного экрана.
  const HomeMobileScroll({
    super.key,
    required this.controller,
    required this.onRefresh,
    required this.pinned,
    required this.header,
    required this.expandedPanel,
    required this.compactBar,
    required this.hasTemplates,
    required this.activeTemplate,
    required this.lists,
    this.banner = const HomeProtectionBanner(
      showGenericKillSwitch: false,
      showProtectionPauses: false,
    ),
  });

  /// Контроллер вертикальной прокрутки.
  final ScrollController controller;

  /// Обновление всех подписок жестом «потянуть вниз».
  final Future<void> Function() onRefresh;

  /// Закреплять ли компактную шапку при прокрутке.
  final bool pinned;

  /// Геометрия шапки.
  final HomeHeaderGeometry header;

  /// Развёрнутая панель статуса.
  final Widget expandedPanel;

  /// Компактная полоса статуса.
  final Widget compactBar;

  /// Доступен ли контроллер шаблонов защиты.
  final bool hasTemplates;

  /// Текущий выбранный шаблон защиты.
  final ProtectionTemplate? activeTemplate;

  /// Слайверы секций провайдеров.
  final List<Widget> lists;

  /// Баннер защиты под шапкой (переопределяется в изолированных тестах).
  final Widget banner;

  @override
  Widget build(BuildContext context) {
    final templateCtrl = context.read<ProtectionTemplateController?>();
    final scrollBody = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: AppRefreshIndicator(
        displacement: 48,
        onRefresh: onRefresh,
        child: CustomScrollView(
          key: const PageStorageKey('mobile-home'),
          controller: controller,
          slivers: [
            if (pinned)
              HomeConnectionHeader(
                geometry: header,
                expanded: expandedPanel,
                compact: compactBar,
                showsTemplates: hasTemplates,
                activeTemplate: activeTemplate,
              )
            else
              SliverToBoxAdapter(child: expandedPanel),
            SliverToBoxAdapter(child: banner),
            ...lists,
            // Даже единственный сервер должен докручиваться до свёрнутой шапки.
            if (pinned)
              SliverLayoutBuilder(
                builder: (context, constraints) => SliverToBoxAdapter(
                  child: SizedBox(
                    height: (constraints.viewportMainAxisExtent +
                            header.collapseExtent -
                            constraints.precedingScrollExtent)
                        .clamp(0.0, constraints.viewportMainAxisExtent),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (templateCtrl == null) return scrollBody;
    return ProtectionTemplateSwipeScope(
      activeTemplate: activeTemplate,
      distanceThreshold: 52,
      velocityThreshold: 260,
      onSelect: (template) => unawaited(
        applyProtectionTemplateWithNotice(context, templateCtrl, template),
      ),
      child: scrollBody,
    );
  }
}
