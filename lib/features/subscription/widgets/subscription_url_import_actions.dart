/// Хелперы чтения ссылок из буфера, файла и зашифрованного `.fetu` для формы.
library;

import 'dart:convert';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/platform/subscription_file_channel.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/providers_controller.dart';
import '../models/share_models.dart';
import '../services/subscription_bundle_codec.dart';
import '../services/subscription_url_policy.dart';
import '../services/subscription_url_rules.dart';
import '../services/vpn_subscription_url.dart';
import 'bundle_passphrase_sheet.dart';
import 'multi_subscription_import_sheet.dart';

/// Итог разбора буфера или выбранного файла.
sealed class ImportPickResult {
  const ImportPickResult();
}

/// Пользователь закрыл выбор без результата.
final class ImportPickCancelled extends ImportPickResult {
  /// Создаёт отмену.
  const ImportPickCancelled();
}

/// Ошибка с локализованным сообщением.
final class ImportPickError extends ImportPickResult {
  /// Создаёт ошибку.
  const ImportPickError(this.message);

  /// Текст ошибки для поля ссылки.
  final String message;
}

/// Выбрана одна или несколько проверенных ссылок.
final class ImportPickUrls extends ImportPickResult {
  /// Создаёт список ссылок.
  const ImportPickUrls(this.urls);

  /// Проверенные HTTPS-ссылки.
  final List<String> urls;
}

Set<String> _existingCanonicalUrls(BuildContext context) {
  try {
    final providers = context.read<ProvidersController>();
    return {
      for (final c in providers.all)
        if ((c.subscriptionUrl ?? '').trim().isNotEmpty)
          canonicalSubscriptionUrl(c.subscriptionUrl!),
    };
  } catch (_) {
    return const <String>{};
  }
}

int? _freeSlots(BuildContext context) {
  try {
    final providers = context.read<ProvidersController>();
    final used = (providers.primaryOccupied ? 1 : 0) + providers.extras.length;
    return (SubscriptionConstants.maxExtraProviders + 1 - used)
        .clamp(0, SubscriptionConstants.maxExtraProviders + 1);
  } catch (_) {
    return null;
  }
}

Future<ImportPickResult> _chooseFromCandidates(
  BuildContext context,
  List<ImportCandidateItem> candidates,
) async {
  if (candidates.isEmpty) {
    return ImportPickError(AppLocalizations.of(context)!.subFileInvalid);
  }
  if (candidates.length == 1) {
    return ImportPickUrls(<String>[candidates.first.url]);
  }
  final picked = await showMultiSubscriptionImportSheet(
    context,
    candidates: candidates,
    freeSlots: _freeSlots(context),
  );
  if (picked == null || picked.isEmpty) return const ImportPickCancelled();
  return ImportPickUrls(picked);
}

/// Читает все ссылки из буфера обмена (1 — сразу, 2+ — через чек-лист).
Future<ImportPickResult> pickUrlsFromClipboard(BuildContext context) async {
  final links = await SubscriptionUrlPolicy.readAllFromClipboard();
  if (!context.mounted) return const ImportPickCancelled();
  if (links.isEmpty) {
    return ImportPickError(AppLocalizations.of(context)!.subClipboardEmpty);
  }
  final existing = _existingCanonicalUrls(context);
  return _chooseFromCandidates(context, [
    for (final url in links)
      ImportCandidateItem(
        url: url,
        alreadyAdded: existing.contains(canonicalSubscriptionUrl(url)),
      ),
  ]);
}

/// Открывает файл подписки или зашифрованный `.fetu` и возвращает выбранные URL.
Future<ImportPickResult> pickUrlsFromFile(BuildContext context) async {
  final picked = await pickSubscriptionFileText();
  if (!context.mounted) return const ImportPickCancelled();
  switch (picked.status) {
    case SubscriptionFilePickStatus.cancelled:
      return const ImportPickCancelled();
    case SubscriptionFilePickStatus.invalid:
      return ImportPickError(AppLocalizations.of(context)!.subFileInvalid);
    case SubscriptionFilePickStatus.ok:
      break;
  }
  final raw = picked.text;
  if (raw == null) return const ImportPickCancelled();
  final existing = _existingCanonicalUrls(context);

  if (SubscriptionBundleCodec.looksLikeBundle(raw)) {
    if (utf8.encode(raw).length > SubscriptionConstants.bundleMaxBytes) {
      return ImportPickError(
        AppLocalizations.of(context)!.subBundleFileTooLarge,
      );
    }
    final unlocked = await showBundleUnlockSheet(context, rawBundle: raw);
    if (!context.mounted || unlocked == null) {
      return const ImportPickCancelled();
    }
    return _chooseFromCandidates(context, [
      for (final item in unlocked.items)
        ImportCandidateItem(
          url: item.url,
          name: item.name,
          serverCount: item.serverCount,
          alreadyAdded: existing.contains(canonicalSubscriptionUrl(item.url)),
        ),
    ]);
  }

  final cleanedFile = raw
      .replaceAll(RegExp(r'[\u0000\u200B-\u200F\uFEFF]+'), '')
      .replaceAll(RegExp(r'[\r\n\t]+'), ' ');
  final links = SubscriptionUrlRules.extractAllLinks(
    VpnSubscriptionUrl.sanitizeUrl(cleanedFile),
  );
  if (links.isEmpty) {
    return ImportPickError(AppLocalizations.of(context)!.subFileInvalid);
  }
  return _chooseFromCandidates(context, [
    for (final url in links)
      ImportCandidateItem(
        url: url,
        alreadyAdded: existing.contains(canonicalSubscriptionUrl(url)),
      ),
  ]);
}
