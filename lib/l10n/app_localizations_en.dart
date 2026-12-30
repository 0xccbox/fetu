// ignore: unused_import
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
  String get settingsQuickTileSubtitle => 'Turn VPN on from quick settings';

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
  String get settingsAutostartSubtitle => 'Allow background start';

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
  String get homeStatusEmptyHint => 'No servers added yet';

  @override
  String get homeRenewHint =>
      'Renew your subscription with your provider or add a new one.';

  @override
  String get homeRestoreFailed => 'Could not read the saved subscription';

  @override
  String get homeRestoreHint => 'Could not open key storage. Tap Retry.';

  @override
  String get homeRetry => 'Retry';

  @override
  String get homeFix => 'Fix';

  @override
  String get homeFixProgressTitle => 'Fixing the connection';

  @override
  String get homeFixProgressHint =>
      'We\'ll try another protocol and another DNS one by one. You can cancel at any time.';

  @override
  String get homeFixCancel => 'Cancel';

  @override
  String get homeFixCancelling => 'Cancelling…';

  @override
  String get homeFixDone => 'Done';

  @override
  String get homeFixStepRestriction =>
      'Checking whether your operator limits access';

  @override
  String get homeFixStepDoor => 'Trying another entry point';

  @override
  String get homeFixStepProtocol => 'Trying another protocol';

  @override
  String get homeFixStepDns => 'Trying another DNS';

  @override
  String get homeFixStepStatusPending => 'waiting';

  @override
  String get homeFixStepStatusRunning => 'in progress';

  @override
  String get homeFixStepStatusSucceeded => 'done';

  @override
  String get homeFixStepStatusFailed => 'did not help';

  @override
  String get homeFixStepStatusSkipped => 'skipped';

  @override
  String get homeFixOutcomeFixedDoor => 'Fixed: switched the entry point.';

  @override
  String get homeFixOutcomeFixedProtocol =>
      'Fixed: switched to another protocol.';

  @override
  String get homeFixOutcomeFixedDns =>
      'Fixed: changed DNS. You can restore the previous one in Settings → DNS.';

  @override
  String get homeFixOutcomeNoInternet =>
      'There is no internet right now. Check Wi‑Fi or mobile data and try again.';

  @override
  String get homeFixOutcomeFailed =>
      'Could not fix it. Pick another server or try Wi‑Fi.';

  @override
  String get homeFixOutcomeCancelled => 'Fix cancelled.';

  @override
  String get homeFixOutcomeTimedOut => 'Took too long. Try again.';

  @override
  String get appLockGroupTitle => 'App protection';

  @override
  String get appLockPinTitle => 'Entry PIN';

  @override
  String get appLockPinSubtitleOn => 'Asked at launch and after returning';

  @override
  String get appLockPinSubtitleOff =>
      'Keeps Fetu\'s screen from a casual glance';

  @override
  String get appLockOn => 'On';

  @override
  String get appLockOff => 'Off';

  @override
  String get appLockHideRecentsTitle => 'Hide in recent apps';

  @override
  String get appLockHideRecentsSubtitle =>
      'Blocks screenshots and the window preview';

  @override
  String get appLockLockNow => 'Lock now';

  @override
  String get appLockSheetTitle => 'PIN';

  @override
  String get appLockSheetIntro =>
      'The PIN hides only the app screen. The VPN, tile, widget and notifications keep working.';

  @override
  String get appLockSheetHonest =>
      'This protects from a casual glance, not from phone forensics.';

  @override
  String get appLockSetPin => 'Set PIN';

  @override
  String get appLockChangePin => 'Change PIN';

  @override
  String get appLockDisablePin => 'Turn off PIN';

  @override
  String get appLockAskCurrent => 'Enter the current PIN';

  @override
  String get appLockAskNew => 'Choose a PIN';

  @override
  String get appLockAskNewHint => '4–8 digits';

  @override
  String get appLockAskConfirm => 'Repeat the PIN';

  @override
  String get appLockMismatch => 'PINs do not match';

  @override
  String get appLockInvalidPin => 'PIN must be 4–8 digits';

  @override
  String get appLockWrongPin => 'Wrong PIN';

  @override
  String appLockBlocked(int seconds) {
    return 'Too many attempts. Try again in $seconds s.';
  }

  @override
  String get appLockContinue => 'Next';

  @override
  String get appLockSave => 'Save';

  @override
  String get appLockCancel => 'Cancel';

  @override
  String get appLockClose => 'Close';

  @override
  String get appLockReturnTitle => 'Ask for PIN after returning';

  @override
  String get appLockReturnImmediate => 'Immediately';

  @override
  String get appLockReturn1m => 'After 1 minute';

  @override
  String get appLockReturn5m => 'After 5 minutes';

  @override
  String get appLockReturn15m => 'After 15 minutes';

  @override
  String get appLockForgotSettingsHint =>
      'Forgot the PIN? It cannot be recovered — only a full reset in Settings → System.';

  @override
  String get appLockTitle => 'Fetu is locked with a PIN';

  @override
  String get appLockEnterPin => 'Enter your PIN';

  @override
  String get appLockUnlock => 'Unlock';

  @override
  String appLockPinDigits(int count, int max) {
    return '$count of $max digits entered';
  }

  @override
  String get appLockBackspace => 'Delete digit';

  @override
  String get appLockForgotPin => 'Forgot PIN?';

  @override
  String get appLockForgotTitle => 'Reset the app?';

  @override
  String get appLockForgotBody =>
      'The PIN cannot be recovered. A full reset deletes subscriptions, settings and the VPN session — you will need to set everything up again.';

  @override
  String get appLockForgotConfirm => 'Reset everything';

  @override
  String get appLockForgotCancel => 'Don\'t reset';

  @override
  String get appLockResetFailed => 'Could not reset. Try again.';

  @override
  String get appLockStorageError => 'Could not save the PIN. Try again.';

  @override
  String get appLockEntryTitle => 'App lock';

  @override
  String get appLockEntrySubtitleOff =>
      'Fingerprint, phone lock, or your own PIN';

  @override
  String get appLockEntrySubtitleDevice => 'Fingerprint or phone lock';

  @override
  String get appLockEntrySubtitlePin => 'Custom PIN';

  @override
  String get appLockEntrySubtitlePinAndBio => 'PIN and fingerprint';

  @override
  String get appLockModeDeviceTitle => 'Fingerprint or phone lock';

  @override
  String get appLockModeDeviceSubtitle => 'Quick unlock without a separate PIN';

  @override
  String get appLockModePinTitle => 'Custom Fetu PIN';

  @override
  String get appLockModePinSubtitle => 'A separate code just for Fetu';

  @override
  String get appLockDeviceAuthActiveTitle => 'Phone lock enabled';

  @override
  String get appLockDeviceAuthActiveBody =>
      'Unlock using your fingerprint or phone screen lock.';

  @override
  String get appLockDeviceAuthDisable => 'Turn off lock';

  @override
  String get appLockSwitchToPin => 'Switch to custom PIN';

  @override
  String get appLockBiometricToggleTitle => 'Unlock with fingerprint';

  @override
  String get appLockBiometricToggleSubtitle =>
      'Open Fetu quickly instead of typing the PIN';

  @override
  String get appLockBiometricPromptTitle => 'Unlock Fetu';

  @override
  String get appLockBiometricPromptSubtitle => 'Confirm to continue';

  @override
  String get appLockDevicePromptSubtitle =>
      'Use your fingerprint or phone lock';

  @override
  String get appLockUsePinInstead => 'Use PIN';

  @override
  String get appLockUseDeviceCode => 'Phone lock';

  @override
  String get appLockBiometricButton => 'Unlock with fingerprint';

  @override
  String get appLockDeviceAuthTitle => 'Fetu is locked';

  @override
  String get appLockDeviceAuthHint =>
      'Confirm with your fingerprint or phone lock';

  @override
  String get appLockUnlockWithDevice => 'Unlock';

  @override
  String get appLockBiometricLockout =>
      'Too many attempts. Wait a moment or use the backup option.';

  @override
  String get appLockBiometricUnavailable =>
      'Fingerprint is unavailable right now. Enter your PIN or check phone settings.';

  @override
  String get appLockDeviceAuthUnavailable =>
      'Phone screen lock is turned off. Enable it in settings or remove Fetu’s lock.';

  @override
  String get appLockDeviceAuthRemove => 'Remove Fetu lock';

  @override
  String get appLockRetry => 'Try again';

  @override
  String get appLockAuthCancelled => 'Verification canceled.';

  @override
  String get appLockAuthFailed => 'Verification failed. Try again.';

  @override
  String get appLockReturnDelayTitle => 'Ask for lock after returning';

  @override
  String get appLockSheetIntroModes =>
      'Locking only covers the Fetu screen. VPN, tile, widget, and notifications keep working.';

  @override
  String get homeUseForSession => 'Add for this session';

  @override
  String get subProtectedResetAction => 'Reset secure storage';

  @override
  String get subProtectedResetTitle => 'Reset secure storage?';

  @override
  String get subProtectedResetBody =>
      'Saved subscriptions and keys will be deleted and must be added again. Settings, routing rules and network memory will be kept.';

  @override
  String get subProtectedResetConfirm => 'Reset storage';

  @override
  String get subProtectedResetDone =>
      'Secure storage cleared. Add your subscription again.';

  @override
  String get subProtectedResetFailed =>
      'Could not clear secure storage. Try again.';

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
  String get protocolTcpHint =>
      'Reliable channel: more resistant to network restrictions';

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
  String get homeLinkFailed => 'Could not open the link';

  @override
  String get homeDownload => 'Download';

  @override
  String get serverCountryGermany => 'Germany';

  @override
  String get serverCountryLatvia => 'Latvia';

  @override
  String get serverCountryNetherlands => 'Netherlands';

  @override
  String get serverCountryJapan => 'Japan';

  @override
  String get serverCountryUS => 'USA';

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
  String get languageUrdu => 'Urdu';

  @override
  String get languageTurkish => 'Turkish';

  @override
  String get languagePersian => 'Persian';

  @override
  String get languageArabic => 'Arabic';

  @override
  String get languageKazakh => 'Kazakh';

  @override
  String get settingsThemeSubtitle => 'Light, dark, or match the system';

  @override
  String get settingsLanguageSubtitle => 'App interface language';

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
  String get settingsSectionHelp => 'Help & diagnostics';

  @override
  String get settingsAdvancedDisclosure => 'Advanced';

  @override
  String get settingsAdvancedDisclosureSubtitle =>
      'IPv6, Android protection, address check';

  @override
  String get settingsDiagnosticsSubtitle => 'Connection check, status & report';

  @override
  String get settingsFactsTitle => 'What Fetu sees';

  @override
  String get settingsFactsSubtitle => 'Facts about privacy and the app';

  @override
  String get settingsFactsTelemetryTitle => 'Telemetry';

  @override
  String get settingsFactsTelemetryValue =>
      'None. Fetu sends no usage statistics and uses no advertising or analytics SDKs.';

  @override
  String get settingsFactsServersTitle => 'Built-in servers';

  @override
  String get settingsFactsServersValue =>
      'None. Server addresses come only from your subscription.';

  @override
  String get settingsFactsStoredTitle => 'What is stored on the device';

  @override
  String get settingsFactsStoredValue =>
      'Settings and rules are local. Your subscription, credentials and random installation ID are in secure storage. The PIN is stored only as a salted hash.';

  @override
  String get settingsFactsVersionTitle => 'Version';

  @override
  String get settingsFactsSignatureTitle => 'APK signing fingerprint';

  @override
  String settingsFactsSignatureValue(String value) {
    return 'SHA-256: $value';
  }

  @override
  String get settingsFactsSignatureHint =>
      'Compare with the fingerprint published in the release.';

  @override
  String get settingsFactsSignatureLoading => 'Reading the fingerprint…';

  @override
  String get settingsFactsSignatureUnavailable => 'Fingerprint is unavailable.';

  @override
  String get settingsFactsNetworkNote =>
      'Update checks contact GitHub and jsDelivr only when you tap; subscriptions and rules come from your provider\'s servers.';

  @override
  String get settingsActionOpen => 'Open';

  @override
  String get settingsSectionAbout => 'About';

  @override
  String get settingsGroupAppearance => 'Appearance';

  @override
  String get settingsGroupConnection => 'Network & connection';

  @override
  String get settingsGroupConnectionHint => 'Auto-connect, DNS, subscriptions';

  @override
  String get settingsGroupProtection => 'Protection & privacy';

  @override
  String get settingsGroupProtectionHint =>
      'Leak protection and full protection';

  @override
  String get settingsGroupRouting => 'Routes';

  @override
  String get settingsGroupSystem => 'System';

  @override
  String get settingsGroupSystemHint => 'Notifications, tile, battery saver';

  @override
  String get settingsGroupSystemDesktopHint => 'Launch at login';

  @override
  String get settingsGroupSystemResetHint => 'Reset app data';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsResetTitle => 'Full app reset';

  @override
  String get settingsResetSubtitle =>
      'Delete subscriptions, settings, rule cache, and start fresh';

  @override
  String get settingsResetButton => 'Reset';

  @override
  String get settingsResetConfirmTitle => 'Reset Fetu to a fresh install?';

  @override
  String get settingsResetConfirmBody =>
      'VPN and autostart will turn off, and all subscriptions, routing rules, caches, and settings will be permanently erased.';

  @override
  String get settingsResetConfirmAction => 'Erase everything';

  @override
  String get settingsResetFailedMessage =>
      'Could not reset all data. Try again.';

  @override
  String get uxTermSmartAccess => 'Smart access';

  @override
  String get uxTermMaxStealth => 'Maximum stealth';

  @override
  String get uxTermClassicProtection => 'Classic protection';

  @override
  String get uxTermCascade => 'Dual route protection';

  @override
  String get failoverTitle => 'Protocol switch';

  @override
  String get failoverReasonTimeout =>
      'The channel stopped responding — switched to a backup';

  @override
  String get failoverReasonPacketLoss =>
      'The connection became unstable — switched to a backup channel';

  @override
  String get failoverReasonBlocked =>
      'The channel was blocked — switched to stealth';

  @override
  String get failoverReasonHandshake =>
      'The channel could not be established — trying another';

  @override
  String get failoverReasonManual => 'Manual switch';

  @override
  String get failoverReasonNetworkChange =>
      'Network changed — adapted connection to carrier';

  @override
  String failoverSwitchedTo(String protocol) {
    return 'Switching to $protocol…';
  }

  @override
  String get connectionErrorNodeMissing =>
      'No server selected. Pick one from the list.';

  @override
  String get connectionErrorConnectFailed =>
      'Could not connect. Check your internet or pick another server.';

  @override
  String get connectionErrorSwitchFailed =>
      'Could not switch the server or channel. The previous tunnel is still active — try another server.';

  @override
  String get connectionErrorCoreUnavailable =>
      'This Fetu build cannot turn on the VPN. Install Fetu from an official source.';

  @override
  String get connectionErrorCoreIntegrityFailed =>
      'Fetu could not verify the network engine files. Reinstall Fetu from an official source.';

  @override
  String get connectionErrorElevationRequired =>
      'Run Fetu as administrator: it is needed for the network adapter';

  @override
  String get connectionErrorDnsUnsupported =>
      'The network engine does not support the selected DNS. Open Settings → DNS and use an https://, tls:// or h3:// address';

  @override
  String get connectionErrorRulesUnsupported =>
      'This Fetu build does not support the current routing rules. Simplify the rules or choose another build in Settings.';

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
  String get connectionStagePreparing => 'Preparing connection';

  @override
  String get connectionStageSecuring => 'Connecting…';

  @override
  String get connectionStageHint =>
      'Usually a few seconds. You can pick another server right away.';

  @override
  String get connectionStageDisconnectingHint =>
      'Please wait, finishing disconnecting.';

  @override
  String get connectionStageSwitchingHint =>
      'Protection stays on while the new server is checked.';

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
  String get connectionErrorDisconnectFailed =>
      'Could not disconnect. Try again.';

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
  String get ruleTypeProcess => 'Desktop app';

  @override
  String get ruleTypeProcessHint => 'e.g. steam.exe';

  @override
  String get ruleActionProxy => 'Via VPN';

  @override
  String get ruleActionDirect => 'Direct';

  @override
  String get ruleActionBlock => 'Block';

  @override
  String get ruleActionServer => 'Via server';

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
      'RU resources go direct, outside the tunnel';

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
  String get splitErrorInvalidProcess =>
      'A process name is expected, e.g. steam.exe';

  @override
  String get splitErrorInvalidPathPattern => 'Invalid app folder pattern';

  @override
  String get splitErrorInvalidCidr =>
      'Invalid IP/CIDR (example: 192.168.1.0/24)';

  @override
  String get splitErrorReloadFailed =>
      'Rules were saved, but could not be applied to the active connection';

  @override
  String get splitErrorRulesAfterReconnect =>
      'Rules saved. They take effect after you reconnect: the current connection cannot apply them';

  @override
  String get splitErrorRulesUnsupportedByCore =>
      'Rules saved, but the VPN will not connect with them: the engine you picked cannot apply them. Choose another engine in Settings or remove these rules';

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
      'Paste the link from your provider or scan a QR code.';

  @override
  String get subDialogFieldLabel => 'Subscription URL';

  @override
  String get subDialogFieldHint => 'https://provider.example/sub';

  @override
  String get subDialogLoad => 'Load';

  @override
  String get subPasteAndLoad => 'Paste & load';

  @override
  String get subPasteTooltip => 'Paste from clipboard';

  @override
  String get subScanQrButton => 'Scan QR code';

  @override
  String get subFileButton => 'Open file';

  @override
  String get subFileInvalid => 'No subscription link found in the file.';

  @override
  String get subTvShareButton => 'Receive from phone via QR';

  @override
  String get subQrScannerTitle => 'QR code scanner';

  @override
  String get subQrScannerHint =>
      'Point the camera at a subscription QR code or your TV screen';

  @override
  String get subQrInvalid =>
      'This QR code does not contain a subscription link';

  @override
  String get subQrCameraDenied =>
      'Camera access is required. Please enable it in settings.';

  @override
  String get subTvReceiveTitle => 'Receive from phone via QR';

  @override
  String get subTvReceiveHint => 'Open Fetu on your phone and scan this code.';

  @override
  String get subTvReceiveWaiting => 'Waiting for subscription from phone…';

  @override
  String get subTvReceiveNoNetwork =>
      'Connect this device to your home Wi-Fi or wired network';

  @override
  String get subTvSendTitle => 'Send to TV';

  @override
  String get subTvSendHint =>
      'Choose a subscription for your TV or paste a separate key.';

  @override
  String subTvTargetAddress(String address) {
    return 'TV address: $address';
  }

  @override
  String get subTvTargetPublicWarning =>
      'This address is not in your home network. Send only if you are sure it is your TV.';

  @override
  String get subImportLinkLookalikeWarning =>
      'Warning: the address contains unusual characters and may imitate another site. Add only if you trust the source.';

  @override
  String get subTvSendOtherUrl => 'Send another link';

  @override
  String get subTvSendOneDeviceNote =>
      'If your provider limits keys to 1 device, paste a separate key for your TV.';

  @override
  String get subTvIssueNewTitle => 'Issue a separate key for this device';

  @override
  String get subTvIssueNewHint =>
      'Uses a free slot of your plan. It has its own settings and traffic stats, and works on one device only.';

  @override
  String get subTvDeviceNameLabel => 'Device name';

  @override
  String get subTvDeviceNameHint => 'For example: Living room TV';

  @override
  String get subTvNoFreeSlot =>
      'All plan slots are taken. Choose a device to replace.';

  @override
  String get subTvPickReplace => 'Choose a device to replace';

  @override
  String get subTvIssueNotAllowed =>
      'This key cannot add devices. Open the app with the plan owner key.';

  @override
  String get subTvIssueUnavailable =>
      'Could not get a key for the new device. Check your connection and try again.';

  @override
  String get subTvSendButton => 'Send to TV';

  @override
  String get subTvSendSuccess => 'Subscription sent to TV';

  @override
  String get subImportLinkTitle => 'Add subscription?';

  @override
  String subImportLinkBody(String host) {
    return 'This link came from outside Fetu. Subscription address: $host';
  }

  @override
  String get subImportLinkConfirm => 'Add';

  @override
  String get subImportLinkAdded => 'Subscription added';

  @override
  String get subTvSendUnreachable =>
      'TV is unreachable. Make sure your phone and TV are on the same Wi-Fi network.';

  @override
  String get subTvSendRejected =>
      'The TV rejected the link. Check the URL and try again.';

  @override
  String get subClipboardEmpty => 'No subscription link in the clipboard';

  @override
  String get subCopiedSafely => 'Copied';

  @override
  String get subLinkCopiedSafely =>
      'Link copied. Keep it private like an access key.';

  @override
  String get subTooltipRefreshShort => 'Refresh';

  @override
  String get subTooltipRemoveShort => 'Remove';

  @override
  String get subTooltipMoreActions => 'More actions';

  @override
  String get subActionRemove => 'Remove subscription';

  @override
  String get subTooltipAddShort => 'Add';

  @override
  String get subUrlEmpty => 'Enter the subscription URL';

  @override
  String get subUrlScheme => 'Only https:// links are supported';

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
  String get unitKilobytes => 'KB';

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
  String get subErrorSignatureRequired =>
      'The update arrived without a signature. Re-import the subscription using a fresh link from your provider.';

  @override
  String get subBundleUnsupportedParameters =>
      'This subscription file uses unsupported encryption parameters.';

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
  String get reportCopy => 'Copy';

  @override
  String get reportShare => 'Share';

  @override
  String get reportCopied => 'Report copied';

  @override
  String get reportNote =>
      'The report contains no server addresses or other private information';

  @override
  String get tunnelModeMock => 'mock';

  @override
  String reportLineGenerated(String date) {
    return 'Report of $date';
  }

  @override
  String reportLineApp(String version) {
    return 'App: Fetu $version';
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
  String reportLineCoreChoices(String entries) {
    return 'Core choices: $entries';
  }

  @override
  String coreJournalEntry(String core, String reason, int count) {
    return '$core ($reason): $count';
  }

  @override
  String get routingSectionMode => 'What goes through VPN?';

  @override
  String get routingTabApps => 'Apps';

  @override
  String get routingTabSites => 'Sites';

  @override
  String get routingTabLists => 'Lists';

  @override
  String get routingAppsHintExcept =>
      'Set exceptions for specific apps — they override your mode and lists.';

  @override
  String get routingAppsHintOnly =>
      'Pick apps to send via VPN. All other apps connect directly.';

  @override
  String get routingSitesHintExcept =>
      'Check a site or add a custom rule that overrides your general mode.';

  @override
  String get routingSitesHintOnly =>
      'Add sites that should go through VPN. All others go direct.';

  @override
  String routingSummaryExceptions(int count) {
    return 'Exceptions: $count';
  }

  @override
  String get routingStrictNote =>
      'Full protection is on: all internet goes through the VPN in any mode.';

  @override
  String get routingModeGlobalTitle => 'Everything via VPN';

  @override
  String get routingModeGlobalDesc => 'All your internet is protected';

  @override
  String get routingModeSmartTitle => 'All except local';

  @override
  String get routingModeSmartDesc => 'Banks and local sites go direct';

  @override
  String get routingModeSelectiveTitle => 'Only selected';

  @override
  String get routingModeSelectiveDesc => 'Only what you choose goes via VPN';

  @override
  String get routingModeGlobalShort => 'All';

  @override
  String get routingModeSmartShort => 'Except local';

  @override
  String get routingModeSelectiveShort => 'Selected';

  @override
  String routingModeEnabledNotice(String mode) {
    return 'Switched to “$mode”';
  }

  @override
  String get routingModeRefreshHint =>
      'Refresh open pages and apps to see the change.';

  @override
  String get providersRefreshDone => 'Subscriptions updated';

  @override
  String providersRefreshPartial(int updated, int total) {
    return '$updated of $total updated';
  }

  @override
  String get providersRefreshFailed => 'Couldn\'t update subscriptions';

  @override
  String get providersRefreshFailedHint =>
      'Check your connection and try again.';

  @override
  String get providersRefreshEmpty => 'Nothing to update';

  @override
  String get providersRefreshEmptyHint =>
      'No update links for these subscriptions.';

  @override
  String providersRefreshWithHealth(int reachable, int total) {
    return 'Updated · $reachable of $total';
  }

  @override
  String get serverHealthCheckAction => 'Check servers';

  @override
  String get serverHealthCheckingShort => 'Checking servers…';

  @override
  String serverHealthCheckingCount(int count) {
    return 'Checking: $count';
  }

  @override
  String serverHealthChecking(int done, int total) {
    return 'Checking servers… $done of $total';
  }

  @override
  String serverHealthReachable(int count) {
    return 'Answering: $count';
  }

  @override
  String serverHealthUnreachable(int count) {
    return 'Not answering: $count';
  }

  @override
  String serverHealthUnsupported(int count) {
    return 'Not checked: $count';
  }

  @override
  String get serverHealthNoticeTitle => 'Server check';

  @override
  String serverHealthNoticeSummary(
      int reachable, int total, int unreachable, int unsupported) {
    return 'Answering: $reachable of $total. Not answering: $unreachable. Not checked: $unsupported.';
  }

  @override
  String get serverHealthLegendHint =>
      'A green dot means the server answers; a red dot means it does not.';

  @override
  String get serverHealthNodeReachable => 'Server answers';

  @override
  String get serverHealthNodeUnreachable => 'Server does not answer';

  @override
  String get serverHealthNodeUnsupported => 'Cannot check without connecting';

  @override
  String get serverHealthNodeChecking => 'Checking server';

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
  String routingRegionalDirectTitle(String region) {
    return '$region — open directly';
  }

  @override
  String get routingRegionalDirectDesc =>
      'Local sites and services work without VPN. Everything else goes through VPN.';

  @override
  String get routingRegionalDirectDescApps =>
      'Sites and apps work without VPN. Everything else goes through VPN.';

  @override
  String get routingRegionalDirectReady => 'Full lists are downloaded';

  @override
  String get routingRegionalDirectPending =>
      'Lists download automatically after VPN connects';

  @override
  String get routingRegionalDirectDownloading => 'Downloading lists…';

  @override
  String get routingRegionalDirectFailed =>
      'Lists will download on the next VPN connection';

  @override
  String get routingRegionalDirectOff => 'Off: all traffic goes through VPN';

  @override
  String routingRegionalDirectAppsCount(int count) {
    return 'Apps going directly: $count';
  }

  @override
  String get routingRegionalDirectVpnVisible =>
      'Some apps may still see that the VPN is on.';

  @override
  String get routingPackFilesTitle => 'Files:';

  @override
  String routingPackRegionTitle(String region) {
    return 'Local sites & banks ($region) — direct';
  }

  @override
  String get routingPackRegionDesc =>
      'GitHub · RoscomVPN & SagerNet (banks & local services)';

  @override
  String get routingPackAdsTitle => 'Ads & trackers blocker';

  @override
  String get routingPackAdsDesc => 'Blocks intrusive ads and tracking domains';

  @override
  String get routingPackAiTitle => 'AI services — via VPN';

  @override
  String get routingPackAiDesc => 'GitHub · SagerNet (ChatGPT, Claude, Gemini)';

  @override
  String get routingPackStreamingTitle => 'Video & social — via VPN';

  @override
  String get routingPackStreamingDesc =>
      'GitHub · SagerNet (YouTube, Instagram, Discord)';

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
  String get routingQuickInputHint => 'Find or add site (sber.ru, youtube)';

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
  String get routingProviderSuggestionTitle =>
      'Your provider suggests different split tunneling settings. Apply them?';

  @override
  String get routingProviderSuggestionApply => 'Apply provider settings';

  @override
  String get routingProviderSuggestionKeep => 'Keep mine';

  @override
  String routingRulesSkippedOnLoad(int count) {
    return 'Could not read some saved rules: $count entries were skipped or fixed. Please review your rule list.';
  }

  @override
  String routingInlineLimitOverflow(int dropped, int limit) {
    return 'Some rules did not fit the limit: $dropped entries skipped (limit $limit). Shorten the list or turn off some rules.';
  }

  @override
  String get routingEmptyExceptions => 'Nothing here yet. Add a site above.';

  @override
  String get networkRoamingTitle => 'Networks & roaming';

  @override
  String get networkRoamingSubtitle => 'Smart network switching';

  @override
  String get networkRoamingAutoNote =>
      'Fetu picks the network, channel and MTU on its own';

  @override
  String get networkKindShortWifi => 'Wi-Fi';

  @override
  String get networkKindShortCellular => 'Mobile';

  @override
  String get networkKindShortEthernet => 'Ethernet';

  @override
  String get networkKindShortOther => 'Network';

  @override
  String get networkKindShortNone => 'Offline';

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
  String get networkRoamingTrustedTitle => 'Trust current network';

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
  String get networkRoamingMtuAuto => 'Auto';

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
  String get appNameFull => 'Fetu';

  @override
  String get settingsAboutCoreTitle => 'Network core';

  @override
  String get settingsAboutProtocolsTitle => 'Protocols';

  @override
  String get aboutTermsTitle => 'Terms of Use';

  @override
  String get aboutPrivacyTitle => 'Privacy Policy';

  @override
  String get legalLinkUnavailable =>
      'Could not open the document in a browser.';

  @override
  String get subscriptionDisclosureTitle => 'Subscription data';

  @override
  String get subscriptionDisclosureBody =>
      'When loading or updating, Fetu sends the provider your subscription link, a random install ID, and OS version.';

  @override
  String get subscriptionDisclosureConfirm => 'Allow';

  @override
  String get vpnDisclosureTitle => 'How the VPN works';

  @override
  String get vpnDisclosureBody =>
      'Android VPN routes traffic through your chosen server. The provider sees your IP; your history isn’t sent to the developer.';

  @override
  String get vpnDisclosureConfirm => 'Continue';

  @override
  String get aboutLicensesTitle => 'Open-source licenses';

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
  String get settingsSplitTitle => 'Split tunneling';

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
  String get settingsSubAutoUpdateSubtitle => 'Updates servers itself';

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

  @override
  String get connectionErrorKillSwitchActive =>
      'VPN dropped — internet paused to protect your IP.';

  @override
  String get connectionErrorKillSwitchUnavailable =>
      'Could not turn on network blocking. Reconnect or check the system VPN settings.';

  @override
  String get connectionErrorOperatorRestricted =>
      'Your network is only letting part of the internet through right now. This is not a Fetu fault: try Wi‑Fi or another entry point if your provider offers one.';

  @override
  String get connectionErrorChannelsExhausted =>
      'All channels of this server stopped responding. Reconnect or pick another server.';

  @override
  String get killSwitchBannerTitle => 'Internet stopped for your safety';

  @override
  String get killSwitchBannerSubtitle =>
      'The VPN dropped unexpectedly, so internet is off — your real IP won\'t leak. Reconnect or turn protection off.';

  @override
  String get killSwitchBannerUnlockAction => 'Disconnect & unlock network';

  @override
  String get settingsKillSwitchTitle => 'Leak protection';

  @override
  String get settingsKillSwitchSubtitle => 'Stops internet if the VPN drops';

  @override
  String get settingsKillSwitchNeedsService =>
      'Needs the “For all users” install — run the Fetu installer again';

  @override
  String get settingsKillSwitchServiceUnavailable =>
      'Fetu service is not responding. Restart the app or the computer';

  @override
  String get settingsKillSwitchUnsupportedPlatform =>
      'Not supported on this platform';

  @override
  String get settingsKillSwitchForcedHint => 'Enabled by Maximum mode';

  @override
  String get settingsKillSwitchToggleTitle => 'Block network without VPN';

  @override
  String get settingsKillSwitchChangePending => 'Applying setting…';

  @override
  String get settingsKillSwitchChangeFailed =>
      'Could not change the network block. Try again.';

  @override
  String get settingsKillSwitchSystemTitle => 'If the phone closes Fetu';

  @override
  String get settingsKillSwitchSystemShortLocked => 'On';

  @override
  String get settingsKillSwitchSystemShortPartial => 'Partial';

  @override
  String get settingsKillSwitchSystemShortOff => 'Off';

  @override
  String get settingsKillSwitchSystemHintLocked =>
      'On · stays protected even if Fetu is closed';

  @override
  String get settingsKillSwitchSystemHintAlwaysOn =>
      'Partial · turn on “Block without VPN” in Android';

  @override
  String get settingsKillSwitchSystemHintOff =>
      'Off · protects only while Fetu is running';

  @override
  String get settingsKillSwitchSystemAppBypassTitle => 'Direct apps';

  @override
  String get settingsKillSwitchSystemAppBypassValue => 'Will stop working';

  @override
  String get networkRoamingCaptiveAutoPauseTitle => 'Auto-pause on Wi-Fi login';

  @override
  String get networkRoamingCaptiveAutoPauseDesc =>
      'VPN pauses on Wi-Fi sign-in pages and resumes by itself';

  @override
  String get captiveBannerTitle => 'Wi-Fi login required';

  @override
  String captiveBannerNamedTitle(String ssid) {
    return 'Wi-Fi \"$ssid\" requires login';
  }

  @override
  String get captiveBannerSubtitleNeedPause =>
      'Sign-in pages cannot load while VPN is active. Pause protection briefly to complete login.';

  @override
  String get captiveBannerSubtitleKillSwitch =>
      'Kill Switch is enabled. Tap below to temporarily pause protection so you can sign in to Wi-Fi.';

  @override
  String get captiveBannerActionPause => 'Pause VPN & sign in';

  @override
  String get captiveBannerSubtitleSystemLockdown =>
      'Android blocks Wi-Fi sign-in outside the VPN. Open system VPN settings to manage the block.';

  @override
  String get captiveBannerActionVpnSettings => 'VPN settings';

  @override
  String get captiveBannerSubtitlePaused =>
      'VPN is paused for Wi-Fi login — protection will resume automatically once access opens.';

  @override
  String get captiveBannerActionResume => 'Resume VPN';

  @override
  String get captiveBannerDismiss => 'Dismiss';

  @override
  String get settingsDnsTitle => 'DNS & filtering';

  @override
  String get settingsDnsSubtitle => 'Ads and tracking filter';

  @override
  String get dnsSheetTitle => 'DNS Servers & Protection';

  @override
  String get dnsSheetSubtitle =>
      'Hides the sites you visit from your provider and foreign Wi-Fi';

  @override
  String get dnsActiveCardLabel => 'Currently active';

  @override
  String dnsFallbackSummary(String name) {
    return 'Backup: $name';
  }

  @override
  String get dnsSourceSubscription => 'Using subscription DNS';

  @override
  String get dnsSourceUser => 'Your choice';

  @override
  String get dnsSourceCustom => 'Your address';

  @override
  String get dnsSourceBadgeSubscription => 'From subscription';

  @override
  String get dnsFallbackAutoTag => 'auto';

  @override
  String get dnsJurisdictionUs => 'USA';

  @override
  String get dnsJurisdictionCh => 'Switzerland';

  @override
  String get dnsJurisdictionCy => 'Cyprus';

  @override
  String get dnsJurisdictionCa => 'Canada';

  @override
  String get dnsJurisdictionEu => 'European Union';

  @override
  String get dnsJurisdictionGr => 'Greece';

  @override
  String get dnsJurisdictionRu => 'Russia';

  @override
  String get dnsJurisdictionAt => 'Austria';

  @override
  String get dnsJurisdictionDk => 'Denmark';

  @override
  String get dnsJurisdictionDe => 'Germany';

  @override
  String get dnsJurisdictionRuEu => 'Russia / EU';

  @override
  String get dnsJurisdictionOwn => 'Yours';

  @override
  String dnsSubscriptionPresentOverridden(String name) {
    return 'The subscription has its own DNS ($name), but your choice is used now.';
  }

  @override
  String dnsSubscriptionPresentActive(String name) {
    return 'Using the subscription\'s DNS ($name). Switch the mode above to use your own.';
  }

  @override
  String get dnsConflictTitle => 'Which DNS wins';

  @override
  String get dnsConflictAlwaysUser => 'My choice';

  @override
  String get dnsConflictAlwaysUserHint => 'Always use the server picked below';

  @override
  String get dnsConflictSubscriptionFirst => 'From subscription';

  @override
  String get dnsConflictSubscriptionFirstHint =>
      'Use the subscription\'s DNS when it has one, otherwise the one picked below';

  @override
  String get dnsCategoryAll => 'All';

  @override
  String get dnsCategoryGeneral => 'Fast';

  @override
  String get dnsCategoryAdblock => 'Ad-block';

  @override
  String get dnsCategorySecurity => 'Security';

  @override
  String get dnsCategoryFamily => 'Family';

  @override
  String get dnsCategoryRegional => 'Independent';

  @override
  String get dnsCategoryCustom => 'Custom / NextDNS';

  @override
  String get dnsBadgeNoLogs => 'No logs';

  @override
  String get dnsBadgeAdBlock => 'Ad-block';

  @override
  String get dnsBadgeSecurity => 'Malware guard';

  @override
  String get dnsBadgeFamilySafe => 'Family safe';

  @override
  String get dnsBadgeFast => 'Fast';

  @override
  String get dnsBadgeDnssec => 'Anti-spoofing';

  @override
  String get dnsBadgeCensorFree => 'Unfiltered';

  @override
  String get dnsNextDnsIdLabel => 'NextDNS Profile ID';

  @override
  String get dnsNextDnsIdHint =>
      'For example: a1b2c3 (from my.nextdns.io dashboard)';

  @override
  String get dnsNextDnsInvalidId =>
      'Enter a valid NextDNS profile ID (4–24 alphanumeric characters)';

  @override
  String get dnsCustomAddressLabel => 'DNS Address (DoH / DoT / DoQ / IP)';

  @override
  String get dnsCustomAddressHint =>
      'https://dns.example.com/dns-query or tls://... or IP';

  @override
  String get dnsCustomInvalidAddress =>
      'Enter a valid https://, tls://, quic://, h3:// URI or IPv4/IPv6 address';

  @override
  String get dnsCustomApply => 'Apply';

  @override
  String get dnsProviderFromSubscription => 'Subscription DNS';

  @override
  String get dnsVariantStandard => 'Standard';

  @override
  String get dnsVariantDefault => 'Default';

  @override
  String get dnsVariantUnfiltered => 'Non-filtering';

  @override
  String get dnsVariantAdblock => 'Ad-blocking';

  @override
  String get dnsVariantSecurity => 'Security';

  @override
  String get dnsVariantFamily => 'Family';

  @override
  String get dnsVariantAdult => 'Adult filter';

  @override
  String get dnsVariantSecured => 'Secured';

  @override
  String get dnsVariantEcs => 'Fast near you';

  @override
  String get dnsVariantHome => 'Home';

  @override
  String get dnsVariantBasic => 'Basic';

  @override
  String get dnsVariantSafe => 'Safe';

  @override
  String get dnsVariantProtective => 'Protective (EU)';

  @override
  String get dnsVariantProfile => 'Custom profile';

  @override
  String get dnsVariantCustom => 'Custom URL';

  @override
  String get dnsDescCloudflareStandard => 'Very fast, no filtering, no logs.';

  @override
  String get dnsDescAdguardUnfiltered =>
      'From AdGuard: fast and secure, no filtering.';

  @override
  String get dnsDescGoogleDns => 'Fast Google DNS with anti-spoofing.';

  @override
  String get dnsDescQuad9Unsecured => 'Swiss non-profit. No blocking, no logs.';

  @override
  String get dnsDescControlDP0 => 'Free Control D DNS. No filters or logs.';

  @override
  String get dnsDescDns4EuUnfiltered =>
      'European independent DNS. No filtering or logs.';

  @override
  String get dnsDescAdguardDefault => 'Blocks ads and tracking in all apps.';

  @override
  String get dnsDescControlDP2 =>
      'Blocks ads, tracking and malicious sites. No signup.';

  @override
  String get dnsDescLibreDnsNoads =>
      'Independent open European DNS. Blocks ads and tracking.';

  @override
  String get dnsDescDns4EuNoads =>
      'European DNS: blocks ads and dangerous sites.';

  @override
  String get dnsDescRethinkDns =>
      'Open-source private DNS. Blocks ads and trackers.';

  @override
  String get dnsDescQuad9Secured =>
      'Swiss non-profit. Blocks malware and phishing.';

  @override
  String get dnsDescQuad9Ecs =>
      'Like Quad9 Secured, but picks servers closer to you.';

  @override
  String get dnsDescCloudflareSecurity =>
      'Very fast DNS. Blocks malware and phishing.';

  @override
  String get dnsDescControlDP1 =>
      'Free Control D. Blocks dangerous and infected sites.';

  @override
  String get dnsDescOpenDnsHome =>
      'Cisco DNS, proven for years. Blocks phishing.';

  @override
  String get dnsDescCleanBrowsingSecurity =>
      'Security DNS: blocks malware, miners and phishing.';

  @override
  String get dnsDescDns4EuProtective =>
      'European DNS with cyber-threat protection.';

  @override
  String get dnsDescYandexSafe =>
      'Fast in Russia and CIS. Blocks phishing and fakes.';

  @override
  String get dnsDescAdguardFamily =>
      'Blocks ads and 18+ sites, enables safe search for kids.';

  @override
  String get dnsDescCloudflareFamily =>
      'Blocks malicious sites and adult content.';

  @override
  String get dnsDescCleanBrowsingFamily =>
      'Strict filter: 18+, proxies and safe search.';

  @override
  String get dnsDescCleanBrowsingAdult =>
      'Blocks adult content and malicious sites.';

  @override
  String get dnsDescControlDFamily => 'Blocks ads, malware and 18+ sites.';

  @override
  String get dnsDescOpenDnsFamily =>
      'Cisco family DNS: blocks 18+ and phishing sites.';

  @override
  String get dnsDescYandexFamily =>
      'Blocks ads and 18+ sites, enables safe search.';

  @override
  String get dnsDescDigitaleGesellschaft =>
      'Swiss non-profit. No logs and no blocking.';

  @override
  String get dnsDescAppliedPrivacy =>
      'Austrian independent DNS. No filtering or data collection.';

  @override
  String get dnsDescUncensoredDns =>
      'Danish independent DNS. No filtering or logs.';

  @override
  String get dnsDescDnsSb => 'Independent: no logs, no filtering.';

  @override
  String get dnsDescLibreDnsStandard =>
      'European community DNS. No filtering, no logs.';

  @override
  String get dnsDescYandexBasic => 'Fast DNS for Russia and CIS. No filtering.';

  @override
  String get dnsDescComssOne => 'Regional DNS: blocks ads and threats.';

  @override
  String get dnsDescNextDns => 'Your profile: paste the ID from my.nextdns.io.';

  @override
  String get dnsDescCustom => 'Your address: DoH, DoT, DoQ or IP.';

  @override
  String get commonClose => 'Close';

  @override
  String get trayShowWindow => 'Open Fetu';

  @override
  String get trayQuit => 'Quit';

  @override
  String get settingsSectionDesktop => 'SYSTEM & STARTUP';

  @override
  String get settingsDesktopAutostartTitle => 'Autostart';

  @override
  String get settingsDesktopAutostartSubtitle =>
      'Starts at login; closing goes to tray';

  @override
  String get settingsDesktopAutostartFailed =>
      'Could not update launch at login';

  @override
  String get actionClear => 'Clear';

  @override
  String get subQrToggleTorch => 'Toggle flashlight';

  @override
  String get startupRecoveryTitle => 'Could not load app storage';

  @override
  String get startupRecoverySubtitle =>
      'The local settings file is corrupted or locked by another process.';

  @override
  String get startupRecoveryErrorLabel => 'Technical code';

  @override
  String get startupRecoveryRetry => 'Retry launch';

  @override
  String get startupRecoveryReset => 'Reset settings cache';

  @override
  String get startupRecoveryResetNote =>
      'Subscriptions and keys in secure storage will be kept.';

  @override
  String get diagnosticsCoreLogSection => 'Event log';

  @override
  String get diagnosticsCoreLogSubtitle => 'No IPs, domains, or keys';

  @override
  String get diagnosticsStartupWarningsTitle => 'Startup warnings';

  @override
  String get diagnosticsCoreLogEmpty => 'No core events or warnings yet';

  @override
  String get diagnosticsCoreLogRefresh => 'Refresh log';

  @override
  String get diagnosticsCoreLogCopy => 'Copy log';

  @override
  String get diagnosticsCoreLogCopied => 'Sanitized log copied';

  @override
  String reportLineStartupWarnings(String warnings) {
    return 'Startup warnings: $warnings';
  }

  @override
  String get reportSectionCoreLogs => 'Core log (sanitized):';

  @override
  String get settingsUpdateCheckButton => 'Check for updates';

  @override
  String get settingsUpdateOpenPlay => 'Updates in Google Play';

  @override
  String get settingsUpdateChecking => 'Checking version…';

  @override
  String get settingsUpdateUpToDate => 'You have the latest version';

  @override
  String settingsUpdateAvailable(String version) {
    return 'Version $version is available';
  }

  @override
  String get settingsUpdateDownload => 'Download update';

  @override
  String get settingsUpdateError => 'Could not check for updates';

  @override
  String get settingsUpdateOpenReleases => 'Open releases page';

  @override
  String get subTooltipCabinet => 'Account & plan';

  @override
  String get subCabinetFallbackSummary => 'Subscription summary';

  @override
  String subCabinetNodesCount(int count) {
    return 'Servers in subscription: $count';
  }

  @override
  String subTrafficResetAt(String date) {
    return 'Traffic resets $date';
  }

  @override
  String get subManageDevicesAction => 'Devices';

  @override
  String get subRenewAction => 'Renew';

  @override
  String get subOpenLinkFailed => 'Could not open link';

  @override
  String get settingsLanBypassTitle => 'Local network';

  @override
  String get settingsLanBypassSubtitle => 'Router and printer — direct, no VPN';

  @override
  String get settingsIpv6Title => 'Modern addresses (IPv6)';

  @override
  String get settingsIpv6Subtitle =>
      'IPv6 leaks are already blocked. Turn on only if a site won\'t open';

  @override
  String get settingsIpv6LockedStrict => 'Disabled by Maximum mode';

  @override
  String get settingsAutoConnectTitle => 'Auto-connect';

  @override
  String get settingsAutoConnectSubtitle => 'Connect VPN on launch';

  @override
  String get settingsAutoConnectOff => 'Manual';

  @override
  String get settingsAutoConnectOnLaunchLabel => 'On launch';

  @override
  String get settingsAutoConnectUntrustedLabel => 'Untrusted Wi-Fi';

  @override
  String get settingsAutoConnectBothLabel => 'Launch & Wi-Fi';

  @override
  String get settingsAutoConnectLaunchTitle => 'When app opens';

  @override
  String get settingsAutoConnectLaunchHint =>
      'Connect to the last server right away';

  @override
  String get settingsAutoConnectUntrustedTitle => 'On untrusted Wi-Fi networks';

  @override
  String get settingsAutoConnectUntrustedHint =>
      'VPN turns on in any unfamiliar Wi-Fi';

  @override
  String networkRoamingTrustedHint(String name) {
    return 'Skip auto-connect on this network ($name)';
  }

  @override
  String get networkRoamingNoNetwork => 'No active network';

  @override
  String get networkRoamingMtuTitle => 'Custom MTU';

  @override
  String networkRoamingMtuValue(int mtu) {
    return '$mtu bytes';
  }

  @override
  String get networkRoamingMtuHint =>
      'Lower if pages stall on cellular networks';

  @override
  String get settingsAppsSplitTitle => 'Per-app routing';

  @override
  String get settingsAppsSplitSubtitle => 'Choose which apps use VPN';

  @override
  String settingsAppsSplitCount(int count) {
    return '$count rules';
  }

  @override
  String get appsPickerTitle => 'Apps (Android)';

  @override
  String get appsPickerSearchHint => 'Search apps…';

  @override
  String get appsPickerShowSystem => 'System';

  @override
  String get appsPickerLoading => 'Loading installed apps…';

  @override
  String get appsPickerEmpty => 'No matching apps found';

  @override
  String get appsPickerStateDefault => 'Follow mode';

  @override
  String get appsPickerActionProxy => 'Via VPN';

  @override
  String get appsPickerActionDirect => 'Direct';

  @override
  String get appsPickerActionBlock => 'Block';

  @override
  String get appsPickerActionServer => 'Via server';

  @override
  String get appsPickerActionServerTitle => 'Via server…';

  @override
  String get appsPickerActionServerHint =>
      'Always via the selected server, separately from the rest of the VPN';

  @override
  String get appsPickerServerPickTitle => 'Which server?';

  @override
  String get appsPickerServerEmpty =>
      'No servers can be pinned. Add or refresh a subscription.';

  @override
  String get appsPickerServerUnavailable => 'Server unavailable';

  @override
  String get appsPickerServerUnavailableHint =>
      'The node is gone from the subscription or unsupported. The app waits and goes offline until you pick another server.';

  @override
  String get appsPickerServerStrictHint =>
      'Custom server selection is ignored in Full Protection mode';

  @override
  String get appsPickerActionDefault => 'Reset';

  @override
  String get appsPickerGooglePlayNote =>
      'Shows installed apps with network access (Google Play compliant).';

  @override
  String get strictIsolationTooltip => 'Protection & privacy';

  @override
  String get settingsStrictIsolationTitle => 'Full protection';

  @override
  String get settingsStrictIsolationSubtitle =>
      'All internet through VPN only. Turns on all three protections';

  @override
  String get strictIsolationStatusActive => 'Active';

  @override
  String get strictIsolationStatusOff => 'Off';

  @override
  String get strictIsolationToggleTitle => 'Full protection';

  @override
  String get strictIsolationToggleHint =>
      'All internet goes through the VPN, no exceptions';

  @override
  String get strictIsolationNoticePendingHint =>
      'Protection starts when you connect the VPN.';

  @override
  String get strictIsolationNoticeOffHint =>
      'Your routing rules are active again.';

  @override
  String get strictIsolationBlockLanTitle => 'Hide from Wi-Fi devices';

  @override
  String get strictIsolationBlockLanHint =>
      'Printers and TVs are hidden; home internet keeps working';

  @override
  String get strictIsolationPinIpTitle => 'Watch your address';

  @override
  String get strictIsolationPinIpHint =>
      'Stops internet if your address or country changes';

  @override
  String get strictIsolationStatusOffTitle => 'Standard protection';

  @override
  String get strictIsolationStatusOffHint =>
      'Your home network and rules work as usual';

  @override
  String get protectionStatusKillSwitchTitle => 'Network blocking is on';

  @override
  String get protectionStatusKillSwitchHint =>
      'If the VPN drops, internet stops at once';

  @override
  String get protectionStatusKillSwitchHoldTitle =>
      'Internet stopped for your safety';

  @override
  String get protectionStatusKillSwitchHoldHint =>
      'The VPN dropped. Reconnect to a server or turn protection off below';

  @override
  String get protectionSummaryNormal => 'Standard';

  @override
  String get protectionSummaryStrict => 'Full protection';

  @override
  String get protectionSummaryIpv6Off => 'IPv6 off';

  @override
  String get protectionSummaryIpv6On => 'IPv6 on';

  @override
  String get protectionEnvExitTitle => 'Address & environment check';

  @override
  String get protectionEnvDisconnectedHint =>
      'Connect to VPN to inspect exit IP and environment';

  @override
  String get protectionEnvConnectedHint =>
      'IP type, time zone, and device language — tap to inspect';

  @override
  String get protectionEnvExitCheck => 'Check';

  @override
  String get protectionEnvIpPinned => 'IP pinned';

  @override
  String get protectionEnvIpResidential => 'Residential IP';

  @override
  String get protectionEnvIpIsp => 'ISP IP';

  @override
  String get protectionEnvIpDatacenter => 'Data center';

  @override
  String get protectionEnvIpUnknown => 'IP type unknown';

  @override
  String protectionEnvTzMatch(String offset) {
    return 'TZ $offset ✓';
  }

  @override
  String protectionEnvTzMismatch(String offset, String country) {
    return 'TZ $offset ≠ $country';
  }

  @override
  String protectionEnvLangMatch(String lang) {
    return 'Lang $lang ✓';
  }

  @override
  String protectionEnvLangMismatch(String lang, String country) {
    return 'Lang $lang ≠ $country';
  }

  @override
  String get routingBypassLanStrictHint =>
      'Controlled in “Protection & privacy”';

  @override
  String get strictIsolationStatusWaitingTitle => 'Full protection ready';

  @override
  String get strictIsolationStatusWaitingHint =>
      'Connect to the VPN — protection starts automatically';

  @override
  String get strictIsolationStatusCheckingTitle => 'Checking protection…';

  @override
  String get strictIsolationStatusCheckingHint => 'This takes a few seconds';

  @override
  String get strictIsolationStatusOkTitle => 'Full protection is on';

  @override
  String strictIsolationStatusOkHint(String exit) {
    return 'All traffic via VPN · $exit';
  }

  @override
  String get strictIsolationStatusWarnTitle => 'Protection is active';

  @override
  String get strictIsolationStatusWarnDeviceHint =>
      'Device time zone or language differs from the server country — not a leak';

  @override
  String get strictIsolationStatusWarnDatacenterHint =>
      'Data center server — some sites may ask for extra checks';

  @override
  String get strictIsolationStatusUnverifiedTitle => 'Full protection is on';

  @override
  String get strictIsolationStatusUnverifiedHint =>
      'Tap to check your address on the internet';

  @override
  String get strictIsolationStatusMismatchTitle => 'Address changed';

  @override
  String get strictIsolationStatusMismatchHint =>
      'Internet is stopped — confirm the new address';

  @override
  String get strictIsolationStatusMismatchDisconnectedHint =>
      'Tunnel stopped — confirm the new address';

  @override
  String get strictIsolationVerifyNow => 'Check again';

  @override
  String get strictIsolationMismatchTitle => 'Your internet address changed';

  @override
  String get strictIsolationDismissBanner => 'Dismiss notice';

  @override
  String strictIsolationMismatchSubtitle(String prev, String next) {
    return 'Was: $prev, now: $next. Internet is paused until you confirm the new address.';
  }

  @override
  String strictIsolationMismatchDisconnectedSubtitle(String prev, String next) {
    return 'Was: $prev, now: $next. The address changed, so the VPN stopped — confirm the new address.';
  }

  @override
  String get strictIsolationConfirmNewExit => 'Confirm new exit';

  @override
  String get cabinetStatusActive => 'Active';

  @override
  String get cabinetStatusExpired => 'Expired';

  @override
  String get cabinetStatusTrial => 'Trial';

  @override
  String get cabinetStatusLimited => 'Limited';

  @override
  String get cabinetStatusDisabled => 'Disabled';

  @override
  String get cabinetMetricTraffic => 'Traffic';

  @override
  String get cabinetMetricDevices => 'Devices';

  @override
  String get cabinetMetricExpires => 'Valid until';

  @override
  String get cabinetGroupCabinet => 'Account and bot';

  @override
  String get cabinetGroupSupport => 'Support';

  @override
  String get cabinetGroupSocial => 'Social networks';

  @override
  String get cabinetGroupDocs => 'Documents';

  @override
  String get cabinetGroupOther => 'Links';

  @override
  String get cabinetLinkConfirmTitle => 'Open site in browser?';

  @override
  String cabinetLinkConfirmBody(String host) {
    return '$host will open outside Fetu. Do not enter passwords or card details unless you trust this site.';
  }

  @override
  String get cabinetLinkConfirmIdn =>
      'Warning: the address has unusual characters — the site may imitate another one.';

  @override
  String get cabinetLinkOpen => 'Open';

  @override
  String get cabinetDevicesTitle => 'Devices';

  @override
  String get cabinetDevicesEmpty => 'No devices yet';

  @override
  String get cabinetDevicesManage => 'Manage devices';

  @override
  String get cabinetDeviceCurrent => 'This device';

  @override
  String cabinetDeviceLastSeen(String date) {
    return 'Last seen: $date';
  }

  @override
  String get cabinetDeviceRename => 'Rename';

  @override
  String get cabinetDeviceRenameTitle => 'Device name';

  @override
  String get cabinetDeviceRemove => 'Remove';

  @override
  String get cabinetDeviceRemoveTitle => 'Remove device?';

  @override
  String cabinetDeviceRemoveBody(String name) {
    return '\"$name\" will lose VPN access and the plan slot will be freed.';
  }

  @override
  String get cabinetDeviceAdd => 'Add device';

  @override
  String get cabinetDeviceAddHint =>
      'Creates a separate key for a TV or another device.';

  @override
  String get cabinetDeviceIssued => 'Key created';

  @override
  String get cabinetDeviceIssuedHint =>
      'Open this subscription link on the new device and do not share it.';

  @override
  String get cabinetDeviceCopyLink => 'Copy link';

  @override
  String get cabinetErrUnavailable =>
      'Service unavailable. Check your connection and retry.';

  @override
  String get cabinetErrNotAllowed => 'The provider did not allow this action.';

  @override
  String get cabinetErrNotFound => 'Device not found — refresh the list.';

  @override
  String get cabinetErrRateLimited => 'Too many requests. Wait a minute.';

  @override
  String get cabinetErrNoSlot =>
      'All plan slots are taken. Remove an unused device.';

  @override
  String get cabinetErrInvalid =>
      'The provider returned an unexpected response.';

  @override
  String get cabinetDevicePickReplace =>
      'All plan slots are taken. Pick the device whose slot the new one will take';

  @override
  String get cabinetDeviceReplace => 'Replace';

  @override
  String cabinetTrafficLeft(String amount) {
    return '$amount left';
  }

  @override
  String get cabinetQuotaExhausted => 'Limit reached';

  @override
  String cabinetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '$days day left',
    );
    return '$_temp0';
  }

  @override
  String get cabinetExpiresToday => 'expires today';

  @override
  String get cabinetExpiredNote => 'expired';

  @override
  String get routingStrictActiveTitle => 'Strict protection is active';

  @override
  String get routingStrictActiveBody =>
      'All traffic goes through VPN only. Local bypass rules are paused — only ad blocking stays active.';

  @override
  String get routingSectionProviders => 'Service rules';

  @override
  String get routingProviderAutoTitle => 'Auto (active VPN)';

  @override
  String routingProviderAutoDescActive(String name) {
    return 'Active rules: $name';
  }

  @override
  String get routingProviderAutoDescEmpty =>
      'Uses rules from the VPN service you connect to';

  @override
  String get routingProviderBadgeActive => 'Active';

  @override
  String get routingProviderBadgePinned => 'Pinned';

  @override
  String get routingProviderPinAction => 'Use';

  @override
  String routingProviderDetailsLabel(int count) {
    return 'Included ($count)';
  }

  @override
  String get routingProviderNoRulesDesc =>
      'This service has no custom lists — Fetu geo-bases are active';

  @override
  String get routingPackDownloadAction => 'Download';

  @override
  String get routingPackRefreshAction => 'Refresh';

  @override
  String get routingPackDeleteAction => 'Delete';

  @override
  String get routingPackActionsTooltip => 'Actions';

  @override
  String get routingProviderSummaryReady => 'List ready and active';

  @override
  String get routingProviderSummaryInline => 'Service rules active';

  @override
  String get routingProviderSummaryPending => 'Loads when VPN connects';

  @override
  String get routingProviderSummaryLkg => 'Using saved list';

  @override
  String get routingProviderSummaryFailed => 'Loads when VPN connects';

  @override
  String get routingProviderSummaryDisabled => 'Service list disabled';

  @override
  String get routingProviderRemoveTooltip => 'Remove list';

  @override
  String get routingSectionGeoBases => 'Ready-made lists · GitHub';

  @override
  String get routingGeoNeedVpnNote => 'Connect to VPN to download this list';

  @override
  String routingGeoSummaryReady(int ready, int total) {
    return 'Downloaded from GitHub: $ready of $total';
  }

  @override
  String get routingGeoSummaryNeedDownload =>
      'Download automatically after VPN connects';

  @override
  String get routingGeoSummaryFailed =>
      'Connect to VPN to download these lists';

  @override
  String get routingGeoStatusReady => 'Downloaded';

  @override
  String get routingGeoStatusLkg => 'From cache';

  @override
  String get routingRegionSelectHint =>
      'Choose your country so local sites and banks go direct';

  @override
  String get routingPackRknTitle => 'Resources unavailable directly — via VPN';

  @override
  String get routingPackRknDesc =>
      'GitHub · RunetFreedom (blocked domains & IPs)';

  @override
  String get routingSectionBaseProtection => 'Base protection & network';

  @override
  String get routingSectionCustomLists => 'Custom lists (.srs)';

  @override
  String get routingCustomAddBtn => 'Add .srs link';

  @override
  String get routingCustomSheetTitle => 'Custom rule list (.srs)';

  @override
  String get routingCustomSheetHint =>
      'Paste an HTTPS link to an .srs list (for example from GitHub or a provider).';

  @override
  String get routingCustomUrlLabel => 'Link https://.../*.srs';

  @override
  String get routingCustomNameLabel => 'Name (optional)';

  @override
  String get routingCustomNameHint => 'For example: Games or News';

  @override
  String get routingCustomActionLabel => 'How to route sites in this list?';

  @override
  String get routingCustomActionHint =>
      'An .srs file only holds addresses, so pick how to handle them:';

  @override
  String get routingCustomActionProxyDesc =>
      'For blocked sites, social apps, and services';

  @override
  String get routingCustomActionDirectDesc =>
      'For banks, local websites, and fast direct access';

  @override
  String get routingCustomActionBlockDesc =>
      'For ad, banner, and tracker blocklists';

  @override
  String get routingCustomStatusPending => 'Loads on VPN';

  @override
  String get routingCustomSubmitBtn => 'Download & add';

  @override
  String get routingCustomPasteBtn => 'Paste & add';

  @override
  String get routingCustomErrEmpty => 'Enter an HTTPS link to an .srs file';

  @override
  String get routingCustomErrHttps => 'Only secure https:// links are allowed';

  @override
  String get routingCustomErrDuplicate => 'This link is already added';

  @override
  String get routingCustomErrLimit => 'Custom list limit reached';

  @override
  String routingCustomSizeKb(int kb) {
    return '$kb KB';
  }

  @override
  String get routingCustomRefreshTooltip => 'Refresh file';

  @override
  String get routingCustomDeleteTooltip => 'Remove list';

  @override
  String get routingRuleAlreadyViaVpn => 'Already via VPN';

  @override
  String get routingRuleAlreadyDirect => 'Already direct';

  @override
  String get routingAppsConfiguredSection => 'Configured';

  @override
  String get routingAppsCatalogSection => 'All apps';

  @override
  String get routingAppsSystemSection => 'System components';

  @override
  String get routingAppsSystemEmpty => 'No hidden system network apps found';

  @override
  String get routingAppActionDefaultHint => 'Follows the selected mode';

  @override
  String get routingAppActionDirectHint => 'Always direct, no VPN';

  @override
  String get routingAppActionProxyHint => 'Always via VPN (even local)';

  @override
  String get routingAppActionBlockHint => 'Block internet access';

  @override
  String get routingAppActionServerHint =>
      'Always via the selected server, separately from the main VPN';

  @override
  String get routingRuleUnavailableExit => 'Server unavailable';

  @override
  String get desktopAppsHintExcept =>
      'Pick an app — its services and every process in its folder follow this rule.';

  @override
  String get desktopAppsHintOnly =>
      'Mark apps that should go through the VPN. The rest stay direct.';

  @override
  String get desktopAppsSearchHint => 'Search apps…';

  @override
  String get desktopAppsShowRunning => 'Running';

  @override
  String get desktopAppsLoading => 'Looking for apps…';

  @override
  String get desktopAppsEmpty => 'Nothing found';

  @override
  String get desktopAppsEmptyRunning =>
      'No running apps with network access right now';

  @override
  String get desktopAppsCatalogSection => 'Programs';

  @override
  String get desktopAppsRunningSection => 'Running now';

  @override
  String desktopAppsProcessCount(int count) {
    return 'Processes: $count';
  }

  @override
  String desktopAppsMoreProcesses(int count) {
    return '+$count more';
  }

  @override
  String get desktopAppsRuleCovers => 'Included in the rule';

  @override
  String get desktopAppsIncludeFolder => 'All processes in the app folder';

  @override
  String get desktopAppsIncludeFolderHint =>
      'Services, updates and games from the app folder';

  @override
  String get desktopAppsRunningSubtitle => 'Running now';

  @override
  String get steamDirectPresetTitle => 'Steam and games direct';

  @override
  String get steamDirectPresetSubtitleApplyGames =>
      'Steam, game downloads, and games in Steam library folders will bypass the VPN.';

  @override
  String get steamDirectPresetSubtitleApplyClientOnly =>
      'Steam and its services will bypass the VPN. The games folder was not found — you can add it in the Steam rule below.';

  @override
  String get steamDirectPresetSubtitleActiveGames =>
      'Steam, updates, and games in Steam folders are bypassing the VPN.';

  @override
  String get steamDirectPresetSubtitleActiveClientOnly =>
      'Steam bypasses the VPN. Game folders are not included in the rule.';

  @override
  String get routingSitesCatalogSection => 'Popular sites';

  @override
  String get routingSitesCustomSection => 'New site';

  @override
  String routingSitesCatalogFooter(int count) {
    return 'Over $count more sites in search — type a name, domain, or alias';
  }

  @override
  String routingSiteGroupSub(String domain, int count) {
    return '$domain · $count domains';
  }

  @override
  String get routingSiteActionDefaultHint => 'Follow mode rules (remove rule)';

  @override
  String get routingSiteNoCatalogMatch =>
      'Not found in catalog — type full domain (e.g. site.org)';

  @override
  String get realDelaySuccess => 'Connection is working';

  @override
  String get telemetryDetailsShow => 'All parameters';

  @override
  String get telemetryDetailsHide => 'Collapse';

  @override
  String get diagnosticsReportShow => 'Show report text';

  @override
  String get diagnosticsReportHide => 'Hide report text';

  @override
  String diagnosticsLogShowAll(int count) {
    return 'Show all ($count)';
  }

  @override
  String get diagnosticsLogCollapse => 'Collapse log';

  @override
  String get diagnosticsLevelInfo => 'Info';

  @override
  String get diagnosticsLevelWarn => 'Warning';

  @override
  String get diagnosticsLevelError => 'Error';

  @override
  String get diagnosticsLevelFatal => 'Critical';

  @override
  String get diagnosticsSourceStartup => 'Startup';

  @override
  String get diagnosticsSourceCore => 'Core';

  @override
  String get diagnosticsSourceTunnel => 'Tunnel';

  @override
  String get diagnosticsSourceFailover => 'Failover';

  @override
  String get diagnosticsSourceFlutter => 'Interface';

  @override
  String get diagnosticsSourcePlatform => 'Platform';

  @override
  String get diagnosticsSourceZone => 'App errors';

  @override
  String get diagnosticsSourceStrictIsolation => 'Full protection';

  @override
  String get diagnosticsSourceAutoConnect => 'Auto-connect';

  @override
  String get diagnosticsEventInitFailed => 'A component failed to start';

  @override
  String get diagnosticsEventBootstrapFailed => 'The app failed to start';

  @override
  String get diagnosticsEventTunnelConnected => 'Tunnel connected';

  @override
  String get diagnosticsEventTunnelDisconnected => 'Tunnel disconnected';

  @override
  String get diagnosticsEventTunnelError => 'Tunnel error';

  @override
  String get diagnosticsEventTunnel => 'Tunnel event';

  @override
  String get diagnosticsEventChannelsExhausted =>
      'All channels are unavailable';

  @override
  String get diagnosticsEventChannelSwitched => 'Switched to a backup channel';

  @override
  String get diagnosticsEventExitPinned => 'Exit address pinned';

  @override
  String get diagnosticsEventExitConfirmed => 'Exit address confirmed';

  @override
  String get diagnosticsEventExitChanged => 'Exit address changed';

  @override
  String get diagnosticsEventAutoConnectStarted => 'Auto-connect started';

  @override
  String get diagnosticsEventAutoConnectSkipped => 'Auto-connect skipped';

  @override
  String get diagnosticsEventCoreEvent => 'Core event';

  @override
  String get diagnosticsEventCoreWarning => 'Core warning';

  @override
  String get diagnosticsEventCoreError => 'Core error';

  @override
  String get diagnosticsEventCoreFatal => 'Critical core error';

  @override
  String get diagnosticsEventFrameworkError => 'Interface error';

  @override
  String get diagnosticsEventPlatformError => 'Platform error';

  @override
  String get diagnosticsEventUnhandledError => 'Unhandled error';

  @override
  String get aboutTechnicalTitle => 'Technical details';

  @override
  String get aboutTechnicalSubtitle => 'Core and supported protocols';

  @override
  String get insecureTlsBannerTitle =>
      'TLS certificate verification is weakened';

  @override
  String get insecureTlsBannerSubtitle =>
      'Certificate verification is disabled for the selected server. Traffic may be intercepted.';

  @override
  String get serverInsecureTlsTooltip =>
      'TLS certificate verification is disabled';

  @override
  String get sensitiveContentUnavailable =>
      'Screen protection is unavailable. Content is hidden to keep it private.';

  @override
  String get sensitiveContentRetry => 'Retry';

  @override
  String get sensitiveContentCopyFailed =>
      'Could not copy securely — nothing was added to the clipboard.';

  @override
  String get statusRestricted => 'Restricted';

  @override
  String get homeErrorMore => 'More';

  @override
  String get homeErrorSheetTitle => 'What you can try';

  @override
  String get homeErrorActionFixTitle => 'Fix automatically';

  @override
  String get homeErrorActionFixSubtitle =>
      'Checks the network, tries another protocol and DNS';

  @override
  String get homeErrorActionRetryTitle => 'Try again';

  @override
  String get homeErrorActionRetrySubtitle => 'Connect to the same server again';

  @override
  String get homeErrorActionCheckServersTitle => 'Check all servers';

  @override
  String get homeErrorActionCheckServersSubtitle =>
      'Marks reachable servers with a green dot';

  @override
  String get homeErrorActionDismissTitle => 'Got it, dismiss';

  @override
  String get homeErrorActionDismissSubtitle => 'Hide this message';

  @override
  String get homeErrorActionUnlockKillSwitch => 'Unlock network';

  @override
  String get subStillLoading =>
      'The app is still loading saved data. Please try again in a moment.';

  @override
  String get settingsCheckServersOnRefreshTitle => 'Server check';

  @override
  String get settingsCheckServersOnRefreshSubtitle =>
      'Show working servers after refresh';

  @override
  String get homeTourStepServer =>
      'Tap any server to turn the VPN on. Tap it again to turn it off.';

  @override
  String get homeTourStepProtocol =>
      'You can pick another protocol manually here when a server offers several.';

  @override
  String get homeTourStepRefreshTouch =>
      'Pull the list down to refresh your subscription and immediately check which servers are reachable.';

  @override
  String get homeTourStepRefreshDesktop =>
      'Press F5 (or Ctrl+R) to refresh the list and immediately check which servers are reachable.';

  @override
  String get homeTourNext => 'Next';

  @override
  String get homeTourDone => 'Got it';

  @override
  String homeTourStepCounter(int current, int total) {
    return '$current of $total';
  }

  @override
  String get actionClose => 'Close';

  @override
  String get actionDone => 'Done';

  @override
  String get subShareAction => 'Share';

  @override
  String get subShareSheetTitle => 'Share subscriptions';

  @override
  String get subShareSheetHint => 'Pick providers and choose how to send.';

  @override
  String get subShareSelectAll => 'All';

  @override
  String get subShareClearSelection => 'Clear';

  @override
  String get subSharePickAtLeastOne => 'Select at least one provider.';

  @override
  String get subShareDeviceTv => 'TV';

  @override
  String get subShareDeviceDesktop => 'Computer';

  @override
  String get subShareDeviceTablet => 'Tablet';

  @override
  String get subShareDevicePhone => 'Phone';

  @override
  String get subShareSendTitleDesktop => 'Send to computer';

  @override
  String get subShareSendTitleTablet => 'Send to tablet';

  @override
  String get subShareSendTitlePhone => 'Send to phone';

  @override
  String get subShareManualLink => 'Paste link manually';

  @override
  String get subShareBackToList => 'Choose from list';

  @override
  String subShareFromDevice(String device) {
    return 'From $device';
  }

  @override
  String subShareConnectedTo(String device) {
    return 'Connected: $device';
  }

  @override
  String subShareFreeSlots(int count) {
    return 'Free slots: $count';
  }

  @override
  String get subShareLimitHint =>
      'Some subscriptions won\'t fit (9-provider limit).';

  @override
  String get subShareWillUpdateBadge => 'Will update';

  @override
  String get subShareNewKeyBadge => 'Separate key';

  @override
  String get subShareSharedLinkBadge => 'Shared link';

  @override
  String subShareNearbyFound(String device) {
    return 'Nearby: $device';
  }

  @override
  String get subShareNearbySendAction => 'Tap to send subscriptions';

  @override
  String get subShareNearbyReceiveAction => 'Tap to receive subscriptions';

  @override
  String get subShareScanReceiverButton => 'Scan receiver QR';

  @override
  String get subShareShowQrButton => 'Show share QR';

  @override
  String get subShareNotReceiverQr =>
      'Not a receive QR. Open \'Receive from phone\' on the other device.';

  @override
  String get subSharePullTitle => 'Share subscriptions';

  @override
  String subSharePullCount(int count) {
    return 'Selected: $count';
  }

  @override
  String get subSharePullHint => 'Scan this code with another device.';

  @override
  String get subShareVisibleNearby => 'Also visible nearby on home Wi-Fi';

  @override
  String get subShareWindowsFirewallHint =>
      'If it won\'t connect, allow Fetu in Windows Firewall.';

  @override
  String get subShareSwitchToReceive => 'No camera? Show QR';

  @override
  String get subShareSwitchToScan => 'Use camera to scan';

  @override
  String get subSharePickOnSenderHint =>
      'Select providers on the other device and tap Send.';

  @override
  String get subShareSendingTitle => 'Sending subscriptions…';

  @override
  String get subShareReceivingTitle => 'Receiving subscriptions…';

  @override
  String get subShareDoneTitle => 'Done';

  @override
  String get subShareStatusWaiting => 'Waiting';

  @override
  String get subShareStatusLoading => 'Loading…';

  @override
  String get subShareStatusAdded => 'Added';

  @override
  String get subShareStatusUpdated => 'Updated';

  @override
  String get subShareStatusLimit => 'No space';

  @override
  String get subShareStatusFailed => 'Failed';

  @override
  String get subShareSasTitle => 'Check code';

  @override
  String get subShareSasHintSender =>
      'Confirm if the same 4 digits show on the other screen.';

  @override
  String subShareSasHintReceiver(String device) {
    return '\"$device\" wants to connect. Verify the code.';
  }

  @override
  String get subShareSasConfirm => 'Code matches';

  @override
  String get subShareSasApprove => 'Allow';

  @override
  String get subShareSasDeclined => 'Connection declined on the other device.';

  @override
  String get subShareDiagOffline =>
      'No Wi-Fi or Ethernet. Join your home network.';

  @override
  String get subShareDiagCellular =>
      'Phone is on mobile data. Turn on Wi-Fi to send.';

  @override
  String get subShareDiagIsolated =>
      'Network blocks device-to-device traffic. Check same Wi-Fi, firewall, or send a .fetu file.';

  @override
  String get subBundleExportTitle => 'Encrypted .fetu file';

  @override
  String subBundleExportHint(int count) {
    return 'Encrypts $count subscription(s). Share the file and code separately.';
  }

  @override
  String get subBundleCodeLabel => 'Protection code';

  @override
  String get subBundleRegenerateCode => 'New code';

  @override
  String get subBundleCodeCopied => 'Code copied';

  @override
  String get subBundleCodeTip => 'The file cannot be opened without this code.';

  @override
  String get subBundleCodeTooShort => 'At least 8 characters.';

  @override
  String get subBundleSaveButton => 'Save as .fetu file';

  @override
  String get subBundleSaved => '.fetu file ready';

  @override
  String get subBundleCreateFailed => 'Could not create .fetu file.';

  @override
  String get subBundleUnlockTitle => 'Protected .fetu file';

  @override
  String get subBundleUnlockHint => 'Enter the protection code to unlock.';

  @override
  String get subBundleUnlockButton => 'Unlock';

  @override
  String get subBundleWrongCode => 'Wrong code or damaged file.';

  @override
  String subMultiFoundTitle(int count) {
    return 'Found subscriptions: $count';
  }

  @override
  String subMultiImportButton(int count) {
    return 'Add ($count)';
  }

  @override
  String get subErrorLimitReached =>
      'Limit reached (9 providers). Remove one first.';

  @override
  String get subShareDiagVpn =>
      'VPN is on and may block local Wi-Fi transfer. Pause it briefly or send a .fetu file.';

  @override
  String get subShareInterrupted =>
      'Connection dropped. Retry or send a .fetu file.';

  @override
  String get subShareSasTimeout =>
      'Verification timed out or connection dropped.';

  @override
  String get subShareStatusCancelled => 'Cancelled';

  @override
  String get subShareExpiredBadge => 'Expired';

  @override
  String get subShareSendToDeviceButton => 'Send';

  @override
  String get subShareRetry => 'Retry';

  @override
  String get subShareReceiveMore => 'Receive more';

  @override
  String get subShareConfirmBatchTitle => 'Add subscriptions?';

  @override
  String subShareConfirmBatchBody(String device, int count) {
    return 'Received $count subscription(s) from \"$device\".';
  }

  @override
  String subShareConfirmPublicHost(String address) {
    return 'Address is outside your home network: $address. Connect anyway?';
  }

  @override
  String get subShareLookalikeShort => 'Suspicious lookalike domain';

  @override
  String get subBundleSavedUnconfirmed =>
      'Sent to system share. Send the code separately.';

  @override
  String subBundleCodeReminder(String code) {
    return 'File code: $code';
  }

  @override
  String get subBundleCustomPassHint =>
      'Keep this code or enter your own password (8+ chars).';

  @override
  String get subBundleShowCode => 'Show code';

  @override
  String get subBundleHideCode => 'Hide code';

  @override
  String get subBundleFileTooLarge => 'File is too large (256 KB limit).';

  @override
  String subMultiImportSummary(int added, int failed) {
    return 'Added: $added, failed: $failed';
  }

  @override
  String get subBundleUseCustomMode => 'Custom password (case-sensitive)';

  @override
  String get templateGroupSemantics => 'Protection preset';

  @override
  String get templateSmartShort => 'Local direct';

  @override
  String get templateMaxShort => 'Maximum';

  @override
  String get templateListShort => 'My list';

  @override
  String get templateSmartTitle => 'Local direct';

  @override
  String get templateSmartDescActive =>
      'Banks and local sites go direct; everything else uses VPN.';

  @override
  String get templateSmartDescPending =>
      'Applies when you connect: banks and local sites go direct, everything else uses VPN.';

  @override
  String get templateMaxTitle => 'Full protection';

  @override
  String get templateMaxDescActive =>
      'All traffic goes strictly through VPN, with no exceptions or leaks.';

  @override
  String get templateMaxDescPending =>
      'Applies when you connect: all traffic strictly through VPN, with no exceptions.';

  @override
  String get templateListTitle => 'My list';

  @override
  String get templateListDescActive =>
      'Only your selected sites and apps go through VPN.';

  @override
  String get templateListDescPending =>
      'Applies when you connect: only your selected sites and apps go through VPN.';

  @override
  String get templateListEmptyHint =>
      'Your list is empty — add sites or apps in Routing settings, otherwise nothing will use VPN.';

  @override
  String get templatePartialHint =>
      'Some settings could not be changed. Check protection and routing.';

  @override
  String get statusPaused => 'Paused';

  @override
  String get templateSmartNoticeActive => 'Banks and local bypass VPN';

  @override
  String get templateSmartNoticePending => 'Local sites will go direct';

  @override
  String get templateMaxNoticeActive => 'All traffic via VPN';

  @override
  String get templateMaxNoticePending => 'Everything will use VPN';

  @override
  String get templateListNoticeActive => 'Only your list via VPN';

  @override
  String get templateListNoticePending => 'Only your list will use VPN';

  @override
  String get pauseActionContinue => 'Continue';

  @override
  String get pauseActionOpenNetwork => 'Open network';

  @override
  String get pauseActionDismiss => 'Dismiss';

  @override
  String get pauseActionReconnect => 'Reconnect';

  @override
  String get pauseMismatchActive => 'Address changed — internet paused.';

  @override
  String get pauseMismatchDisconnected =>
      'Address changed — confirm the new one.';

  @override
  String get protectionShieldKillSwitchMaxHint => 'Enabled by Maximum mode';

  @override
  String get protectionPrivacyDetailsTitle => 'Check details';

  @override
  String protectionShieldModeSubtitle(String mode) {
    return 'Mode: $mode';
  }

  @override
  String get protectionSummaryCustom => 'Extra protection on';

  @override
  String get subActionRefreshHint => 'Download a fresh list of servers';

  @override
  String get serverHealthCheckHint => 'See which servers are responding';

  @override
  String get subShareActionHint => 'Send this subscription to another device';

  @override
  String get subTooltipCabinetHint => 'Plan, traffic, and devices';

  @override
  String get subActionRemoveHint => 'Remove this provider from the device';

  @override
  String get settingsUpdateActionCheck => 'Check';

  @override
  String get settingsUpdateActionRetry => 'Retry';

  @override
  String get settingsUpdateDownloadShort => 'Download';

  @override
  String get settingsUpdateTapToDownload => 'Tap to download';

  @override
  String updateBannerTitle(String version) {
    return 'Version $version is out';
  }

  @override
  String get updateBannerSubtitle => 'An app update is available';

  @override
  String get updateBannerSubtitleVerified =>
      'Signature verified · ready to update';

  @override
  String get updateBannerAction => 'Update';

  @override
  String get updateBannerDismiss => 'Dismiss update notice';

  @override
  String get updateSheetTitle => 'Update available';

  @override
  String get updateSheetBody =>
      'The official release page will open — your settings and subscriptions will stay intact.';

  @override
  String get updateSheetVerifiedBadge => 'Release metadata signature verified';

  @override
  String get updateSheetFallbackNote =>
      'Download the file for your device from the GitHub release page.';

  @override
  String get updateSheetLater => 'Later';

  @override
  String get settingsSignatureCopyTooltip => 'Copy fingerprint';

  @override
  String get settingsSignatureCopied => 'Fingerprint copied';

  @override
  String get cabinetSettingsTitle => 'Device settings';

  @override
  String get cabinetSettingsManagedNote =>
      'DNS protection and lists for this key are set by the administrator.';

  @override
  String get cabinetSettingsUnavailableNote =>
      'The server has not loaded the filter catalog yet — filter management is unavailable.';

  @override
  String get cabinetSettingsProtectionSection => 'DNS protection & ads';

  @override
  String get cabinetSettingsListsTitle => 'Filter lists';

  @override
  String get cabinetSettingsAllowTitle => 'Do not block (exceptions)';

  @override
  String get cabinetSettingsBlockTitle => 'Block additionally';

  @override
  String get cabinetSettingsSaved =>
      'Saved. Changes apply in a few seconds without reconnecting the VPN.';

  @override
  String get cabinetSettingsTrafficTitle => 'Routing mode';

  @override
  String get cabinetSettingsTrafficSmart => 'Smart';

  @override
  String get cabinetSettingsTrafficFull => 'Full';

  @override
  String get cabinetSettingsStrictDnsTitle => 'Strict DNS';

  @override
  String get cabinetSettingsStrictDnsHint =>
      'All DNS traffic goes through the VPN only';

  @override
  String get cabinetSettingsDomainHint => 'example.com';

  @override
  String get cabinetSettingsAddDomain => 'Add domain';

  @override
  String get cabinetSettingsDomainInvalid =>
      'Enter a domain name, e.g. example.com';

  @override
  String get cabinetSettingsDomainLimit => 'Exception domain limit reached';

  @override
  String get cabinetErrManaged =>
      'Protection settings for this key are managed by the administrator.';

  @override
  String get cabinetErrListNotAllowed =>
      'This list is not allowed by the provider\'s policy.';

  @override
  String get cabinetDeviceSettings => 'Device settings';
}
