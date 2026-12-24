/// Мост к событиям сна и пробуждения ОС (Windows `WM_POWERBROADCAST`).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../constants/windows_core_constants.dart';
import 'platform_capabilities.dart';

/// Системное событие питания компьютера.
enum DesktopPowerEvent {
  /// Система переходит в спящий режим / гибернацию.
  suspend,

  /// Система вышла из сна (события дедуплицированы).
  resume,
}

/// Слушает нативные уведомления о сне/пробуждении и передаёт их в DI.
class DesktopPowerChannel {
  /// Создаёт канал питания; [channel], [capabilities] и [resumeDebounce]
  /// переопределяются в тестах.
  DesktopPowerChannel({
    @visibleForTesting MethodChannel? channel,
    @visibleForTesting PlatformCapabilities? capabilities,
    Duration resumeDebounce = WindowsCoreConstants.powerResumeDebounce,
  })  : _channel = channel ??
            _defaultChannel(capabilities ?? PlatformCapabilities.current()),
        _resumeDebounce = resumeDebounce {
    _channel?.setMethodCallHandler(_onNativeCall);
  }

  final MethodChannel? _channel;
  final Duration _resumeDebounce;
  final _events = StreamController<DesktopPowerEvent>.broadcast();
  Timer? _resumeTimer;

  static MethodChannel? _defaultChannel(PlatformCapabilities capabilities) {
    if (!capabilities.supportsDesktopPowerEvents) return null;
    return const MethodChannel(WindowsCoreConstants.desktopPowerChannelName);
  }

  /// Поток событий сна и пробуждения.
  Stream<DesktopPowerEvent> get events => _events.stream;

  Future<dynamic> _onNativeCall(MethodCall call) async {
    if (call.method != 'onPowerEvent') {
      throw MissingPluginException('Unknown method: ${call.method}');
    }
    final kind = call.arguments;
    if (kind == 'suspend') {
      _resumeTimer?.cancel();
      _resumeTimer = null;
      if (!_events.isClosed) _events.add(DesktopPowerEvent.suspend);
    } else if (kind == 'resume') {
      _resumeTimer?.cancel();
      if (_resumeDebounce == Duration.zero) {
        if (!_events.isClosed) _events.add(DesktopPowerEvent.resume);
      } else {
        _resumeTimer = Timer(_resumeDebounce, () {
          if (!_events.isClosed) _events.add(DesktopPowerEvent.resume);
        });
      }
    }
    return null;
  }

  /// Освобождает ресурсы и таймер дебаунса.
  void dispose() {
    _resumeTimer?.cancel();
    _resumeTimer = null;
    _events.close();
  }
}
