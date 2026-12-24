/// Главная кнопка подключения VPN.
///
/// Крупная кнопка с градиентом, используется как основной CTA на главном экране.
/// Поддерживает состояния: idle/loading/connected.
library;

import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../typography/app_typography.dart';
import 'focus_highlight_box.dart';

/// Состояние кнопки подключения.
enum ConnectionButtonState {
  /// Готова к подключению
  idle,

  /// Идёт подключение (показываем loader)
  loading,

  /// Подключено (можно отключить)
  connected,
}

/// Главная кнопка подключения/отключения VPN.
///
/// Пример:
/// ```dart
/// PrimaryButton(
///   state: ConnectionButtonState.idle,
///   onPressed: () => _connectToVpn(),
/// )
/// ```
class PrimaryButton extends StatelessWidget {
  /// Текущее состояние кнопки
  final ConnectionButtonState state;

  /// Callback при нажатии
  final VoidCallback? onPressed;

  /// Текст кнопки (из AppLocalizations; обязателен — правило 14)
  final String label;

  /// Размер кнопки (large = 60px height, normal = 48px)
  final bool large;

  const PrimaryButton({
    required this.state,
    required this.label,
    this.onPressed,
    this.large = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final buttonHeight = large ? 60.0 : 48.0;
    final isLoading = state == ConnectionButtonState.loading;
    final isConnected = state == ConnectionButtonState.connected;
    final borderRadius = BorderRadius.circular(large ? 16 : 12);

    // Градиент зависит от состояния
    final gradient = isConnected
        ? AppColors.connectedGradient
        : AppColors.connectButtonGradient;

    return Container(
      constraints: BoxConstraints(minHeight: buttonHeight),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color:
                (isConnected ? AppColors.statusConnected : AppColors.accentCool)
                    .withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: AppColors.transparent,
        borderRadius: borderRadius,
        child: FocusHighlightBox(
          borderRadius: borderRadius,
          child: InkWell(
            onTap: isLoading ? null : onPressed,
            borderRadius: borderRadius,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: buttonHeight),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: large ? 10 : 8,
                ),
                child: isLoading
                    ? Center(child: _buildLoadingIndicator())
                    : _buildButtonContent(isConnected),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Индикатор загрузки (белый circular progress)
  static Widget _buildLoadingIndicator() {
    return const SizedBox(
      width: 24,
      height: 24,
      child: CircularProgressIndicator(
        strokeWidth: 3,
        valueColor: AlwaysStoppedAnimation<Color>(AppColors.white),
      ),
    );
  }

  /// Контент кнопки (текст + иконка)
  Widget _buildButtonContent(bool isConnected) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Иконка
        Icon(
          isConnected ? Icons.power_off : Icons.power_settings_new,
          color: AppColors.white,
          size: large ? 24 : 20,
        ),

        const SizedBox(width: 12),

        // Текст
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style:
                (large ? AppTypography.h4 : AppTypography.labelLarge).copyWith(
              color: AppColors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// Компактная кнопка (для secondary actions).
///
/// Пример: кнопки "Выбрать сервер", "Настройки" и т.д.
class SecondaryButton extends StatelessWidget {
  /// Текст кнопки
  final String label;

  /// Callback при нажатии
  final VoidCallback? onPressed;

  /// Иконка (опционально)
  final IconData? icon;

  /// Цвет акцента
  final Color? accentColor;

  const SecondaryButton({
    required this.label,
    this.onPressed,
    this.icon,
    this.accentColor,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveAccentColor = accentColor ?? AppColors.accentCool;
    final borderRadius = BorderRadius.circular(12);

    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        color: AppColors.darkSurface,
        borderRadius: borderRadius,
        border: Border.all(
          color: effectiveAccentColor.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Material(
        color: AppColors.transparent,
        borderRadius: borderRadius,
        child: FocusHighlightBox(
          borderRadius: borderRadius,
          child: InkWell(
            onTap: onPressed,
            borderRadius: borderRadius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        color: effectiveAccentColor,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTypography.labelMedium.copyWith(
                          color: effectiveAccentColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
