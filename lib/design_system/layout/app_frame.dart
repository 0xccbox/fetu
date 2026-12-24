import 'package:material_ui/material_ui.dart';

import 'app_breakpoints.dart';

/// Корневая рамка приложения: на очень широком окне (Windows 4K, TV)
/// ограничивает ширину интерфейса [AppBreakpoints.appMaxWidth] и центрирует
/// его, чтобы раскладка не растягивалась бесконечно.
class AppFrame extends StatelessWidget {
  /// Создаёт рамку вокруг [child].
  const AppFrame({super.key, required this.child});

  /// Навигатор приложения.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width <= AppBreakpoints.appMaxWidth) return child;
    final media = MediaQuery.of(context);
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: AppBreakpoints.appMaxWidth),
          // Дочерний MediaQuery отдаёт потомкам реальную (ограниченную) ширину.
          child: MediaQuery(
            data: media.copyWith(
              size: Size(AppBreakpoints.appMaxWidth, media.size.height),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
