import 'dart:async';
import 'dart:io';

import 'package:fetu/core/constants/app_lock_constants.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/features/settings/controllers/app_lock_controller.dart';
import 'package:fetu/features/settings/models/app_lock_state.dart';
import 'package:fetu/features/settings/widgets/dns_filter_chip.dart';
import 'package:fetu/features/settings/widgets/pin_pad.dart';
import 'package:fetu/features/settings/widgets/settings_card.dart';
import 'package:fetu/features/settings/widgets/settings_row.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Открывает шторку настройки PIN-кода.
Future<void> showPinSetupSheet(BuildContext context) => showAppSheet<void>(
      context,
      isScrollControlled: true,
      builder: (_) => const PinSetupSheet(),
    );

enum _PinAction { set, change, disable }

enum _PinStep { menu, current, newPin, confirm }

/// Шторка PIN: включение, смена, выключение и задержка возврата.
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
    setState(() {
      _step = _PinStep.menu;
      _currentPin = '';
      _newPin = '';
      _pin = '';
      _error = null;
      _mismatch = false;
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
    final theme = Theme.of(context);
    final palette = context.palette;
    final blocked = controller.isBlocked;
    final message = _message(l10n, controller);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.appLockSheetTitle,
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
                _buildMenu(context, l10n, controller)
              else
                _buildInput(
                  context,
                  l10n,
                  controller,
                  palette,
                  message,
                  blocked,
                ),
              if (_step != _PinStep.menu) ...[
                const SizedBox(height: 4),
                TextButton(
                  onPressed: _busy ? null : _backToMenu,
                  child: Text(l10n.appLockCancel),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                l10n.appLockSheetHonest,
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenu(
    BuildContext context,
    AppLocalizations l10n,
    AppLockController controller,
  ) {
    final settings = controller.settings;
    final isAndroid = !kIsWeb && Platform.isAndroid;
    final blocked = controller.isBlocked;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.appLockSheetIntro,
          style: AppTypography.bodySmall.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        if (blocked) ...[
          _errorText(l10n, controller),
          const SizedBox(height: 8),
        ],
        if (settings.enabled) ...[
          PrimaryButton(
            state: ConnectionButtonState.idle,
            label: l10n.appLockChangePin,
            onPressed: _busy ? null : () => _startAction(_PinAction.change),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : () => _startAction(_PinAction.disable),
            child: Text(l10n.appLockDisablePin),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.appLockReturnTitle,
            style: AppTypography.labelMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in AppLockReturnDelay.values)
                DnsFilterChip(
                  label: _returnDelayLabel(l10n, value),
                  selected: settings.returnDelay == value,
                  onTap: () => unawaited(controller.setReturnDelay(value)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SettingsRow(
            leading: const SettingsIconBadge(
              icon: Icons.lock_clock_outlined,
            ),
            title: l10n.appLockLockNow,
            onTap: () {
              Navigator.of(context).maybePop();
              controller.lockNow();
            },
          ),
        ] else
          PrimaryButton(
            state: ConnectionButtonState.idle,
            label: l10n.appLockSetPin,
            onPressed: _busy ? null : () => _startAction(_PinAction.set),
          ),
        if (isAndroid) ...[
          const SizedBox(height: 8),
          SettingsRow(
            leading: const SettingsIconBadge(
              icon: Icons.visibility_off_outlined,
            ),
            title: l10n.appLockHideRecentsTitle,
            subtitle: l10n.appLockHideRecentsSubtitle,
            toggled: settings.hideInRecents,
            trailing: ExcludeFocus(
              child: ExcludeSemantics(
                child: AppSwitch(
                  value: settings.hideInRecents,
                  onChanged: (value) =>
                      unawaited(controller.setHideInRecents(value)),
                ),
              ),
            ),
            onTap: () => unawaited(
              controller.setHideInRecents(!settings.hideInRecents),
            ),
          ),
        ],
        if (settings.enabled) ...[
          const SizedBox(height: 12),
          Text(
            l10n.appLockForgotSettingsHint,
            style: AppTypography.caption.copyWith(
              color: context.palette.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildInput(
    BuildContext context,
    AppLocalizations l10n,
    AppLockController controller,
    AppPalette palette,
    String? message,
    bool blocked,
  ) {
    final title = switch (_step) {
      _PinStep.current => l10n.appLockAskCurrent,
      _PinStep.newPin => l10n.appLockAskNew,
      _PinStep.confirm => l10n.appLockAskConfirm,
      _PinStep.menu => l10n.appLockSheetTitle,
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTypography.h4,
        ),
        if (_step == _PinStep.newPin) ...[
          const SizedBox(height: 4),
          Text(
            l10n.appLockAskNewHint,
            textAlign: TextAlign.center,
            style:
                AppTypography.bodySmall.copyWith(color: palette.textSecondary),
          ),
        ],
        const SizedBox(height: 10),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium.copyWith(
                color: Theme.of(context).colorScheme.error,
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
            });
          },
          onBackspace: () {
            if (_pin.isEmpty) return;
            setState(() {
              _pin = _pin.substring(0, _pin.length - 1);
              _mismatch = false;
            });
          },
        ),
        const SizedBox(height: 8),
        PrimaryButton(
          state: _busy
              ? ConnectionButtonState.loading
              : ConnectionButtonState.idle,
          label: buttonLabel,
          onPressed: onPressed,
        ),
      ],
    );
  }

  Widget _errorText(AppLocalizations l10n, AppLockController controller) {
    final seconds =
        (controller.retryRemaining.inMilliseconds / 1000).ceil().clamp(1, 999);
    return Text(
      l10n.appLockBlocked(seconds),
      textAlign: TextAlign.center,
      style: AppTypography.bodyMedium.copyWith(
        color: Theme.of(context).colorScheme.error,
      ),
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
      AppLockResult.storageError => l10n.appLockStorageError,
      AppLockResult.blocked => l10n.appLockWrongPin,
      _ => null,
    };
  }

  String _returnDelayLabel(
    AppLocalizations l10n,
    AppLockReturnDelay value,
  ) =>
      switch (value) {
        AppLockReturnDelay.immediate => l10n.appLockReturnImmediate,
        AppLockReturnDelay.oneMinute => l10n.appLockReturn1m,
        AppLockReturnDelay.fiveMinutes => l10n.appLockReturn5m,
        AppLockReturnDelay.fifteenMinutes => l10n.appLockReturn15m,
      };
}
