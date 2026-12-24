/// Platform channel приёма deep-link ссылок (`fetu://tv?...`, `fetu://import?...`)
/// на Android, iOS и Windows.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'platform_capabilities.dart';

/// Тонкий мост к входящим `fetu://` ссылкам из системной камеры и браузера.
class DeepLinkChannel {
  /// Создаёт канал; [channel] и [capabilities] подменяются в тестах.
  DeepLinkChannel({
    @visibleForTesting MethodChannel? channel,
    @visibleForTesting PlatformCapabilities? capabilities,
  }) : _channel = channel ??
            _defaultChannel(capabilities ?? PlatformCapabilities.current()) {
    _channel?.setMethodCallHandler(_onNativeCall);
  }

  /// Имя платформенного канала deep-link ссылок.
  static const String channelName = 'com.fetu.app/deep_link';

  final MethodChannel? _channel;
  final StreamController<String> _links = StreamController<String>.broadcast();

  static MethodChannel? _defaultChannel(PlatformCapabilities capabilities) =>
      capabilities.supportsDeepLinks ? const MethodChannel(channelName) : null;

  /// Поток ссылок, пришедших в уже запущенное приложение.
  Stream<String> get links => _links.stream;

  Future<dynamic> _onNativeCall(MethodCall call) async {
    if (call.method == 'onDeepLink') {
      final raw = call.arguments;
      if (raw is String && !_links.isClosed) _links.add(raw);
      return null;
    }
    throw MissingPluginException('Unknown method: ${call.method}');
  }

  /// Забирает deep-link, с которым приложение было запущено (холодный старт).
  Future<String?> consumePendingLink() async {
    final channel = _channel;
    if (channel == null) return null;
    try {
      return await channel.invokeMethod<String>('consumePendingDeepLink');
    } on PlatformException catch (error) {
      if (kDebugMode) {
        debugPrint('[DeepLinkChannel] consumePendingDeepLink: ${error.code}');
      }
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Освобождает поток.
  void dispose() => _links.close();
}
