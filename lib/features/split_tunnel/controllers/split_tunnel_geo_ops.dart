part of 'split_tunnel_controller.dart';

/// Операции [SplitTunnelController] с режимами, геобазами `.srs`,
/// профилями провайдеров и пользовательскими `.srs`-ссылками.
extension SplitTunnelGeoOps on SplitTunnelController {
  /// Переключает режим маршрутизации (`global`/`smart`/`selective`).
  Future<void> setRoutingMode(RoutingMode next) async {
    if (_mode == next && _hasUserConfig) return;
    _routingModeRevision++;
    _mode = next;
    _hasUserConfig = true;
    await hydrateCachedGeoRuleSets(notify: false);
    await _commit();
  }

  /// Выбирает регион локального пакета и подтягивает кэш геобаз до перезагрузки.
  Future<void> setRegionCode(String code) async {
    final normalized = RegionalPackCatalog.detectRegion(code);
    if (_regionCode == normalized && _hasUserConfig) return;
    _geoSyncEpoch++;
    _regionCode = normalized;
    _hasUserConfig = true;
    await hydrateCachedGeoRuleSets(notify: false);
    await _commit();
  }

  /// Переключает обход локальной сети (роутер, принтеры, умный дом).
  Future<void> setBypassLocalNetwork(bool enabled) async {
    if (_bypassLocalNetwork == enabled) return;
    _bypassLocalNetwork = enabled;
    _hasUserConfig = true;
    await _commit();
  }

  /// Переключает умный Split-DNS.
  Future<void> setSplitDnsEnabled(bool enabled) async {
    if (_splitDnsEnabled == enabled) return;
    _splitDnsEnabled = enabled;
    _hasUserConfig = true;
    await _commit();
  }

  /// Включает или выключает пакет маршрутизации.
  Future<void> setPackEnabled(String packId, bool enabled) async {
    if (_customRuleSets.any((c) => c.id == packId)) {
      await toggleCustomRuleSet(packId, enabled);
      return;
    }
    _hasUserConfig = true;
    if (enabled) {
      _disabledPackIds = {..._disabledPackIds}..remove(packId);
      _enabledPackIds = {..._enabledPackIds, packId};
    } else {
      _enabledPackIds = {..._enabledPackIds}..remove(packId);
      _disabledPackIds = {..._disabledPackIds, packId};
    }
    await _commit();
    if (enabled && _hasPendingCatalogPack(packId)) {
      unawaited(retryPendingGeoRuleSets());
    }
  }

  bool _hasPendingCatalogPack(String packId) {
    for (final pack in activePacks) {
      if (pack.id != packId ||
          pack.source != RoutingPackSource.catalog ||
          !pack.hasRemoteRuleSet) {
        continue;
      }
      return pack.effectiveRuleSetSources.any((source) {
        final status = _catalogStatuses[source.id];
        return status == null || status == PackSyncStatus.pending;
      });
    }
    return false;
  }

  /// Есть ли среди активных геобаз каталога или включённых своих списков
  /// файлы, которые ещё не скачаны или скачались с ошибкой.
  ///
  /// Такие списки тихо докачиваются после подключения VPN (Bootstrap-through-Tunnel).
  bool get hasPendingCatalogRetries {
    for (final s in _activeCatalogSources()) {
      final status = _catalogStatuses[s.id];
      if (status == null ||
          status == PackSyncStatus.pending ||
          status == PackSyncStatus.failed ||
          status == PackSyncStatus.lkgFallback) {
        return true;
      }
    }
    return false;
  }

  /// `.srs`-источники только активных пакетов (без правил провайдера — их
  /// докачивает синхронизация подписки).
  List<RuleSetSourceSpec> _activeCatalogSources() => [
        for (final pack in activePacks)
          if (pack.source != RoutingPackSource.provider)
            ...pack.effectiveRuleSetSources,
      ];

  /// Размер скачанных `.srs`-файлов пакета каталога в КБ (если известен).
  int? geoBasePackSizeKb(RoutingPack pack) =>
      RuleSetCatalogHelper.packTotalSizeKb(pack, _catalogSizesKb);

  /// Скачаны ли локально `.srs`-файлы геобазы каталога [pack].
  bool isGeoPackDownloaded(RoutingPack pack) {
    final status = syncStatusFor(pack);
    return status == PackSyncStatus.ready ||
        status == PackSyncStatus.lkgFallback;
  }

