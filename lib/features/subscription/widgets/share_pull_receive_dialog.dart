/// Диалог получения пакета подписок с раздающего устройства (`m=pull` или nearby `tx`).
library;

import 'dart:async';

import 'package:fetu/core/constants/subscription_constants.dart';
import 'package:fetu/core/di/sl.dart';
import 'package:fetu/core/platform/android_shell_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/design_system/design_system.dart';
import 'package:fetu/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/providers_controller.dart';
import '../controllers/share_batch_importer.dart';
import '../models/share_models.dart';
import '../services/lan_share_diagnostics.dart';
import '../services/lan_share_session.dart';
import '../services/tv_share_protocol.dart';
import 'share_device_icon.dart';
import 'subscription_actions.dart';
import 'tv_send_options_section.dart';

/// Открывает диалог приёма от раздающего устройства (по QR `m=pull` или из «Рядом»).
Future<bool> showSharePullReceiveDialog(
  BuildContext context, {
  TvShareEndpoint? endpoint,
  NearbyShareDevice? nearbyDevice,
}) async {
  assert(endpoint != null || nearbyDevice != null);
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _SharePullReceiveDialog(
      endpoint: endpoint,
      nearbyDevice: nearbyDevice,
    ),
  );
  return ok ?? false;
}

enum _PullRxStage {
  confirmPublic,
  connecting,
  verifySas,
  receiving,
  done,
  error,
}

class _SharePullReceiveDialog extends StatefulWidget {
  const _SharePullReceiveDialog({this.endpoint, this.nearbyDevice});

  final TvShareEndpoint? endpoint;
  final NearbyShareDevice? nearbyDevice;

  @override
  State<_SharePullReceiveDialog> createState() =>
      _SharePullReceiveDialogState();
}

