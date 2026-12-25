import 'dart:async';

import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/widgets/app_lock_action_button.dart';
import 'package:fetu/features/settings/widgets/app_lock_menu_content.dart';
import 'package:fetu/features/settings/widgets/pin_pad.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Открывает шторку настройки защиты входа (отпечаток/код телефона или PIN).
Future<void> showPinSetupSheet(BuildContext context) => showAppSheet<void>(
      context,
      isScrollControlled: true,
      builder: (_) => const PinSetupSheet(),
    );

enum _PinAction { set, change, disable }

enum _PinStep { menu, current, newPin, confirm }

/// Шторка защиты приложения: выбор режима, настройка PIN и отпечатка.
class PinSetupSheet extends StatefulWidget {
  /// Создаёт шторку.
  const PinSetupSheet({super.key});

  @override
  State<PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends State<PinSetupSheet> {
  _PinAction _action = _PinAction.set;
  _PinStep _step = _PinStep.menu;
  String _currentPin = '';
  String _newPin = '';
  String _pin = '';
  bool _busy = false;
  bool _mismatch = false;
  AppLockResult? _error;
  Timer? _countdown;
  AppLockController? _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(context.read<AppLockController>().refreshCapabilities());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = context.read<AppLockController>();
    if (_countdown == null && _controller!.isBlocked) {
      _startCountdown();
    }
  }

