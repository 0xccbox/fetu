/// Координатор открытия формы отправки подписки по `fetu://tv?...` deep-link.
library;

import 'dart:async';

import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

import '../services/tv_share_protocol.dart';
import 'tv_send_subscription_sheet.dart';

/// Подписывается на системные deep-link ссылки `fetu://tv?...` и открывает
/// шторку выбора и отправки подписки поверх текущего экрана навигатора.
class TvDeepLinkCoordinator {
  /// Создаёт координатор.
  TvDeepLinkCoordinator({
    required DeepLinkChannel channel,
    required GlobalKey<NavigatorState> navigatorKey,
  })  : _channel = channel,
        _navigatorKey = navigatorKey;

  final DeepLinkChannel _channel;
  final GlobalKey<NavigatorState> _navigatorKey;

  StreamSubscription<String>? _subscription;
  bool _disposed = false;
  bool _openingSheet = false;

  /// Начинает слушать входящие deep-link ссылки и проверяет холодный старт.
  Future<void> start() async {
    _subscription ??= _channel.links.listen((raw) => unawaited(handleUri(raw)));
    final pending = await _channel.consumePendingLink();
    if (pending != null && !_disposed) {
      unawaited(handleUri(pending));
    }
  }

  /// Разбирает [rawUri] и открывает шторку отправки на принимающее устройство.
  Future<void> handleUri(String rawUri) async {
    if (_disposed || _openingSheet) return;
    final endpoint = TvShareEndpoint.tryParse(rawUri);
    if (endpoint == null) return;

    _openingSheet = true;
    try {
      final navContext = await _waitForNavigatorContext();
      if (_disposed || navContext == null || !navContext.mounted) return;
      final sent = await showTvSendSubscriptionSheet(
        navContext,
        endpoint: endpoint,
      );
      if (!sent || _disposed || !navContext.mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(navContext);
      final l10n = AppLocalizations.of(navContext);
      if (messenger != null && l10n != null) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.subTvSendSuccess)));
      }
    } finally {
      _openingSheet = false;
    }
  }

  Future<BuildContext?> _waitForNavigatorContext() async {
    for (var attempt = 0; attempt < 20; attempt++) {
      if (_disposed) return null;
      final ctx = _navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) return ctx;
      await WidgetsBinding.instance.endOfFrame;
    }
    return _navigatorKey.currentContext;
  }

  /// Останавливает прослушивание ссылок.
  Future<void> dispose() async {
    _disposed = true;
    await _subscription?.cancel();
  }
}
