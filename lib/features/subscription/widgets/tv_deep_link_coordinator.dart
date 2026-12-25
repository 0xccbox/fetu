/// Координатор системных ссылок `fetu://`: передача подписки на ТВ (`fetu://tv?...`)
/// и добавление подписки с сайта (`fetu://import?url=...`).
library;

import 'dart:async';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/share_models.dart';
import '../services/subscription_import_link.dart';
import '../services/tv_share_protocol.dart';
import 'share_pull_receive_dialog.dart';
import 'subscription_actions.dart';
import 'subscription_import_dialog.dart';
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
  final Stopwatch _importCooldown = Stopwatch();

  /// Начинает слушать входящие deep-link ссылки и проверяет холодный старт.
  Future<void> start() async {
    _subscription ??= _channel.links.listen((raw) => unawaited(handleUri(raw)));
    final pending = await _channel.consumePendingLink();
    if (pending != null && !_disposed) {
      unawaited(handleUri(pending));
    }
  }

  /// Разбирает [rawUri]: шторка отправки на ТВ либо подтверждение добавления подписки.
  Future<void> handleUri(String rawUri) async {
    if (_disposed || _openingSheet) return;
    final endpoint = TvShareEndpoint.tryParse(rawUri);
    if (endpoint == null) {
      final importUrl = SubscriptionImportLink.tryParse(rawUri);
      if (importUrl != null &&
          (!_importCooldown.isRunning ||
              _importCooldown.elapsed >=
                  SubscriptionConstants.importLinkCooldown)) {
        _importCooldown
          ..reset()
          ..start();
        await _handleImport(importUrl);
      }
      return;
    }

    _openingSheet = true;
    try {
      final navContext = await _waitForNavigatorContext();
      if (_disposed || navContext == null || !navContext.mounted) return;
      if (endpoint.mode == ShareQrMode.pull) {
        await showSharePullReceiveDialog(navContext, endpoint: endpoint);
        return;
      }
      final sent = await showTvSendSubscriptionSheet(
        navContext,
        endpoint: endpoint,
      );
      if (!sent || _disposed || !navContext.mounted) return;
      final l10n = AppLocalizations.of(navContext);
      if (l10n != null) {
        AppNoticeHost.show(
          navContext,
          AppNoticeData(message: l10n.subTvSendSuccess),
        );
      }
    } finally {
      _openingSheet = false;
    }
  }

  /// Спрашивает подтверждение и добавляет подписку с сайта (одним нажатием).
  Future<void> _handleImport(String url) async {
    _openingSheet = true;
    try {
      final navContext = await _waitForNavigatorContext();
      if (_disposed || navContext == null || !navContext.mounted) return;
      final confirmed =
          await showSubscriptionImportDialog(navContext, url: url);
      if (!confirmed || _disposed || !navContext.mounted) return;
      final (submitted: submitted, error: error) =
          await submitSubscriptionUrl(navContext, url);
      if (!submitted || _disposed || !navContext.mounted) return;
      final l10n = AppLocalizations.of(navContext);
      if (l10n == null) return;
      AppNoticeHost.show(
        navContext,
        AppNoticeData(
          message: error ?? l10n.subImportLinkAdded,
          tone: error == null ? AppNoticeTone.success : AppNoticeTone.error,
        ),
      );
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
    _importCooldown.stop();
    await _subscription?.cancel();
  }
}
