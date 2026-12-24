import 'package:material_ui/material_ui.dart';

import '../../../../design_system/theme/app_palette.dart';
import '../../../../design_system/typography/app_typography.dart';

/// Заголовок секции экрана настроек.
class SettingsSection extends StatelessWidget {
  /// Создаёт заголовок.
  const SettingsSection({super.key, required this.title});

  /// Название секции.
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
      child: Text(
        title.toUpperCase(),
        style: AppTypography.overline.copyWith(
          color: context.palette.textSecondary,
        ),
      ),
    );
  }
}
