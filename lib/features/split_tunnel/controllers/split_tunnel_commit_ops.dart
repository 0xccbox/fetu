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
      _rememberInlineBudget(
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
            isAndroid:
                !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
            rules: _rules,
          ),
        ),
      );

  /// Запоминает, сколько JSON-записей не влезло в лимит при сборке снимка
  /// (аудит A15), и уведомляет UI в микрозадаче — сборка бывает синхронной
  /// внутри сборки конфига.
  RoutingSnapshot _rememberInlineBudget(RoutingSnapshot snapshot) {
    final dropped = snapshot.droppedInlineRules;
    if (dropped != _droppedInlineRules) {
      _droppedInlineRules = dropped;
      Future<void>.microtask(() {
        if (!_disposed) _notifySafe();
      });
    }
    return snapshot;
  }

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
    return _commit();
  }

  Future<bool> _commit() {
    if (_disposed) return Future<bool>.value(false);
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
    _commitQueue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<bool> _flushCommit(
    List<SplitRule> rules,
    StoredRoutingConfig config,
  ) async {
    final store = _store;
    if (store != null) {
      try {
        await store.save(rules: rules, config: config);
      } catch (e) {
        // Состояние в памяти не должно расходиться с диском (B79): если
        // пользователь не успел сделать следующий шаг, возвращаем прежнее.
        if (!_disposed && _sameRules(_rules, rules)) {
          _restoreSavedState();
        }
        _setError(SplitTunnelError.saveFailed, 'Не удалось сохранить: $e');
        return false;
      }
    }
    _savedRules = List<SplitRule>.unmodifiable(rules);
    _savedConfig = config;
    // После успешной записи в хранилище уже нет пропущенных/исправленных
    // при загрузке правил (B47).
    _skippedRulesOnLoad = 0;
    await _reloadTunnelOnly();
    return true;
  }

  static bool _sameRules(List<SplitRule> a, List<SplitRule> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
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

  /// Запоминает текущее состояние как последнее сохранённое.
  void _rememberSavedState() {
    _savedRules = List<SplitRule>.unmodifiable(_rules);
    _savedConfig = StoredRoutingConfig(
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
  }

  /// Возвращает состояние последнего успешного сохранения (B79).
  void _restoreSavedState() {
    final cfg = _savedConfig;
    if (cfg == null) return;
    _rules = List<SplitRule>.from(_savedRules);
    _mode = cfg.mode;
    _regionCode = cfg.regionCode;
    _bypassLocalNetwork = cfg.bypassLocalNetwork;
    _splitDnsEnabled = cfg.splitDnsEnabled;
    _hasUserConfig = cfg.hasUserConfig;
    _enabledPackIds = Set<String>.from(cfg.enabledPackIds);
    _disabledPackIds = Set<String>.from(cfg.disabledPackIds);
    _selectedProviderId = cfg.selectedProviderId;
    _customRuleSets = List<CustomRuleSet>.from(cfg.customRuleSets);
  }
}
