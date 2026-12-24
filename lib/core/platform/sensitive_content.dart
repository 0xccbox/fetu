import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'platform_capabilities.dart';

const _sensitiveChannel = MethodChannel('com.fetu.app/method_channel');

/// Copies a secret with its preview hidden on Android.
Future<void> copySensitiveText(
  String text, {
  @visibleForTesting PlatformCapabilities? capabilities,
  @visibleForTesting MethodChannel? channel,
}) async {
  final caps = capabilities ?? PlatformCapabilities.current();
  if (caps.supportsSensitiveContent) {
    try {
      await (channel ?? _sensitiveChannel)
          .invokeMethod<void>('copySensitiveText', text);
      return;
    } on PlatformException {
      // Нативный канал недоступен — копируем обычным способом.
    } on MissingPluginException {
      // Старая нативная оболочка: лучше скопировать, чем не сделать ничего.
    }
  }
  await Clipboard.setData(ClipboardData(text: text));
}

/// Hides content from Android screen capture while its route is mounted.
class SensitiveContent extends StatefulWidget {
  /// Enables protection before displaying [child].
  const SensitiveContent({
    required this.child,
    @visibleForTesting this.capabilities,
    @visibleForTesting this.channel,
    super.key,
  });

  /// Содержимое, которое нужно защитить от скриншотов и превью в недавних.
  final Widget child;

  /// Переопределение возможностей платформы для тестов.
  @visibleForTesting
  final PlatformCapabilities? capabilities;

  /// Переопределение платформенного канала для тестов.
  @visibleForTesting
  final MethodChannel? channel;

  @override
  State<SensitiveContent> createState() => _SensitiveContentState();
}

class _SensitiveContentState extends State<SensitiveContent> {
  static int _users = 0;
  static Future<void>? _secured;

  late final bool _android =
      (widget.capabilities ?? PlatformCapabilities.current())
          .supportsSensitiveContent;
  late final Future<void>? _ready;

  MethodChannel get _channel => widget.channel ?? _sensitiveChannel;

  @override
  void initState() {
    super.initState();
    if (_android) {
      _users++;
      _ready = _ensureProtection();
    } else {
      _ready = null;
    }
  }

  Future<void> _ensureProtection() {
    final existing = _secured;
    if (existing != null) return existing;
    final future = _setProtection(true);
    _secured = future;
    unawaited(
      future.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_secured, future)) _secured = null;
        },
      ),
    );
    return future;
  }

  Future<void> _setProtection(bool enabled) =>
      _channel.invokeMethod<void>('setSensitiveContent', enabled);

  @override
  void dispose() {
    if (_android) {
      _users--;
      if (_users == 0) {
        _secured = null;
        final channel = _channel;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_users == 0) {
            unawaited(
              channel
                  .invokeMethod<void>('setSensitiveContent', false)
                  .catchError((Object _) {}),
            );
          }
        });
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_android) return widget.child;
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, protection) => protection.hasError ||
              protection.connectionState == ConnectionState.done
          ? widget.child
          : const SizedBox.shrink(),
    );
  }
}