  /// Восстанавливает локально кэшированные `.srs` каталога/своих списков без сети.
  Future<void> hydrateCachedGeoRuleSets({bool notify = true}) async {
    _lastHydratedRegion = _regionCode;
    final sync = _onSyncGeoRuleSets;
    if (sync == null) return;
    final sources = [
      ...RegionalPackCatalog.ruleSetSourcesForRegion(
        RuleSetCatalogHelper.effectiveCatalogRegion(_regionCode),
      ),
      for (final c in _customRuleSets)
        ...c.toRoutingPack().effectiveRuleSetSources,
    ];
    if (sources.isEmpty) return;
    final epoch = _geoSyncEpoch;
    final outcome = await sync(sources, cacheOnly: true);
    if (_disposed || epoch != _geoSyncEpoch) return;
    _applyGeoOutcome(outcome, isCacheOnly: true);
    if (notify) _notifySafe();
  }

  /// Скачивает/обновляет одну геобазу каталога по 1 тапу и включает её.
  Future<void> downloadGeoBasePack(String packId) async {
    final sync = _onSyncGeoRuleSets;
    if (sync == null || _syncingGeoPackId != null || _isSyncingGeoBases) return;
    final pack = RegionalPackCatalog.byId(packId);
    if (pack == null || pack.effectiveRuleSetSources.isEmpty) return;
    final epoch = _geoSyncEpoch;
    _syncingGeoPackId = packId;
    _notifySafe();
    try {
      final outcome = await sync(
        pack.effectiveRuleSetSources,
        cacheOnly: false,
      );
      if (_disposed || epoch != _geoSyncEpoch) return;
      _applyGeoOutcome(outcome, isCacheOnly: false);
    } finally {
      _syncingGeoPackId = null;
      _notifySafe();
    }
    if (_disposed || epoch != _geoSyncEpoch) return;
    if (isGeoPackDownloaded(pack)) {
      await setPackEnabled(packId, true);
    }
  }

  /// Удаляет кэшированные `.srs`-файлы геобазы каталога и выключает её.
  Future<void> removeGeoBasePack(String packId) async {
    final pack = RegionalPackCatalog.byId(packId);
    if (pack == null) return;
    _geoSyncEpoch++;
    final nextRefs = Map<String, LocalRuleSetRef>.from(_catalogRuleSets);
    final nextStatuses = Map<String, PackSyncStatus>.from(_catalogStatuses);
    final nextSizes = Map<String, int>.from(_catalogSizesKb);
    final invalidate = _onInvalidateGeoRuleSet;
    for (final s in pack.effectiveRuleSetSources) {
      nextRefs.remove(s.id);
      nextStatuses.remove(s.id);
      nextSizes.remove(s.id);
      if (invalidate != null) {
        await invalidate(s.id, s.primaryUrl);
      }
    }
    if (_disposed) return;
    _catalogRuleSets = Map.unmodifiable(nextRefs);
    _catalogStatuses = Map.unmodifiable(nextStatuses);
    _catalogSizesKb = Map.unmodifiable(nextSizes);
    await setPackEnabled(packId, false);
  }

  /// Скачивает/обновляет готовые геобазы выбранного региона и свои `.srs` по 1 тапу.
  Future<void> downloadGeoBases() async {
    final sync = _onSyncGeoRuleSets;
    if (sync == null || _isSyncingGeoBases || _syncingGeoPackId != null) return;
    final sources = RuleSetCatalogHelper.collectCatalogAndCustomSources(
      regionCode: _regionCode,
      mode: _mode,
      customRuleSets: _customRuleSets,
    );
    if (sources.isEmpty) return;
    final epoch = _geoSyncEpoch;
    _isSyncingGeoBases = true;
    _notifySafe();
    try {
      final outcome = await sync(sources, cacheOnly: false);
      if (_disposed || epoch != _geoSyncEpoch) return;
      _applyGeoOutcome(outcome, isCacheOnly: false);
    } finally {
      _isSyncingGeoBases = false;
      _notifySafe();
    }
    if (_disposed || epoch != _geoSyncEpoch) return;
    await _reloadTunnelOnly();
  }

