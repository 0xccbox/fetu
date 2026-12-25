import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/components/app_notice.dart';
import '../../l10n/app_localizations.dart';
import '../app/app_messenger.dart';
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
    } on PlatformException {
      _reportSensitiveCopyFailure();
    } on MissingPluginException {
      _reportSensitiveCopyFailure();
    }
    return;
  }
  await Clipboard.setData(ClipboardData(text: text));
}

void _reportSensitiveCopyFailure() {
  Timer.run(() {
    final context = appScaffoldMessengerKey.currentContext;
    if (context == null || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;
    final shown = AppNoticeHost.showGlobal(
      AppNoticeData(
        message: l10n.sensitiveContentCopyFailed,
        tone: AppNoticeTone.error,
      ),
    );
    if (shown) return;
    final messenger = appScaffoldMessengerKey.currentState;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l10n.sensitiveContentCopyFailed)),
      );
  });
}

/// Hides content from Android screen capture while its route is mounted.
class FetuSensitiveContent extends StatefulWidget {
  /// Enables protection before displaying [child].
  const FetuSensitiveContent({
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
  State<FetuSensitiveContent> createState() => _FetuSensitiveContentState();
}

class _FetuSensitiveContentState extends State<FetuSensitiveContent> {
  static int _users = 0;
  static Future<void>? _secured;

  late final bool _android =
      (widget.capabilities ?? PlatformCapabilities.current())
          .supportsSensitiveContent;
  Future<void>? _ready;

  MethodChannel get _channel => widget.channel ?? _sensitiveChannel;

  @override
  void initState() {
    super.initState();
    if (_android) {
      _users++;
      _ready = _ensureProtection();
    }
  }

  void _retryProtection() {
    if (identical(_secured, _ready)) _secured = null;
    setState(() {
      _ready = _ensureProtection();
    });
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
      builder: (context, protection) {
        if (protection.hasError) {
          return _ProtectionUnavailable(onRetry: _retryProtection);
        }
        return protection.connectionState == ConnectionState.done
            ? widget.child
            : const SizedBox.shrink();
      },
    );
  }
}

class _ProtectionUnavailable extends StatelessWidget {
  const _ProtectionUnavailable({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 40,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.sensitiveContentUnavailable,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: onRetry,
                  child: Text(l10n.sensitiveContentRetry),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
