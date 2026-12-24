import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';

/// Единое поведение прокрутки для всех платформ.
///
/// * Мышь, тачпад, стилус и тач одинаково перетаскивают списки (на Windows
///   по умолчанию мышью список не «тянется»).
/// * На desktop показывается полоса прокрутки; на мобильных — без неё.
/// * Одна мягкая физика (bouncing, как в iOS) везде — список плавно
///   «пружинит» на краях на Android, Windows и TV.
class AppScrollBehavior extends MaterialScrollBehavior {
  /// Создаёт поведение прокрутки приложения.
  const AppScrollBehavior();

  static const _desktop = {
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.macOS,
  };

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.invertedStylus,
      };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (!_desktop.contains(getPlatform(context))) return child;
    return super.buildScrollbar(context, child, details);
  }
}