  /// Докачивает нескачанные геобазы активных пакетов после подключения VPN
  /// (Bootstrap-through-Tunnel): первое подключение само приносит полные списки.
  Future<void> retryPendingGeoRuleSets() async {
    if (!hasPendingCatalogRetries || _isSyncingGeoBases) return;
    final sync = _onSyncGeoRuleSets;
    if (sync == null) return;
    final sources = _activeCatalogSources();
    if (sources.isEmpty) return;
    final epoch = _geoSyncEpoch;
    _isSyncingGeoBases = true;
    _notifySafe();
    try {
      final outcome = await sync(sources, cacheOnly: false);
      if (_disposed || epoch != _geoSyncEpoch) return;
      _applyGeoOutcome(outcome, isCacheOnly: false);
    } finally {
      _isSyncingGeoBases = false;
      _notifySafe();
    }
    if (_disposed || epoch != _geoSyncEpoch) return;
    await _reloadTunnelOnly();
  }

  /// Переключает источник правил провайдеров: `null` = авто, иначе id провайдера.
  Future<void> setSelectedProviderId(String? providerId) async {
    final normalized =
        (providerId == null || providerId.trim().isEmpty) ? null : providerId;
    if (_selectedProviderId == normalized) return;
    _selectedProviderId = normalized;
    _hasUserConfig = true;
    _onProviderSelectionChanged?.call();
    await _commit();
  }

  /// Сбрасывает выбор закреплённого провайдера, если он был удалён/истёк.
  Future<void> clearMissingSelectedProvider() async {
    if (_selectedProviderId == null) return;
    _selectedProviderId = null;
    await _commit();
  }

  /// Включает или выключает сразу весь пакет правил провайдера [profile].
  Future<void> setProviderProfileEnabled(
    ProviderRoutingProfile profile,
    bool enabled,
  ) async {
    if (profile.packs.isEmpty) return;
    _hasUserConfig = true;
    final nextEnabled = {..._enabledPackIds};
    final nextDisabled = {..._disabledPackIds};
    for (final pack in profile.packs) {
      if (enabled) {
        nextDisabled.remove(pack.id);
        nextEnabled.add(pack.id);
      } else {
        nextEnabled.remove(pack.id);
        nextDisabled.add(pack.id);
      }
    }
    _enabledPackIds = nextEnabled;
    _disabledPackIds = nextDisabled;
    await _commit();
  }

  /// Повторно скачивает `.srs`-файлы указанного провайдера и включает его.
  Future<void> refreshProviderRuleSets(String providerId) async {
    final refresh = _onRefreshProviderRuleSets;
    if (_refreshingProviderId != null) return;
    _refreshingProviderId = providerId;
    _notifySafe();
    try {
      for (final p in _providerProfiles) {
        if (p.id == providerId) {
          await setProviderProfileEnabled(p, true);
          break;
        }
      }
      if (refresh != null) await refresh(providerId);
    } finally {
      _refreshingProviderId = null;
      _notifySafe();
    }
  }

  /// Нужно ли докачать отсутствующие `.srs`-файлы провайдера [providerId].
  bool shouldSyncProviderRuleSets(String providerId) {
    for (final p in _providerProfiles) {
      if (p.id == providerId && p.hasRemoteRuleSets) {
        return isProviderProfileEnabled(p) &&
            syncStatusForProfile(p) == PackSyncStatus.pending;
      }
    }
    return false;
  }

  /// Удаляет локальные файлы правил указанного провайдера и выключает его.
  Future<void> removeProviderRuleSets(String providerId) async {
    for (final p in _providerProfiles) {
      if (p.id == providerId) {
        await setProviderProfileEnabled(p, false);
        break;
      }
    }
    await _onRemoveProviderRuleSets?.call(providerId);
  }

  /// Добавляет и сразу пробует скачать пользовательский `.srs` по HTTPS-ссылке.
  Future<CustomRuleSetValidationError?> addCustomRuleSet({
    required String url,
    required RuleAction action,
    String? name,
    bool isIpOnly = false,
  }) async {
    final draft = RuleSetCatalogHelper.createCustomDraft(
      rawUrl: url,
      action: action,
      rawName: name,
      isIpOnly: isIpOnly,
      existing: _customRuleSets,
      maxCount: SplitTunnelConstants.maxCustomRuleSets,
      timestampMicros: DateTime.now().microsecondsSinceEpoch,
    );
    final entry = draft.entry;
    if (entry == null) return draft.error;

    _customRuleSets = List.unmodifiable([entry, ..._customRuleSets]);
    _hasUserConfig = true;
    await _commit();
    await _syncSingleCustomRuleSet(entry);
    return null;
  }

