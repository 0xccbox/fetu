import 'dart:async';

import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/core/di/modules/app_reset_coordinator.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/widgets/app_lock_action_button.dart';
import 'package:fetu/features/settings/widgets/pin_pad.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Экран блокировки поверх всего приложения.
///
/// Показывается вместо содержимого Fetu, пока пользователь не подтвердит
/// вход отпечатком/кодом телефона или собственным PIN. Туннель, плитка,
/// виджет и уведомления при этом продолжают работать.
class AppLockScreen extends StatefulWidget {
  /// Создаёт экран блокировки.
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String _pin = '';
  bool _submitting = false;
  bool _autoPrompted = false;
  AppLockResult? _lastResult;
  bool _confirmReset = false;
  bool _resetting = false;
  bool _resetFailed = false;
  Timer? _countdown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context.read<AppLockController>();
    if (_countdown == null && controller.isBlocked) {
      _startCountdown();
    }
    if (!_autoPrompted &&
        (controller.isDeviceAuthActive ||
            controller.canUnlockPinWithBiometric)) {
      _autoPrompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_triggerSystemAuth());
      });
    }
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final controller = context.read<AppLockController>();
      if (!controller.isBlocked) {
        _countdown?.cancel();
        _countdown = null;
      }
      setState(() {});
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final controller = context.read<AppLockController>();
    if (controller.isBlocked) return;
    setState(() {
      _submitting = true;
      _lastResult = null;
      _resetFailed = false;
    });
    final result = await controller.submitPin(_pin);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _lastResult = result;
      if (result != AppLockResult.success) _pin = '';
    });
    if (result == AppLockResult.wrongPin && controller.isBlocked) {
      _startCountdown();
    }
  }

  Future<void> _triggerSystemAuth() async {
    if (_submitting) return;
    final controller = context.read<AppLockController>();
    final l10n = AppLocalizations.of(context)!;
    final isDeviceMode = controller.isDeviceAuthActive;
    final prompt = DeviceAuthPrompt(
      title: l10n.appLockBiometricPromptTitle,
      subtitle: isDeviceMode
          ? l10n.appLockDevicePromptSubtitle
          : l10n.appLockBiometricPromptSubtitle,
      negativeButton:
          isDeviceMode ? l10n.appLockUseDeviceCode : l10n.appLockUsePinInstead,
    );
    setState(() {
      _submitting = true;
      _lastResult = null;
      _resetFailed = false;
    });
    final result = await controller.unlockWithSystemAuth(prompt);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _lastResult = result == AppLockResult.success ? null : result;
    });
  }

  Future<void> _removeUnavailableDeviceAuth() async {
    if (_submitting) return;
    final controller = context.read<AppLockController>();
    setState(() {
      _submitting = true;
      _lastResult = null;
    });
    final result = await controller.clearUnavailableDeviceAuth();
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _lastResult = result == AppLockResult.success ? null : result;
    });
  }

  Future<void> _confirmForgotReset() async {
    final coordinator = context.read<AppResetCoordinator?>();
    if (coordinator == null || _resetting) return;
    setState(() {
      _resetting = true;
      _resetFailed = false;
    });
    final ok = await coordinator.resetAll();
    if (!mounted) return;
    setState(() {
      _resetting = false;
      if (!ok) {
        _resetFailed = true;
        _confirmReset = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<AppLockController>();
    final hasReset = context.select(
      (AppResetCoordinator? coordinator) => coordinator != null,
    );
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final brand = AppColors.brandFor(brightness);
    final palette = context.palette;
    final isDeviceMode = controller.isDeviceAuthActive;
    final needsPinRecovery = !isDeviceMode && controller.needsPinRecovery;
    final showRecoveryHeader = needsPinRecovery && !_confirmReset;
    final pinReadError = needsPinRecovery && controller.pinPresenceUnknown;
    final badgeBg =
        isDark ? AppColors.brandContainerDark : AppColors.brandContainerLight;

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: brand.withValues(alpha: 0.22)),
                    ),
                    child: Icon(
                      isDeviceMode
                          ? Icons.fingerprint_rounded
                          : Icons.lock_outline_rounded,
                      size: 32,
                      color: brand,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isDeviceMode
                        ? l10n.appLockDeviceAuthTitle
                        : showRecoveryHeader
                            ? (pinReadError
                                ? l10n.appLockTitle
                                : l10n.appLockForgotTitle)
                            : l10n.appLockTitle,
                    textAlign: TextAlign.center,
                    style: AppTypography.h3.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isDeviceMode
                        ? l10n.appLockDeviceAuthHint
                        : showRecoveryHeader
                            ? (pinReadError
                                ? l10n.appLockAuthFailed
                                : l10n.appLockForgotBody)
                            : l10n.appLockEnterPin,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMedium.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (_confirmReset)
                    _buildResetConfirm(l10n, palette)
                  else if (isDeviceMode)
                    _buildDeviceAuthBody(l10n, controller, palette)
                  else if (needsPinRecovery)
                    _buildPinRecoveryBody(
                      l10n,
                      controller,
                      palette,
                      hasReset,
                      pinReadError,
                    )
                  else
                    _buildPinBody(l10n, controller, palette, hasReset),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPinRecoveryBody(
    AppLocalizations l10n,
    AppLockController controller,
    AppPalette palette,
    bool hasReset,
    bool readError,
  ) {
    if (readError) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppLockActionButton(
            loading: _submitting,
            label: l10n.appLockRetry,
            onPressed: _submitting
                ? null
                : () => unawaited(_retryPinPresence(controller)),
          ),
        ],
      );
    }
    if (hasReset) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppLockActionButton(
            loading: _submitting,
            label: l10n.appLockForgotConfirm,
            onPressed: _submitting
                ? null
                : () => setState(() {
                      _confirmReset = true;
                      _pin = '';
                      _lastResult = null;
                    }),
          ),
        ],
      );
    }
    return Text(
      l10n.appLockForgotSettingsHint,
      textAlign: TextAlign.center,
      style: AppTypography.bodyMedium.copyWith(color: palette.textSecondary),
    );
  }

  Future<void> _retryPinPresence(AppLockController controller) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    await controller.refreshPinPresence();
    if (!mounted) return;
    setState(() => _submitting = false);
  }

  Widget _buildDeviceAuthBody(
    AppLocalizations l10n,
    AppLockController controller,
    AppPalette palette,
  ) {
    final unavailable = _lastResult == AppLockResult.biometricUnavailable &&
        controller.isDeviceAuthConfirmedMissing;
    final message = unavailable
        ? l10n.appLockDeviceAuthUnavailable
        : _systemAuthMessage(l10n);
    final errorColor = AppColors.errorFor(Theme.of(context).brightness);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium.copyWith(
                  color: unavailable ? palette.textSecondary : errorColor,
                ),
              ),
            ),
          ),
        AppLockActionButton(
          loading: _submitting,
          icon: Icons.fingerprint_rounded,
          label: unavailable ? l10n.appLockRetry : l10n.appLockUnlockWithDevice,
          onPressed: _submitting ? null : () => unawaited(_triggerSystemAuth()),
        ),
        if (unavailable) ...[
          const SizedBox(height: 10),
          TextButton(
            onPressed: _submitting
                ? null
                : () => unawaited(_removeUnavailableDeviceAuth()),
            child: Text(l10n.appLockDeviceAuthRemove),
          ),
        ],
      ],
    );
  }

  Widget _buildPinBody(
    AppLocalizations l10n,
    AppLockController controller,
    AppPalette palette,
    bool hasReset,
  ) {
    final blocked = controller.isBlocked;
    final canSubmit = !_submitting &&
        !blocked &&
        _pin.length >= AppLockConstants.minPinLength &&
        _pin.length <= AppLockConstants.maxPinLength;
    final message = _message(l10n, controller);
    final errorColor = AppColors.errorFor(Theme.of(context).brightness);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium.copyWith(color: errorColor),
              ),
            ),
          ),
        PinPad(
          length: _pin.length,
          enabled: !_submitting && !blocked,
          biometricTooltip: l10n.appLockBiometricButton,
          onBiometric: controller.canUnlockPinWithBiometric
              ? () => unawaited(_triggerSystemAuth())
              : null,
          onDigit: (digit) {
            if (_pin.length >= AppLockConstants.maxPinLength) return;
            setState(() {
              _pin += digit;
              _lastResult = null;
            });
          },
          onBackspace: () {
            if (_pin.isEmpty) return;
            setState(() {
              _pin = _pin.substring(0, _pin.length - 1);
              _lastResult = null;
            });
          },
        ),
        const SizedBox(height: 18),
        AppLockActionButton(
          loading: _submitting,
          label: l10n.appLockUnlock,
          onPressed: canSubmit ? _submit : null,
        ),
        if (hasReset) ...[
          const SizedBox(height: 6),
          TextButton(
            onPressed: _submitting
                ? null
                : () => setState(() {
                      _confirmReset = true;
                      _pin = '';
                      _lastResult = null;
                    }),
            child: Text(l10n.appLockForgotPin),
          ),
        ],
      ],
    );
  }

  Widget _buildResetConfirm(AppLocalizations l10n, AppPalette palette) {
    final danger = AppColors.errorFor(Theme.of(context).brightness);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.appLockForgotTitle,
          textAlign: TextAlign.center,
          style: AppTypography.h4,
        ),
        const SizedBox(height: 8),
        Text(
          l10n.appLockForgotBody,
          textAlign: TextAlign.center,
          style:
              AppTypography.bodyMedium.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton(
              onPressed: _resetting
                  ? null
                  : () => setState(() {
                        _confirmReset = false;
                        _resetFailed = false;
                      }),
              child: Text(l10n.appLockForgotCancel),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: danger),
              onPressed: _resetting ? null : _confirmForgotReset,
              child: Text(l10n.appLockForgotConfirm),
            ),
          ],
        ),
      ],
    );
  }

  String? _systemAuthMessage(AppLocalizations l10n) => switch (_lastResult) {
        AppLockResult.biometricLockout => l10n.appLockBiometricLockout,
        AppLockResult.biometricUnavailable => l10n.appLockAuthFailed,
        AppLockResult.cancelled => l10n.appLockAuthCancelled,
        AppLockResult.storageError => l10n.appLockAuthFailed,
        _ => null,
      };

  String? _message(AppLocalizations l10n, AppLockController controller) {
    if (_resetFailed) return l10n.appLockResetFailed;
    if (controller.isBlocked) {
      final seconds = (controller.retryRemaining.inMilliseconds / 1000)
          .ceil()
          .clamp(1, 999);
      return l10n.appLockBlocked(seconds);
    }
    return switch (_lastResult) {
      AppLockResult.wrongPin => l10n.appLockWrongPin,
      AppLockResult.invalidPin => l10n.appLockInvalidPin,
      AppLockResult.blocked => l10n.appLockWrongPin,
      AppLockResult.biometricLockout => l10n.appLockBiometricLockout,
      AppLockResult.biometricUnavailable => l10n.appLockBiometricUnavailable,
      AppLockResult.storageError => l10n.appLockAuthFailed,
      AppLockResult.pinRecoveryRequired => l10n.appLockForgotBody,
      _ => null,
    };
  }
}
