import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get statusDisconnected => 'Disconnected';

  @override
  String get statusConnecting => 'Connecting';

  @override
  String get statusConnected => 'Connected';

  @override
  String get statusDisconnecting => 'Disconnecting';

  @override
  String get statusError => 'Error';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionSave => 'Save';

  @override
  String get actionApply => 'Apply';

  @override
  String get actionRefresh => 'Refresh';

  @override
  String get notificationStatusConnected => 'VPN is on';

  @override
  String get notificationStatusConnecting => 'Connecting…';

  @override
  String get notificationStop => 'Stop';

  @override
  String get notificationSpeedUnit => 'Mbps';

  @override
  String get notificationByteUnits => 'B,KB,MB,GB';

  @override
  String get settingsQuickTileManualHint =>
      'Open quick settings, tap Edit and drag the Fetu tile in';

  @override
  String get settingsQuickTileAdd => 'Add';

  @override
  String get notificationQualityDegraded => 'Unstable';

  @override
  String get settingsNotificationsSubtitle =>
      'Shade card with speed and a Stop button';

  @override
  String get settingsQuickTileSubtitle =>
      'Turn VPN on with one tap from quick settings';

  @override
  String get settingsNotificationsOn => 'On';

  @override
  String get settingsQuickTileAdded => 'Tile added';

  @override
  String get settingsQuickTileDone => 'Added';

  @override
  String get settingsQuickTileAlreadyAdded =>
      'Tile is already in quick settings';

  @override
  String get settingsNotificationsEnable => 'Turn on';

  @override
  String get settingsQuickTileTitle => 'Quick settings tile';

  @override
  String get settingsNotificationsTitle => 'Notifications';

  @override
  String get settingsSectionNotificationsAndQuickAccess =>
      'Notifications & Quick Access';

  @override
  String get settingsSectionBackground => 'Background work';

  @override
  String get settingsBatteryProtectionTitle => 'Battery saver';

  @override
  String get settingsBatteryProtectionOnSubtitle =>
      'Unrestricted background work';

  @override
  String get settingsBatteryProtectionOffSubtitle =>
      'Prevent system from closing VPN';

  @override
  String get settingsBatteryProtectionOn => 'Protected';

  @override
  String get settingsBatteryProtectionEnable => 'Turn on';

  @override
  String get settingsBatteryProtectionActiveInfo => 'Battery protection';

  @override
  String get settingsBatteryProtectionActiveValue => 'Active';

  @override
  String get settingsBatteryProtectionOpenSystem => 'Battery settings';

  @override
  String get settingsAutostartTitle => 'Autostart';

  @override
  String get settingsAutostartSubtitle =>
      'Background startup in device settings';

  @override
  String get settingsAutostartConfigure => 'Configure';

  @override
  String get notificationPingUnit => 'ms';

  @override
  String get notificationQualityBad => 'No connection';

  @override
  String get homeTooltipSubscription => 'Subscription';

  @override
  String get homeTooltipAnnouncement => 'Announcement';

  @override
  String get homeTooltipSplitTunnel => 'Split tunneling';

  @override
  String get homeTooltipSettings => 'Settings';

  @override
  String get homeTooltipToggleTheme => 'Toggle theme';

  @override
  String get homeAppName => 'Fetu';

  @override
  String get homeMenu => 'Menu';

  @override
  String get homeStartTitle => 'Set up connection';

  @override
  String get homeStartHint =>
      'Add a link from your provider to get your server list.';

  @override
  String get homeNoServerSelected => 'No server selected';

  @override
  String get homeUnknownLocation => 'Location not provided';

  @override
  String get homeLoadingSubscription => 'Loading subscription…';

  @override
  String get homeUpdatingSubscription => 'Updating subscription…';

  @override
  String get homeSubscriptionUpdated => 'Subscription updated';

  @override
  String get homeServersAfterImport =>
      'Servers will appear after you add a subscription.';

  @override
  String get homeEmptyTitle => 'Add your first subscription';

  @override
  String get homeStatusEmptyHint => 'Add a subscription to get started';

  @override
  String get homeStatusSetup => 'Ready to set up';

  @override
  String get homeRenewHint =>
      'Renew your subscription with your provider or add a new one.';

  @override
  String get homeRestoreFailed => 'Could not read the saved subscription';

  @override
  String get homeRestoreHint =>
      'Secure storage is unavailable. Try loading it again.';

  @override
  String get homeRetry => 'Retry';

  @override
  String get homeUseForSession => 'Add for this session';

  @override
  String get homeSessionOnly =>
      'This subscription won\'t be saved after restart.';

  @override
  String get homeDisconnectToChooseServer =>
      'Disconnect to choose another server.';

  @override
  String get protocolSelectorLabel => 'Connection channel';

  @override
  String get protocolAuto => 'Auto';

  @override
  String get protocolAutoHint => 'Fast channel first, fallback on failure';

  @override
  String get protocolUdpHint => 'Fast channel: lower latency';

  @override
  String get protocolTcpHint => 'Reliable channel: better against blocking';

  @override
  String get protocolMenuCurrent => 'Active now';

  @override
  String get homeProviderTelegram => 'Telegram';

  @override
  String get homeProviderBot => 'Bot';

  @override
  String get homeProviderWebsite => 'Website';

  @override
  String get homeProviderSupport => 'Support';

  @override
  String get homeProviderLink => 'Link';

  @override
  String get homeMoreLinks => 'More links';

  @override
  String get homeLinkFailed => 'Could not open the link';

  @override
  String get homeDownload => 'Download';

  @override
  String get serverCountryGermany => 'Germany';

  @override
  String get serverCountryNetherlands => 'Netherlands';

  @override
  String get serverCountryJapan => 'Japan';

  @override
  String get serverCountryUS => 'United States';

  @override
  String get serverCountryRussia => 'Russia';

  @override
  String get serverCountryFrance => 'France';

  @override
  String get serverCountryFinland => 'Finland';

  @override
  String get serverCountryUK => 'United Kingdom';

  @override
  String get serverCountryKazakhstan => 'Kazakhstan';

  @override
  String get serverCountrySingapore => 'Singapore';

  @override
  String homeProtectionMode(String mode) {
    return 'Protection mode: $mode';
  }

  @override
  String get modeSelectionTitle => 'Choose a mode';

  @override
  String get modeSelectionSubtitle => 'How do you prefer to use the app?';

  @override
  String get modeSimpleTitle => 'Simple mode';

  @override
  String get modeSimpleDescription =>
      'Smart access, maximum stealth and dual route protection are enabled automatically. Network terms are translated into plain language.';

  @override
  String get modeAdvancedTitle => 'Advanced mode';

  @override
  String get modeAdvancedDescription =>
      'Full telemetry: protocols, Real-Delay 204, .srs rule-set statuses and provider developer_meta.';

  @override
  String get modeSelectionHint =>
      'You can change the mode in Settings at any time.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionInterface => 'Interface';

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsSectionInterfaceAndTheme => 'Appearance & Interface';

  @override
  String get settingsThemeLabel => 'Theme';

  @override
  String get settingsLanguageLabel => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageRussian => 'Russian';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsModeLabel => 'Mode';

  @override
  String get settingsAboutDetails =>
      'sing-box network core supporting Hysteria 2, VLESS, and AmneziaWG';

  @override
  String get themeModeLight => 'Light';

  @override
  String get themeModeDark => 'Dark';

  @override
  String get themeModeSystem => 'System';

  @override
  String get settingsSectionNetwork => 'Network & Rules';

  @override
  String get settingsSplitSubtitle =>
      'What goes through VPN and what stays direct';

  @override
  String get settingsSectionAdvanced => 'For pros';

  @override
  String get settingsDiagnosticsTitle => 'Diagnostics';

  @override
  String get settingsDiagnosticsSubtitle => 'Connection check, status & report';

  @override
  String get settingsActionOpen => 'Open';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get uxTermSmartAccess => 'Smart access';

  @override
  String get uxTermMaxStealth => 'Maximum stealth';

  @override
  String get uxTermClassicProtection => 'Classic protection';

  @override
  String get uxTermCascade => 'Dual route protection';

  @override
  String get uiModeSimpleLabel => 'simple';

  @override
  String get uiModeAdvancedLabel => 'advanced';

  @override
  String get failoverTitle => 'Protocol switch';

  @override
  String get failoverReasonTimeoutSimple =>
      'The channel stopped responding — switched to a backup';

  @override
  String failoverReasonTimeoutAdvanced(String protocol) {
    return '$protocol connection timeout';
  }

  @override
  String get failoverReasonPacketLossSimple =>
      'The connection became unstable — switched to a backup channel';

  @override
  String failoverReasonPacketLossAdvanced(String protocol) {
    return 'Packet loss on $protocol';
  }

  @override
  String get failoverReasonBlockedSimple =>
      'The channel was blocked — switched to stealth';

  @override
  String failoverReasonBlockedAdvanced(String protocol) {
    return '$protocol is blocked';
  }

  @override
  String get failoverReasonHandshakeSimple =>
      'The channel could not be established — trying another';

  @override
  String failoverReasonHandshakeAdvanced(String protocol) {
    return '$protocol handshake failed';
  }

  @override
  String get failoverReasonManual => 'Manual switch';

  @override
  String get failoverReasonNetworkChangeSimple =>
      'Network changed — adapted connection to carrier';

  @override
  String failoverReasonNetworkChangeAdvanced(String protocol) {
    return 'Network change: switched to $protocol';
  }

  @override
  String failoverSwitchedTo(String protocol) {
    return 'Switching to $protocol…';
  }

  @override
  String get connectionErrorNodeMissing => 'No server selected for connection';

  @override
  String get connectionErrorConnectFailed => 'Could not connect';

  @override
  String get connectionErrorSwitchFailed =>
      'Could not switch the server or channel. The previous tunnel is still active.';

  @override
  String get connectionErrorCoreUnavailable =>
      'This build does not include the network engine';

  @override
  String get connectionErrorElevationRequired =>
      'Run Fetu as administrator: it is needed for the network adapter';

  @override
  String get homeDisconnect => 'Disconnect';

  @override
  String get homeStatusOff => 'Not protected';

  @override
  String get homeStatusOffHint => 'Tap a server to connect';

  @override
  String get homeStatusProtected => 'Protected';

  @override
  String get homeStatusSwitching => 'Switching server';

  @override
  String homeSwitchedTo(String name) {
    return 'Switched to $name';
  }

  @override
  String get homeUndo => 'Undo';

  @override
  String homeServerActive(int ms) {
    return 'Connected · $ms ms';
  }

  @override
  String get homeServerActiveNoPing => 'Connected';

  @override
  String get homeSubscriptionMenu => 'Subscription actions';

  @override
  String get homeSelectServer => 'Select a server';

  @override
  String get homeChooseServerHint => 'Choose a server from the list below';

  @override
  String get homeSelectedServer => 'Selected';

  @override
  String get smartSelectionTitle => 'Smart server selection';

  @override
  String get smartSelectionSubtitle => 'Automatically pick the best server';

  @override
  String get smartSelectionFinding => 'Finding the best server…';

  @override
  String get smartSelectionUnavailable =>
      'Could not recommend a server. Try again or choose manually.';

  @override
  String get connectionErrorDisconnectFailed => 'Could not disconnect';

  @override
  String get metricTime => 'Time';

  @override
  String get metricPing => 'Ping';

  @override
  String get metricTraffic => 'Traffic';

  @override
  String serverHealthScoreValue(int score) {
    return 'Score $score';
  }

  @override
  String get splitTitle => 'Split tunneling';

  @override
  String get splitTooltipAddRule => 'Add rule';

  @override
  String get splitSectionPresets => 'Preset sets';

  @override
  String get splitSectionMyRules => 'My rules';

  @override
  String get splitEmptyRules =>
      'No rules yet.\nApply a preset set or add a rule with the «+» button.';

  @override
  String get splitNewRule => 'New rule';

  @override
  String get splitEditRule => 'Edit rule';

  @override
  String get splitFieldPattern => 'Pattern';

  @override
  String get splitFieldType => 'Rule type';

  @override
  String get splitFieldAction => 'Action';

  @override
  String get splitPatternRequired => 'Enter a pattern';

  @override
  String get ruleTypeDomain => 'Exact domain';

  @override
  String get ruleTypeDomainSuffix => 'Domain and subdomains';

  @override
  String get ruleTypeKeyword => 'Keyword';

  @override
  String get ruleTypeRegex => 'Regex';

  @override
  String get ruleTypeCidr => 'IP / CIDR';

  @override
  String get ruleTypeGeoip => 'Private IPs (GeoIP)';

  @override
  String get ruleGeoipCountriesUnsupported =>
      'Country codes are ignored. Use an .srs rule set.';

  @override
  String get ruleTypeApp => 'App (Android)';

  @override
  String get ruleTypeDomainHint => 'e.g. vk.com';

  @override
  String get ruleTypeDomainSuffixHint => 'e.g. google.com';

  @override
  String get ruleTypeKeywordHint => 'e.g. youtube';

  @override
  String get ruleTypeRegexHint => 'e.g. ^ads\\d*\\.';

  @override
  String get ruleTypeCidrHint => 'e.g. 192.168.1.0/24';

  @override
  String get ruleTypeGeoipHint => 'private';

  @override
  String get ruleTypeAppHint => 'e.g. com.example.app';

  @override
  String get ruleActionProxy => 'Via tunnel';

  @override
  String get ruleActionDirect => 'Direct';

  @override
  String get ruleActionBlock => 'Block';

  @override
  String get ruleSourcePreset => 'preset';

  @override
  String ruleEnabledSemantic(String pattern) {
    return 'Rule $pattern is active';
  }

  @override
  String ruleDisabledSemantic(String pattern) {
    return 'Rule $pattern is disabled';
  }

  @override
  String get splitTooltipDeleteRule => 'Delete rule';

  @override
  String get splitTooltipApplyPreset => 'Apply set';

  @override
  String get splitTooltipRemovePreset => 'Remove set';

  @override
  String presetDomainsSuffix(int count) {
    return '$count domains';
  }

  @override
  String get presetRuDirectTitle => 'Russian websites';

  @override
  String get presetRuDirectDescription =>
      'RU resources go direct, bypassing the tunnel';

  @override
  String get presetBlockedProxyTitle => 'Blocked resources';

  @override
  String get presetBlockedProxyDescription =>
      'Always via tunnel, regardless of country';

  @override
  String get presetAdsBlockTitle => 'Ads and trackers';

  @override
  String get presetAdsBlockDescription => 'Blocks advertising domains';

  @override
  String get presetSocialProxyTitle => 'Social networks';

  @override
  String get presetSocialProxyDescription =>
      'Social networks always via tunnel';

  @override
  String get splitErrorLoadFailed => 'Could not load rules';

  @override
  String get splitErrorSaveFailed => 'Could not save rules';

  @override
  String get splitErrorRuleNotFound => 'Rule not found';

  @override
  String get splitErrorPresetUnknown => 'Unknown rule set';

  @override
  String get splitErrorNoProviderRules =>
      'The subscription has no applicable rules';

  @override
  String splitErrorLimitReached(int limit) {
    return 'Rule limit reached ($limit)';
  }

  @override
  String splitErrorPatternTooShort(int min) {
    return 'Pattern is too short (minimum $min characters)';
  }

  @override
  String splitErrorPatternTooLong(int max) {
    return 'Pattern is too long (maximum $max characters)';
  }

  @override
  String get splitErrorPatternEmpty => 'Pattern is empty after normalization';

  @override
  String get splitErrorDuplicate => 'This rule already exists';

  @override
  String get splitErrorInvalidRegex => 'Invalid regular expression';

  @override
  String get splitErrorInvalidDomain => 'A domain is expected, e.g. vk.com';

  @override
  String get splitErrorInvalidKeyword =>
      'Keyword: letters, digits, dots and hyphens';

  @override
  String get splitErrorInvalidGeoip =>
      'Enter private. For countries, use an .srs rule set.';

  @override
  String get splitErrorInvalidPackage =>
      'A package name is expected, e.g. com.example.app';

  @override
  String get splitErrorInvalidCidr =>
      'Invalid IP/CIDR (example: 192.168.1.0/24)';

  @override
  String get splitErrorReloadFailed =>
      'Rules were saved, but could not be applied to the active connection';

  @override
  String get subTooltipRefresh => 'Refresh subscription';

  @override
  String get subTooltipAdd => 'Add subscription';

  @override
  String get subTooltipRemove => 'Remove subscription';

  @override
  String get subRemoveTitle => 'Remove subscription?';

  @override
  String get subRemoveBody =>
      'The subscription servers will disappear from the list. If the VPN is connected, it will be disconnected.';

  @override
  String get subRemoveConfirm => 'Remove';

  @override
  String get subRemoved => 'Subscription removed';

  @override
  String get subSectionServers => 'Servers';

  @override
  String get subEmptyTitle => 'No subscription added';

  @override
  String get subEmptyHint => 'Get a link from your provider and add it here';

  @override
  String get subAddButton => 'Add subscription';

  @override
  String get subDefaultTitle => 'Subscription';

  @override
  String subCopied(String value) {
    return 'Copied: $value';
  }

  @override
  String subConnectingTo(String node) {
    return 'Connecting to “$node”…';
  }

  @override
  String subConnectFailed(String node) {
    return 'Could not connect to “$node”';
  }

  @override
  String subProviderRulesApplied(int count) {
    return 'Provider rules applied ($count)';
  }

  @override
  String get subDialogAddTitle => 'Add subscription';

  @override
  String get subDialogHint =>
      'Copy the link from your provider and tap “Paste from clipboard”.';

  @override
  String get subDialogFieldLabel => 'Subscription URL';

  @override
  String get subDialogFieldHint => 'https://provider.example/sub';

  @override
  String get subDialogLoad => 'Load';

  @override
  String get subPasteTooltip => 'Paste from clipboard';

  @override
  String get subClipboardEmpty => 'No subscription link in the clipboard';

  @override
  String get subTooltipRefreshShort => 'Refresh';

  @override
  String get subTooltipRemoveShort => 'Remove';

  @override
  String get subTooltipAddShort => 'Add';

  @override
  String get subUrlEmpty => 'Enter the subscription URL';

  @override
  String get subUrlScheme => 'Only https:// and vpn:// links are supported';

  @override
  String get accountPlanNotSpecified => 'Plan not specified';

  @override
  String get accountExpiredLabel => 'expired';

  @override
  String accountDevices(int used, int max) {
    return 'Devices: $used of $max';
  }

  @override
  String accountBalance(String value) {
    return 'Balance: $value';
  }

  @override
  String accountValidUntil(String date) {
    return 'Valid until $date';
  }

  @override
  String get trafficUnlimited => 'unlimited';

  @override
  String get trafficOutOf => 'of';

  @override
  String get unitBytes => 'B';

  @override
  String get unitMegabytes => 'MB';

  @override
  String get unitGigabytes => 'GB';

  @override
  String providerRulesTitle(int count) {
    return 'Provider rules: $count';
  }

  @override
  String get providerRulesSubtitle => 'Split tunneling from the subscription';

  @override
  String get nodeConnect => 'Connect';

  @override
  String get subTooltipHideAnnouncement => 'Hide announcement';

  @override
  String get subTooltipCopy => 'Copy';

  @override
  String get subErrorEnterUrl => 'Enter the subscription URL';

  @override
  String get subErrorNoUpdateUrl => 'Update URL is not set';

  @override
  String get subErrorNetwork =>
      'Network unavailable or the subscription server did not respond';

  @override
  String get subErrorServerError =>
      'Subscription server is temporarily unavailable — try again later';

  @override
  String get subErrorAccessDenied =>
      'Subscription access denied (check device limit or key status)';

  @override
  String get subErrorNotFound => 'Subscription not found or link expired';

  @override
  String get subErrorLoadFailed => 'Could not load the subscription';

  @override
  String get subErrorBroken => 'Saved subscription is corrupted';

  @override
  String get subErrorSaveFailed => 'Could not save the subscription';

  @override
  String get subErrorInvalidKey =>
      'Invalid subscription key (check Base64 and length)';

  @override
  String get subErrorExpired => 'Subscription has expired';

  @override
  String get subErrorOutdatedVersion => 'Outdated subscription format version';

  @override
  String get subErrorNoNodes => 'No available servers';

  @override
  String get subErrorInvalid => 'Invalid subscription';

  @override
  String get subErrorSignature => 'Subscription signature is invalid';

  @override
  String get diagnosticsTitle => 'Diagnostics';

  @override
  String get realDelayTitle => 'Real-Delay (HTTP 204)';

  @override
  String get realDelaySectionTitle => 'Connection check';

  @override
  String get realDelayReady => 'Measure response time via active VPN';

  @override
  String get realDelayProbing => 'Checking connection…';

  @override
  String get realDelayMeasure => 'Check';

  @override
  String get realDelayRecheck => 'Check again';

  @override
  String realDelayValue(int ms) {
    return '$ms ms';
  }

  @override
  String get realDelayFailed => 'Server did not respond';

  @override
  String get realDelayNoTunnel => 'Connect to a server to check';

  @override
  String get telemetrySection => 'Tunnel status';

  @override
  String get telemetryState => 'State';

  @override
  String get telemetryProtocol => 'Protocol';

  @override
  String get telemetryTunnelMode => 'Core';

  @override
  String get telemetryPlatform => 'Platform';

  @override
  String get telemetryNetwork => 'Network';

  @override
  String telemetryNetworkCaptive(String network) {
    return '$network (login required)';
  }

  @override
  String get telemetryRoutingMode => 'Routing';

  @override
  String get telemetryLastError => 'Last error';

  @override
  String get telemetryLatency => 'Latency (ping)';

  @override
  String telemetryLatencyValue(int ms) {
    return '$ms ms';
  }

  @override
  String get telemetryDownload => 'Download';

  @override
  String get telemetryUpload => 'Upload';

  @override
  String get telemetryDuration => 'Session time';

  @override
  String get telemetrySplitRules => 'Rules';

  @override
  String telemetrySplitRulesValue(int active, int total) {
    return '$active active of $total';
  }

  @override
  String get telemetrySubscription => 'Subscription';

  @override
  String telemetrySubscriptionValue(String provider, int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes servers',
      one: '$nodes server',
    );
    return '$provider · $_temp0';
  }

  @override
  String telemetrySubscriptionNodesOnly(int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes servers',
      one: '$nodes server',
    );
    return '$_temp0';
  }

  @override
  String get telemetryNoValue => '—';

  @override
  String get reportSection => 'Diagnostic report';

  @override
  String get reportRefresh => 'Refresh';

  @override
  String get reportCopy => 'Copy';

  @override
  String get reportShare => 'Share';

  @override
  String get reportCopied => 'Report copied';

  @override
  String get reportNote =>
      'The report contains no server addresses or other private information';

  @override
  String get tunnelModeReal => 'sing-box';

  @override
  String get tunnelModeMock => 'mock';

  @override
  String reportLineGenerated(String date) {
    return 'Report of $date';
  }

  @override
  String reportLineApp(String version, String mode) {
    return 'App: Fetu $version (mode: $mode)';
  }

  @override
  String reportLinePlatform(String platform) {
    return 'Platform: $platform';
  }

  @override
  String reportLineTunnel(String state, String protocol) {
    return 'Tunnel: $state, protocol: $protocol';
  }

  @override
  String reportLineTunnelNoProtocol(String state) {
    return 'Tunnel: $state';
  }

  @override
  String reportLineError(String error) {
    return 'Error: $error';
  }

  @override
  String reportLineMetrics(String down, String up, String ping) {
    return 'Metrics: ↓ $down / ↑ $up, ping $ping ms';
  }

  @override
  String reportLineRealDelay(int value) {
    return 'Delay (HTTP 204): $value ms';
  }

  @override
  String get reportLineRealDelayMissing => 'Delay (HTTP 204): not measured';

  @override
  String reportLineNetwork(String network) {
    return 'Network: $network';
  }

  @override
  String reportLineRoutingMode(String mode, int active, int total) {
    return 'Routing: $mode ($active active rules of $total)';
  }

  @override
  String reportLineRules(int active, int total) {
    return 'Routing: $active active rules of $total';
  }

  @override
  String reportLineSubscription(String provider, int nodes) {
    return 'Subscription: $provider, servers: $nodes';
  }

  @override
  String reportLineSubscriptionNodesOnly(int nodes) {
    return 'Subscription: servers: $nodes';
  }

  @override
  String reportLineSubscriptionExpires(String date) {
    return 'Subscription valid until: $date';
  }

  @override
  String get reportLineNoSubscription => 'Subscription: not added';

  @override
  String reportLineCore(String mode) {
    return 'Core: $mode';
  }

  @override
  String get routingSectionMode => 'Routing mode';

  @override
  String get routingModeGlobalTitle => 'Everything via VPN';

  @override
  String get routingModeGlobalDesc => 'Maximum privacy, no exceptions';

  @override
  String get routingModeSmartTitle => 'Smart access';

  @override
  String get routingModeSmartDesc =>
      'Local sites and banks go direct, the rest via VPN';

  @override
  String get routingModeSelectiveTitle => 'Selected only';

  @override
  String get routingModeSelectiveDesc =>
      'Everything direct, only chosen items via VPN';

  @override
  String get routingModeGlobalShort => 'All VPN';

  @override
  String get routingModeSmartShort => 'Smart';

  @override
  String get routingModeSelectiveShort => 'Selective';

  @override
  String get routingSectionPacks => 'Ready-made packs';

  @override
  String get routingSectionProviderPacks => 'From your provider';

  @override
  String get routingSectionSmartOptions => 'Smart options';

  @override
  String get routingSectionQuickAdd => 'Check or add a website';

  @override
  String get routingSectionExceptions => 'My exceptions';

  @override
  String get routingSectionAdvanced => 'Advanced rules';

  @override
  String get routingRegionLabel => 'Your country';

  @override
  String get routingRegionGlobal => 'Worldwide';

  @override
  String get routingRegionRu => 'Russia';

  @override
  String get routingRegionTr => 'Turkey';

  @override
  String get routingRegionIr => 'Iran';

  @override
  String get routingRegionCn => 'China';

  @override
  String get routingRegionKz => 'Kazakhstan';

  @override
  String get routingRegionBy => 'Belarus';

  @override
  String get routingRegionAe => 'UAE';

  @override
  String get routingBypassLanTitle => 'Local network direct';

  @override
  String get routingBypassLanDesc => 'Router, printers and smart home';

  @override
  String get routingSplitDnsTitle => 'Smart DNS';

  @override
  String get routingSplitDnsDesc =>
      'Speeds up local sites and banks while keeping protected queries encrypted';

  @override
  String routingPackRegionTitle(String region) {
    return 'Local services & banks ($region)';
  }

  @override
  String get routingPackRegionDesc => 'Work directly at full speed';

  @override
  String get routingPackAdsTitle => 'Ads & trackers blocker';

  @override
  String get routingPackAdsDesc => 'Blocks intrusive ads and tracking domains';

  @override
  String get routingPackAiTitle => 'AI services';

  @override
  String get routingPackAiDesc => 'ChatGPT, Claude, Gemini — via VPN';

  @override
  String get routingPackStreamingTitle => 'Video & social';

  @override
  String get routingPackStreamingDesc =>
      'YouTube, Instagram, X, Discord, Netflix — via VPN';

  @override
  String get routingPackProviderInlineTitle => 'Provider rules';

  @override
  String get routingPackProviderInlineDesc =>
      'Routing list from your subscription';

  @override
  String get routingPackProviderDefaultDesc =>
      'Auto-updated rule pack from your provider';

  @override
  String get routingPackStatusReady => '.srs ready';

  @override
  String get routingPackStatusPending => 'syncs on connect';

  @override
  String get routingPackStatusLkg => 'cached (LKG)';

  @override
  String get routingPackStatusFailed => 'sync failed';

  @override
  String get routingPackStatusInline => 'built-in';

  @override
  String get routingQuickInputHint => 'Link or site name';

  @override
  String routingCheckResultProxy(String domain) {
    return '$domain currently goes via VPN';
  }

  @override
  String routingCheckResultDirect(String domain) {
    return '$domain currently goes direct';
  }

  @override
  String routingCheckResultBlock(String domain) {
    return '$domain is currently blocked';
  }

  @override
  String get routingCheckSourceUser => 'by your rule';

  @override
  String routingCheckSourcePack(String pack) {
    return 'by pack «$pack»';
  }

  @override
  String get routingCheckSourceMode => 'by active routing mode';

  @override
  String get routingQuickActionProxy => 'Via VPN';

  @override
  String get routingQuickActionDirect => 'Direct';

  @override
  String get routingQuickActionBlock => 'Block';

  @override
  String routingServiceGroupHint(String service, int count) {
    return 'Detected $service — all $count domains and CDNs will be added';
  }

  @override
  String routingQuickAdded(String target) {
    return 'Added: $target';
  }

  @override
  String get routingEmptyExceptions => 'Nothing here yet. Add a site above.';

  @override
  String get networkRoamingTitle => 'Networks & roaming';

  @override
  String get networkRoamingSubtitle => 'Switching between Wi-Fi and mobile';

  @override
  String get settingsBackgroundProtectionTitle => 'Background work';

  @override
  String get settingsBackgroundProtectionSubtitle =>
      'Battery-saving exclusion and autostart';

  @override
  String get settingsBackgroundProtectionValue => 'Open';

  @override
  String get networkRoamingCurrentTitle => 'Current network';

  @override
  String get networkRoamingSmartTitle => 'Smart network handover';

  @override
  String get networkRoamingSmartDesc =>
      'Smoothly switches between Wi-Fi and mobile data';

  @override
  String get networkRoamingCellularStealthTitle => 'Mobile network protection';

  @override
  String get networkRoamingCellularStealthDesc =>
      'Reliable channel when UDP is blocked';

  @override
  String get networkRoamingTrustedTitle => 'Trusted network';

  @override
  String get networkRoamingTrustedDesc => 'Mark this network as trusted';

  @override
  String get networkRoamingMakeTrusted => 'Mark as trusted';

  @override
  String get networkRoamingIsTrusted => 'Trusted network (active)';

  @override
  String networkRoamingMtuLabel(int mtu) {
    return 'MTU: $mtu';
  }

  @override
  String get networkRoamingMtuAuto => 'Auto (1360 cellular / 1500 Wi-Fi)';

  @override
  String get networkRoamingCaptiveDetected =>
      'Warning: Wi-Fi captive portal detected';

  @override
  String get networkRoamingHistoryTitle => 'Network history & memory';

  @override
  String get networkRoamingHistoryEmpty => 'No network history recorded yet';

  @override
  String get networkRoamingClearHistory => 'Clear network memory';

  @override
  String get networkRoamingHistoryCleared => 'Network memory cleared';

  @override
  String get networkRoamingStatusActive => 'On';

  @override
  String get networkRoamingStatusOff => 'Off';

  @override
  String get appNameFull => 'Fetu VPN';

  @override
  String get settingsAboutCoreTitle => 'Network core';

  @override
  String get settingsAboutProtocolsTitle => 'Protocols';

  @override
  String get settingsAboutArchitectureTitle => 'Architecture';

  @override
  String get networkKindWifi => 'Wi-Fi network';

  @override
  String networkKindWifiNamed(String ssid) {
    return 'Wi-Fi ($ssid)';
  }

  @override
  String get networkKindCellular => 'Mobile data';

  @override
  String get networkKindEthernet => 'Wired network';

  @override
  String get networkKindOther => 'Other network';

  @override
  String get networkKindNone => 'No connection';

  @override
  String networkRoamingHistoryBest(String protocol, int count) {
    return 'Best: $protocol · $count samples';
  }

  @override
  String get homeConnectHint =>
      'Tap a server to turn the VPN on. Tap it again to turn it off.';

  @override
  String get homeConnectHintGotIt => 'Got it';

  @override
  String get homeStatPing => 'Ping';

  @override
  String get popoverMoreRules => 'Rules and sites';

  @override
  String get popoverMoreNetworks => 'Current network and history';

  @override
  String get modeSimpleHint => 'Everything is automatic, no technical terms';

  @override
  String get modeAdvancedHint => 'Protocols, latency and detailed stats';

  @override
  String get settingsSplitTitle => 'Split tunneling';

  @override
  String get modeSimpleShort => 'Simple';

  @override
  String get modeAdvancedShort => 'Advanced';

  @override
  String get routingSectionLists => 'Ready-made lists';

  @override
  String get routingSectionMySites => 'My sites';

  @override
  String routingSectionProviderNamed(String name) {
    return '$name lists';
  }

  @override
  String get routingListsHintGlobal =>
      'All traffic goes through VPN. You can turn on ad blocking here.';

  @override
  String get routingListsHintSmart =>
      'Enabled lists go direct or are blocked, everything else uses VPN.';

  @override
  String get routingListsHintSelective =>
      'Only enabled lists and your sites go through VPN. Everything else is direct.';

  @override
  String get routingPackInactive => 'Not used in this mode';

  @override
  String get routingNoProviderLists =>
      'This provider does not supply its own lists — built-in Fetu lists are used.';

  @override
  String get settingsSubAutoUpdateTitle => 'Subscription updates';

  @override
  String get settingsSubAutoUpdateSubtitle =>
      'Auto-refresh servers for all subscriptions';

  @override
  String get subAutoUpdateAutoShort => 'Provider';

  @override
  String get subAutoUpdateAutoTitle => 'Provider default (Auto)';

  @override
  String get subAutoUpdateAutoHint =>
      'Uses the provider interval (1 h fallback)';

  @override
  String get subAutoUpdateOffShort => 'Off';

  @override
  String get subAutoUpdateOffTitle => 'Off';

  @override
  String get subAutoUpdateOffHint => 'Manual refresh only';

  @override
  String get subAutoUpdate30mShort => '30m';

  @override
  String get subAutoUpdate30mTitle => 'Every 30 minutes';

  @override
  String get subAutoUpdate1hShort => '1h';

  @override
  String get subAutoUpdate1hTitle => 'Every hour';

  @override
  String get subAutoUpdate90mShort => '1.5h';

  @override
  String get subAutoUpdate90mTitle => 'Every 1.5 hours';

  @override
  String get subAutoUpdate2hShort => '2h';

  @override
  String get subAutoUpdate2hTitle => 'Every 2 hours';

  @override
  String get subAutoUpdate6hShort => '6h';

  @override
  String get subAutoUpdate6hTitle => 'Every 6 hours';

  @override
  String get subAutoUpdate12hShort => '12h';

  @override
  String get subAutoUpdate12hTitle => 'Every 12 hours';

  @override
  String get subAutoUpdate24hShort => '24h';

  @override
  String get subAutoUpdate24hTitle => 'Every 24 hours';

  @override
  String subAutoUpdateLastUpdated(String time) {
    return 'Updated: $time';
  }

  @override
  String get subUpdatedJustNow => 'Updated just now';

  @override
  String get subUpdatedOneMinuteAgo => 'Updated 1 minute ago';

  @override
  String subUpdatedMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes minutes ago',
      one: '$minutes minute ago',
    );
    return 'Updated $_temp0';
  }

  @override
  String get subUpdatedOneHourAgo => 'Updated 1 hour ago';

  @override
  String subUpdatedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours ago',
      one: '$hours hour ago',
    );
    return 'Updated $_temp0';
  }

  @override
  String get subUpdatedYesterday => 'Updated yesterday';

  @override
  String subUpdatedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: '$days day ago',
    );
    return 'Updated $_temp0';
  }

  @override
  String subUpdatedMinutesAgoShort(int minutes) {
    return 'Updated $minutes min ago';
  }

  @override
  String subUpdatedHoursAgoShort(int hours) {
    return 'Updated $hours hr ago';
  }

  @override
  String subUpdatedDaysAgoShort(int days) {
    return 'Updated ${days}d ago';
  }
}