  @override
  void dispose() {
    _controller?.clearDeviceSwitchApproval();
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

  void _startAction(_PinAction action) {
    setState(() {
      _action = action;
      _step = action == _PinAction.set ? _PinStep.newPin : _PinStep.current;
      _currentPin = '';
      _newPin = '';
      _pin = '';
      _error = null;
      _mismatch = false;
    });
  }

  void _backToMenu() {
    context.read<AppLockController>().clearDeviceSwitchApproval();
    setState(() {
      _step = _PinStep.menu;
      _currentPin = '';
      _newPin = '';
      _pin = '';
      _error = null;
      _mismatch = false;
    });
  }

  DeviceAuthPrompt _devicePrompt(AppLocalizations l10n) => DeviceAuthPrompt(
        title: l10n.appLockBiometricPromptTitle,
        subtitle: l10n.appLockDevicePromptSubtitle,
        negativeButton: l10n.appLockUseDeviceCode,
      );

  Future<void> _enableDeviceAuth() async {
    if (_busy) return;
    final controller = context.read<AppLockController>();
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await controller.enableDeviceAuth(_devicePrompt(l10n));
    if (!mounted) return;
    if (result == AppLockResult.success) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _error = result == AppLockResult.cancelled ? null : result;
    });
  }

  Future<void> _disableDeviceAuth() async {
    if (_busy) return;
    final controller = context.read<AppLockController>();
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await controller.disableDeviceAuth(_devicePrompt(l10n));
    if (!mounted) return;
    if (result == AppLockResult.success) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _error = result == AppLockResult.cancelled ? null : result;
    });
  }

  Future<void> _switchToPinFromDevice() async {
    if (_busy) return;
    final controller = context.read<AppLockController>();
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    final check = await controller.verifyDeviceAuth(_devicePrompt(l10n));
    if (!mounted) return;
    setState(() => _busy = false);
    if (check == AppLockResult.success) {
      _startAction(_PinAction.set);
      return;
    }
    setState(() => _error = check == AppLockResult.cancelled ? null : check);
  }

  Future<void> _toggleBiometricWithPin(bool value) async {
    if (_busy) return;
    final controller = context.read<AppLockController>();
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await controller.setBiometricWithPin(
      value,
      prompt: DeviceAuthPrompt(
        title: l10n.appLockBiometricPromptTitle,
        subtitle: l10n.appLockBiometricPromptSubtitle,
        negativeButton: l10n.appLockCancel,
      ),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error =
          result == AppLockResult.success || result == AppLockResult.cancelled
              ? null
              : result;
    });
  }

  Future<void> _submitCurrent() async {
    if (_busy) return;
    final controller = context.read<AppLockController>();
    setState(() {
      _busy = true;
      _error = null;
      _mismatch = false;
    });
    final result = _action == _PinAction.change
        ? await controller.verifyCurrentPin(_pin)
        : await controller.disablePin(_pin);
    if (!mounted) return;
    if (result == AppLockResult.success) {
      if (_action == _PinAction.disable) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _busy = false;
        _currentPin = _pin;
        _pin = '';
        _step = _PinStep.newPin;
      });
      return;
    }
    setState(() {
      _busy = false;
      _pin = '';
      _error = result;
    });
    if (controller.isBlocked) _startCountdown();
  }

  void _submitNew() {
    if (!isValidPin(_pin)) {
      setState(() {
        _error = AppLockResult.invalidPin;
        _pin = '';
      });
      return;
    }
    setState(() {
      _newPin = _pin;
      _pin = '';
      _step = _PinStep.confirm;
      _error = null;
      _mismatch = false;
    });
  }

  Future<void> _submitConfirm() async {
    if (_busy) return;
    if (_pin != _newPin) {
      setState(() {
        _mismatch = true;
        _pin = '';
      });
      return;
    }
    if (!isValidPin(_newPin)) {
      setState(() {
        _error = AppLockResult.invalidPin;
        _pin = '';
      });
      return;
    }
    final controller = context.read<AppLockController>();
    setState(() {
      _busy = true;
      _error = null;
      _mismatch = false;
    });
    final result = _action == _PinAction.set
        ? await controller.enablePin(_newPin)
        : await controller.changePin(
            currentPin: _currentPin,
            newPin: _newPin,
          );
    if (!mounted) return;
    if (result == AppLockResult.success) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _pin = '';
      _error = result;
      if (result == AppLockResult.wrongPin && _action == _PinAction.change) {
        _step = _PinStep.current;
        _currentPin = '';
        _newPin = '';
      }
    });
    if (controller.isBlocked) _startCountdown();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = context.watch<AppLockController>();
    final palette = context.palette;
    final blocked = controller.isBlocked;
    final message = _message(l10n, controller);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.appLockGroupTitle,
                      style: AppTypography.h3,
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.appLockClose,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              if (_step == _PinStep.menu)
                AppLockMenuContent(
                  controller: controller,
                  busy: _busy,
                  feedback: message,
                  onEnableDeviceAuth: () => unawaited(_enableDeviceAuth()),
                  onDisableDeviceAuth: () => unawaited(_disableDeviceAuth()),
                  onSwitchToPinFromDevice: () =>
                      unawaited(_switchToPinFromDevice()),
                  onSetPin: () => _startAction(_PinAction.set),
                  onChangePin: () => _startAction(_PinAction.change),
                  onDisablePin: () => _startAction(_PinAction.disable),
                  onToggleBiometricWithPin: (value) =>
                      unawaited(_toggleBiometricWithPin(value)),
                )
              else
                _buildInput(context, l10n, palette, message, blocked),
              if (_step != _PinStep.menu) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _busy ? null : _backToMenu,
                  child: Text(l10n.appLockCancel),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                l10n.appLockSheetHonest,
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInput(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
    String? message,
    bool blocked,
  ) {
    final title = switch (_step) {
      _PinStep.current => l10n.appLockAskCurrent,
      _PinStep.newPin => l10n.appLockAskNew,
      _PinStep.confirm => l10n.appLockAskConfirm,
      _PinStep.menu => l10n.appLockGroupTitle,
    };
    final buttonLabel = switch (_step) {
      _PinStep.current when _action == _PinAction.disable =>
        l10n.appLockDisablePin,
      _PinStep.newPin => l10n.appLockContinue,
      _PinStep.confirm => l10n.appLockSave,
      _ => l10n.appLockContinue,
    };
    final canContinue = !_busy &&
        !blocked &&
        _pin.length >= AppLockConstants.minPinLength &&
        _pin.length <= AppLockConstants.maxPinLength;
    final onPressed = switch (_step) {
      _PinStep.current => canContinue ? _submitCurrent : null,
      _PinStep.newPin => canContinue ? _submitNew : null,
      _PinStep.confirm => canContinue ? _submitConfirm : null,
      _PinStep.menu => null,
    };
    final errorColor = AppColors.errorFor(Theme.of(context).brightness);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Text(title, textAlign: TextAlign.center, style: AppTypography.h4),
        if (_step == _PinStep.newPin) ...[
          const SizedBox(height: 4),
          Text(
            l10n.appLockAskNewHint,
            textAlign: TextAlign.center,
            style:
                AppTypography.bodySmall.copyWith(color: palette.textSecondary),
          ),
        ],
        const SizedBox(height: 14),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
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
          enabled: !_busy && !blocked,
          onDigit: (digit) {
            if (_pin.length >= AppLockConstants.maxPinLength) return;
            setState(() {
              _pin += digit;
              _mismatch = false;
              _error = null;
            });
          },
          onBackspace: () {
            if (_pin.isEmpty) return;
            setState(() {
              _pin = _pin.substring(0, _pin.length - 1);
              _mismatch = false;
              _error = null;
            });
          },
        ),
        const SizedBox(height: 16),
        AppLockActionButton(
          loading: _busy,
          label: buttonLabel,
          onPressed: onPressed,
        ),
      ],
    );
  }

  String? _message(AppLocalizations l10n, AppLockController controller) {
    if (controller.isBlocked) {
      final seconds = (controller.retryRemaining.inMilliseconds / 1000)
          .ceil()
          .clamp(1, 999);
      return l10n.appLockBlocked(seconds);
    }
    if (_mismatch) return l10n.appLockMismatch;
    return switch (_error) {
      AppLockResult.wrongPin => l10n.appLockWrongPin,
      AppLockResult.invalidPin => l10n.appLockInvalidPin,
      AppLockResult.biometricLockout => l10n.appLockBiometricLockout,
      AppLockResult.biometricUnavailable => controller.isPinActive
          ? l10n.appLockBiometricUnavailable
          : l10n.appLockDeviceAuthUnavailable,
      AppLockResult.storageError => l10n.appLockStorageError,
      AppLockResult.blocked => l10n.appLockWrongPin,
      _ => null,
    };
  }
}
