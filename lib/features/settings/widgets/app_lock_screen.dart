import 'dart:async';

import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/core/di/modules/app_reset_coordinator.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/widgets/pin_pad.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Экран блокировки поверх всего приложения.
///
/// Показывается вместо содержимого Fetu, пока не введён верный PIN. Туннель,
/// плитка, виджет и уведомления при этом продолжают работать.
class AppLockScreen extends StatefulWidget {
  /// Создаёт экран блокировки.
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String _pin = '';
  bool _submitting = false;
  AppLockResult? _lastResult;
  bool _confirmReset = false;
  bool _resetting = false;
  bool _resetFailed = false;
  Timer? _countdown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_countdown == null && context.read<AppLockController>().isBlocked) {
      _startCountdown();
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
    final scheme = theme.colorScheme;
    final palette = context.palette;
    final blocked = controller.isBlocked;
    final canSubmit = !_submitting &&
        !blocked &&
        _pin.length >= AppLockConstants.minPinLength &&
        _pin.length <= AppLockConstants.maxPinLength;
    final message = _message(l10n, controller);

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 42,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.appLockTitle,
                    textAlign: TextAlign.center,
                    style: AppTypography.h3,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.appLockEnterPin,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMedium
                        .copyWith(color: palette.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  if (_confirmReset)
                    _buildResetConfirm(l10n, palette)
                  else ...[
                    if (message != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          message,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMedium
                              .copyWith(color: scheme.error),
                        ),
                      ),
                    PinPad(
                      length: _pin.length,
                      enabled: !_submitting && !blocked,
                      onDigit: (digit) {
                        if (_pin.length >= AppLockConstants.maxPinLength) {
                          return;
                        }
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
                    const SizedBox(height: 8),
                    PrimaryButton(
                      state: _submitting
                          ? ConnectionButtonState.loading
                          : ConnectionButtonState.idle,
                      label: l10n.appLockUnlock,
                      onPressed: canSubmit ? _submit : null,
                    ),
                    if (hasReset)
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
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResetConfirm(AppLocalizations l10n, AppPalette palette) {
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
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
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
            const SizedBox(width: 8),
            TextButton(
              onPressed: _resetting ? null : _confirmForgotReset,
              child: Text(l10n.appLockForgotConfirm),
            ),
          ],
        ),
      ],
    );
  }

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
      _ => null,
    };
  }
}
