import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/design_system/components/app_notice.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../models/share_models.dart';
import '../services/subscription_import_link.dart';
import '../services/subscription_url_policy.dart';
import '../services/tv_share_protocol.dart';
import '../services/vpn_subscription_url.dart';
import 'qr_scanner_screen.dart';
import 'share_pull_receive_dialog.dart';
import 'subscription_import_dialog.dart';
import 'tv_qr_receive_dialog.dart';
import 'tv_send_subscription_sheet.dart';

/// Итог нажатия кнопки QR-действия в форме добавления подписки.
sealed class SubscriptionQrOutcome {
  const SubscriptionQrOutcome();
}

/// Отсканирована или получена ссылка подписки — её нужно загрузить.
final class SubscriptionQrUrl extends SubscriptionQrOutcome {
  /// Очищенный и проверенный URL подписки.
  const SubscriptionQrUrl(this.url);

  /// Ссылка подписки.
  final String url;
}

/// Подписка успешно отправлена на телевизор (текущему устройству грузить нечего).
final class SubscriptionQrSentToTv extends SubscriptionQrOutcome {
  /// Создаёт результат успешной отправки.
  const SubscriptionQrSentToTv();
}

/// Пользователь отменил или распознанный код не подошёл ([error] для формы).
final class SubscriptionQrCancelled extends SubscriptionQrOutcome {
  /// Создаёт отмену/ошибку.
  const SubscriptionQrCancelled({this.error});

  /// Локализованный текст ошибки, если QR не является подпиской.
  final String? error;
}

/// Определяет, показывать ли режим приёмника по умолчанию вместо сканера камеры.
Future<bool> shouldUseTvShareReceiver({
  Future<bool> Function()? tvDetector,
}) async {
  if (tvDetector != null) return tvDetector();
  final capabilities = PlatformCapabilities.current();
  if (capabilities.isWeb) return false;
  var isTv = false;
  if (capabilities.isAndroid && sl.isRegistered<AndroidShellChannel>()) {
    isTv = await sl<AndroidShellChannel>().isTelevision();
  }
  return DeviceRoleInfo.defaultsToReceiver(
    capabilities: capabilities,
    isTelevision: isTv,
  );
}

/// Ссылка подписки из содержимого QR-кода: прямая HTTPS-ссылка или
/// `fetu://import?url=…` (ссылка с сайта/бота).
String? resolveScannedSubscriptionUrl(String raw) {
  final importUrl = SubscriptionImportLink.tryParse(raw);
  if (importUrl != null) return importUrl;
  final clean = VpnSubscriptionUrl.sanitizeUrl(raw);
  return SubscriptionUrlPolicy.isAllowed(clean) ? clean : null;
}

/// Выполняет QR-действие: на ТВ ждёт ссылку по QR, на телефоне открывает сканер.
Future<SubscriptionQrOutcome> runSubscriptionQrAction(
  BuildContext context, {
  required bool tvMode,
}) async {
  if (tvMode) {
    final received = await showTvQrReceiveDialog(context);
    if (received == null) return const SubscriptionQrCancelled();
    final clean = resolveScannedSubscriptionUrl(received);
    return clean != null
        ? SubscriptionQrUrl(clean)
        : const SubscriptionQrCancelled();
  }

  final raw = await showQrScannerScreen(context);
  if (raw == null || !context.mounted) return const SubscriptionQrCancelled();

  final tvEndpoint = TvShareEndpoint.tryParse(raw);
  if (tvEndpoint != null) {
    if (tvEndpoint.mode == ShareQrMode.pull) {
      final received = await showSharePullReceiveDialog(
        context,
        endpoint: tvEndpoint,
      );
      if (!context.mounted) return const SubscriptionQrCancelled();
      return received
          ? const SubscriptionQrSentToTv()
          : const SubscriptionQrCancelled();
    }
    final sent = await showTvSendSubscriptionSheet(
      context,
      endpoint: tvEndpoint,
    );
    if (!context.mounted) return const SubscriptionQrCancelled();
    if (sent) {
      final l10n = AppLocalizations.of(context)!;
      AppNoticeHost.show(
        context,
        AppNoticeData(message: l10n.subTvSendSuccess),
      );
      return const SubscriptionQrSentToTv();
    }
    return const SubscriptionQrCancelled();
  }

  final importUrl = SubscriptionImportLink.tryParse(raw);
  if (importUrl != null) {
    final confirmed = await showSubscriptionImportDialog(
      context,
      url: importUrl,
    );
    return confirmed
        ? SubscriptionQrUrl(importUrl)
        : const SubscriptionQrCancelled();
  }

  final clean = resolveScannedSubscriptionUrl(raw);
  if (clean != null) {
    return SubscriptionQrUrl(clean);
  }
  return SubscriptionQrCancelled(
    error: AppLocalizations.of(context)!.subQrInvalid,
  );
}
