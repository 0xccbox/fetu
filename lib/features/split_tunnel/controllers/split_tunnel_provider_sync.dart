part of 'split_tunnel_controller.dart';

/// Синхронизация состояния провайдеров: пакеты, профили и рекомендованные
/// настройки маршрутизации из подписки (вынесено для лимита 500 строк).
extension SplitTunnelProviderSync on SplitTunnelController {
  /// Синхронизирует пакеты провайдера и статусы `.srs` из активной подписки.
  void syncProviderState({
    required List<RoutingPack> providerPacks,
    String? providerName,
    Map<String, LocalRuleSetRef> ruleSetRefs =
        const <String, LocalRuleSetRef>{},
    Map<String, PackSyncStatus> statuses = const <String, PackSyncStatus>{},
    List<ProviderRoutingProfile>? providerProfiles,
    String? activeProviderId,
    String? connectedProviderId,
    RoutingMode? suggestedMode,
    String? suggestedRegion,
    bool? suggestedBypassLocal,
    bool? suggestedSplitDns,
  }) {
    _providerPacks = List.unmodifiable(providerPacks);
    _providerName = providerName;
    _syncedRuleSets = Map.unmodifiable(ruleSetRefs);
    _packStatuses = Map.unmodifiable(statuses);
    if (providerProfiles != null) {
      _providerProfiles = List.unmodifiable(providerProfiles);
    } else if (providerPacks.isNotEmpty) {
      _providerProfiles = List.unmodifiable([
        ProviderRoutingProfile(
          id: 'primary',
          name: providerName ?? '',
          packs: List.unmodifiable(providerPacks),
          statuses: Map.unmodifiable(statuses),
          isPrimary: true,
          isConnectedOwner: true,
          isActiveForRouting: true,
        ),
      ]);
    } else {
      _providerProfiles = const <ProviderRoutingProfile>[];
    }
    _activeProviderId = activeProviderId;
    _connectedProviderId = connectedProviderId;

    final suggestion = ProviderRoutingSuggestion(
      mode: suggestedMode,
      regionCode: suggestedRegion == null
          ? null
          : RegionalPackCatalog.detectRegion(suggestedRegion),
      bypassLocalNetwork: suggestedBypassLocal,
      splitDnsEnabled: suggestedSplitDns,
    );
    if (!_hasUserConfig) {
      // Настройки ещё не менял пользователь — рекомендация применяется сама.
      if (suggestedMode != null) _mode = suggestedMode;
      if (suggestedRegion != null) {
        final nextRegion = RegionalPackCatalog.detectRegion(suggestedRegion);
        if (nextRegion != _regionCode) {
          _regionCode = nextRegion;
          if (_lastHydratedRegion != null &&
              _lastHydratedRegion != _regionCode) {
            unawaited(hydrateCachedGeoRuleSets());
          }
        }
      }
      if (suggestedBypassLocal != null) {
        _bypassLocalNetwork = suggestedBypassLocal;
      }
      if (suggestedSplitDns != null) {
        _splitDnsEnabled = suggestedSplitDns;
      }
      _pendingSuggestion = null;
    } else if (!suggestion.isEmpty &&
        suggestion.signature != _dismissedSuggestionSignature &&
        suggestion.signature != _appliedSuggestionSignature &&
        !_matchesSuggestion(suggestion)) {
      // Пользователь уже настроил маршрут сам: не игнорируем рекомендацию
      // молча, а показываем подсказку с кнопкой «Применить» (B46).
      _pendingSuggestion = suggestion;
    }
    _notifySafe();
  }

  /// Совпадают ли текущие настройки с предложением провайдера.
  bool _matchesSuggestion(ProviderRoutingSuggestion s) =>
      (s.mode == null || s.mode == _mode) &&
      (s.regionCode == null || s.regionCode == _regionCode) &&
      (s.bypassLocalNetwork == null ||
          s.bypassLocalNetwork == _bypassLocalNetwork) &&
      (s.splitDnsEnabled == null || s.splitDnsEnabled == _splitDnsEnabled);

  /// Применяет ожидающее предложение провайдера и сохраняет настройки (B46).
  Future<void> applyPendingSuggestion() async {
    final s = _pendingSuggestion;
    if (s == null) return;
    _appliedSuggestionSignature = s.signature;
    _pendingSuggestion = null;
    _hasUserConfig = true;
    if (s.mode != null) _mode = s.mode!;
    if (s.regionCode != null) {
      final nextRegion = RegionalPackCatalog.detectRegion(s.regionCode!);
      if (nextRegion != _regionCode) {
        _regionCode = nextRegion;
        await hydrateCachedGeoRuleSets(notify: false);
      }
    }
    if (s.bypassLocalNetwork != null) {
      _bypassLocalNetwork = s.bypassLocalNetwork!;
    }
    if (s.splitDnsEnabled != null) _splitDnsEnabled = s.splitDnsEnabled!;
    _notifySafe();
    await _commit();
  }

  /// Пользователь отклонил предложение провайдера — не повторяем его снова.
  void dismissPendingSuggestion() {
    final s = _pendingSuggestion;
    if (s == null) return;
    _dismissedSuggestionSignature = s.signature;
    _pendingSuggestion = null;
    _notifySafe();
  }
}