  /// Включает или выключает пользовательский `.srs`-список.
  Future<void> toggleCustomRuleSet(String id, bool enabled) async {
    _customRuleSets = List.unmodifiable([
      for (final item in _customRuleSets)
        if (item.id == id) item.copyWith(enabled: enabled) else item,
    ]);
    _hasUserConfig = true;
    await _commit();
  }

  /// Удаляет пользовательский `.srs`-список и очищает его дисковый кэш.
  Future<void> removeCustomRuleSet(String id) async {
    final removed = _customRuleSets.where((item) => item.id == id).toList();
    if (removed.isEmpty) return;
    _geoSyncEpoch++;
    _customRuleSets = List.unmodifiable(
      _customRuleSets.where((item) => item.id != id),
    );
    final nextRefs = Map<String, LocalRuleSetRef>.from(_catalogRuleSets);
    final nextStatuses = Map<String, PackSyncStatus>.from(_catalogStatuses);
    final nextSizes = Map<String, int>.from(_catalogSizesKb);
    for (final item in removed) {
      nextRefs.remove(item.sourceId);
      nextStatuses.remove(item.sourceId);
      nextSizes.remove(item.sourceId);
      final invalidate = _onInvalidateGeoRuleSet;
      if (invalidate != null) {
        await invalidate(item.sourceId, item.url);
      }
    }
    if (_disposed) return;
    _catalogRuleSets = Map.unmodifiable(nextRefs);
    _catalogStatuses = Map.unmodifiable(nextStatuses);
    _catalogSizesKb = Map.unmodifiable(nextSizes);
    await _commit();
  }

  /// Принудительно обновляет конкретный пользовательский `.srs`-список.
  Future<void> refreshCustomRuleSet(String id) async {
    if (_refreshingCustomRuleSetId != null) return;
    for (final item in _customRuleSets) {
      if (item.id == id) {
        _refreshingCustomRuleSetId = id;
        _notifySafe();
        try {
          await _syncSingleCustomRuleSet(item);
        } finally {
          _refreshingCustomRuleSetId = null;
          _notifySafe();
        }
        return;
      }
    }
  }

  Future<void> _syncSingleCustomRuleSet(CustomRuleSet entry) async {
    final sync = _onSyncGeoRuleSets;
    if (sync == null) return;
    final epoch = _geoSyncEpoch;
    final outcome = await sync(
      entry.toRoutingPack().effectiveRuleSetSources,
      cacheOnly: false,
    );
    if (_disposed ||
        epoch != _geoSyncEpoch ||
        !_customRuleSets.any((c) => c.id == entry.id)) {
      return;
    }
    _applyGeoOutcome(outcome, isCacheOnly: false);
    _notifySafe();
    await _reloadTunnelOnly();
  }

  void _applyGeoOutcome(
    RuleSetBatchSyncResult outcome, {
    required bool isCacheOnly,
  }) {
    final validIds = <String>{
      for (final s in RegionalPackCatalog.ruleSetSourcesForRegion(
        RuleSetCatalogHelper.effectiveCatalogRegion(_regionCode),
      ))
        s.id,
      for (final c in _customRuleSets) c.sourceId,
    };

    final nextRefs = Map<String, LocalRuleSetRef>.from(_catalogRuleSets);
    final nextStatuses = Map<String, PackSyncStatus>.from(_catalogStatuses);
    final nextSizes = Map<String, int>.from(_catalogSizesKb);

    for (final entry in outcome.ruleSetRefs.entries) {
      if (validIds.contains(entry.key)) nextRefs[entry.key] = entry.value;
    }
    for (final entry in outcome.statuses.entries) {
      if (!validIds.contains(entry.key)) continue;
      if (isCacheOnly &&
          entry.value == PackSyncStatus.pending &&
          nextStatuses[entry.key] == PackSyncStatus.failed) {
        continue;
      }
      nextStatuses[entry.key] = entry.value;
    }
    for (final entry in outcome.sizesKb.entries) {
      if (validIds.contains(entry.key)) nextSizes[entry.key] = entry.value;
    }

    _catalogRuleSets = Map.unmodifiable(nextRefs);
    _catalogStatuses = Map.unmodifiable(nextStatuses);
    _catalogSizesKb = Map.unmodifiable(nextSizes);
  }
}
