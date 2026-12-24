import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'platform_capabilities.dart';

const _channel = MethodChannel('com.fetu.app/method_channel');

/// Copies a secret with its preview hidden on Android.
Future<void> copySensitiveText(String text) {
  if (PlatformCapabilities.current().supportsSensitiveContent) {
    return _channel.invokeMethod<void>('copySensitiveText', text);
  }
  return Clipboard.setData(ClipboardData(text: text));
}

/// Hides content from Android screen capture while its route is mounted.
class SensitiveContent extends StatefulWidget {
  /// Enables protection before displaying [child].
  const SensitiveContent({required this.child, super.key});

  final Widget child;

  @override
  State<SensitiveContent> createState() => _SensitiveContentState();
}

class _SensitiveContentState extends State<SensitiveContent> {
  static int _users = 0;
  static Future<void>? _secured;

  late final bool _android =
      PlatformCapabilities.current().supportsSensitiveContent;
  late final Future<void>? _ready;

  @override
  void initState() {
    super.initState();
    if (_android) {
      _users++;
      _ready = _secured ??= _setProtection(true);
    } else {
      _ready = null;
    }
  }

  static Future<void> _setProtection(bool enabled) =>
      _channel.invokeMethod<void>('setSensitiveContent', enabled);

  @override
  void dispose() {
    if (_android && --_users == 0) {
      _secured = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_users == 0) {
          unawaited(_setProtection(false).catchError((Object _) {}));
        }
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_android) return widget.child;
    return FutureBuilder<void>(
      future: _ready,
      builder: (context, protection) =>
          protection.connectionState == ConnectionState.done &&
                  !protection.hasError
              ? widget.child
              : const SizedBox.shrink(),
    );
  }
}
