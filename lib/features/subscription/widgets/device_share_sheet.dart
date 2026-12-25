/// Единая шторка «Поделиться провайдерами» из меню `⋯` на карточке провайдера.
///
/// Позволяет отметить галочками нужных провайдеров и сразу выбрать способ:
/// устройство рядом (автопоиск), сканер QR, QR раздачи (`m=pull`) или файл `.fetu`.
library;

import 'dart:async';

import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/sensitive_content.dart';
import 'package:fetu/core/platform/subscription_file_channel.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/providers_controller.dart';
import '../controllers/subscription_controller.dart';
import '../models/share_models.dart';
import '../services/lan_share_discovery.dart';
import '../services/share_provider_labels.dart';
import '../services/tv_share_protocol.dart';
import 'bundle_passphrase_sheet.dart';
import 'qr_scanner_screen.dart';
import 'share_device_icon.dart';
import 'share_provider_tile.dart';
import 'share_pull_qr_dialog.dart';
import 'tv_send_subscription_sheet.dart';

/// Открывает шторку «Поделиться» с предвыбранным [initialProvider] (если передан).
Future<void> showDeviceShareSheet(
  BuildContext context, {
  SubscriptionController? initialProvider,
}) =>
    showAppSheet<void>(
      context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FetuSensitiveContent(
        child: DeviceShareSheet(initialProvider: initialProvider),
      ),
    );

/// Шторка выбора провайдеров и способа передачи на другое устройство.
class DeviceShareSheet extends StatefulWidget {
  /// Создаёт шторку; [initialProvider] отмечается галочкой сразу.
  const DeviceShareSheet({super.key, this.initialProvider});

  /// Провайдер, из меню которого открыли шторку.
  final SubscriptionController? initialProvider;

  @override
  State<DeviceShareSheet> createState() => _DeviceShareSheetState();
}

class _DeviceShareSheetState extends State<DeviceShareSheet> {
  late final List<ShareableProvider> _options;
  late final Set<String> _selectedIds;
  final LanShareDiscovery _discovery = LanShareDiscovery(
    roleFilter: ShareDeviceRole.receive,
  );
  bool _busy = false;
  String? _error;
  String? _savedBundleCode;

  @override
  void initState() {
    super.initState();
    _options = _collectOptions();
    final initialKey = widget.initialProvider?.storageKey;
    if (initialKey != null && _options.any((p) => p.id == initialKey)) {
      _selectedIds = <String>{initialKey};
    } else if (_options.isNotEmpty) {
      final active = _options.where((p) => !p.isExpired);
      _selectedIds = <String>{
        (active.isNotEmpty ? active.first : _options.first).id,
      };
    } else {
      _selectedIds = <String>{};
    }
    unawaited(_discovery.startListening());
  }

  @override
  void dispose() {
    unawaited(_discovery.dispose());
    super.dispose();
  }

  List<ShareableProvider> _collectOptions() {
    try {
      return collectShareableProviders(context.read<ProvidersController>());
    } catch (_) {
      return const <ShareableProvider>[];
    }
  }

  List<ShareItemPayload> _selectedPayloads() => <ShareItemPayload>[
        for (final p in _options)
          if (_selectedIds.contains(p.id))
            ShareItemPayload(
              id: p.id,
              name: p.name,
              url: p.url,
              serverCount: p.serverCount,
            ),
      ];

  bool _ensureSelection(AppLocalizations l10n) {
    if (_selectedIds.isNotEmpty) return true;
    setState(() => _error = l10n.subSharePickAtLeastOne);
    return false;
  }

