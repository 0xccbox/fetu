part of 'split_tunnel_controller.dart';

/// Сборка снимка маршрутизации и последовательная фиксация изменений
/// (сохранение, Zero-Drop reload, ошибки) для [SplitTunnelController].
extension SplitTunnelCommitOps on SplitTunnelController {
  /// Собирает 3-слойный [RoutingSnapshot] для `SingBoxConfigGenerator`.
  RoutingSnapshot buildRoutingSnapshot({
    List<LocalRuleSetRef> fallbackRuleSets = const <LocalRuleSetRef>[],
    List<String> bypassDomains = const <String>[],
    List<String> captiveBypassDomains = const <String>[],
    DnsEndpoint? primaryDns,
    DnsEndpoint? fallbackDns,
    bool ipv6Enabled = false,
    bool blockStun = true,
  }) =>
      RoutingSnapshotBuilder.build(
        mode: _mode,
        bypassLocalNetwork: _bypassLocalNetwork,
        splitDnsEnabled: _splitDnsEnabled,
        rules: _rules,
        activePacks: activePacks,
        syncedRuleSets: {..._catalogRuleSets, ..._syncedRuleSets},
        disabledPackIds: _disabledPackIds,
        knownPackIds: {for (final pack in availablePacks) pack.id},
        fallbackRuleSets: fallbackRuleSets,
        bypassDomains: bypassDomains,
        captiveBypassDomains: captiveBypassDomains,
        primaryDns: primaryDns,
        fallbackDns: fallbackDns,
        ipv6Enabled: ipv6Enabled,
        blockStun: blockStun,
        excludePackages: RussianAppsBypass.resolve(
          enabled: bypassRussianApps,
          mode: _mode,
          isAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
          rules: _rules,
        ),
      );

  Future<bool> _applyEdit(RuleEdit edit) async {
    final error = edit.error;
    if (error != null) {
      _setError(error);
      return false;
    }
    final next = edit.rules;
    if (next == null) {
      _errorMessage = null;
      _errorCode = null;
      _notifySafe();
      return true;
    }
    _rules = next;
    await _commit();
    return true;
  }

  Future<void> _commit() {
    if (_disposed) return Future<void>.value();
    _errorMessage = null;
    _errorCode = null;
    _notifySafe();

    final snapshotRules = List<SplitRule>.unmodifiable(_rules);
    final snapshotConfig = StoredRoutingConfig(
      mode: _mode,
      regionCode: _regionCode,
      bypassLocalNetwork: _bypassLocalNetwork,
      splitDnsEnabled: _splitDnsEnabled,
      hasUserConfig: _hasUserConfig,
      enabledPackIds: Set<String>.unmodifiable(_enabledPackIds),
      disabledPackIds: Set<String>.unmodifiable(_disabledPackIds),
      selectedProviderId: _selectedProviderId,
      customRuleSets: List<CustomRuleSet>.unmodifiable(_customRuleSets),
    );
    final next = _commitQueue.then(
      (_) => _flushCommit(snapshotRules, snapshotConfig),
    );
    _commitQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _flushCommit(
    List<SplitRule> rules,
    StoredRoutingConfig config,
  ) async {
    final store = _store;
    if (store != null) {
      try {
        await store.save(rules: rules, config: config);
      } catch (e) {
        _setError(SplitTunnelError.saveFailed, 'Не удалось сохранить: $e');
      }
    }
    await _reloadTunnelOnly();
  }

  Future<void> _reloadTunnelOnly() async {
    final callback = _onRulesChanged;
    if (callback == null) return;
    Object? failure;
    try {
      await callback();
    } catch (e) {
      failure = e;
    }
    if (failure == null) return;
    if (failure is ConfigGenerationException &&
        failure.failure == ConfigGenerationFailure.unsupportedRouting) {
      const code = SplitTunnelError.rulesUnsupportedByCore;
      _setError(
        code,
        '${SplitRuleValidator.defaultDebugMessage(code)}: ${failure.message}',
      );
      return;
    }
    _setError(
      SplitTunnelError.reloadFailed,
      'Правила сохранены, но reload не удался: $failure',
    );
  }

  void _setError(SplitTunnelError code, [String? debugMessage]) {
    _errorCode = code;
    _errorMessage =
        debugMessage ?? SplitRuleValidator.defaultDebugMessage(code);
    _notifySafe();
  }

  /// Снимает подсказку, которая больше не нужна: правила заработали.
  void clearNotice() {
    if (_errorCode?.isNotice != true) return;
    _errorMessage = null;
    _errorCode = null;
    _notifySafe();
  }
}