class _SharePullReceiveDialogState extends State<_SharePullReceiveDialog> {
  EncryptedShareSession? _session;
  StreamSubscription<ShareSessionMessage>? _sub;
  Future<bool>? _remoteSasFuture;
  _PullRxStage _stage = _PullRxStage.connecting;
  String? _sasCode;
  String _myName = '';
  ShareDeviceKind _myKind = ShareDeviceKind.phone;
  bool _waitingRemoteSas = false;
  bool _receivingBatch = false;
  bool _started = false;
  String? _error;
  final List<ShareItemProgress> _items = <ShareItemProgress>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final l10n = AppLocalizations.of(context)!;
    final isTv = sl.isRegistered<AndroidShellChannel>() &&
        (sl<AndroidShellChannel>().cachedIsTelevision ?? false);
    _myKind = DeviceRoleInfo.resolveKind(
      capabilities: PlatformCapabilities.current(),
      isTelevision: isTv,
      shortestSide: MediaQuery.sizeOf(context).shortestSide,
    );
    _myName = shareDeviceDefaultName(l10n, _myKind);
    if (widget.endpoint != null && !widget.endpoint!.isPrivateNetwork) {
      _stage = _PullRxStage.confirmPublic;
      return;
    }
    unawaited(_connect());
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    unawaited(_session?.close());
    super.dispose();
  }

  Future<void> _connect() async {
    final l10n = AppLocalizations.of(context)!;
    if (mounted && _stage != _PullRxStage.connecting) {
      setState(() {
        _stage = _PullRxStage.connecting;
        _error = null;
      });
    }
    EncryptedShareSession? opened;
    try {
      if (widget.endpoint != null) {
        opened = await EncryptedShareSession.connectWithQr(
          widget.endpoint!,
          clientHello: SharePeerHello(
            name: _myName,
            kind: _myKind,
            role: ShareDeviceRole.receive,
          ),
        );
        if (!mounted) {
          await opened.close();
          return;
        }
        await _activate(opened, sendHello: false);
      } else {
        final res = await EncryptedShareSession.connectWithSas(
          device: widget.nearbyDevice!,
          localName: _myName,
          localKind: _myKind,
        );
        opened = res.session;
        if (!mounted) {
          await opened.close();
          return;
        }
        _session = opened;
        _remoteSasFuture = res.remoteConfirmed;
        setState(() {
          _sasCode = res.sasCode;
          _waitingRemoteSas = false;
          _stage = _PullRxStage.verifySas;
        });
        unawaited(
          res.remoteConfirmed.then((ok) {
            if (!mounted || !identical(_session, opened)) return;
            if (!ok) {
              final closedEarly = opened!.isClosed;
              setState(() {
                _stage = _PullRxStage.error;
                _error = closedEarly
                    ? l10n.subShareSasTimeout
                    : l10n.subShareSasDeclined;
              });
            }
          }),
        );
      }
    } catch (_) {
      await opened?.close();
      final diagnosis = await LanShareDiagnostics.diagnose();
      if (!mounted) return;
      setState(() {
        _stage = _PullRxStage.error;
        _error = shareNetworkDiagnosisMessage(l10n, diagnosis);
      });
    }
  }

  Future<void> _approveSas() async {
    final l10n = AppLocalizations.of(context)!;
    final session = _session;
    final remoteConfirmed = _remoteSasFuture;
    if (session == null || remoteConfirmed == null || _waitingRemoteSas) return;
    setState(() => _waitingRemoteSas = true);
    try {
      await session.sendSasDecision(accepted: true);
      final ok = await remoteConfirmed;
      if (!mounted || !identical(_session, session)) return;
      if (!ok) {
        setState(() {
          _stage = _PullRxStage.error;
          _error = session.isClosed
              ? l10n.subShareSasTimeout
              : l10n.subShareSasDeclined;
        });
        return;
      }
      await _activate(session);
    } catch (_) {
      if (!mounted || !identical(_session, session)) return;
      await session.close();
      setState(() {
        _stage = _PullRxStage.error;
        _error = l10n.subShareSasTimeout;
      });
    }
  }

  Future<void> _cancelSas() async {
    final session = _session;
    if (session != null) {
      try {
        await session.sendSasDecision(accepted: false);
      } catch (_) {}
      await session.close();
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _activate(
    EncryptedShareSession session, {
    bool sendHello = true,
  }) async {
    _session = session;
    _remoteSasFuture = null;
    setState(() => _stage = _PullRxStage.receiving);
    await _sub?.cancel();
    _sub = session.messages.listen(
      (message) {
        if (message is ShareBatchMessage && !_receivingBatch) {
          unawaited(_handleBatch(session, message.items));
        }
      },
      onDone: () {
        // Не переключаем на «Готово», пока пакет ещё скачивается.
        if (mounted && _stage == _PullRxStage.receiving && !_receivingBatch) {
          setState(() {
            _stage = _items.isEmpty ? _PullRxStage.error : _PullRxStage.done;
            if (_items.isEmpty) {
              _error = AppLocalizations.of(context)!.subShareInterrupted;
            }
          });
        }
      },
    );
    if (!sendHello) return;
    ProvidersController? providers;
    if (mounted) {
      try {
        providers = context.read<ProvidersController>();
      } catch (_) {}
    }
    final used = providers == null
        ? 0
        : (providers.primaryOccupied ? 1 : 0) + providers.extras.length;
    try {
      await session.send(
        ShareHelloMessage(
          SharePeerHello(
            name: _myName,
            kind: _myKind,
            role: ShareDeviceRole.receive,
            usedSlots: used,
            maxSlots: SubscriptionConstants.maxExtraProviders + 1,
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> _safeSendProgress(
    EncryptedShareSession session,
    List<ShareItemProgress> batch,
  ) async {
    if (session.isClosed) return;
    try {
      await session.send(ShareProgressMessage(batch));
    } catch (_) {}
  }

  Future<void> _handleBatch(
    EncryptedShareSession session,
    List<ShareItemPayload> batch,
  ) async {
    if (!mounted || _receivingBatch) return;
    final uniqueBatch = deduplicateIncomingBatch(batch);
    if (uniqueBatch.isEmpty) return;
    _receivingBatch = true;
    try {
      final ProvidersController providers;
      try {
        providers = context.read<ProvidersController>();
      } catch (_) {
        if (mounted) {
          setState(() {
            _stage = _PullRxStage.error;
            _error = AppLocalizations.of(context)!.subFileInvalid;
          });
        }
        return;
      }
      final l10n = AppLocalizations.of(context)!;
      final sourceLabel = widget.nearbyDevice?.name.isNotEmpty == true
          ? widget.nearbyDevice!.name
          : (widget.endpoint?.deviceName.isNotEmpty == true
              ? widget.endpoint!.deviceName
              : shareDeviceDefaultName(
                  l10n,
                  widget.nearbyDevice?.kind ??
                      widget.endpoint?.deviceKind ??
                      ShareDeviceKind.desktop,
                ));
      await runIncomingSubscriptionBatch(
        items: uniqueBatch,
        providers: providers,
        confirmBatch: (items) => confirmIncomingSubscriptionBatch(
          context,
          sourceLabel: sourceLabel,
          items: items,
        ),
        isCancelled: () => !mounted,
        onProgress: (updates) async {
          if (mounted) {
            setState(() {
              for (final entry in updates) {
                final idx = _items.indexWhere((e) => e.id == entry.id);
                if (idx >= 0) {
                  _items[idx] = entry;
                } else {
                  _items.add(entry);
                }
              }
            });
          }
          await _safeSendProgress(session, updates);
        },
      );
    } catch (_) {
      // Обрыв сети или сбой записи не должен оставлять вечный индикатор.
    } finally {
      _receivingBatch = false;
      if (mounted && _stage == _PullRxStage.receiving) {
        setState(() => _stage = _PullRxStage.done);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final narrow = AppBreakpoints.isCompact(MediaQuery.sizeOf(context).width);
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: narrow ? 16 : 36,
        vertical: 20,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 380,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: switch (_stage) {
            _PullRxStage.confirmPublic => TvSendPublicHostGate(
                title: l10n.subTvReceiveTitle,
                hostsDisplay: widget.endpoint!.allHostsDisplay,
                onCancel: () => Navigator.of(context).pop(false),
                onConfirm: () => unawaited(_connect()),
              ),
            _PullRxStage.connecting => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
            _PullRxStage.verifySas => ShareSasCodeView(
                code: _sasCode ?? '',
                title: l10n.subShareSasTitle,
                hint: l10n.subShareSasHintSender,
                confirmLabel: l10n.subShareSasConfirm,
                cancelLabel: l10n.actionCancel,
                waitingRemote: _waitingRemoteSas,
                onConfirm: () => unawaited(_approveSas()),
                onCancel: () => unawaited(_cancelSas()),
              ),
            _PullRxStage.error => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child:
                        Text(l10n.subTvReceiveTitle, style: AppTypography.h3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _error ?? l10n.subTvSendUnreachable,
                    textAlign: TextAlign.center,
                    style: AppTypography.bodySmall
                        .copyWith(color: AppColors.errorFor(theme.brightness)),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton(
                        autofocus: true,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(112, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => unawaited(_connect()),
                        child: Text(l10n.subShareRetry),
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(112, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(l10n.actionClose),
                      ),
                    ],
                  ),
                ],
              ),
            _PullRxStage.receiving || _PullRxStage.done => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      _stage == _PullRxStage.done
                          ? l10n.subShareDoneTitle
                          : l10n.subShareReceivingTitle,
                      textAlign: TextAlign.center,
                      style: AppTypography.h3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    for (final item in _items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name.isEmpty
                                    ? l10n.subDefaultTitle
                                    : item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMedium,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ShareStatusChip(
                              status: item.status,
                              errorCode: item.errorCode,
                            ),
                          ],
                        ),
                      ),
                  const SizedBox(height: 14),
                  FilledButton(
                    autofocus: true,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: _stage == _PullRxStage.done
                        ? () => Navigator.of(context).pop(
                              _items.any(
                                (e) =>
                                    e.status == ShareItemStatus.added ||
                                    e.status == ShareItemStatus.updated,
                              ),
                            )
                        : null,
                    child: Text(l10n.actionDone),
                  ),
                ],
              ),
          },
        ),
      ),
    );
  }
}