  Future<void> _sendToNearby(NearbyShareDevice device) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    if (!_ensureSelection(l10n)) return;
    final selected = Set<String>.from(_selectedIds);
    final nav = Navigator.of(context);
    final navContext = nav.context;
    nav.pop();
    if (!navContext.mounted) return;
    final sent = await showTvSendSubscriptionSheet(
      navContext,
      nearbyDevice: device,
      initialSelectedIds: selected,
    );
    if (sent && navContext.mounted) {
      AppNoticeHost.show(
        navContext,
        AppNoticeData(message: l10n.subTvSendSuccess),
      );
    }
  }

  Future<void> _scanReceiverQr() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    if (!_ensureSelection(l10n)) return;
    final raw = await showQrScannerScreen(context);
    if (raw == null || !mounted) return;
    final endpoint = TvShareEndpoint.tryParse(raw);
    if (endpoint == null || endpoint.mode != ShareQrMode.push) {
      setState(() => _error = l10n.subShareNotReceiverQr);
      return;
    }
    final selected = Set<String>.from(_selectedIds);
    final nav = Navigator.of(context);
    final navContext = nav.context;
    nav.pop();
    if (!navContext.mounted) return;
    final sent = await showTvSendSubscriptionSheet(
      navContext,
      endpoint: endpoint,
      initialSelectedIds: selected,
    );
    if (sent && navContext.mounted) {
      AppNoticeHost.show(
        navContext,
        AppNoticeData(message: l10n.subTvSendSuccess),
      );
    }
  }

  Future<void> _showPullQr() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    if (!_ensureSelection(l10n)) return;
    final items = _selectedPayloads();
    final nav = Navigator.of(context);
    final navContext = nav.context;
    nav.pop();
    if (!navContext.mounted) return;
    await showSharePullQrDialog(navContext, items: items);
  }

  Future<void> _exportBundle() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    if (!_ensureSelection(l10n)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final created = await showBundleExportSheet(
      context,
      items: _selectedPayloads(),
    );
    if (!mounted) return;
    if (created == null) {
      setState(() => _busy = false);
      return;
    }
    final status = await exportSubscriptionBundleFile(
      contents: created.contents,
    );
    if (!mounted) return;
    switch (status) {
      case SubscriptionBundleExportStatus.saved:
      case SubscriptionBundleExportStatus.unconfirmed:
        setState(() {
          _busy = false;
          _savedBundleCode = created.code;
        });
        AppNoticeHost.show(
          context,
          AppNoticeData(
            message: status == SubscriptionBundleExportStatus.saved
                ? l10n.subBundleSaved
                : l10n.subBundleSavedUnconfirmed,
            tone: AppNoticeTone.success,
          ),
        );
      case SubscriptionBundleExportStatus.cancelled:
        setState(() => _busy = false);
      case SubscriptionBundleExportStatus.failed:
        setState(() {
          _busy = false;
          _error = l10n.subBundleCreateFailed;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    final allSelected =
        _options.isNotEmpty && _selectedIds.length == _options.length;
    final isTv = sl.isRegistered<AndroidShellChannel>() &&
        (sl<AndroidShellChannel>().cachedIsTelevision ?? false);
    final canScan =
        PlatformCapabilities.current().prefersCameraQrScanner && !isTv;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child:
                        Text(l10n.subShareSheetTitle, style: AppTypography.h3),
                  ),
                ),
                if (_options.length > 1)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              if (allSelected) {
                                _selectedIds.clear();
                              } else {
                                _selectedIds
                                  ..clear()
                                  ..addAll(_options.map((p) => p.id));
                              }
                            }),
                    child: Text(
                      allSelected
                          ? l10n.subShareClearSelection
                          : l10n.subShareSelectAll,
                    ),
                  ),
              ],
            ),
            Text(
              l10n.subShareSheetHint,
              style: AppTypography.bodySmall
                  .copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_savedBundleCode != null) ...[
                      _BundleCodeReminderBanner(
                        code: _savedBundleCode!,
                        l10n: l10n,
                      ),
                      const SizedBox(height: 10),
                    ],
                    ValueListenableBuilder<List<NearbyShareDevice>>(
                      valueListenable: _discovery.devices,
                      builder: (context, devices, _) {
                        if (devices.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final device in devices.take(3))
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: FilledButton.tonalIcon(
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(48, 52),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                    ),
                                    onPressed: _busy
                                        ? null
                                        : () => _sendToNearby(device),
                                    icon: Icon(
                                      shareDeviceIcon(device.kind),
                                      color: brand,
                                    ),
                                    label: Text(
                                      l10n.subShareNearbyFound(
                                        device.name.isEmpty
                                            ? shareDeviceDefaultName(
                                                l10n,
                                                device.kind,
                                              )
                                            : device.name,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                    if (_options.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          l10n.subSharePickAtLeastOne,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      for (final provider in _options)
                        ShareProviderTile(
                          provider: provider,
                          selected: _selectedIds.contains(provider.id),
                          enabled: !_busy,
                          onChanged: (checked) => setState(() {
                            _error = null;
                            if (checked) {
                              _selectedIds.add(provider.id);
                            } else {
                              _selectedIds.remove(provider.id);
                            }
                          }),
                        ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: AppTypography.bodySmall
                    .copyWith(color: theme.colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            if (canScan) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 50),
                  shape: const StadiumBorder(),
                ),
                onPressed: _busy || _options.isEmpty ? null : _scanReceiverQr,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                label: Text(l10n.subShareScanReceiverButton),
              ),
              const SizedBox(height: 8),
            ],
            if (!canScan)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 50),
                  shape: const StadiumBorder(),
                ),
                onPressed: _busy || _options.isEmpty ? null : _showPullQr,
                icon: const Icon(Icons.qr_code_2_rounded, size: 19),
                label: Text(l10n.subShareShowQrButton),
              )
            else
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: const StadiumBorder(),
                ),
                onPressed: _busy || _options.isEmpty ? null : _showPullQr,
                icon: Icon(Icons.qr_code_2_rounded, size: 19, color: brand),
                label: Text(l10n.subShareShowQrButton),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: const StadiumBorder(),
              ),
              onPressed: _busy || _options.isEmpty ? null : _exportBundle,
              icon: Icon(Icons.lock_outline_rounded, size: 19, color: brand),
              label: Text(l10n.subBundleSaveButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _BundleCodeReminderBanner extends StatelessWidget {
  const _BundleCodeReminderBanner({required this.code, required this.l10n});

  final String code;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = AppColors.brandFor(theme.brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: brand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: brand.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.key_rounded, size: 18, color: brand),
          const SizedBox(width: 8),
          Expanded(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                l10n.subBundleCodeReminder(code),
                style: AppTypography.labelMedium.copyWith(
                  fontFamily: AppTypography.monoFamily,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.subTooltipCopy,
            onPressed: () async {
              await copySensitiveText(code);
              if (!context.mounted) return;
              AppNoticeHost.show(
                context,
                AppNoticeData(message: l10n.subBundleCodeCopied),
              );
            },
            icon: Icon(Icons.copy_rounded, size: 18, color: brand),
          ),
        ],
      ),
    );
  }
}
