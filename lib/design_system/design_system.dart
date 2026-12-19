/// Единая точка входа для дизайн-системы Fetu.
///
/// Экспортирует все компоненты, темы, типографику и цвета.
/// Использование:
/// ```dart
/// import 'package:fetu/design_system/design_system.dart';
/// ```
library design_system;

// ============================================================================
// COMPONENTS
// ============================================================================
export 'components/anchored_popover.dart';
export 'components/app_animated_text.dart';
export 'components/app_collapse.dart';
export 'components/app_notice.dart';
export 'components/app_press_scale.dart';
export 'components/app_sheet.dart';
export 'components/app_switch.dart';
export 'components/fetu_logo.dart';
export 'components/focus_highlight_box.dart';
export 'components/metric_card.dart';
export 'components/popover_tile.dart';
export 'components/primary_button.dart';
export 'components/status_badge.dart';

// ============================================================================
// LAYOUT / MOTION
// ============================================================================
export 'layout/adaptive_body.dart';
export 'layout/app_breakpoints.dart';
export 'layout/app_frame.dart';
export 'layout/app_scroll_behavior.dart';
export 'motion/app_motion.dart';

// ============================================================================
// THEME
// ============================================================================
export 'theme/app_colors.dart';
export 'theme/app_palette.dart';
export 'theme/app_theme.dart';
export 'theme/theme_controller.dart';

// ============================================================================
// TYPOGRAPHY
// ============================================================================
export 'typography/app_typography.dart';
