// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get statusDisconnected => 'Bağlantı kesildi';

  @override
  String get statusConnecting => 'Bağlanıyor';

  @override
  String get statusConnected => 'Bağlandı';

  @override
  String get statusDisconnecting => 'Bağlantı kesiliyor';

  @override
  String get statusError => 'Hata';

  @override
  String get actionCancel => 'İptal';

  @override
  String get actionSave => 'Kaydet';

  @override
  String get actionApply => 'Uygula';

  @override
  String get actionRefresh => 'Yenile';

  @override
  String get notificationStatusConnected => 'VPN açık';

  @override
  String get notificationStatusConnecting => 'Bağlanıyor…';

  @override
  String get notificationStop => 'Durdur';

  @override
  String get notificationSpeedUnit => 'Mbps';

  @override
  String get notificationByteUnits => 'B,KB,MB,GB';

  @override
  String get settingsQuickTileManualHint =>
      'Hızlı ayarları açın, Düzenle\'ye dokunun ve Fetu kutucuğunu içeri sürükleyin';

  @override
  String get settingsQuickTileAdd => 'Ekle';

  @override
  String get notificationQualityDegraded => 'Kararsız';

  @override
  String get settingsNotificationsSubtitle =>
      'Hız ve Durdur düğmeli bildirim kartı';

  @override
  String get settingsQuickTileSubtitle => 'Hızlı ayarlardan VPN\'i açın';

  @override
  String get settingsNotificationsOn => 'Açık';

  @override
  String get settingsQuickTileAdded => 'Kutucuk eklendi';

  @override
  String get settingsQuickTileDone => 'Eklendi';

  @override
  String get settingsQuickTileAlreadyAdded => 'Kutucuk zaten hızlı ayarlarda';

  @override
  String get settingsNotificationsEnable => 'Aç';

  @override
  String get settingsQuickTileTitle => 'Hızlı ayarlar kutucuğu';

  @override
  String get settingsNotificationsTitle => 'Bildirimler';

  @override
  String get settingsSectionNotificationsAndQuickAccess =>
      'Bildirimler ve hızlı erişim';

  @override
  String get settingsSectionBackground => 'Arka plan çalışması';

  @override
  String get settingsBatteryProtectionTitle => 'Pil tasarrufu';

  @override
  String get settingsBatteryProtectionOnSubtitle =>
      'Kısıtsız arka plan çalışması';

  @override
  String get settingsBatteryProtectionOffSubtitle =>
      'Sistemin VPN\'i kapatmasını önleyin';

  @override
  String get settingsBatteryProtectionOn => 'Korumalı';

  @override
  String get settingsBatteryProtectionEnable => 'Aç';

  @override
  String get settingsBatteryProtectionActiveInfo => 'Pil koruması';

  @override
  String get settingsBatteryProtectionActiveValue => 'Etkin';

  @override
  String get settingsBatteryProtectionOpenSystem => 'Pil ayarları';

  @override
  String get settingsAutostartTitle => 'Otomatik başlatma';

  @override
  String get settingsAutostartSubtitle => 'Arka planda başlamaya izin ver';

  @override
  String get settingsAutostartConfigure => 'Yapılandır';

  @override
  String get notificationPingUnit => 'ms';

  @override
  String get notificationQualityBad => 'Bağlantı yok';

  @override
  String get homeTooltipSubscription => 'Abonelik';

  @override
  String get homeTooltipAnnouncement => 'Duyuru';

  @override
  String get homeTooltipSplitTunnel => 'Bölünmüş tünelleme';

  @override
  String get homeTooltipSettings => 'Ayarlar';

  @override
  String get homeTooltipToggleTheme => 'Temayı değiştir';

  @override
  String get homeAppName => 'Fetu';

  @override
  String get homeMenu => 'Menü';

  @override
  String get homeStartTitle => 'Bağlantıyı kur';

  @override
  String get homeStartHint =>
      'Sunucu listenizi almak için sağlayıcınızdan bir bağlantı ekleyin.';

  @override
  String get homeNoServerSelected => 'Sunucu seçilmedi';

  @override
  String get homeUnknownLocation => 'Konum belirtilmedi';

  @override
  String get homeLoadingSubscription => 'Abonelik yükleniyor…';

  @override
  String get homeUpdatingSubscription => 'Abonelik güncelleniyor…';

  @override
  String get homeSubscriptionUpdated => 'Abonelik güncellendi';

  @override
  String get homeServersAfterImport =>
      'Abonelik ekledikten sonra sunucular görünecek.';

  @override
  String get homeEmptyTitle => 'İlk aboneliğinizi ekleyin';

  @override
  String get homeStatusEmptyHint => 'Henüz sunucu eklenmedi';

  @override
  String get homeRenewHint =>
      'Aboneliğinizi sağlayıcınızdan yenileyin veya yeni bir tane ekleyin.';

  @override
  String get homeRestoreFailed => 'Kayıtlı abonelik okunamadı';

  @override
  String get homeRestoreHint =>
      'Anahtar deposu açılamadı. «Yeniden dene»ye dokunun.';

  @override
  String get homeRetry => 'Tekrar dene';

  @override
  String get homeFix => 'Düzelt';

  @override
  String get homeFixProgressTitle => 'Bağlantı düzeltiliyor';

  @override
  String get homeFixProgressHint =>
      'Tek tek başka bir protokol ve başka bir DNS deneyeceğiz. İstediğiniz zaman iptal edebilirsiniz.';

  @override
  String get homeFixCancel => 'İptal';

  @override
  String get homeFixCancelling => 'İptal ediliyor…';

  @override
  String get homeFixDone => 'Tamam';

  @override
  String get homeFixStepRestriction =>
      'Operatörün erişimi kısıtlayıp kısıtlamadığı kontrol ediliyor';

  @override
  String get homeFixStepDoor => 'Başka bir giriş noktası deneniyor';

  @override
  String get homeFixStepProtocol => 'Başka bir protokol deneniyor';

  @override
  String get homeFixStepDns => 'Başka bir DNS deneniyor';

  @override
  String get homeFixStepStatusPending => 'bekliyor';

  @override
  String get homeFixStepStatusRunning => 'sürüyor';

  @override
  String get homeFixStepStatusSucceeded => 'tamamlandı';

  @override
  String get homeFixStepStatusFailed => 'yardımcı olmadı';

  @override
  String get homeFixStepStatusSkipped => 'atlandı';

  @override
  String get homeFixOutcomeFixedDoor =>
      'Düzeltildi: giriş noktası değiştirildi.';

  @override
  String get homeFixOutcomeFixedProtocol =>
      'Düzeltildi: başka protokole geçildi.';

  @override
  String get homeFixOutcomeFixedDns =>
      'Düzeltildi: DNS değiştirildi. Öncekini Ayarlar → DNS\'ten geri yükleyebilirsiniz.';

  @override
  String get homeFixOutcomeNoInternet =>
      'Şu anda internet yok. Wi‑Fi veya mobil veriyi kontrol edip tekrar deneyin.';

  @override
  String get homeFixOutcomeFailed =>
      'Düzeltilemedi. Başka bir sunucu seçin veya Wi‑Fi\'yi deneyin.';

  @override
  String get homeFixOutcomeCancelled => 'Düzeltme iptal edildi.';

  @override
  String get homeFixOutcomeTimedOut => 'Çok uzun sürdü. Tekrar deneyin.';

  @override
  String get appLockGroupTitle => 'Uygulama koruması';

  @override
  String get appLockPinTitle => 'Giriş PIN\'i';

  @override
  String get appLockPinSubtitleOn => 'Başlangıçta ve geri dönüşte sorulur';

  @override
  String get appLockPinSubtitleOff => 'Fetu ekranını yan bakışlardan korur';

  @override
  String get appLockOn => 'Açık';

  @override
  String get appLockOff => 'Kapalı';

  @override
  String get appLockHideRecentsTitle => 'Son uygulamalarda gizle';

  @override
  String get appLockHideRecentsSubtitle =>
      'Ekran görüntülerini ve pencere önizlemesini engeller';

  @override
  String get appLockLockNow => 'Şimdi kilitle';

  @override
  String get appLockSheetTitle => 'PIN';

  @override
  String get appLockSheetIntro =>
      'PIN yalnızca uygulama ekranını gizler. VPN, kutucuk, widget ve bildirimler çalışmaya devam eder.';

  @override
  String get appLockSheetHonest =>
      'Bu, yan bakışlara karşı korur; telefon adli incelemesine karşı değil.';

  @override
  String get appLockSetPin => 'PIN belirle';

  @override
  String get appLockChangePin => 'PIN\'i değiştir';

  @override
  String get appLockDisablePin => 'PIN\'i kapat';

  @override
  String get appLockAskCurrent => 'Mevcut PIN\'i girin';

  @override
  String get appLockAskNew => 'Bir PIN seçin';

  @override
  String get appLockAskNewHint => '4–8 hane';

  @override
  String get appLockAskConfirm => 'PIN\'i yineleyin';

  @override
  String get appLockMismatch => 'PIN\'ler eşleşmiyor';

  @override
  String get appLockInvalidPin => 'PIN 4–8 haneli olmalıdır';

  @override
  String get appLockWrongPin => 'Yanlış PIN';

  @override
  String appLockBlocked(int seconds) {
    return 'Çok fazla deneme. $seconds sn sonra tekrar deneyin.';
  }

  @override
  String get appLockContinue => 'İleri';

  @override
  String get appLockSave => 'Kaydet';

  @override
  String get appLockCancel => 'İptal';

  @override
  String get appLockClose => 'Kapat';

  @override
  String get appLockReturnTitle => 'Geri dönünce PIN sor';

  @override
  String get appLockReturnImmediate => 'Hemen';

  @override
  String get appLockReturn1m => '1 dakika sonra';

  @override
  String get appLockReturn5m => '5 dakika sonra';

  @override
  String get appLockReturn15m => '15 dakika sonra';

  @override
  String get appLockForgotSettingsHint =>
      'PIN\'i mi unuttunuz? Kurtarılamaz — yalnızca Ayarlar → Sistem\'den tam sıfırlamayla.';

  @override
  String get appLockTitle => 'Fetu PIN ile kilitli';

  @override
  String get appLockEnterPin => 'PIN\'inizi girin';

  @override
  String get appLockUnlock => 'Kilidi aç';

  @override
  String appLockPinDigits(int count, int max) {
    return '$max hanenin $count tanesi girildi';
  }

  @override
  String get appLockBackspace => 'Rakamı sil';

  @override
  String get appLockForgotPin => 'PIN\'i mi unuttunuz?';

  @override
  String get appLockForgotTitle => 'Uygulama sıfırlansın mı?';

  @override
  String get appLockForgotBody =>
      'PIN kurtarılamaz. Tam sıfırlama abonelikleri, ayarları ve VPN oturumunu siler — her şeyi yeniden kurmanız gerekir.';

  @override
  String get appLockForgotConfirm => 'Her şeyi sıfırla';

  @override
  String get appLockForgotCancel => 'Sıfırlama';

  @override
  String get appLockResetFailed => 'Sıfırlanamadı. Tekrar deneyin.';

  @override
  String get appLockStorageError => 'PIN kaydedilemedi. Tekrar deneyin.';

  @override
  String get appLockEntryTitle => 'Uygulama kilidi';

  @override
  String get appLockEntrySubtitleOff =>
      'Parmak izi, telefon kilidi veya özel PIN';

  @override
  String get appLockEntrySubtitleDevice => 'Parmak izi veya telefon kilidi';

  @override
  String get appLockEntrySubtitlePin => 'Özel PIN';

  @override
  String get appLockEntrySubtitlePinAndBio => 'PIN ve parmak izi';

  @override
  String get appLockModeDeviceTitle => 'Parmak izi veya telefon kilidi';

  @override
  String get appLockModeDeviceSubtitle => 'Ayrı PIN olmadan hızlı giriş';

  @override
  String get appLockModePinTitle => 'Özel Fetu PIN';

  @override
  String get appLockModePinSubtitle => 'Yalnızca Fetu için ayrı kod';

  @override
  String get appLockDeviceAuthActiveTitle => 'Telefon kilidi etkin';

  @override
  String get appLockDeviceAuthActiveBody =>
      'Giriş parmak izi veya telefon ekran kilidiyle açılır.';

  @override
  String get appLockDeviceAuthDisable => 'Kilidi kapat';

  @override
  String get appLockSwitchToPin => 'Özel PIN’e geç';

  @override
  String get appLockBiometricToggleTitle => 'Parmak iziyle aç';

  @override
  String get appLockBiometricToggleSubtitle =>
      'PIN yazmadan Fetu’yu hızlıca açın';

  @override
  String get appLockBiometricPromptTitle => 'Fetu’yu aç';

  @override
  String get appLockBiometricPromptSubtitle => 'Devam etmek için doğrulayın';

  @override
  String get appLockDevicePromptSubtitle =>
      'Parmak izi veya telefon kilidini kullanın';

  @override
  String get appLockUsePinInstead => 'PIN gir';

  @override
  String get appLockUseDeviceCode => 'Telefon kilidi';

  @override
  String get appLockBiometricButton => 'Parmak iziyle aç';

  @override
  String get appLockDeviceAuthTitle => 'Fetu kilitli';

  @override
  String get appLockDeviceAuthHint =>
      'Parmak izi veya telefon kilidiyle doğrulayın';

  @override
  String get appLockUnlockWithDevice => 'Kilidi aç';

  @override
  String get appLockBiometricLockout =>
      'Çok fazla deneme. Bekleyin veya yedek yöntemi kullanın.';

  @override
  String get appLockBiometricUnavailable =>
      'Parmak izi şu an kullanılamıyor. PIN girin veya telefon ayarlarını kontrol edin.';

  @override
  String get appLockDeviceAuthUnavailable =>
      'Telefon ekran kilidi kapalı. Ayarlardan açın veya Fetu kilidini kaldırın.';

  @override
  String get appLockDeviceAuthRemove => 'Fetu kilidini kaldır';

  @override
  String get appLockRetry => 'Tekrar dene';

  @override
  String get appLockAuthCancelled => 'Doğrulama iptal edildi.';

  @override
  String get appLockAuthFailed => 'Doğrulama başarısız oldu. Tekrar deneyin.';

  @override
  String get appLockReturnDelayTitle => 'Döndükten sonra kilidi sor';

  @override
  String get appLockSheetIntroModes =>
      'Kilit yalnızca Fetu ekranını kapatır. VPN, kutucuk, widget ve bildirimler çalışmaya devam eder.';

  @override
  String get homeUseForSession => 'Bu oturum için ekle';

  @override
  String get subProtectedResetAction => 'Güvenli depolamayı sıfırla';

  @override
  String get subProtectedResetTitle => 'Güvenli depolama sıfırlansın mı?';

  @override
  String get subProtectedResetBody =>
      'Kayıtlı abonelikler ve anahtarlar silinecek ve yeniden eklenmesi gerekecek. Ayarlar, yönlendirme kuralları ve ağ belleği korunacak.';

  @override
  String get subProtectedResetConfirm => 'Depolamayı sıfırla';

  @override
  String get subProtectedResetDone =>
      'Güvenli depolama temizlendi. Aboneliğinizi yeniden ekleyin.';

  @override
  String get subProtectedResetFailed =>
      'Güvenli depolama temizlenemedi. Tekrar deneyin.';

  @override
  String get homeSessionOnly =>
      'Bu abonelik yeniden başlatmadan sonra kaydedilmez.';

  @override
  String get homeDisconnectToChooseServer =>
      'Başka bir sunucu seçmek için bağlantıyı kesin.';

  @override
  String get protocolSelectorLabel => 'Bağlantı kanalı';

  @override
  String get protocolAuto => 'Otomatik';

  @override
  String get protocolAutoHint => 'Önce hızlı kanal, hata durumunda yedek';

  @override
  String get protocolUdpHint => 'Hızlı kanal: daha düşük gecikme';

  @override
  String get protocolTcpHint =>
      'Güvenilir kanal: ağ kısıtlamalarına daha dayanıklı';

  @override
  String get protocolMenuCurrent => 'Şu an etkin';

  @override
  String get homeProviderTelegram => 'Telegram';

  @override
  String get homeProviderBot => 'Bot';

  @override
  String get homeProviderWebsite => 'Web sitesi';

  @override
  String get homeProviderSupport => 'Destek';

  @override
  String get homeProviderLink => 'Bağlantı';

  @override
  String get homeLinkFailed => 'Bağlantı açılamadı';

  @override
  String get homeDownload => 'İndir';

  @override
  String get serverCountryGermany => 'Almanya';

  @override
  String get serverCountryLatvia => 'Letonya';

  @override
  String get serverCountryNetherlands => 'Hollanda';

  @override
  String get serverCountryJapan => 'Japonya';

  @override
  String get serverCountryUS => 'ABD';

  @override
  String get serverCountryRussia => 'Rusya';

  @override
  String get serverCountryFrance => 'Fransa';

  @override
  String get serverCountryFinland => 'Finlandiya';

  @override
  String get serverCountryUK => 'Birleşik Krallık';

  @override
  String get serverCountryKazakhstan => 'Kazakistan';

  @override
  String get serverCountrySingapore => 'Singapur';

  @override
  String homeProtectionMode(String mode) {
    return 'Koruma modu: $mode';
  }

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get settingsSectionInterface => 'Arayüz';

  @override
  String get settingsSectionAppearance => 'Görünüm';

  @override
  String get settingsSectionInterfaceAndTheme => 'Görünüm ve arayüz';

  @override
  String get settingsThemeLabel => 'Tema';

  @override
  String get settingsLanguageLabel => 'Dil';

  @override
  String get languageSystem => 'Sistem';

  @override
  String get languageRussian => 'Rusça';

  @override
  String get languageEnglish => 'İngilizce';

  @override
  String get languageUrdu => 'Urduca';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languagePersian => 'Farsça';

  @override
  String get languageArabic => 'Arapça';

  @override
  String get languageKazakh => 'Kazakça';

  @override
  String get settingsThemeSubtitle => 'Açık, koyu veya sistemle uyumlu';

  @override
  String get settingsLanguageSubtitle => 'Uygulama arayüzü dili';

  @override
  String get themeModeLight => 'Açık';

  @override
  String get themeModeDark => 'Koyu';

  @override
  String get themeModeSystem => 'Sistem';

  @override
  String get settingsSectionNetwork => 'Ağ ve kurallar';

  @override
  String get settingsSplitSubtitle =>
      'Neyin VPN\'den geçeceği ve neyin doğrudan kalacağı';

  @override
  String get settingsSectionHelp => 'Yardım ve tanılama';

  @override
  String get settingsAdvancedDisclosure => 'Gelişmiş';

  @override
  String get settingsAdvancedDisclosureSubtitle =>
      'IPv6, Android koruması, adres kontrolü';

  @override
  String get settingsDiagnosticsSubtitle => 'Bağlantı kontrolü, durum ve rapor';

  @override
  String get settingsFactsTitle => 'Fetu ne görür';

  @override
  String get settingsFactsSubtitle => 'Gizlilik ve uygulama hakkında gerçekler';

  @override
  String get settingsFactsTelemetryTitle => 'Telemetri';

  @override
  String get settingsFactsTelemetryValue =>
      'Hiçbiri. Fetu kullanım istatistiği göndermez ve reklam veya analiz SDK\'sı kullanmaz.';

  @override
  String get settingsFactsServersTitle => 'Yerleşik sunucular';

  @override
  String get settingsFactsServersValue =>
      'Hiçbiri. Sunucu adresleri yalnızca aboneliğinizden gelir.';

  @override
  String get settingsFactsStoredTitle => 'Cihazda ne saklanır';

  @override
  String get settingsFactsStoredValue =>
      'Ayarlar ve kurallar yereldir. Aboneliğiniz, kimlik bilgileriniz ve rastgele kurulum kimliği güvenli depolamada tutulur. PIN yalnızca tuzlanmış karma olarak saklanır.';

  @override
  String get settingsFactsVersionTitle => 'Sürüm';

  @override
  String get settingsFactsSignatureTitle => 'APK imza parmak izi';

  @override
  String settingsFactsSignatureValue(String value) {
    return 'SHA-256: $value';
  }

  @override
  String get settingsFactsSignatureHint =>
      'Sürümde yayımlanan parmak iziyle karşılaştırın.';

  @override
  String get settingsFactsSignatureLoading => 'Parmak izi okunuyor…';

  @override
  String get settingsFactsSignatureUnavailable => 'Parmak izi kullanılamıyor.';

  @override
  String get settingsFactsNetworkNote =>
      'Güncelleme kontrolleri yalnızca siz dokunduğunuzda GitHub ve jsDelivr ile iletişime geçer; abonelikler ve kurallar sağlayıcınızın sunucularından gelir.';

  @override
  String get settingsActionOpen => 'Aç';

  @override
  String get settingsSectionAbout => 'Hakkında';

  @override
  String get settingsGroupAppearance => 'Görünüm';

  @override
  String get settingsGroupConnection => 'Ağ ve bağlantı';

  @override
  String get settingsGroupConnectionHint =>
      'Otomatik bağlanma, DNS, abonelikler';

  @override
  String get settingsGroupProtection => 'Koruma ve gizlilik';

  @override
  String get settingsGroupProtectionHint => 'Sızıntı koruması ve tam koruma';

  @override
  String get settingsGroupRouting => 'Rotalar';

  @override
  String get settingsGroupSystem => 'Sistem';

  @override
  String get settingsGroupSystemHint => 'Bildirimler, kutucuk, pil tasarrufu';

  @override
  String get settingsGroupSystemDesktopHint => 'Oturum açılışında başlat';

  @override
  String get settingsGroupSystemResetHint => 'Uygulama verilerini sıfırla';

  @override
  String settingsVersion(String version) {
    return 'Sürüm $version';
  }

  @override
  String get settingsResetTitle => 'Uygulamayı tamamen sıfırla';

  @override
  String get settingsResetSubtitle =>
      'Abonelikleri, ayarları, kural önbelleğini silin ve sıfırdan başlayın';

  @override
  String get settingsResetButton => 'Sıfırla';

  @override
  String get settingsResetConfirmTitle =>
      'Fetu yeni kurulum gibi sıfırlansın mı?';

  @override
  String get settingsResetConfirmBody =>
      'VPN ve otomatik başlatma kapanacak; tüm abonelikler, yönlendirme kuralları, önbellekler ve ayarlar kalıcı olarak silinecek.';

  @override
  String get settingsResetConfirmAction => 'Her şeyi sil';

  @override
  String get settingsResetFailedMessage =>
      'Tüm veriler sıfırlanamadı. Tekrar deneyin.';

  @override
  String get uxTermSmartAccess => 'Akıllı erişim';

  @override
  String get uxTermMaxStealth => 'Maksimum gizlilik';

  @override
  String get uxTermClassicProtection => 'Klasik koruma';

  @override
  String get uxTermCascade => 'Çift rotalı koruma';

  @override
  String get failoverTitle => 'Protokol değişimi';

  @override
  String get failoverReasonTimeout =>
      'Kanal yanıt vermeyi bıraktı — yedek kanala geçildi';

  @override
  String get failoverReasonPacketLoss =>
      'Bağlantı kararsızlaştı — yedek kanala geçildi';

  @override
  String get failoverReasonBlocked => 'Kanal engellendi — gizli moda geçildi';

  @override
  String get failoverReasonHandshake =>
      'Kanal kurulamadı — başka biri deneniyor';

  @override
  String get failoverReasonManual => 'Elle değiştirme';

  @override
  String get failoverReasonNetworkChange =>
      'Ağ değişti — bağlantı operatöre uyarlandı';

  @override
  String failoverSwitchedTo(String protocol) {
    return '$protocol protokolüne geçiliyor…';
  }

  @override
  String get connectionErrorNodeMissing =>
      'Sunucu seçilmedi. Listeden bir tane seçin.';

  @override
  String get connectionErrorConnectFailed =>
      'Bağlanılamadı. İnternetinizi kontrol edin veya başka bir sunucu seçin.';

  @override
  String get connectionErrorSwitchFailed =>
      'Sunucu veya kanal değiştirilemedi. Önceki tünel hâlâ etkin — başka bir sunucu deneyin.';

  @override
  String get connectionErrorCoreUnavailable =>
      'Bu Fetu sürümü VPN\'i açamaz. Fetu\'yu resmi bir kaynaktan yükleyin.';

  @override
  String get connectionErrorCoreIntegrityFailed =>
      'Fetu ağ motoru dosyalarını doğrulayamadı. Fetu\'yu resmi bir kaynaktan yeniden yükleyin.';

  @override
  String get connectionErrorElevationRequired =>
      'Fetu\'yu yönetici olarak çalıştırın: ağ bağdaştırıcısı için gereklidir';

  @override
  String get connectionErrorDnsUnsupported =>
      'Ağ motoru seçilen DNS\'i desteklemiyor. Ayarlar → DNS\'i açın ve https://, tls:// veya h3:// adresi kullanın';

  @override
  String get connectionErrorRulesUnsupported =>
      'Bu Fetu sürümü mevcut yönlendirme kurallarını desteklemiyor. Kuralları basitleştirin veya Ayarlar\'dan başka bir sürüm seçin.';

  @override
  String get homeDisconnect => 'Bağlantıyı kes';

  @override
  String get homeStatusOff => 'Korumasız';

  @override
  String get homeStatusOffHint => 'Bağlanmak için bir sunucuya dokunun';

  @override
  String get homeStatusProtected => 'Korumalı';

  @override
  String get homeStatusSwitching => 'Sunucu değiştiriliyor';

  @override
  String get connectionStagePreparing => 'Bağlantı hazırlanıyor';

  @override
  String get connectionStageSecuring => 'Bağlanıyor…';

  @override
  String get connectionStageHint =>
      'Genellikle birkaç saniye sürer. Başka bir sunucuyu hemen seçebilirsiniz.';

  @override
  String get connectionStageDisconnectingHint =>
      'Lütfen bekleyin, bağlantı kesiliyor.';

  @override
  String get connectionStageSwitchingHint =>
      'Yeni sunucu denetlenirken koruma devam eder.';

  @override
  String homeSwitchedTo(String name) {
    return '$name sunucusuna geçildi';
  }

  @override
  String get homeUndo => 'Geri al';

  @override
  String homeServerActive(int ms) {
    return 'Bağlandı · $ms ms';
  }

  @override
  String get homeServerActiveNoPing => 'Bağlandı';

  @override
  String get homeSubscriptionMenu => 'Abonelik işlemleri';

  @override
  String get homeSelectServer => 'Sunucu seç';

  @override
  String get homeChooseServerHint => 'Aşağıdaki listeden bir sunucu seçin';

  @override
  String get homeSelectedServer => 'Seçili';

  @override
  String get smartSelectionTitle => 'Akıllı sunucu seçimi';

  @override
  String get smartSelectionSubtitle => 'En iyi sunucuyu otomatik seç';

  @override
  String get smartSelectionFinding => 'En iyi sunucu aranıyor…';

  @override
  String get smartSelectionUnavailable =>
      'Sunucu önerilemedi. Tekrar deneyin veya elle seçin.';

  @override
  String get connectionErrorDisconnectFailed =>
      'Bağlantı kesilemedi. Tekrar deneyin.';

  @override
  String get metricTime => 'Süre';

  @override
  String get metricPing => 'Gecikme';

  @override
  String get metricTraffic => 'Trafik';

  @override
  String serverHealthScoreValue(int score) {
    return 'Puan $score';
  }

  @override
  String get splitTitle => 'Bölünmüş tünelleme';

  @override
  String get splitTooltipAddRule => 'Kural ekle';

  @override
  String get splitSectionPresets => 'Hazır setler';

  @override
  String get splitSectionMyRules => 'Kurallarım';

  @override
  String get splitEmptyRules =>
      'Henüz kural yok.\nBir hazır set uygulayın veya «+» düğmesiyle kural ekleyin.';

  @override
  String get splitNewRule => 'Yeni kural';

  @override
  String get splitEditRule => 'Kuralı düzenle';

  @override
  String get splitFieldPattern => 'Desen';

  @override
  String get splitFieldType => 'Kural türü';

  @override
  String get splitFieldAction => 'İşlem';

  @override
  String get splitPatternRequired => 'Bir desen girin';

  @override
  String get ruleTypeDomain => 'Tam alan adı';

  @override
  String get ruleTypeDomainSuffix => 'Alan adı ve alt alan adları';

  @override
  String get ruleTypeKeyword => 'Anahtar kelime';

  @override
  String get ruleTypeRegex => 'Regex';

  @override
  String get ruleTypeCidr => 'IP / CIDR';

  @override
  String get ruleTypeGeoip => 'Özel IP\'ler (GeoIP)';

  @override
  String get ruleGeoipCountriesUnsupported =>
      'Ülke kodları yok sayılır. Bir .srs kural seti kullanın.';

  @override
  String get ruleTypeApp => 'Uygulama (Android)';

  @override
  String get ruleTypeDomainHint => 'örn. vk.com';

  @override
  String get ruleTypeDomainSuffixHint => 'örn. google.com';

  @override
  String get ruleTypeKeywordHint => 'örn. youtube';

  @override
  String get ruleTypeRegexHint => 'örn. ^ads\\d*\\.';

  @override
  String get ruleTypeCidrHint => 'örn. 192.168.1.0/24';

  @override
  String get ruleTypeGeoipHint => 'private';

  @override
  String get ruleTypeAppHint => 'örn. com.example.app';

  @override
  String get ruleTypeProcess => 'Masaüstü uygulaması';

  @override
  String get ruleTypeProcessHint => 'örn. steam.exe';

  @override
  String get ruleActionProxy => 'VPN üzerinden';

  @override
  String get ruleActionDirect => 'Doğrudan';

  @override
  String get ruleActionBlock => 'Engelle';

  @override
  String get ruleActionServer => 'Sunucu üzerinden';

  @override
  String get ruleSourcePreset => 'hazır set';

  @override
  String ruleEnabledSemantic(String pattern) {
    return '$pattern kuralı etkin';
  }

  @override
  String ruleDisabledSemantic(String pattern) {
    return '$pattern kuralı devre dışı';
  }

  @override
  String get splitTooltipDeleteRule => 'Kuralı sil';

  @override
  String get splitTooltipApplyPreset => 'Seti uygula';

  @override
  String get splitTooltipRemovePreset => 'Seti kaldır';

  @override
  String presetDomainsSuffix(int count) {
    return '$count alan adı';
  }

  @override
  String get presetRuDirectTitle => 'Rus web siteleri';

  @override
  String get presetRuDirectDescription =>
      'RU kaynakları tünelin dışında doğrudan gider';

  @override
  String get presetBlockedProxyTitle => 'Engellenen kaynaklar';

  @override
  String get presetBlockedProxyDescription =>
      'Ülkeden bağımsız olarak her zaman tünelden geçer';

  @override
  String get presetAdsBlockTitle => 'Reklamlar ve izleyiciler';

  @override
  String get presetAdsBlockDescription => 'Reklam alan adlarını engeller';

  @override
  String get presetSocialProxyTitle => 'Sosyal ağlar';

  @override
  String get presetSocialProxyDescription =>
      'Sosyal ağlar her zaman tünelden geçer';

  @override
  String get splitErrorLoadFailed => 'Kurallar yüklenemedi';

  @override
  String get splitErrorSaveFailed => 'Kurallar kaydedilemedi';

  @override
  String get splitErrorRuleNotFound => 'Kural bulunamadı';

  @override
  String get splitErrorPresetUnknown => 'Bilinmeyen kural seti';

  @override
  String get splitErrorNoProviderRules => 'Abonelikte uygulanabilir kural yok';

  @override
  String splitErrorLimitReached(int limit) {
    return 'Kural sınırına ulaşıldı ($limit)';
  }

  @override
  String splitErrorPatternTooShort(int min) {
    return 'Desen çok kısa (en az $min karakter)';
  }

  @override
  String splitErrorPatternTooLong(int max) {
    return 'Desen çok uzun (en fazla $max karakter)';
  }

  @override
  String get splitErrorPatternEmpty => 'Normalizasyondan sonra desen boş';

  @override
  String get splitErrorDuplicate => 'Bu kural zaten var';

  @override
  String get splitErrorInvalidRegex => 'Geçersiz düzenli ifade';

  @override
  String get splitErrorInvalidDomain => 'Bir alan adı bekleniyor, örn. vk.com';

  @override
  String get splitErrorInvalidKeyword =>
      'Anahtar kelime: harfler, rakamlar, noktalar ve tireler';

  @override
  String get splitErrorInvalidGeoip =>
      'private girin. Ülkeler için bir .srs kural seti kullanın.';

  @override
  String get splitErrorInvalidPackage =>
      'Paket adı bekleniyor, örn. com.example.app';

  @override
  String get splitErrorInvalidProcess => 'İşlem adı bekleniyor, örn. steam.exe';

  @override
  String get splitErrorInvalidPathPattern => 'Geçersiz uygulama klasörü deseni';

  @override
  String get splitErrorInvalidCidr =>
      'Geçersiz IP/CIDR (örnek: 192.168.1.0/24)';

  @override
  String get splitErrorReloadFailed =>
      'Kurallar kaydedildi ama etkin bağlantıya uygulanamadı';

  @override
  String get splitErrorRulesAfterReconnect =>
      'Kurallar kaydedildi. Yeniden bağlandıktan sonra geçerli olacak: mevcut bağlantı bunları uygulayamaz';

  @override
  String get splitErrorRulesUnsupportedByCore =>
      'Kurallar kaydedildi ama VPN onlarla bağlanmayacak: seçtiğiniz motor bunları uygulayamaz. Ayarlar\'dan başka bir motor seçin veya bu kuralları kaldırın';

  @override
  String get subTooltipRefresh => 'Aboneliği yenile';

  @override
  String get subTooltipAdd => 'Abonelik ekle';

  @override
  String get subTooltipRemove => 'Aboneliği kaldır';

  @override
  String get subRemoveTitle => 'Abonelik kaldırılsın mı?';

  @override
  String get subRemoveBody =>
      'Abonelik sunucuları listeden kaybolacak. VPN bağlıysa bağlantı kesilecek.';

  @override
  String get subRemoveConfirm => 'Kaldır';

  @override
  String get subRemoved => 'Abonelik kaldırıldı';

  @override
  String get subSectionServers => 'Sunucular';

  @override
  String get subEmptyTitle => 'Abonelik eklenmedi';

  @override
  String get subEmptyHint =>
      'Sağlayıcınızdan bir bağlantı alın ve buraya ekleyin';

  @override
  String get subAddButton => 'Abonelik ekle';

  @override
  String get subDefaultTitle => 'Abonelik';

  @override
  String subCopied(String value) {
    return 'Kopyalandı: $value';
  }

  @override
  String subConnectingTo(String node) {
    return '“$node” sunucusuna bağlanılıyor…';
  }

  @override
  String subConnectFailed(String node) {
    return '“$node” sunucusuna bağlanılamadı';
  }

  @override
  String subProviderRulesApplied(int count) {
    return 'Sağlayıcı kuralları uygulandı ($count)';
  }

  @override
  String get subDialogAddTitle => 'Abonelik ekle';

  @override
  String get subDialogHint =>
      'Sağlayıcınızdan gelen bağlantıyı yapıştırın veya QR kod tarayın.';

  @override
  String get subDialogFieldLabel => 'Abonelik URL\'si';

  @override
  String get subDialogFieldHint => 'https://provider.example/sub';

  @override
  String get subDialogLoad => 'Yükle';

  @override
  String get subPasteAndLoad => 'Yapıştır ve yükle';

  @override
  String get subPasteTooltip => 'Panodan yapıştır';

  @override
  String get subScanQrButton => 'QR kod tara';

  @override
  String get subFileButton => 'Dosya aç';

  @override
  String get subFileInvalid => 'Dosyada abonelik bağlantısı bulunamadı.';

  @override
  String get subTvShareButton => 'Telefondan QR ile al';

  @override
  String get subQrScannerTitle => 'QR kod tarayıcı';

  @override
  String get subQrScannerHint =>
      'Kamerayı bir abonelik QR koduna veya TV ekranınıza doğrultun';

  @override
  String get subQrInvalid => 'Bu QR kod abonelik bağlantısı içermiyor';

  @override
  String get subQrCameraDenied =>
      'Kamera erişimi gerekli. Lütfen ayarlardan etkinleştirin.';

  @override
  String get subTvReceiveTitle => 'Telefondan QR ile al';

  @override
  String get subTvReceiveHint =>
      'Telefonunuzda Fetu’yu açın ve bu kodu tarayın.';

  @override
  String get subTvReceiveWaiting => 'Telefondan abonelik bekleniyor…';

  @override
  String get subTvReceiveNoNetwork =>
      'Bu cihazı ev Wi-Fi\'nize veya kablolu ağınıza bağlayın';

  @override
  String get subTvSendTitle => 'TV\'ye gönder';

  @override
  String get subTvSendHint =>
      'TV\'niz için bir abonelik seçin veya ayrı bir anahtar yapıştırın.';

  @override
  String subTvTargetAddress(String address) {
    return 'TV adresi: $address';
  }

  @override
  String get subTvTargetPublicWarning =>
      'Bu adres ev ağınızda değil. Yalnızca TV\'niz olduğundan eminseniz gönderin.';

  @override
  String get subImportLinkLookalikeWarning =>
      'Uyarı: adres olağandışı karakterler içeriyor ve başka bir siteyi taklit ediyor olabilir. Yalnızca kaynağa güveniyorsanız ekleyin.';

  @override
  String get subTvSendOtherUrl => 'Başka bir bağlantı gönder';

  @override
  String get subTvSendOneDeviceNote =>
      'Sağlayıcınız anahtarları 1 cihazla sınırlıyorsa TV\'niz için ayrı bir anahtar yapıştırın.';

  @override
  String get subTvIssueNewTitle => 'Bu cihaz için ayrı anahtar oluştur';

  @override
  String get subTvIssueNewHint =>
      'Planınızdaki boş bir yuvayı kullanır. Kendi ayarları ve trafik istatistikleri vardır ve yalnızca tek cihazda çalışır.';

  @override
  String get subTvDeviceNameLabel => 'Cihaz adı';

  @override
  String get subTvDeviceNameHint => 'Örneğin: Salon TV';

  @override
  String get subTvNoFreeSlot =>
      'Plan yuvalarının tümü dolu. Değiştirmek için bir cihaz seçin.';

  @override
  String get subTvPickReplace => 'Değiştirilecek cihazı seçin';

  @override
  String get subTvIssueNotAllowed =>
      'Bu anahtar cihaz ekleyemez. Uygulamayı plan sahibinin anahtarıyla açın.';

  @override
  String get subTvIssueUnavailable =>
      'Yeni cihaz için anahtar alınamadı. Bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get subTvSendButton => 'TV\'ye gönder';

  @override
  String get subTvSendSuccess => 'Abonelik TV\'ye gönderildi';

  @override
  String get subImportLinkTitle => 'Abonelik eklensin mi?';

  @override
  String subImportLinkBody(String host) {
    return 'Bu bağlantı Fetu dışından geldi. Abonelik adresi: $host';
  }

  @override
  String get subImportLinkConfirm => 'Ekle';

  @override
  String get subImportLinkAdded => 'Abonelik eklendi';

  @override
  String get subTvSendUnreachable =>
      'TV\'ye ulaşılamıyor. Telefonunuzun ve TV\'nin aynı Wi-Fi ağında olduğundan emin olun.';

  @override
  String get subTvSendRejected =>
      'TV bağlantıyı reddetti. URL\'yi kontrol edip tekrar deneyin.';

  @override
  String get subClipboardEmpty => 'Panoda abonelik bağlantısı yok';

  @override
  String get subCopiedSafely => 'Kopyalandı';

  @override
  String get subLinkCopiedSafely =>
      'Bağlantı kopyalandı. Erişim anahtarı gibi gizli tutun.';

  @override
  String get subTooltipRefreshShort => 'Yenile';

  @override
  String get subTooltipRemoveShort => 'Kaldır';

  @override
  String get subTooltipMoreActions => 'Daha fazla işlem';

  @override
  String get subActionRemove => 'Aboneliği kaldır';

  @override
  String get subTooltipAddShort => 'Ekle';

  @override
  String get subUrlEmpty => 'Abonelik URL\'sini girin';

  @override
  String get subUrlScheme => 'Yalnızca https:// bağlantıları desteklenir';

  @override
  String get accountPlanNotSpecified => 'Plan belirtilmedi';

  @override
  String get accountExpiredLabel => 'süresi doldu';

  @override
  String accountDevices(int used, int max) {
    return 'Cihazlar: $max içinden $used';
  }

  @override
  String accountBalance(String value) {
    return 'Bakiye: $value';
  }

  @override
  String accountValidUntil(String date) {
    return '$date tarihine kadar geçerli';
  }

  @override
  String get trafficUnlimited => 'sınırsız';

  @override
  String get trafficOutOf => '/';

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
    return 'Sağlayıcı kuralları: $count';
  }

  @override
  String get providerRulesSubtitle => 'Abonelikten bölünmüş tünelleme';

  @override
  String get nodeConnect => 'Bağlan';

  @override
  String get subTooltipHideAnnouncement => 'Duyuruyu gizle';

  @override
  String get subTooltipCopy => 'Kopyala';

  @override
  String get subErrorEnterUrl => 'Abonelik URL\'sini girin';

  @override
  String get subErrorNoUpdateUrl => 'Güncelleme URL\'si ayarlanmadı';

  @override
  String get subErrorNetwork =>
      'Ağ kullanılamıyor veya abonelik sunucusu yanıt vermedi';

  @override
  String get subErrorServerError =>
      'Abonelik sunucusu geçici olarak kullanılamıyor — daha sonra tekrar deneyin';

  @override
  String get subErrorAccessDenied =>
      'Abonelik erişimi reddedildi (cihaz sınırını veya anahtar durumunu kontrol edin)';

  @override
  String get subErrorNotFound =>
      'Abonelik bulunamadı veya bağlantının süresi doldu';

  @override
  String get subErrorLoadFailed => 'Abonelik yüklenemedi';

  @override
  String get subErrorBroken => 'Kayıtlı abonelik bozuk';

  @override
  String get subErrorSaveFailed => 'Abonelik kaydedilemedi';

  @override
  String get subErrorInvalidKey =>
      'Geçersiz abonelik anahtarı (Base64 ve uzunluğu kontrol edin)';

  @override
  String get subErrorExpired => 'Aboneliğin süresi doldu';

  @override
  String get subErrorOutdatedVersion => 'Eski abonelik biçim sürümü';

  @override
  String get subErrorNoNodes => 'Kullanılabilir sunucu yok';

  @override
  String get subErrorInvalid => 'Geçersiz abonelik';

  @override
  String get subErrorSignature => 'Abonelik imzası geçersiz';

  @override
  String get subErrorSignatureRequired =>
      'Güncelleme imzasız geldi. Sağlayıcınızdan gelen yeni bir bağlantıyla aboneliği yeniden içe aktarın.';

  @override
  String get subBundleUnsupportedParameters =>
      'Bu abonelik dosyası desteklenmeyen şifreleme parametreleri kullanıyor.';

  @override
  String get realDelaySectionTitle => 'Bağlantı kontrolü';

  @override
  String get realDelayReady => 'Etkin VPN üzerinden yanıt süresini ölçün';

  @override
  String get realDelayProbing => 'Bağlantı kontrol ediliyor…';

  @override
  String get realDelayMeasure => 'Kontrol et';

  @override
  String get realDelayRecheck => 'Tekrar kontrol et';

  @override
  String realDelayValue(int ms) {
    return '$ms ms';
  }

  @override
  String get realDelayFailed => 'Sunucu yanıt vermedi';

  @override
  String get realDelayNoTunnel => 'Kontrol etmek için bir sunucuya bağlanın';

  @override
  String get telemetrySection => 'Tünel durumu';

  @override
  String get telemetryTunnelMode => 'Çekirdek';

  @override
  String get telemetryPlatform => 'Platform';

  @override
  String get telemetryNetwork => 'Ağ';

  @override
  String telemetryNetworkCaptive(String network) {
    return '$network (oturum açma gerekli)';
  }

  @override
  String get telemetryRoutingMode => 'Yönlendirme';

  @override
  String get telemetryLastError => 'Son hata';

  @override
  String get telemetryLatency => 'Gecikme (ping)';

  @override
  String telemetryLatencyValue(int ms) {
    return '$ms ms';
  }

  @override
  String get telemetryDownload => 'İndirme';

  @override
  String get telemetryUpload => 'Yükleme';

  @override
  String get telemetryDuration => 'Oturum süresi';

  @override
  String get telemetrySplitRules => 'Kurallar';

  @override
  String telemetrySplitRulesValue(int active, int total) {
    return '$total kuraldan $active etkin';
  }

  @override
  String get telemetrySubscription => 'Abonelik';

  @override
  String telemetrySubscriptionValue(String provider, int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes sunucu',
      one: '$nodes sunucu',
    );
    return '$provider · $_temp0';
  }

  @override
  String telemetrySubscriptionNodesOnly(int nodes) {
    String _temp0 = intl.Intl.pluralLogic(
      nodes,
      locale: localeName,
      other: '$nodes sunucu',
      one: '$nodes sunucu',
    );
    return '$_temp0';
  }

  @override
  String get telemetryNoValue => '—';

  @override
  String get reportSection => 'Tanılama raporu';

  @override
  String get reportCopy => 'Kopyala';

  @override
  String get reportShare => 'Paylaş';

  @override
  String get reportCopied => 'Rapor kopyalandı';

  @override
  String get reportNote =>
      'Rapor sunucu adresleri veya başka özel bilgi içermez';

  @override
  String get tunnelModeMock => 'mock';

  @override
  String reportLineGenerated(String date) {
    return '$date tarihli rapor';
  }

  @override
  String reportLineApp(String version) {
    return 'Uygulama: Fetu $version';
  }

  @override
  String reportLinePlatform(String platform) {
    return 'Platform: $platform';
  }

  @override
  String reportLineTunnel(String state, String protocol) {
    return 'Tünel: $state, protokol: $protocol';
  }

  @override
  String reportLineTunnelNoProtocol(String state) {
    return 'Tünel: $state';
  }

  @override
  String reportLineError(String error) {
    return 'Hata: $error';
  }

  @override
  String reportLineMetrics(String down, String up, String ping) {
    return 'Ölçümler: ↓ $down / ↑ $up, ping $ping ms';
  }

  @override
  String reportLineRealDelay(int value) {
    return 'Gecikme (HTTP 204): $value ms';
  }

  @override
  String get reportLineRealDelayMissing => 'Gecikme (HTTP 204): ölçülmedi';

  @override
  String reportLineNetwork(String network) {
    return 'Ağ: $network';
  }

  @override
  String reportLineRoutingMode(String mode, int active, int total) {
    return 'Yönlendirme: $mode ($total kuraldan $active etkin)';
  }

  @override
  String reportLineRules(int active, int total) {
    return 'Yönlendirme: $total kuraldan $active etkin';
  }

  @override
  String reportLineSubscription(String provider, int nodes) {
    return 'Abonelik: $provider, sunucular: $nodes';
  }

  @override
  String reportLineSubscriptionNodesOnly(int nodes) {
    return 'Abonelik: sunucular: $nodes';
  }

  @override
  String reportLineSubscriptionExpires(String date) {
    return 'Abonelik geçerlilik bitişi: $date';
  }

  @override
  String get reportLineNoSubscription => 'Abonelik: eklenmedi';

  @override
  String reportLineCore(String mode) {
    return 'Çekirdek: $mode';
  }

  @override
  String reportLineCoreChoices(String entries) {
    return 'Çekirdek seçenekleri: $entries';
  }

  @override
  String coreJournalEntry(String core, String reason, int count) {
    return '$core ($reason): $count';
  }

  @override
  String get routingSectionMode => 'Neler VPN\'den geçsin?';

  @override
  String get routingTabApps => 'Uygulamalar';

  @override
  String get routingTabSites => 'Siteler';

  @override
  String get routingTabLists => 'Listeler';

  @override
  String get routingAppsHintExcept =>
      'Belirli uygulamalar için istisna ayarlayın — modunuzu ve listelerinizi geçersiz kılar.';

  @override
  String get routingAppsHintOnly =>
      'VPN\'den gönderilecek uygulamaları seçin. Diğer tüm uygulamalar doğrudan bağlanır.';

  @override
  String get routingSitesHintExcept =>
      'Bir siteyi işaretleyin veya genel modunuzu geçersiz kılan özel bir kural ekleyin.';

  @override
  String get routingSitesHintOnly =>
      'VPN\'den geçmesi gereken siteleri ekleyin. Diğerleri doğrudan gider.';

  @override
  String routingSummaryExceptions(int count) {
    return 'İstisnalar: $count';
  }

  @override
  String get routingStrictNote =>
      'Tam koruma açık: her modda tüm internet VPN\'den geçer.';

  @override
  String get routingModeGlobalTitle => 'Her şey VPN\'den';

  @override
  String get routingModeGlobalDesc => 'Tüm internetiniz korumalı';

  @override
  String get routingModeSmartTitle => 'Yerel hariç her şey';

  @override
  String get routingModeSmartDesc => 'Bankalar ve yerel siteler doğrudan gider';

  @override
  String get routingModeSelectiveTitle => 'Yalnızca seçilenler';

  @override
  String get routingModeSelectiveDesc =>
      'Yalnızca seçtikleriniz VPN\'den geçer';

  @override
  String get routingModeGlobalShort => 'Tümü';

  @override
  String get routingModeSmartShort => 'Yerel hariç';

  @override
  String get routingModeSelectiveShort => 'Seçili';

  @override
  String routingModeEnabledNotice(String mode) {
    return '“$mode” moduna geçildi';
  }

  @override
  String get routingModeRefreshHint =>
      'Değişikliği görmek için açık sayfaları ve uygulamaları yenileyin.';

  @override
  String get providersRefreshDone => 'Abonelikler güncellendi';

  @override
  String providersRefreshPartial(int updated, int total) {
    return '$total aboneliğin $updated tanesi güncellendi';
  }

  @override
  String get providersRefreshFailed => 'Abonelikler güncellenemedi';

  @override
  String get providersRefreshFailedHint =>
      'Bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get providersRefreshEmpty => 'Güncellenecek bir şey yok';

  @override
  String get providersRefreshEmptyHint =>
      'Bu abonelikler için güncelleme bağlantısı yok.';

  @override
  String providersRefreshWithHealth(int reachable, int total) {
    return 'Güncellendi · $reachable/$total';
  }

  @override
  String get serverHealthCheckAction => 'Sunucuları denetle';

  @override
  String get serverHealthCheckingShort => 'Sunucular denetleniyor…';

  @override
  String serverHealthCheckingCount(int count) {
    return 'Kontrol: $count';
  }

  @override
  String serverHealthChecking(int done, int total) {
    return 'Sunucular denetleniyor… $total sunucudan $done';
  }

  @override
  String serverHealthReachable(int count) {
    return 'Yanıt verenler: $count';
  }

  @override
  String serverHealthUnreachable(int count) {
    return 'Yanıt vermeyenler: $count';
  }

  @override
  String serverHealthUnsupported(int count) {
    return 'Denetlenemeyen: $count';
  }

  @override
  String get serverHealthNoticeTitle => 'Sunucu denetimi';

  @override
  String serverHealthNoticeSummary(
      int reachable, int total, int unreachable, int unsupported) {
    return 'Yanıt veren: $total sunucudan $reachable. Yanıt vermeyen: $unreachable. Denetlenemeyen: $unsupported.';
  }

  @override
  String get serverHealthLegendHint =>
      'Yeşil nokta sunucunun yanıt verdiğini, kırmızı nokta vermediğini gösterir.';

  @override
  String get serverHealthNodeReachable => 'Sunucu yanıt veriyor';

  @override
  String get serverHealthNodeUnreachable => 'Sunucu yanıt vermiyor';

  @override
  String get serverHealthNodeUnsupported => 'Bağlanmadan denetlenemez';

  @override
  String get serverHealthNodeChecking => 'Sunucu denetleniyor';

  @override
  String get routingSectionPacks => 'Hazır paketler';

  @override
  String get routingSectionProviderPacks => 'Sağlayıcınızdan';

  @override
  String get routingSectionSmartOptions => 'Akıllı seçenekler';

  @override
  String get routingSectionQuickAdd =>
      'Bir web sitesini kontrol edin veya ekleyin';

  @override
  String get routingSectionExceptions => 'İstisnalarım';

  @override
  String get routingSectionAdvanced => 'Gelişmiş kurallar';

  @override
  String get routingRegionLabel => 'Ülkeniz';

  @override
  String get routingRegionGlobal => 'Dünya geneli';

  @override
  String get routingRegionRu => 'Rusya';

  @override
  String get routingRegionTr => 'Türkiye';

  @override
  String get routingRegionIr => 'İran';

  @override
  String get routingRegionCn => 'Çin';

  @override
  String get routingRegionKz => 'Kazakistan';

  @override
  String get routingRegionBy => 'Belarus';

  @override
  String get routingRegionAe => 'BAE';

  @override
  String get routingBypassLanTitle => 'Yerel ağ doğrudan';

  @override
  String get routingBypassLanDesc => 'Yönlendirici, yazıcılar ve akıllı ev';

  @override
  String get routingSplitDnsTitle => 'Akıllı DNS';

  @override
  String get routingSplitDnsDesc =>
      'Yerel siteleri ve bankaları hızlandırır, korumalı sorguları şifreli tutar';

  @override
  String routingRegionalDirectTitle(String region) {
    return '$region — doğrudan aç';
  }

  @override
  String get routingRegionalDirectDesc =>
      'Yerel siteler ve hizmetler VPN olmadan çalışır. Diğer her şey VPN\'den geçer.';

  @override
  String get routingRegionalDirectDescApps =>
      'Siteler ve uygulamalar VPN olmadan çalışır. Diğer her şey VPN\'den geçer.';

  @override
  String get routingRegionalDirectReady => 'Tam listeler indirildi';

  @override
  String get routingRegionalDirectPending =>
      'Listeler VPN bağlandıktan sonra otomatik indirilir';

  @override
  String get routingRegionalDirectDownloading => 'Listeler indiriliyor…';

  @override
  String get routingRegionalDirectFailed =>
      'Listeler sonraki VPN bağlantısında indirilecek';

  @override
  String get routingRegionalDirectOff => 'Kapalı: tüm trafik VPN\'den geçer';

  @override
  String routingRegionalDirectAppsCount(int count) {
    return 'Doğrudan giden uygulamalar: $count';
  }

  @override
  String get routingRegionalDirectVpnVisible =>
      'Bazı uygulamalar VPN\'in açık olduğunu hâlâ görebilir.';

  @override
  String get routingPackFilesTitle => 'Dosyalar:';

  @override
  String routingPackRegionTitle(String region) {
    return 'Yerel siteler ve bankalar ($region) — doğrudan';
  }

  @override
  String get routingPackRegionDesc =>
      'GitHub · RoscomVPN ve SagerNet (bankalar ve yerel hizmetler)';

  @override
  String get routingPackAdsTitle => 'Reklam ve izleyici engelleyici';

  @override
  String get routingPackAdsDesc =>
      'Rahatsız edici reklamları ve izleme alan adlarını engeller';

  @override
  String get routingPackAiTitle => 'AI hizmetleri — VPN üzerinden';

  @override
  String get routingPackAiDesc => 'GitHub · SagerNet (ChatGPT, Claude, Gemini)';

  @override
  String get routingPackStreamingTitle => 'Video ve sosyal — VPN üzerinden';

  @override
  String get routingPackStreamingDesc =>
      'GitHub · SagerNet (YouTube, Instagram, Discord)';

  @override
  String get routingPackProviderInlineTitle => 'Sağlayıcı kuralları';

  @override
  String get routingPackProviderInlineDesc =>
      'Aboneliğinizden yönlendirme listesi';

  @override
  String get routingPackProviderDefaultDesc =>
      'Sağlayıcınızdan otomatik güncellenen kural paketi';

  @override
  String get routingPackStatusReady => '.srs hazır';

  @override
  String get routingPackStatusPending => 'bağlanınca eşitlenir';

  @override
  String get routingPackStatusLkg => 'önbellekte (LKG)';

  @override
  String get routingPackStatusFailed => 'eşitleme başarısız';

  @override
  String get routingPackStatusInline => 'yerleşik';

  @override
  String get routingQuickInputHint => 'Site ara veya ekle (sber.ru, youtube)';

  @override
  String routingCheckResultProxy(String domain) {
    return '$domain şu an VPN\'den geçiyor';
  }

  @override
  String routingCheckResultDirect(String domain) {
    return '$domain şu an doğrudan gidiyor';
  }

  @override
  String routingCheckResultBlock(String domain) {
    return '$domain şu an engelleniyor';
  }

  @override
  String get routingCheckSourceUser => 'kuralınız sayesinde';

  @override
  String routingCheckSourcePack(String pack) {
    return '«$pack» paketi sayesinde';
  }

  @override
  String get routingCheckSourceMode => 'etkin yönlendirme modu sayesinde';

  @override
  String get routingQuickActionProxy => 'VPN üzerinden';

  @override
  String get routingQuickActionDirect => 'Doğrudan';

  @override
  String get routingQuickActionBlock => 'Engelle';

  @override
  String routingServiceGroupHint(String service, int count) {
    return '$service algılandı — $count alan adının tamamı ve CDN\'ler eklenecek';
  }

  @override
  String routingQuickAdded(String target) {
    return 'Eklendi: $target';
  }

  @override
  String get routingProviderSuggestionTitle =>
      'Sağlayıcınız farklı bölünmüş tünelleme ayarları öneriyor. Uygulansın mı?';

  @override
  String get routingProviderSuggestionApply => 'Sağlayıcı ayarlarını uygula';

  @override
  String get routingProviderSuggestionKeep => 'Benimkileri koru';

  @override
  String routingRulesSkippedOnLoad(int count) {
    return 'Kayıtlı bazı kurallar okunamadı: $count kayıt atlandı veya düzeltildi. Lütfen kural listenizi gözden geçirin.';
  }

  @override
  String routingInlineLimitOverflow(int dropped, int limit) {
    return 'Bazı kurallar sınıra sığmadı: $dropped kayıt atlandı (sınır $limit). Listeyi kısaltın veya bazı kuralları kapatın.';
  }

  @override
  String get routingEmptyExceptions =>
      'Burada henüz bir şey yok. Yukarıdan bir site ekleyin.';

  @override
  String get networkRoamingTitle => 'Ağlar ve dolaşım';

  @override
  String get networkRoamingSubtitle => 'Akıllı ağ geçişi';

  @override
  String get networkRoamingAutoNote =>
      'Fetu ağı, kanalı ve MTU\'yu kendi seçer';

  @override
  String get networkKindShortWifi => 'Wi-Fi';

  @override
  String get networkKindShortCellular => 'Mobil';

  @override
  String get networkKindShortEthernet => 'Ethernet';

  @override
  String get networkKindShortOther => 'Ağ';

  @override
  String get networkKindShortNone => 'Çevrimdışı';

  @override
  String get settingsBackgroundProtectionTitle => 'Arka plan çalışması';

  @override
  String get settingsBackgroundProtectionSubtitle =>
      'Pil tasarrufu istisnası ve otomatik başlatma';

  @override
  String get settingsBackgroundProtectionValue => 'Aç';

  @override
  String get networkRoamingCurrentTitle => 'Mevcut ağ';

  @override
  String get networkRoamingSmartTitle => 'Akıllı ağ devri';

  @override
  String get networkRoamingSmartDesc =>
      'Wi-Fi ve mobil veri arasında sorunsuz geçiş';

  @override
  String get networkRoamingCellularStealthTitle => 'Mobil ağ koruması';

  @override
  String get networkRoamingCellularStealthDesc =>
      'UDP engellendiğinde güvenilir kanal';

  @override
  String get networkRoamingTrustedTitle => 'Mevcut ağı güvenilir işaretle';

  @override
  String get networkRoamingTrustedDesc => 'Bu ağı güvenilir olarak işaretle';

  @override
  String get networkRoamingMakeTrusted => 'Güvenilir işaretle';

  @override
  String get networkRoamingIsTrusted => 'Güvenilir ağ (etkin)';

  @override
  String networkRoamingMtuLabel(int mtu) {
    return 'MTU: $mtu';
  }

  @override
  String get networkRoamingMtuAuto => 'Otomatik';

  @override
  String get networkRoamingCaptiveDetected =>
      'Uyarı: Wi-Fi yakalama portalı algılandı';

  @override
  String get networkRoamingHistoryTitle => 'Ağ geçmişi ve belleği';

  @override
  String get networkRoamingHistoryEmpty => 'Henüz ağ geçmişi kaydedilmedi';

  @override
  String get networkRoamingClearHistory => 'Ağ belleğini temizle';

  @override
  String get networkRoamingHistoryCleared => 'Ağ belleği temizlendi';

  @override
  String get networkRoamingStatusActive => 'Açık';

  @override
  String get networkRoamingStatusOff => 'Kapalı';

  @override
  String get appNameFull => 'Fetu';

  @override
  String get settingsAboutCoreTitle => 'Ağ çekirdeği';

  @override
  String get settingsAboutProtocolsTitle => 'Protokoller';

  @override
  String get aboutTermsTitle => 'Kullanım Koşulları';

  @override
  String get aboutPrivacyTitle => 'Gizlilik Politikası';

  @override
  String get legalLinkUnavailable => 'Belge tarayıcıda açılamadı.';

  @override
  String get subscriptionDisclosureTitle => 'Abonelik verileri';

  @override
  String get subscriptionDisclosureBody =>
      'Yükleme veya güncellemede Fetu sağlayıcıya abonelik bağlantısını, rastgele kurulum kimliğini ve OS sürümünü gönderir.';

  @override
  String get subscriptionDisclosureConfirm => 'İzin ver';

  @override
  String get vpnDisclosureTitle => 'VPN nasıl çalışır';

  @override
  String get vpnDisclosureBody =>
      'Android VPN trafiği seçtiğiniz sunucudan geçirir. Sağlayıcı IP’nizi görür; Fetu geçmişinizi geliştiriciye göndermez.';

  @override
  String get vpnDisclosureConfirm => 'Devam';

  @override
  String get aboutLicensesTitle => 'Açık kaynak lisansları';

  @override
  String get networkKindWifi => 'Wi-Fi ağı';

  @override
  String networkKindWifiNamed(String ssid) {
    return 'Wi-Fi ($ssid)';
  }

  @override
  String get networkKindCellular => 'Mobil veri';

  @override
  String get networkKindEthernet => 'Kablolu ağ';

  @override
  String get networkKindOther => 'Diğer ağ';

  @override
  String get networkKindNone => 'Bağlantı yok';

  @override
  String networkRoamingHistoryBest(String protocol, int count) {
    return 'En iyi: $protocol · $count örnek';
  }

  @override
  String get homeConnectHint =>
      'VPN\'i açmak için bir sunucuya dokunun. Kapatmak için tekrar dokunun.';

  @override
  String get homeConnectHintGotIt => 'Anladım';

  @override
  String get homeStatPing => 'Gecikme';

  @override
  String get popoverMoreRules => 'Kurallar ve siteler';

  @override
  String get popoverMoreNetworks => 'Mevcut ağ ve geçmiş';

  @override
  String get settingsSplitTitle => 'Bölünmüş tünelleme';

  @override
  String get routingSectionLists => 'Hazır listeler';

  @override
  String get routingSectionMySites => 'Sitelerim';

  @override
  String routingSectionProviderNamed(String name) {
    return '$name listeleri';
  }

  @override
  String get routingListsHintGlobal =>
      'Tüm trafik VPN\'den geçer. Burada reklam engellemeyi açabilirsiniz.';

  @override
  String get routingListsHintSmart =>
      'Etkin listeler doğrudan gider veya engellenir, diğer her şey VPN kullanır.';

  @override
  String get routingListsHintSelective =>
      'Yalnızca etkin listeler ve siteleriniz VPN\'den geçer. Diğer her şey doğrudandır.';

  @override
  String get routingPackInactive => 'Bu modda kullanılmıyor';

  @override
  String get routingNoProviderLists =>
      'Bu sağlayıcı kendi listelerini sunmuyor — Fetu\'nun yerleşik listeleri kullanılıyor.';

  @override
  String get settingsSubAutoUpdateTitle => 'Abonelik güncellemeleri';

  @override
  String get settingsSubAutoUpdateSubtitle => 'Sunucuları kendisi günceller';

  @override
  String get subAutoUpdateAutoShort => 'Sağlayıcı';

  @override
  String get subAutoUpdateAutoTitle => 'Sağlayıcı varsayılanı (Otomatik)';

  @override
  String get subAutoUpdateAutoHint =>
      'Sağlayıcı aralığını kullanır (yedek 1 sa)';

  @override
  String get subAutoUpdateOffShort => 'Kapalı';

  @override
  String get subAutoUpdateOffTitle => 'Kapalı';

  @override
  String get subAutoUpdateOffHint => 'Yalnızca elle yenileme';

  @override
  String get subAutoUpdate30mShort => '30dk';

  @override
  String get subAutoUpdate30mTitle => 'Her 30 dakikada';

  @override
  String get subAutoUpdate1hShort => '1sa';

  @override
  String get subAutoUpdate1hTitle => 'Her saat';

  @override
  String get subAutoUpdate90mShort => '1.5sa';

  @override
  String get subAutoUpdate90mTitle => 'Her 1,5 saatte';

  @override
  String get subAutoUpdate2hShort => '2sa';

  @override
  String get subAutoUpdate2hTitle => 'Her 2 saatte';

  @override
  String get subAutoUpdate6hShort => '6sa';

  @override
  String get subAutoUpdate6hTitle => 'Her 6 saatte';

  @override
  String get subAutoUpdate12hShort => '12sa';

  @override
  String get subAutoUpdate12hTitle => 'Her 12 saatte';

  @override
  String get subAutoUpdate24hShort => '24sa';

  @override
  String get subAutoUpdate24hTitle => 'Her 24 saatte';

  @override
  String subAutoUpdateLastUpdated(String time) {
    return 'Güncellendi: $time';
  }

  @override
  String get subUpdatedJustNow => 'Az önce güncellendi';

  @override
  String get subUpdatedOneMinuteAgo => '1 dakika önce güncellendi';

  @override
  String subUpdatedMinutesAgo(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes dakika önce güncellendi',
      one: '$minutes dakika önce güncellendi',
    );
    return '$_temp0';
  }

  @override
  String get subUpdatedOneHourAgo => '1 saat önce güncellendi';

  @override
  String subUpdatedHoursAgo(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours saat önce güncellendi',
      one: '$hours saat önce güncellendi',
    );
    return '$_temp0';
  }

  @override
  String get subUpdatedYesterday => 'Dün güncellendi';

  @override
  String subUpdatedDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün önce güncellendi',
      one: '$days gün önce güncellendi',
    );
    return '$_temp0';
  }

  @override
  String subUpdatedMinutesAgoShort(int minutes) {
    return '$minutes dk önce';
  }

  @override
  String subUpdatedHoursAgoShort(int hours) {
    return '$hours sa önce';
  }

  @override
  String subUpdatedDaysAgoShort(int days) {
    return '${days}g önce';
  }

  @override
  String get connectionErrorKillSwitchActive =>
      'VPN koptu — IP korunması için internet duraklatıldı.';

  @override
  String get connectionErrorKillSwitchUnavailable =>
      'Ağ engelleme açılamadı. Yeniden bağlanın veya sistem VPN ayarlarını kontrol edin.';

  @override
  String get connectionErrorOperatorRestricted =>
      'Ağınız şu anda internetin yalnızca bir kısmını geçiriyor. Bu Fetu\'nun hatası değil: Wi‑Fi veya sağlayıcınız sunuyorsa başka bir giriş noktası deneyin.';

  @override
  String get connectionErrorChannelsExhausted =>
      'Bu sunucunun tüm kanalları yanıt vermeyi bıraktı. Yeniden bağlanın veya başka bir sunucu seçin.';

  @override
  String get killSwitchBannerTitle => 'Güvenliğiniz için internet durduruldu';

  @override
  String get killSwitchBannerSubtitle =>
      'VPN beklenmedik şekilde düştü, bu yüzden internet kapalı — gerçek IP\'niz sızmayacak. Yeniden bağlanın veya korumayı kapatın.';

  @override
  String get killSwitchBannerUnlockAction => 'Bağlantıyı kes ve ağı aç';

  @override
  String get settingsKillSwitchTitle => 'Sızıntı koruması';

  @override
  String get settingsKillSwitchSubtitle => 'VPN koparsa interneti durdurur';

  @override
  String get settingsKillSwitchNeedsService =>
      '“Tüm kullanıcılar için” kurulum gerekir — Fetu yükleyicisini yeniden çalıştırın';

  @override
  String get settingsKillSwitchServiceUnavailable =>
      'Fetu hizmeti yanıt vermiyor. Uygulamayı veya bilgisayarı yeniden başlatın';

  @override
  String get settingsKillSwitchUnsupportedPlatform =>
      'Bu platformda desteklenmiyor';

  @override
  String get settingsKillSwitchForcedHint => 'Maksimum moduyla etkin';

  @override
  String get settingsKillSwitchToggleTitle => 'VPN olmadan ağı engelle';

  @override
  String get settingsKillSwitchChangePending => 'Ayar uygulanıyor…';

  @override
  String get settingsKillSwitchChangeFailed =>
      'Ağ engellemesi değiştirilemedi. Tekrar deneyin.';

  @override
  String get settingsKillSwitchSystemTitle => 'Telefon Fetu\'yu kapatırsa';

  @override
  String get settingsKillSwitchSystemShortLocked => 'Açık';

  @override
  String get settingsKillSwitchSystemShortPartial => 'Kısmi';

  @override
  String get settingsKillSwitchSystemShortOff => 'Kapalı';

  @override
  String get settingsKillSwitchSystemHintLocked =>
      'Açık · Fetu kapalıyken de korur';

  @override
  String get settingsKillSwitchSystemHintAlwaysOn =>
      'Kısmi · Android\'de VPN\'siz engellemeyi açın';

  @override
  String get settingsKillSwitchSystemHintOff =>
      'Kapalı · yalnız Fetu açıkken korur';

  @override
  String get settingsKillSwitchSystemAppBypassTitle => 'Doğrudan uygulamalar';

  @override
  String get settingsKillSwitchSystemAppBypassValue => 'Çalışmayı durduracak';

  @override
  String get networkRoamingCaptiveAutoPauseTitle =>
      'Wi-Fi oturumunda otomatik duraklat';

  @override
  String get networkRoamingCaptiveAutoPauseDesc =>
      'VPN, Wi-Fi oturum açma sayfalarında duraklar ve kendiliğinden devam eder';

  @override
  String get captiveBannerTitle => 'Wi-Fi oturumu gerekli';

  @override
  String captiveBannerNamedTitle(String ssid) {
    return 'Wi-Fi \"$ssid\" oturum istiyor';
  }

  @override
  String get captiveBannerSubtitleNeedPause =>
      'VPN etkinken oturum açma sayfaları yüklenemez. Oturumu tamamlamak için korumayı kısa süre duraklatın.';

  @override
  String get captiveBannerSubtitleKillSwitch =>
      'Kill Switch etkin. Wi-Fi\'ye giriş yapabilmek için korumayı geçici olarak duraklatmak üzere aşağıya dokunun.';

  @override
  String get captiveBannerActionPause => 'VPN\'i duraklat ve oturum aç';

  @override
  String get captiveBannerSubtitleSystemLockdown =>
      'Android, VPN dışında Wi-Fi oturum açmayı engeller. Engellemeyi yönetmek için sistem VPN ayarlarını açın.';

  @override
  String get captiveBannerActionVpnSettings => 'VPN ayarları';

  @override
  String get captiveBannerSubtitlePaused =>
      'Wi-Fi oturumu için VPN duraklatıldı — erişim açıldığında koruma otomatik devam edecek.';

  @override
  String get captiveBannerActionResume => 'VPN\'i sürdür';

  @override
  String get captiveBannerDismiss => 'Kapat';

  @override
  String get settingsDnsTitle => 'DNS ve filtreleme';

  @override
  String get settingsDnsSubtitle => 'Reklam ve izleme filtresi';

  @override
  String get dnsSheetTitle => 'DNS Sunucuları ve Koruma';

  @override
  String get dnsSheetSubtitle =>
      'Ziyaret ettiğiniz siteleri sağlayıcıdan ve yabancı Wi-Fi\'dan gizler';

  @override
  String get dnsActiveCardLabel => 'Şu an etkin';

  @override
  String dnsFallbackSummary(String name) {
    return 'Yedek: $name';
  }

  @override
  String get dnsSourceSubscription => 'Abonelik DNS\'i kullanılıyor';

  @override
  String get dnsSourceUser => 'Sizin seçiminiz';

  @override
  String get dnsSourceCustom => 'Sizin adresiniz';

  @override
  String get dnsSourceBadgeSubscription => 'Abonelikten';

  @override
  String get dnsFallbackAutoTag => 'otomatik';

  @override
  String get dnsJurisdictionUs => 'ABD';

  @override
  String get dnsJurisdictionCh => 'İsviçre';

  @override
  String get dnsJurisdictionCy => 'Kıbrıs';

  @override
  String get dnsJurisdictionCa => 'Kanada';

  @override
  String get dnsJurisdictionEu => 'Avrupa Birliği';

  @override
  String get dnsJurisdictionGr => 'Yunanistan';

  @override
  String get dnsJurisdictionRu => 'Rusya';

  @override
  String get dnsJurisdictionAt => 'Avusturya';

  @override
  String get dnsJurisdictionDk => 'Danimarka';

  @override
  String get dnsJurisdictionDe => 'Almanya';

  @override
  String get dnsJurisdictionRuEu => 'Rusya / AB';

  @override
  String get dnsJurisdictionOwn => 'Sizin';

  @override
  String dnsSubscriptionPresentOverridden(String name) {
    return 'Aboneliğin kendi DNS\'i ($name) var ama şu an sizin seçiminiz kullanılıyor.';
  }

  @override
  String dnsSubscriptionPresentActive(String name) {
    return 'Aboneliğin DNS\'i ($name) kullanılıyor. Kendinizinkini kullanmak için yukarıdan modu değiştirin.';
  }

  @override
  String get dnsConflictTitle => 'Hangi DNS kazanır';

  @override
  String get dnsConflictAlwaysUser => 'Benim seçimim';

  @override
  String get dnsConflictAlwaysUserHint =>
      'Her zaman aşağıda seçilen sunucuyu kullan';

  @override
  String get dnsConflictSubscriptionFirst => 'Abonelikten';

  @override
  String get dnsConflictSubscriptionFirstHint =>
      'Varsa aboneliğin DNS\'ini, yoksa aşağıda seçileni kullan';

  @override
  String get dnsCategoryAll => 'Tümü';

  @override
  String get dnsCategoryGeneral => 'Hızlı';

  @override
  String get dnsCategoryAdblock => 'Reklam engelleme';

  @override
  String get dnsCategorySecurity => 'Güvenlik';

  @override
  String get dnsCategoryFamily => 'Aile';

  @override
  String get dnsCategoryRegional => 'Bağımsız';

  @override
  String get dnsCategoryCustom => 'Özel / NextDNS';

  @override
  String get dnsBadgeNoLogs => 'Kayıt yok';

  @override
  String get dnsBadgeAdBlock => 'Reklam engelleme';

  @override
  String get dnsBadgeSecurity => 'Kötü amaçlı yazılım koruması';

  @override
  String get dnsBadgeFamilySafe => 'Aile dostu';

  @override
  String get dnsBadgeFast => 'Hızlı';

  @override
  String get dnsBadgeDnssec => 'Sahteciliğe karşı';

  @override
  String get dnsBadgeCensorFree => 'Filtresiz';

  @override
  String get dnsNextDnsIdLabel => 'NextDNS Profil Kimliği';

  @override
  String get dnsNextDnsIdHint => 'Örneğin: a1b2c3 (my.nextdns.io panelinden)';

  @override
  String get dnsNextDnsInvalidId =>
      'Geçerli bir NextDNS profil kimliği girin (4–24 harf/rakam)';

  @override
  String get dnsCustomAddressLabel => 'DNS Adresi (DoH / DoT / DoQ / IP)';

  @override
  String get dnsCustomAddressHint =>
      'https://dns.example.com/dns-query veya tls://... veya IP';

  @override
  String get dnsCustomInvalidAddress =>
      'Geçerli bir https://, tls://, quic://, h3:// URI veya IPv4/IPv6 adresi girin';

  @override
  String get dnsCustomApply => 'Uygula';

  @override
  String get dnsProviderFromSubscription => 'Abonelik DNS\'i';

  @override
  String get dnsVariantStandard => 'Standart';

  @override
  String get dnsVariantDefault => 'Varsayılan';

  @override
  String get dnsVariantUnfiltered => 'Filtresiz';

  @override
  String get dnsVariantAdblock => 'Reklam engelleyen';

  @override
  String get dnsVariantSecurity => 'Güvenlik';

  @override
  String get dnsVariantFamily => 'Aile';

  @override
  String get dnsVariantAdult => 'Yetişkin filtresi';

  @override
  String get dnsVariantSecured => 'Güvenli';

  @override
  String get dnsVariantEcs => 'Size yakın hızlı';

  @override
  String get dnsVariantHome => 'Ev';

  @override
  String get dnsVariantBasic => 'Temel';

  @override
  String get dnsVariantSafe => 'Güvenli';

  @override
  String get dnsVariantProtective => 'Koruyucu (AB)';

  @override
  String get dnsVariantProfile => 'Özel profil';

  @override
  String get dnsVariantCustom => 'Özel URL';

  @override
  String get dnsDescCloudflareStandard =>
      'Çok hızlı, filtreleme yok, kayıt yok.';

  @override
  String get dnsDescAdguardUnfiltered =>
      'AdGuard\'dan: hızlı ve güvenli, filtreleme yok.';

  @override
  String get dnsDescGoogleDns => 'Sahteciliğe karşı korumalı hızlı Google DNS.';

  @override
  String get dnsDescQuad9Unsecured =>
      'İsviçre kâr amacı gütmeyen kuruluş. Engel yok, kayıt yok.';

  @override
  String get dnsDescControlDP0 =>
      'Ücretsiz Control D DNS. Filtre veya kayıt yok.';

  @override
  String get dnsDescDns4EuUnfiltered =>
      'Avrupa bağımsız DNS\'i. Filtreleme veya kayıt yok.';

  @override
  String get dnsDescAdguardDefault =>
      'Tüm uygulamalarda reklamları ve izlemeyi engeller.';

  @override
  String get dnsDescControlDP2 =>
      'Reklamları, izlemeyi ve zararlı siteleri engeller. Kayıt gerekmez.';

  @override
  String get dnsDescLibreDnsNoads =>
      'Bağımsız açık Avrupa DNS\'i. Reklamları ve izlemeyi engeller.';

  @override
  String get dnsDescDns4EuNoads =>
      'Avrupa DNS\'i: reklamları ve tehlikeli siteleri engeller.';

  @override
  String get dnsDescRethinkDns =>
      'Açık kaynaklı gizli DNS. Reklamları ve izleyicileri engeller.';

  @override
  String get dnsDescQuad9Secured =>
      'İsviçre kâr amacı gütmeyen kuruluş. Kötü amaçlı yazılım ve kimlik avını engeller.';

  @override
  String get dnsDescQuad9Ecs =>
      'Quad9 Secured gibi ama size daha yakın sunucular seçer.';

  @override
  String get dnsDescCloudflareSecurity =>
      'Çok hızlı DNS. Kötü amaçlı yazılım ve kimlik avını engeller.';

  @override
  String get dnsDescControlDP1 =>
      'Ücretsiz Control D. Tehlikeli ve bulaşmış siteleri engeller.';

  @override
  String get dnsDescOpenDnsHome =>
      'Cisco DNS, yıllardır kanıtlanmış. Kimlik avını engeller.';

  @override
  String get dnsDescCleanBrowsingSecurity =>
      'Güvenlik DNS\'i: kötü amaçlı yazılım, madencilik ve kimlik avını engeller.';

  @override
  String get dnsDescDns4EuProtective => 'Siber tehdit korumalı Avrupa DNS\'i.';

  @override
  String get dnsDescYandexSafe =>
      'Rusya ve BDT\'de hızlı. Kimlik avı ve sahte siteleri engeller.';

  @override
  String get dnsDescAdguardFamily =>
      'Reklamları ve 18+ siteleri engeller, çocuklar için güvenli aramayı açar.';

  @override
  String get dnsDescCloudflareFamily =>
      'Zararlı siteleri ve yetişkin içeriği engeller.';

  @override
  String get dnsDescCleanBrowsingFamily =>
      'Sıkı filtre: 18+, proxy\'ler ve güvenli arama.';

  @override
  String get dnsDescCleanBrowsingAdult =>
      'Yetişkin içeriğini ve zararlı siteleri engeller.';

  @override
  String get dnsDescControlDFamily =>
      'Reklamları, kötü amaçlı yazılımları ve 18+ siteleri engeller.';

  @override
  String get dnsDescOpenDnsFamily =>
      'Cisco aile DNS\'i: 18+ ve kimlik avı sitelerini engeller.';

  @override
  String get dnsDescYandexFamily =>
      'Reklamları ve 18+ siteleri engeller, güvenli aramayı açar.';

  @override
  String get dnsDescDigitaleGesellschaft =>
      'İsviçre kâr amacı gütmeyen kuruluş. Kayıt ve engelleme yok.';

  @override
  String get dnsDescAppliedPrivacy =>
      'Avusturya bağımsız DNS\'i. Filtreleme veya veri toplama yok.';

  @override
  String get dnsDescUncensoredDns =>
      'Danimarka bağımsız DNS\'i. Filtreleme veya kayıt yok.';

  @override
  String get dnsDescDnsSb => 'Bağımsız: kayıt yok, filtreleme yok.';

  @override
  String get dnsDescLibreDnsStandard =>
      'Avrupa topluluk DNS\'i. Filtreleme yok, kayıt yok.';

  @override
  String get dnsDescYandexBasic =>
      'Rusya ve BDT için hızlı DNS. Filtreleme yok.';

  @override
  String get dnsDescComssOne =>
      'Bölgesel DNS: reklamları ve tehditleri engeller.';

  @override
  String get dnsDescNextDns =>
      'Profiliniz: my.nextdns.io\'dan kimliği yapıştırın.';

  @override
  String get dnsDescCustom => 'Adresiniz: DoH, DoT, DoQ veya IP.';

  @override
  String get commonClose => 'Kapat';

  @override
  String get trayShowWindow => 'Fetu\'yu aç';

  @override
  String get trayQuit => 'Çıkış';

  @override
  String get settingsSectionDesktop => 'SİSTEM VE BAŞLANGIÇ';

  @override
  String get settingsDesktopAutostartTitle => 'Otomatik başlatma';

  @override
  String get settingsDesktopAutostartSubtitle =>
      'Oturum açılışında başlar; kapatınca sistem tepsisine gider';

  @override
  String get settingsDesktopAutostartFailed =>
      'Oturum açılışında başlatma güncellenemedi';

  @override
  String get actionClear => 'Temizle';

  @override
  String get subQrToggleTorch => 'Feneri aç/kapat';

  @override
  String get startupRecoveryTitle => 'Uygulama depolaması yüklenemedi';

  @override
  String get startupRecoverySubtitle =>
      'Yerel ayarlar dosyası bozuk veya başka bir işlem tarafından kilitlenmiş.';

  @override
  String get startupRecoveryErrorLabel => 'Teknik kod';

  @override
  String get startupRecoveryRetry => 'Başlatmayı yinele';

  @override
  String get startupRecoveryReset => 'Ayarlar önbelleğini sıfırla';

  @override
  String get startupRecoveryResetNote =>
      'Güvenli depolamadaki abonelikler ve anahtarlar korunacak.';

  @override
  String get diagnosticsCoreLogSection => 'Olay günlüğü';

  @override
  String get diagnosticsCoreLogSubtitle => 'IP, alan adı veya anahtar yok';

  @override
  String get diagnosticsStartupWarningsTitle => 'Başlangıç uyarıları';

  @override
  String get diagnosticsCoreLogEmpty => 'Henüz çekirdek olayı veya uyarı yok';

  @override
  String get diagnosticsCoreLogRefresh => 'Günlüğü yenile';

  @override
  String get diagnosticsCoreLogCopy => 'Günlüğü kopyala';

  @override
  String get diagnosticsCoreLogCopied => 'Temizlenmiş günlük kopyalandı';

  @override
  String reportLineStartupWarnings(String warnings) {
    return 'Başlangıç uyarıları: $warnings';
  }

  @override
  String get reportSectionCoreLogs => 'Çekirdek günlüğü (temizlenmiş):';

  @override
  String get settingsUpdateCheckButton => 'Güncellemeleri kontrol et';

  @override
  String get settingsUpdateOpenPlay => 'Google Play\'de güncellemeler';

  @override
  String get settingsUpdateChecking => 'Sürüm kontrol ediliyor…';

  @override
  String get settingsUpdateUpToDate => 'En son sürüme sahipsiniz';

  @override
  String settingsUpdateAvailable(String version) {
    return '$version sürümü mevcut';
  }

  @override
  String get settingsUpdateDownload => 'Güncellemeyi indir';

  @override
  String get settingsUpdateError => 'Güncellemeler kontrol edilemedi';

  @override
  String get settingsUpdateOpenReleases => 'Sürümler sayfasını aç';

  @override
  String get subTooltipCabinet => 'Hesap ve plan';

  @override
  String get subCabinetFallbackSummary => 'Abonelik özeti';

  @override
  String subCabinetNodesCount(int count) {
    return 'Abonelikteki sunucular: $count';
  }

  @override
  String subTrafficResetAt(String date) {
    return 'Trafik $date tarihinde sıfırlanır';
  }

  @override
  String get subManageDevicesAction => 'Cihazlar';

  @override
  String get subRenewAction => 'Yenile';

  @override
  String get subOpenLinkFailed => 'Bağlantı açılamadı';

  @override
  String get settingsLanBypassTitle => 'Yerel ağ';

  @override
  String get settingsLanBypassSubtitle =>
      'Yönlendirici ve yazıcı — doğrudan, VPN\'siz';

  @override
  String get settingsIpv6Title => 'Modern adresler (IPv6)';

  @override
  String get settingsIpv6Subtitle =>
      'IPv6 sızıntıları zaten engelli. Yalnız bir site açılmıyorsa açın';

  @override
  String get settingsIpv6LockedStrict => 'Maksimum moduyla kapalı';

  @override
  String get settingsAutoConnectTitle => 'Otomatik bağlan';

  @override
  String get settingsAutoConnectSubtitle => 'Başlatmada VPN\'e bağlan';

  @override
  String get settingsAutoConnectOff => 'Elle';

  @override
  String get settingsAutoConnectOnLaunchLabel => 'Başlatmada';

  @override
  String get settingsAutoConnectUntrustedLabel => 'Güvenilmeyen Wi-Fi';

  @override
  String get settingsAutoConnectBothLabel => 'Başlatma ve Wi-Fi';

  @override
  String get settingsAutoConnectLaunchTitle => 'Uygulama açıldığında';

  @override
  String get settingsAutoConnectLaunchHint => 'Hemen son sunucuya bağlan';

  @override
  String get settingsAutoConnectUntrustedTitle =>
      'Güvenilmeyen Wi-Fi ağlarında';

  @override
  String get settingsAutoConnectUntrustedHint =>
      'Bilmediğiniz her Wi-Fi\'da VPN açılır';

  @override
  String networkRoamingTrustedHint(String name) {
    return 'Bu ağda otomatik bağlanmayı atla ($name)';
  }

  @override
  String get networkRoamingNoNetwork => 'Etkin ağ yok';

  @override
  String get networkRoamingMtuTitle => 'Özel MTU';

  @override
  String networkRoamingMtuValue(int mtu) {
    return '$mtu bayt';
  }

  @override
  String get networkRoamingMtuHint =>
      'Mobil ağlarda sayfalar takılırsa azaltın';

  @override
  String get settingsAppsSplitTitle => 'Uygulama başına yönlendirme';

  @override
  String get settingsAppsSplitSubtitle =>
      'Hangi uygulamaların VPN kullanacağını seçin';

  @override
  String settingsAppsSplitCount(int count) {
    return '$count kural';
  }

  @override
  String get appsPickerTitle => 'Uygulamalar (Android)';

  @override
  String get appsPickerSearchHint => 'Uygulama ara…';

  @override
  String get appsPickerShowSystem => 'Sistem';

  @override
  String get appsPickerLoading => 'Yüklü uygulamalar yükleniyor…';

  @override
  String get appsPickerEmpty => 'Eşleşen uygulama bulunamadı';

  @override
  String get appsPickerStateDefault => 'Modu izle';

  @override
  String get appsPickerActionProxy => 'VPN üzerinden';

  @override
  String get appsPickerActionDirect => 'Doğrudan';

  @override
  String get appsPickerActionBlock => 'Engelle';

  @override
  String get appsPickerActionServer => 'Sunucu üzerinden';

  @override
  String get appsPickerActionServerTitle => 'Sunucu üzerinden…';

  @override
  String get appsPickerActionServerHint =>
      'Her zaman seçilen sunucu üzerinden, VPN\'in geri kalanından ayrı';

  @override
  String get appsPickerServerPickTitle => 'Hangi sunucu?';

  @override
  String get appsPickerServerEmpty =>
      'Sabitlenebilecek sunucu yok. Abonelik ekleyin veya yenileyin.';

  @override
  String get appsPickerServerUnavailable => 'Sunucu kullanılamıyor';

  @override
  String get appsPickerServerUnavailableHint =>
      'Düğüm abonelikten kalkmış veya desteklenmiyor. Uygulama bekler ve başka sunucu seçene kadar çevrimdışı kalır.';

  @override
  String get appsPickerServerStrictHint =>
      'Tam koruma modunda özel sunucu seçimi geçersizdir';

  @override
  String get appsPickerActionDefault => 'Sıfırla';

  @override
  String get appsPickerGooglePlayNote =>
      'Ağ erişimi olan yüklü uygulamaları gösterir (Google Play uyumlu).';

  @override
  String get strictIsolationTooltip => 'Koruma ve gizlilik';

  @override
  String get settingsStrictIsolationTitle => 'Tam koruma';

  @override
  String get settingsStrictIsolationSubtitle =>
      'Tüm internet yalnız VPN üzerinden. Üç korumayı birden açar';

  @override
  String get strictIsolationStatusActive => 'Etkin';

  @override
  String get strictIsolationStatusOff => 'Kapalı';

  @override
  String get strictIsolationToggleTitle => 'Tam koruma';

  @override
  String get strictIsolationToggleHint =>
      'Tüm internet VPN\'den geçer, istisna yok';

  @override
  String get strictIsolationNoticePendingHint =>
      'VPN\'e bağlandığınızda koruma başlar.';

  @override
  String get strictIsolationNoticeOffHint =>
      'Yönlendirme kurallarınız yeniden etkin.';

  @override
  String get strictIsolationBlockLanTitle => 'Wi-Fi cihazlarından gizle';

  @override
  String get strictIsolationBlockLanHint =>
      'Yazıcı ve TV görünmez; ev interneti çalışmaya devam eder';

  @override
  String get strictIsolationPinIpTitle => 'Adresinizi izleyin';

  @override
  String get strictIsolationPinIpHint =>
      'Adres veya ülke değişirse interneti durdurur';

  @override
  String get strictIsolationStatusOffTitle => 'Standart koruma';

  @override
  String get strictIsolationStatusOffHint =>
      'Ev ağınız ve kurallarınız her zamanki gibi çalışır';

  @override
  String get protectionStatusKillSwitchTitle => 'Ağ engelleme açık';

  @override
  String get protectionStatusKillSwitchHint =>
      'VPN düşerse internet anında durur';

  @override
  String get protectionStatusKillSwitchHoldTitle =>
      'Güvenliğiniz için internet durduruldu';

  @override
  String get protectionStatusKillSwitchHoldHint =>
      'VPN düştü. Bir sunucuya yeniden bağlanın veya aşağıdan korumayı kapatın';

  @override
  String get protectionSummaryNormal => 'Standart';

  @override
  String get protectionSummaryStrict => 'Tam koruma';

  @override
  String get protectionSummaryIpv6Off => 'IPv6 kapalı';

  @override
  String get protectionSummaryIpv6On => 'IPv6 açık';

  @override
  String get protectionEnvExitTitle => 'Adres ve ortam kontrolü';

  @override
  String get protectionEnvDisconnectedHint =>
      'Çıkış IP\'sini ve ortamı incelemek için VPN\'e bağlanın';

  @override
  String get protectionEnvConnectedHint =>
      'IP türü, saat dilimi ve cihaz dili — incelemek için dokunun';

  @override
  String get protectionEnvExitCheck => 'Kontrol et';

  @override
  String get protectionEnvIpPinned => 'IP sabitlendi';

  @override
  String get protectionEnvIpResidential => 'Yerleşik IP';

  @override
  String get protectionEnvIpIsp => 'ISS IP';

  @override
  String get protectionEnvIpDatacenter => 'Veri merkezi';

  @override
  String get protectionEnvIpUnknown => 'IP türü bilinmiyor';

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
    return 'Dil $lang ✓';
  }

  @override
  String protectionEnvLangMismatch(String lang, String country) {
    return 'Dil $lang ≠ $country';
  }

  @override
  String get routingBypassLanStrictHint =>
      '“Koruma ve gizlilik” içinde yönetilir';

  @override
  String get strictIsolationStatusWaitingTitle => 'Tam koruma hazır';

  @override
  String get strictIsolationStatusWaitingHint =>
      'VPN\'e bağlanın — koruma otomatik başlar';

  @override
  String get strictIsolationStatusCheckingTitle => 'Koruma kontrol ediliyor…';

  @override
  String get strictIsolationStatusCheckingHint => 'Bu birkaç saniye sürer';

  @override
  String get strictIsolationStatusOkTitle => 'Tam koruma açık';

  @override
  String strictIsolationStatusOkHint(String exit) {
    return 'Tüm trafik VPN\'den · $exit';
  }

  @override
  String get strictIsolationStatusWarnTitle => 'Koruma etkin';

  @override
  String get strictIsolationStatusWarnDeviceHint =>
      'Cihaz saat dilimi veya dili sunucu ülkesinden farklı — bu sızıntı değil';

  @override
  String get strictIsolationStatusWarnDatacenterHint =>
      'Veri merkezi sunucusu — bazı siteler ek doğrulama isteyebilir';

  @override
  String get strictIsolationStatusUnverifiedTitle => 'Tam koruma açık';

  @override
  String get strictIsolationStatusUnverifiedHint =>
      'İnternetteki adresinizi kontrol etmek için dokunun';

  @override
  String get strictIsolationStatusMismatchTitle => 'Adres değişti';

  @override
  String get strictIsolationStatusMismatchHint =>
      'İnternet durduruldu — yeni adresi onaylayın';

  @override
  String get strictIsolationStatusMismatchDisconnectedHint =>
      'Tünel durdu — yeni adresi onaylayın';

  @override
  String get strictIsolationVerifyNow => 'Tekrar kontrol et';

  @override
  String get strictIsolationMismatchTitle => 'İnternet adresiniz değişti';

  @override
  String get strictIsolationDismissBanner => 'Uyarıyı kapat';

  @override
  String strictIsolationMismatchSubtitle(String prev, String next) {
    return 'Önce: $prev, şimdi: $next. Yeni adresi onaylayana kadar internet duraklatıldı.';
  }

  @override
  String strictIsolationMismatchDisconnectedSubtitle(String prev, String next) {
    return 'Önce: $prev, şimdi: $next. Adres değişti, bu yüzden VPN durdu — yeni adresi onaylayın.';
  }

  @override
  String get strictIsolationConfirmNewExit => 'Yeni çıkışı onayla';

  @override
  String get cabinetStatusActive => 'Etkin';

  @override
  String get cabinetStatusExpired => 'Süresi doldu';

  @override
  String get cabinetStatusTrial => 'Deneme';

  @override
  String get cabinetStatusLimited => 'Sınırlı';

  @override
  String get cabinetStatusDisabled => 'Devre dışı';

  @override
  String get cabinetMetricTraffic => 'Trafik';

  @override
  String get cabinetMetricDevices => 'Cihazlar';

  @override
  String get cabinetMetricExpires => 'Bitiş tarihi';

  @override
  String get cabinetGroupCabinet => 'Hesap ve bot';

  @override
  String get cabinetGroupSupport => 'Destek';

  @override
  String get cabinetGroupSocial => 'Sosyal ağlar';

  @override
  String get cabinetGroupDocs => 'Belgeler';

  @override
  String get cabinetGroupOther => 'Bağlantılar';

  @override
  String get cabinetLinkConfirmTitle => 'Site tarayıcıda açılsın mı?';

  @override
  String cabinetLinkConfirmBody(String host) {
    return '$host Fetu dışında açılır. Siteye güvenmiyorsanız parola veya kart bilgisi girmeyin.';
  }

  @override
  String get cabinetLinkConfirmIdn =>
      'Uyarı: adres olağandışı karakterler içeriyor — site başka birini taklit ediyor olabilir.';

  @override
  String get cabinetLinkOpen => 'Aç';

  @override
  String get cabinetDevicesTitle => 'Cihazlar';

  @override
  String get cabinetDevicesEmpty => 'Henüz cihaz yok';

  @override
  String get cabinetDevicesManage => 'Cihazları yönet';

  @override
  String get cabinetDeviceCurrent => 'Bu cihaz';

  @override
  String cabinetDeviceLastSeen(String date) {
    return 'Son görülme: $date';
  }

  @override
  String get cabinetDeviceRename => 'Yeniden adlandır';

  @override
  String get cabinetDeviceRenameTitle => 'Cihaz adı';

  @override
  String get cabinetDeviceRemove => 'Kaldır';

  @override
  String get cabinetDeviceRemoveTitle => 'Cihaz kaldırılsın mı?';

  @override
  String cabinetDeviceRemoveBody(String name) {
    return '\"$name\" VPN erişimini kaybedecek ve plan yuvası boşalacak.';
  }

  @override
  String get cabinetDeviceAdd => 'Cihaz ekle';

  @override
  String get cabinetDeviceAddHint =>
      'TV veya başka bir cihaz için ayrı anahtar oluşturur.';

  @override
  String get cabinetDeviceIssued => 'Anahtar oluşturuldu';

  @override
  String get cabinetDeviceIssuedHint =>
      'Bu abonelik bağlantısını yeni cihazda açın ve paylaşmayın.';

  @override
  String get cabinetDeviceCopyLink => 'Bağlantıyı kopyala';

  @override
  String get cabinetErrUnavailable =>
      'Hizmet kullanılamıyor. Bağlantınızı kontrol edip tekrar deneyin.';

  @override
  String get cabinetErrNotAllowed => 'Sağlayıcı bu işleme izin vermedi.';

  @override
  String get cabinetErrNotFound => 'Cihaz bulunamadı — listeyi yenileyin.';

  @override
  String get cabinetErrRateLimited => 'Çok fazla istek. Bir dakika bekleyin.';

  @override
  String get cabinetErrNoSlot =>
      'Plan yuvalarının tümü dolu. Kullanılmayan bir cihazı kaldırın.';

  @override
  String get cabinetErrInvalid => 'Sağlayıcı beklenmedik bir yanıt döndürdü.';

  @override
  String get cabinetDevicePickReplace =>
      'Plan yuvalarının tümü dolu. Yeni cihazın yerine geçeceği cihazı seçin';

  @override
  String get cabinetDeviceReplace => 'Değiştir';

  @override
  String cabinetTrafficLeft(String amount) {
    return '$amount kaldı';
  }

  @override
  String get cabinetQuotaExhausted => 'Limite ulaşıldı';

  @override
  String cabinetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün kaldı',
      one: '$days gün kaldı',
    );
    return '$_temp0';
  }

  @override
  String get cabinetExpiresToday => 'bugün bitiyor';

  @override
  String get cabinetExpiredNote => 'süresi doldu';

  @override
  String get routingStrictActiveTitle => 'Sıkı koruma etkin';

  @override
  String get routingStrictActiveBody =>
      'Tüm trafik yalnızca VPN\'den geçer. Yerel atlama kuralları duraklatıldı — yalnızca reklam engelleme etkin kalır.';

  @override
  String get routingSectionProviders => 'Hizmet kuralları';

  @override
  String get routingProviderAutoTitle => 'Otomatik (etkin VPN)';

  @override
  String routingProviderAutoDescActive(String name) {
    return 'Etkin kurallar: $name';
  }

  @override
  String get routingProviderAutoDescEmpty =>
      'Bağlandığınız VPN hizmetinin kurallarını kullanır';

  @override
  String get routingProviderBadgeActive => 'Etkin';

  @override
  String get routingProviderBadgePinned => 'Sabitlendi';

  @override
  String get routingProviderPinAction => 'Kullan';

  @override
  String routingProviderDetailsLabel(int count) {
    return 'Dahil ($count)';
  }

  @override
  String get routingProviderNoRulesDesc =>
      'Bu hizmetin özel listeleri yok — Fetu coğrafi tabanları etkin';

  @override
  String get routingPackDownloadAction => 'İndir';

  @override
  String get routingPackRefreshAction => 'Yenile';

  @override
  String get routingPackDeleteAction => 'Sil';

  @override
  String get routingPackActionsTooltip => 'İşlemler';

  @override
  String get routingProviderSummaryReady => 'Liste hazır ve etkin';

  @override
  String get routingProviderSummaryInline => 'Hizmet kuralları etkin';

  @override
  String get routingProviderSummaryPending => 'VPN bağlanınca yüklenir';

  @override
  String get routingProviderSummaryLkg => 'Kayıtlı liste kullanılıyor';

  @override
  String get routingProviderSummaryFailed => 'VPN bağlanınca yüklenir';

  @override
  String get routingProviderSummaryDisabled => 'Hizmet listesi devre dışı';

  @override
  String get routingProviderRemoveTooltip => 'Listeyi kaldır';

  @override
  String get routingSectionGeoBases => 'Hazır listeler · GitHub';

  @override
  String get routingGeoNeedVpnNote =>
      'Bu listeyi indirmek için VPN\'e bağlanın';

  @override
  String routingGeoSummaryReady(int ready, int total) {
    return 'GitHub\'dan indirildi: $total listenin $ready tanesi';
  }

  @override
  String get routingGeoSummaryNeedDownload =>
      'VPN bağlandıktan sonra otomatik indir';

  @override
  String get routingGeoSummaryFailed =>
      'Bu listeleri indirmek için VPN\'e bağlanın';

  @override
  String get routingGeoStatusReady => 'İndirildi';

  @override
  String get routingGeoStatusLkg => 'Önbellekten';

  @override
  String get routingRegionSelectHint =>
      'Yerel siteler ve bankaların doğrudan gitmesi için ülkenizi seçin';

  @override
  String get routingPackRknTitle =>
      'Doğrudan erişilemeyen kaynaklar — VPN üzerinden';

  @override
  String get routingPackRknDesc =>
      'GitHub · RunetFreedom (engellenen alan adları ve IP\'ler)';

  @override
  String get routingSectionBaseProtection => 'Temel koruma ve ağ';

  @override
  String get routingSectionCustomLists => 'Özel listeler (.srs)';

  @override
  String get routingCustomAddBtn => '.srs bağlantısı ekle';

  @override
  String get routingCustomSheetTitle => 'Özel kural listesi (.srs)';

  @override
  String get routingCustomSheetHint =>
      'Bir .srs listesine HTTPS bağlantısı yapıştırın (örneğin GitHub\'dan veya sağlayıcıdan).';

  @override
  String get routingCustomUrlLabel => 'Bağlantı https://.../*.srs';

  @override
  String get routingCustomNameLabel => 'Ad (isteğe bağlı)';

  @override
  String get routingCustomNameHint => 'Örneğin: Oyunlar veya Haberler';

  @override
  String get routingCustomActionLabel =>
      'Bu listedeki siteler nasıl yönlendirilsin?';

  @override
  String get routingCustomActionHint =>
      '.srs dosyası yalnızca adresler içerir, bu yüzden nasıl işleneceğini seçin:';

  @override
  String get routingCustomActionProxyDesc =>
      'Engellenen siteler, sosyal uygulamalar ve hizmetler için';

  @override
  String get routingCustomActionDirectDesc =>
      'Bankalar, yerel web siteleri ve hızlı doğrudan erişim için';

  @override
  String get routingCustomActionBlockDesc =>
      'Reklam, banner ve izleyici engelleme listeleri için';

  @override
  String get routingCustomStatusPending => 'VPN\'de yüklenir';

  @override
  String get routingCustomSubmitBtn => 'İndir ve ekle';

  @override
  String get routingCustomPasteBtn => 'Yapıştır ve ekle';

  @override
  String get routingCustomErrEmpty =>
      'Bir .srs dosyasına HTTPS bağlantısı girin';

  @override
  String get routingCustomErrHttps =>
      'Yalnızca güvenli https:// bağlantılara izin verilir';

  @override
  String get routingCustomErrDuplicate => 'Bu bağlantı zaten eklendi';

  @override
  String get routingCustomErrLimit => 'Özel liste sınırına ulaşıldı';

  @override
  String routingCustomSizeKb(int kb) {
    return '$kb KB';
  }

  @override
  String get routingCustomRefreshTooltip => 'Dosyayı yenile';

  @override
  String get routingCustomDeleteTooltip => 'Listeyi kaldır';

  @override
  String get routingRuleAlreadyViaVpn => 'Zaten VPN üzerinden';

  @override
  String get routingRuleAlreadyDirect => 'Zaten doğrudan';

  @override
  String get routingAppsConfiguredSection => 'Yapılandırılmış';

  @override
  String get routingAppsCatalogSection => 'Tüm uygulamalar';

  @override
  String get routingAppsSystemSection => 'Sistem bileşenleri';

  @override
  String get routingAppsSystemEmpty => 'Gizli sistem ağ uygulaması bulunamadı';

  @override
  String get routingAppActionDefaultHint => 'Seçili modu izler';

  @override
  String get routingAppActionDirectHint => 'Her zaman doğrudan, VPN\'siz';

  @override
  String get routingAppActionProxyHint =>
      'Her zaman VPN üzerinden (yerel olsa bile)';

  @override
  String get routingAppActionBlockHint => 'İnternet erişimini engelle';

  @override
  String get routingAppActionServerHint =>
      'Her zaman seçilen sunucu üzerinden, ana VPN\'den ayrı';

  @override
  String get routingRuleUnavailableExit => 'Sunucu kullanılamıyor';

  @override
  String get desktopAppsHintExcept =>
      'Bir uygulama seçin — hizmetleri ve klasöründeki her işlem bu kuralı izler.';

  @override
  String get desktopAppsHintOnly =>
      'VPN\'den geçmesi gereken uygulamaları işaretleyin. Diğerleri doğrudan kalır.';

  @override
  String get desktopAppsSearchHint => 'Uygulama ara…';

  @override
  String get desktopAppsShowRunning => 'Çalışan';

  @override
  String get desktopAppsLoading => 'Uygulamalar aranıyor…';

  @override
  String get desktopAppsEmpty => 'Bir şey bulunamadı';

  @override
  String get desktopAppsEmptyRunning =>
      'Şu an ağ erişimi olan çalışan uygulama yok';

  @override
  String get desktopAppsCatalogSection => 'Programlar';

  @override
  String get desktopAppsRunningSection => 'Şu an çalışan';

  @override
  String desktopAppsProcessCount(int count) {
    return 'İşlemler: $count';
  }

  @override
  String desktopAppsMoreProcesses(int count) {
    return '+$count daha';
  }

  @override
  String get desktopAppsRuleCovers => 'Kurala dahil';

  @override
  String get desktopAppsIncludeFolder => 'Uygulama klasöründeki tüm işlemler';

  @override
  String get desktopAppsIncludeFolderHint =>
      'Uygulama klasöründeki hizmetler, güncellemeler ve oyunlar';

  @override
  String get desktopAppsRunningSubtitle => 'Şu an çalışan';

  @override
  String get steamDirectPresetTitle => 'Steam ve oyunlar doğrudan';

  @override
  String get steamDirectPresetSubtitleApplyGames =>
      'Steam, güncelleme indirmeleri ve Steam klasörlerindeki oyunlar VPN\'i atlayarak bağlanır.';

  @override
  String get steamDirectPresetSubtitleApplyClientOnly =>
      'Steam ve hizmetleri VPN\'i atlar. Oyun klasörü bulunamadı — aşağıdaki Steam kuralından ekleyebilirsiniz.';

  @override
  String get steamDirectPresetSubtitleActiveGames =>
      'Steam, güncellemeler ve Steam klasörlerindeki oyunlar VPN\'i atlıyor.';

  @override
  String get steamDirectPresetSubtitleActiveClientOnly =>
      'Steam VPN\'i atlıyor. Oyun klasörleri kuralla kapsanmıyor.';

  @override
  String get routingSitesCatalogSection => 'Popüler siteler';

  @override
  String get routingSitesCustomSection => 'Yeni site';

  @override
  String routingSitesCatalogFooter(int count) {
    return 'Aramada $count+ daha fazla site — bir ad, alan adı veya takma ad yazın';
  }

  @override
  String routingSiteGroupSub(String domain, int count) {
    return '$domain · $count alan adı';
  }

  @override
  String get routingSiteActionDefaultHint =>
      'Mod kurallarını izle (kuralı kaldır)';

  @override
  String get routingSiteNoCatalogMatch =>
      'Katalogda bulunamadı — tam alan adını yazın (örn. site.org)';

  @override
  String get realDelaySuccess => 'Bağlantı çalışıyor';

  @override
  String get telemetryDetailsShow => 'Tüm parametreler';

  @override
  String get telemetryDetailsHide => 'Daralt';

  @override
  String get diagnosticsReportShow => 'Rapor metnini göster';

  @override
  String get diagnosticsReportHide => 'Rapor metnini gizle';

  @override
  String diagnosticsLogShowAll(int count) {
    return 'Tümünü göster ($count)';
  }

  @override
  String get diagnosticsLogCollapse => 'Günlüğü daralt';

  @override
  String get diagnosticsLevelInfo => 'Bilgi';

  @override
  String get diagnosticsLevelWarn => 'Uyarı';

  @override
  String get diagnosticsLevelError => 'Hata';

  @override
  String get diagnosticsLevelFatal => 'Kritik';

  @override
  String get diagnosticsSourceStartup => 'Başlangıç';

  @override
  String get diagnosticsSourceCore => 'Çekirdek';

  @override
  String get diagnosticsSourceTunnel => 'Tünel';

  @override
  String get diagnosticsSourceFailover => 'Yedek kanallar';

  @override
  String get diagnosticsSourceFlutter => 'Arayüz';

  @override
  String get diagnosticsSourcePlatform => 'Platform';

  @override
  String get diagnosticsSourceZone => 'Uygulama hataları';

  @override
  String get diagnosticsSourceStrictIsolation => 'Tam koruma';

  @override
  String get diagnosticsSourceAutoConnect => 'Otomatik bağlanma';

  @override
  String get diagnosticsEventInitFailed => 'Bir bileşen başlatılamadı';

  @override
  String get diagnosticsEventBootstrapFailed => 'Uygulama başlatılamadı';

  @override
  String get diagnosticsEventTunnelConnected => 'Tünel bağlandı';

  @override
  String get diagnosticsEventTunnelDisconnected => 'Tünel bağlantısı kesildi';

  @override
  String get diagnosticsEventTunnelError => 'Tünel hatası';

  @override
  String get diagnosticsEventTunnel => 'Tünel olayı';

  @override
  String get diagnosticsEventChannelsExhausted => 'Tüm kanallar kullanılamıyor';

  @override
  String get diagnosticsEventChannelSwitched => 'Yedek kanala geçildi';

  @override
  String get diagnosticsEventExitPinned => 'Çıkış adresi sabitlendi';

  @override
  String get diagnosticsEventExitConfirmed => 'Çıkış adresi doğrulandı';

  @override
  String get diagnosticsEventExitChanged => 'Çıkış adresi değişti';

  @override
  String get diagnosticsEventAutoConnectStarted => 'Otomatik bağlanma başladı';

  @override
  String get diagnosticsEventAutoConnectSkipped => 'Otomatik bağlanma atlandı';

  @override
  String get diagnosticsEventCoreEvent => 'Çekirdek olayı';

  @override
  String get diagnosticsEventCoreWarning => 'Çekirdek uyarısı';

  @override
  String get diagnosticsEventCoreError => 'Çekirdek hatası';

  @override
  String get diagnosticsEventCoreFatal => 'Kritik çekirdek hatası';

  @override
  String get diagnosticsEventFrameworkError => 'Arayüz hatası';

  @override
  String get diagnosticsEventPlatformError => 'Platform hatası';

  @override
  String get diagnosticsEventUnhandledError => 'İşlenmeyen hata';

  @override
  String get aboutTechnicalTitle => 'Teknik bilgiler';

  @override
  String get aboutTechnicalSubtitle => 'Çekirdek ve desteklenen protokoller';

  @override
  String get insecureTlsBannerTitle => 'TLS sertifika doğrulaması zayıflatıldı';

  @override
  String get insecureTlsBannerSubtitle =>
      'Seçili sunucu için sertifika doğrulaması kapalı. Trafik ele geçirilebilir.';

  @override
  String get serverInsecureTlsTooltip => 'TLS sertifika doğrulaması kapalı';

  @override
  String get sensitiveContentUnavailable =>
      'Ekran koruması kullanılamıyor. Gizliliği korumak için içerik gizlendi.';

  @override
  String get sensitiveContentRetry => 'Tekrar dene';

  @override
  String get sensitiveContentCopyFailed =>
      'Güvenli kopyalama yapılamadı — panoya hiçbir şey eklenmedi.';

  @override
  String get statusRestricted => 'Kısıtlı';

  @override
  String get homeErrorMore => 'Diğer';

  @override
  String get homeErrorSheetTitle => 'Neler deneyebilirsiniz';

  @override
  String get homeErrorActionFixTitle => 'Otomatik onar';

  @override
  String get homeErrorActionFixSubtitle =>
      'Ağı kontrol eder, başka bir protokol ve DNS dener';

  @override
  String get homeErrorActionRetryTitle => 'Tekrar dene';

  @override
  String get homeErrorActionRetrySubtitle => 'Aynı sunucuya yeniden bağlan';

  @override
  String get homeErrorActionCheckServersTitle => 'Tüm sunucuları kontrol et';

  @override
  String get homeErrorActionCheckServersSubtitle =>
      'Ulaşılabilir sunucuları yeşil noktayla işaretler';

  @override
  String get homeErrorActionDismissTitle => 'Anladım, kapat';

  @override
  String get homeErrorActionDismissSubtitle => 'Bu mesajı gizle';

  @override
  String get homeErrorActionUnlockKillSwitch => 'Ağın kilidini aç';

  @override
  String get subStillLoading =>
      'Uygulama kayıtlı verileri hâlâ yüklüyor. Bir saniye sonra tekrar deneyin.';

  @override
  String get settingsCheckServersOnRefreshTitle => 'Sunucu kontrolü';

  @override
  String get settingsCheckServersOnRefreshSubtitle =>
      'Yenilemeden sonra çalışanları göster';

  @override
  String get homeTourStepServer =>
      'VPN\'i açmak için herhangi bir sunucuya dokunun. Kapatmak için tekrar dokunun.';

  @override
  String get homeTourStepProtocol =>
      'Bir sunucuda birden fazla protokol varsa buradan elle seçim yapabilirsiniz.';

  @override
  String get homeTourStepRefreshTouch =>
      'Listeyi aşağı çekin — aboneliği yenileyip hangi sunucuların çalıştığını hemen kontrol edelim.';

  @override
  String get homeTourStepRefreshDesktop =>
      'F5 (veya Ctrl+R) tuşuna basın — listeyi yenileyip hangi sunucuların çalıştığını hemen kontrol edelim.';

  @override
  String get homeTourNext => 'İleri';

  @override
  String get homeTourDone => 'Anladım';

  @override
  String homeTourStepCounter(int current, int total) {
    return '$current / $total';
  }

  @override
  String get actionClose => 'Kapat';

  @override
  String get actionDone => 'Tamam';

  @override
  String get subShareAction => 'Paylaş';

  @override
  String get subShareSheetTitle => 'Abonelikleri paylaş';

  @override
  String get subShareSheetHint =>
      'Sağlayıcıları seçin ve gönderme yöntemini belirleyin.';

  @override
  String get subShareSelectAll => 'Tümü';

  @override
  String get subShareClearSelection => 'Temizle';

  @override
  String get subSharePickAtLeastOne => 'En az bir sağlayıcı seçin.';

  @override
  String get subShareDeviceTv => 'TV';

  @override
  String get subShareDeviceDesktop => 'Bilgisayar';

  @override
  String get subShareDeviceTablet => 'Tablet';

  @override
  String get subShareDevicePhone => 'Telefon';

  @override
  String get subShareSendTitleDesktop => 'Bilgisayara gönder';

  @override
  String get subShareSendTitleTablet => 'Tablete gönder';

  @override
  String get subShareSendTitlePhone => 'Telefona gönder';

  @override
  String get subShareManualLink => 'Bağlantıyı elle yapıştır';

  @override
  String get subShareBackToList => 'Listeden seç';

  @override
  String subShareFromDevice(String device) {
    return '«$device» cihazından';
  }

  @override
  String subShareConnectedTo(String device) {
    return 'Bağlandı: $device';
  }

  @override
  String subShareFreeSlots(int count) {
    return 'Boş yer: $count';
  }

  @override
  String get subShareLimitHint =>
      'Bazı abonelikler sığmayacak (9 sağlayıcı sınırı).';

  @override
  String get subShareWillUpdateBadge => 'Güncellenecek';

  @override
  String get subShareNewKeyBadge => 'Ayrı anahtar';

  @override
  String get subShareSharedLinkBadge => 'Ortak bağlantı';

  @override
  String subShareNearbyFound(String device) {
    return 'Yakında: $device';
  }

  @override
  String get subShareNearbySendAction => 'Abonelik göndermek için dokunun';

  @override
  String get subShareNearbyReceiveAction => 'Abonelik almak için dokunun';

  @override
  String get subShareScanReceiverButton => 'Alıcı QR kodunu tara';

  @override
  String get subShareShowQrButton => 'Paylaşım QR kodu göster';

  @override
  String get subShareNotReceiverQr =>
      'Bu bir alma QR kodu değil. Diğer cihazda \'Telefondan al\'ı açın.';

  @override
  String get subSharePullTitle => 'Abonelik paylaşımı';

  @override
  String subSharePullCount(int count) {
    return 'Seçili: $count';
  }

  @override
  String get subSharePullHint => 'Bu kodu başka bir cihazla tarayın.';

  @override
  String get subShareVisibleNearby => 'Ev Wi-Fi ağında yakında da görünür';

  @override
  String get subShareWindowsFirewallHint =>
      'Bağlanmazsa Windows Güvenlik Duvarı\'nda Fetu\'ya izin verin.';

  @override
  String get subShareSwitchToReceive => 'Kamera yok mu? QR göster';

  @override
  String get subShareSwitchToScan => 'Kamerayla tara';

  @override
  String get subSharePickOnSenderHint =>
      'Diğer cihazda sağlayıcıları seçin ve Gönder\'e dokunun.';

  @override
  String get subShareSendingTitle => 'Abonelikler gönderiliyor…';

  @override
  String get subShareReceivingTitle => 'Abonelikler alınıyor…';

  @override
  String get subShareDoneTitle => 'Tamamlandı';

  @override
  String get subShareStatusWaiting => 'Bekliyor';

  @override
  String get subShareStatusLoading => 'Yükleniyor…';

  @override
  String get subShareStatusAdded => 'Eklendi';

  @override
  String get subShareStatusUpdated => 'Güncellendi';

  @override
  String get subShareStatusLimit => 'Yer yok';

  @override
  String get subShareStatusFailed => 'Hata';

  @override
  String get subShareSasTitle => 'Kodu doğrula';

  @override
  String get subShareSasHintSender =>
      'Diğer ekranda aynı 4 hane görünüyorsa onaylayın.';

  @override
  String subShareSasHintReceiver(String device) {
    return '\"$device\" bağlanmak istiyor. Kodu doğrulayın.';
  }

  @override
  String get subShareSasConfirm => 'Kod eşleşiyor';

  @override
  String get subShareSasApprove => 'İzin ver';

  @override
  String get subShareSasDeclined => 'Bağlantı diğer cihazda reddedildi.';

  @override
  String get subShareDiagOffline =>
      'Wi-Fi veya Ethernet yok. Ev ağınıza bağlanın.';

  @override
  String get subShareDiagCellular =>
      'Telefon mobil veride. Göndermek için Wi-Fi\'yi açın.';

  @override
  String get subShareDiagIsolated =>
      'Ağ cihazlar arası bağlantıyı engelliyor. Aynı Wi-Fi\'yi, güvenlik duvarını kontrol edin veya .fetu dosyası gönderin.';

  @override
  String get subBundleExportTitle => 'Şifreli .fetu dosyası';

  @override
  String subBundleExportHint(int count) {
    return '$count abonelik şifrelenir. Dosyayı ve kodu ayrı paylaşın.';
  }

  @override
  String get subBundleCodeLabel => 'Koruma kodu';

  @override
  String get subBundleRegenerateCode => 'Yeni kod';

  @override
  String get subBundleCodeCopied => 'Kod kopyalandı';

  @override
  String get subBundleCodeTip => 'Bu kod olmadan dosya açılamaz.';

  @override
  String get subBundleCodeTooShort => 'En az 8 karakter.';

  @override
  String get subBundleSaveButton => '.fetu dosyası kaydet';

  @override
  String get subBundleSaved => '.fetu dosyası hazır';

  @override
  String get subBundleCreateFailed => '.fetu dosyası oluşturulamadı.';

  @override
  String get subBundleUnlockTitle => 'Korumalı .fetu dosyası';

  @override
  String get subBundleUnlockHint => 'Açmak için koruma kodunu girin.';

  @override
  String get subBundleUnlockButton => 'Aç';

  @override
  String get subBundleWrongCode => 'Yanlış kod veya bozuk dosya.';

  @override
  String subMultiFoundTitle(int count) {
    return 'Bulunan abonelik: $count';
  }

  @override
  String subMultiImportButton(int count) {
    return 'Ekle ($count)';
  }

  @override
  String get subErrorLimitReached =>
      'Sınıra ulaşıldı (9 sağlayıcı). Önce birini silin.';

  @override
  String get subShareDiagVpn =>
      'VPN açık; yerel Wi-Fi aktarımını engelleyebilir. Kısa süre kapatın veya .fetu dosyası gönderin.';

  @override
  String get subShareInterrupted =>
      'Bağlantı kesildi. Tekrar deneyin veya .fetu dosyası gönderin.';

  @override
  String get subShareSasTimeout =>
      'Doğrulama süresi doldu veya bağlantı kesildi.';

  @override
  String get subShareStatusCancelled => 'İptal edildi';

  @override
  String get subShareExpiredBadge => 'Süresi doldu';

  @override
  String get subShareSendToDeviceButton => 'Gönder';

  @override
  String get subShareRetry => 'Tekrar dene';

  @override
  String get subShareReceiveMore => 'Daha fazla al';

  @override
  String get subShareConfirmBatchTitle => 'Abonelikler eklensin mi?';

  @override
  String subShareConfirmBatchBody(String device, int count) {
    return '\"$device\" cihazından $count abonelik alındı.';
  }

  @override
  String subShareConfirmPublicHost(String address) {
    return 'Adres ev ağınızın dışında: $address. Yine de bağlanılsın mı?';
  }

  @override
  String get subShareLookalikeShort => 'Şüpheli benzer alan adı';

  @override
  String get subBundleSavedUnconfirmed =>
      'Sistem paylaşımına aktarıldı. Kodu ayrı gönderin.';

  @override
  String subBundleCodeReminder(String code) {
    return 'Dosya kodu: $code';
  }

  @override
  String get subBundleCustomPassHint =>
      'Bu kodu koruyun veya kendi şifrenizi girin (8+ karakter).';

  @override
  String get subBundleShowCode => 'Kodu göster';

  @override
  String get subBundleHideCode => 'Kodu gizle';

  @override
  String get subBundleFileTooLarge => 'Dosya çok büyük (256 KB sınırı).';

  @override
  String subMultiImportSummary(int added, int failed) {
    return 'Eklenen: $added, hata: $failed';
  }

  @override
  String get subBundleUseCustomMode => 'Özel şifre (büyük/küçük harf duyarlı)';

  @override
  String get templateGroupSemantics => 'Koruma şablonu';

  @override
  String get templateSmartShort => 'Yerel doğrudan';

  @override
  String get templateMaxShort => 'Maksimum';

  @override
  String get templateListShort => 'Listem';

  @override
  String get templateSmartTitle => 'Yerel doğrudan';

  @override
  String get templateSmartDescActive =>
      'Bankalar ve yerel siteler doğrudan, geri kalanı VPN üzerinden gider.';

  @override
  String get templateSmartDescPending =>
      'Bağlanınca uygulanır: bankalar ve yerel siteler doğrudan, geri kalanı VPN üzerinden.';

  @override
  String get templateMaxTitle => 'Tam koruma';

  @override
  String get templateMaxDescActive =>
      'Tüm trafik istisna ve sızıntı olmadan yalnızca VPN üzerinden geçer.';

  @override
  String get templateMaxDescPending =>
      'Bağlanınca uygulanır: tüm trafik istisnasız yalnızca VPN üzerinden.';

  @override
  String get templateListTitle => 'Listem';

  @override
  String get templateListDescActive =>
      'Yalnızca seçtiğiniz site ve uygulamalar VPN üzerinden gider.';

  @override
  String get templateListDescPending =>
      'Bağlanınca uygulanır: yalnızca seçilen site ve uygulamalar VPN üzerinden gider.';

  @override
  String get templateListEmptyHint =>
      'Liste şimdilik boş — Yönlendirme ayarlarından site veya uygulama ekleyin, yoksa hiçbir şey VPN’den geçmez.';

  @override
  String get templatePartialHint =>
      'Bazı ayarlar değiştirilemedi. Koruma ve yönlendirmeyi kontrol edin.';

  @override
  String get statusPaused => 'Duraklatıldı';

  @override
  String get templateSmartNoticeActive => 'Banka ve yerel VPN dışı';

  @override
  String get templateSmartNoticePending => 'Yerel siteler doğrudan gider';

  @override
  String get templateMaxNoticeActive => 'Tüm trafik VPN üzerinden';

  @override
  String get templateMaxNoticePending => 'Her şey VPN’den geçecek';

  @override
  String get templateListNoticeActive => 'VPN’den yalnızca liste';

  @override
  String get templateListNoticePending => 'Yalnızca listeniz VPN’den geçer';

  @override
  String get pauseActionContinue => 'Devam et';

  @override
  String get pauseActionOpenNetwork => 'Ağı aç';

  @override
  String get pauseActionDismiss => 'Gizle';

  @override
  String get pauseActionReconnect => 'Yeniden bağlan';

  @override
  String get pauseMismatchActive => 'Adres değişti — internet duraklatıldı.';

  @override
  String get pauseMismatchDisconnected => 'Adres değişti — yenisini onaylayın.';

  @override
  String get protectionShieldKillSwitchMaxHint => 'Maksimum moduyla etkin';

  @override
  String get protectionPrivacyDetailsTitle => 'Denetim ayrıntıları';

  @override
  String protectionShieldModeSubtitle(String mode) {
    return 'Mod: $mode';
  }

  @override
  String get protectionSummaryCustom => 'Ek koruma açık';

  @override
  String get subActionRefreshHint => 'Güncel sunucu listesini indir';

  @override
  String get serverHealthCheckHint => 'Hangi sunucuların yanıt verdiğini gör';

  @override
  String get subShareActionHint => 'Aboneliği başka bir cihaza aktar';

  @override
  String get subTooltipCabinetHint => 'Plan, trafik ve cihazlar';

  @override
  String get subActionRemoveHint => 'Bu sağlayıcıyı cihazdan kaldır';

  @override
  String get settingsUpdateActionCheck => 'Denetle';

  @override
  String get settingsUpdateActionRetry => 'Tekrar dene';

  @override
  String get settingsUpdateDownloadShort => 'İndir';

  @override
  String get settingsUpdateTapToDownload => 'İndirmek için dokunun';

  @override
  String updateBannerTitle(String version) {
    return 'Sürüm $version çıktı';
  }

  @override
  String get updateBannerSubtitle => 'Uygulama güncellemesi mevcut';

  @override
  String get updateBannerSubtitleVerified =>
      'İmza doğrulandı · güncellenebilir';

  @override
  String get updateBannerAction => 'Güncelle';

  @override
  String get updateBannerDismiss => 'Güncelleme bildirimini kapat';

  @override
  String get updateSheetTitle => 'Güncelleme mevcut';

  @override
  String get updateSheetBody =>
      'Resmî sürüm sayfası açılacak — ayarlarınız ve abonelikleriniz korunur.';

  @override
  String get updateSheetVerifiedBadge => 'Sürüm üst verisi imzası doğrulandı';

  @override
  String get updateSheetFallbackNote =>
      'Cihazınıza uygun dosyayı GitHub sürüm sayfasından indirin.';

  @override
  String get updateSheetLater => 'Daha sonra';

  @override
  String get settingsSignatureCopyTooltip => 'Parmak izini kopyala';

  @override
  String get settingsSignatureCopied => 'Parmak izi kopyalandı';

  @override
  String get cabinetSettingsTitle => 'Cihaz ayarları';

  @override
  String get cabinetSettingsManagedNote =>
      'Bu anahtarın DNS koruması ve listeleri yönetici tarafından belirlenir.';

  @override
  String get cabinetSettingsUnavailableNote =>
      'Sunucu filtre kataloğunu henüz yüklemedi — filtre yönetimi kullanılamıyor.';

  @override
  String get cabinetSettingsProtectionSection => 'DNS koruması ve reklamlar';

  @override
  String get cabinetSettingsListsTitle => 'Filtre listeleri';

  @override
  String get cabinetSettingsAllowTitle => 'Engelleme (istisnalar)';

  @override
  String get cabinetSettingsBlockTitle => 'Ek olarak engelle';

  @override
  String get cabinetSettingsSaved =>
      'Kaydedildi. Değişiklikler VPN yeniden bağlanmadan birkaç saniye içinde uygulanır.';

  @override
  String get cabinetSettingsTrafficTitle => 'Yönlendirme modu';

  @override
  String get cabinetSettingsTrafficSmart => 'Akıllı';

  @override
  String get cabinetSettingsTrafficFull => 'Tam';

  @override
  String get cabinetSettingsStrictDnsTitle => 'Katı DNS';

  @override
  String get cabinetSettingsStrictDnsHint =>
      'Tüm DNS trafiği yalnızca VPN üzerinden gider';

  @override
  String get cabinetSettingsDomainHint => 'example.com';

  @override
  String get cabinetSettingsAddDomain => 'Alan adı ekle';

  @override
  String get cabinetSettingsDomainInvalid =>
      'Bir alan adı girin, örn. example.com';

  @override
  String get cabinetSettingsDomainLimit => 'İstisna alan adı sınırına ulaşıldı';

  @override
  String get cabinetErrManaged =>
      'Bu anahtarın koruma ayarları yönetici tarafından yönetilir.';

  @override
  String get cabinetErrListNotAllowed =>
      'Bu liste sağlayıcının kurallarına göre kullanılamaz.';

  @override
  String get cabinetDeviceSettings => 'Cihaz ayarları';
}
