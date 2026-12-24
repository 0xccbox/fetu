import 'package:fetu/l10n/app_localizations.dart';
import 'package:fetu/l10n/app_localizations_ar.dart';
import 'package:fetu/l10n/app_localizations_en.dart';
import 'package:fetu/l10n/app_localizations_fa.dart';
import 'package:fetu/l10n/app_localizations_kk.dart';
import 'package:fetu/l10n/app_localizations_ru.dart';
import 'package:fetu/l10n/app_localizations_tr.dart';
import 'package:fetu/l10n/app_localizations_ur.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppLocalizations (RU/EN/UR/TR/FA/AR/KK паритет, правило 14/28)', () {
    final ru = AppLocalizationsRu();
    final en = AppLocalizationsEn();
    final ur = AppLocalizationsUr();
    final tr = AppLocalizationsTr();
    final fa = AppLocalizationsFa();
    final ar = AppLocalizationsAr();
    final kk = AppLocalizationsKk();

    test('все ключевые группы строк непустые в обеих локалях', () {
      // Представители каждой группы ключей arb: статусы, режимы,
      // настройки, failover, ошибки, split/subscription, диагностика.
      final ruKeys = [
        ru.statusConnected,
        ru.settingsAdvancedDisclosure,
        ru.uxTermSmartAccess,
        ru.failoverTitle,
        ru.connectionErrorConnectFailed,
        ru.splitTitle,
        ru.subErrorNetwork,
        ru.realDelaySuccess,
        ru.reportLineNoSubscription,
      ];
      final enKeys = [
        en.statusConnected,
        en.settingsAdvancedDisclosure,
        en.uxTermSmartAccess,
        en.failoverTitle,
        en.connectionErrorConnectFailed,
        en.splitTitle,
        en.subErrorNetwork,
        en.realDelaySuccess,
        en.reportLineNoSubscription,
      ];
      for (final value in ruKeys) {
        expect(value, isNotEmpty);
      }
      for (final value in enKeys) {
        expect(value, isNotEmpty);
      }
      final urKeys = [
        ur.statusConnected,
        ur.settingsAdvancedDisclosure,
        ur.uxTermSmartAccess,
        ur.failoverTitle,
        ur.connectionErrorConnectFailed,
        ur.splitTitle,
        ur.subErrorNetwork,
        ur.realDelaySuccess,
        ur.reportLineNoSubscription,
        ur.languageUrdu,
      ];
      for (final value in urKeys) {
        expect(value, isNotEmpty);
      }
      final trKeys = [
        tr.statusConnected,
        tr.settingsAdvancedDisclosure,
        tr.uxTermSmartAccess,
        tr.failoverTitle,
        tr.connectionErrorConnectFailed,
        tr.splitTitle,
        tr.subErrorNetwork,
        tr.realDelaySuccess,
        tr.reportLineNoSubscription,
        tr.languageTurkish,
      ];
      for (final value in trKeys) {
        expect(value, isNotEmpty);
      }
      final faKeys = [
        fa.statusConnected,
        fa.settingsAdvancedDisclosure,
        fa.uxTermSmartAccess,
        fa.failoverTitle,
        fa.connectionErrorConnectFailed,
        fa.splitTitle,
        fa.subErrorNetwork,
        fa.realDelaySuccess,
        fa.reportLineNoSubscription,
        fa.languagePersian,
      ];
      for (final value in faKeys) {
        expect(value, isNotEmpty);
      }
      final arKeys = [
        ar.statusConnected,
        ar.settingsAdvancedDisclosure,
        ar.uxTermSmartAccess,
        ar.failoverTitle,
        ar.connectionErrorConnectFailed,
        ar.splitTitle,
        ar.subErrorNetwork,
        ar.realDelaySuccess,
        ar.reportLineNoSubscription,
        ar.languageArabic,
      ];
      for (final value in arKeys) {
        expect(value, isNotEmpty);
      }
      final kkKeys = [
        kk.statusConnected,
        kk.settingsAdvancedDisclosure,
        kk.uxTermSmartAccess,
        kk.failoverTitle,
        kk.connectionErrorConnectFailed,
        kk.splitTitle,
        kk.subErrorNetwork,
        kk.realDelaySuccess,
        kk.reportLineNoSubscription,
        kk.languageKazakh,
      ];
      for (final value in kkKeys) {
        expect(value, isNotEmpty);
      }
    });

    test('ключевые строки различаются между RU и EN', () {
      expect(ru.statusConnected, isNot(equals(en.statusConnected)));
      expect(ru.splitTitle, isNot(equals(en.splitTitle)));
      expect(ru.settingsTitle, isNot(equals(en.settingsTitle)));
      expect(ur.settingsTitle, isNot(equals(en.settingsTitle)));
      expect(ur.statusConnected, isNot(equals(ru.statusConnected)));
      expect(tr.settingsTitle, isNot(equals(en.settingsTitle)));
      expect(fa.settingsTitle, isNot(equals(en.settingsTitle)));
      expect(ar.settingsTitle, isNot(equals(en.settingsTitle)));
      expect(kk.settingsTitle, isNot(equals(en.settingsTitle)));
    });

    test('локали корректно инициализируются', () {
      expect(AppLocalizationsRu().localeName, 'ru');
      expect(AppLocalizationsEn().localeName, 'en');
      expect(AppLocalizationsUr().localeName, 'ur');
      expect(AppLocalizationsTr().localeName, 'tr');
      expect(AppLocalizationsFa().localeName, 'fa');
      expect(AppLocalizationsAr().localeName, 'ar');
      expect(AppLocalizationsKk().localeName, 'kk');
    });

    test('поддерживаемые локали: ru, en, ur, tr, fa, ar и kk', () {
      expect(AppLocalizations.supportedLocales, contains(const Locale('ru')));
      expect(AppLocalizations.supportedLocales, contains(const Locale('en')));
      expect(AppLocalizations.supportedLocales, contains(const Locale('ur')));
      expect(AppLocalizations.supportedLocales, contains(const Locale('tr')));
      expect(AppLocalizations.supportedLocales, contains(const Locale('fa')));
      expect(AppLocalizations.supportedLocales, contains(const Locale('ar')));
      expect(AppLocalizations.supportedLocales, contains(const Locale('kk')));
      expect(AppLocalizations.supportedLocales, hasLength(7));
    });

    test('параметризованные строки подставляют значения', () {
      expect(ru.accountDevices(2, 5), contains('2'));
      expect(ru.accountDevices(2, 5), contains('5'));
      expect(en.presetDomainsSuffix(10), contains('10'));
      expect(ru.failoverSwitchedTo('Reality'), contains('Reality'));
      expect(ru.reportLineApp('1.0.0'), contains('1.0.0'));
      expect(ur.accountDevices(2, 5), contains('2'));
      expect(ur.accountDevices(2, 5), contains('5'));
      expect(ur.reportLineApp('1.0.0'), contains('1.0.0'));
      expect(tr.accountDevices(2, 5), contains('2'));
      expect(tr.accountDevices(2, 5), contains('5'));
      expect(fa.accountDevices(2, 5), contains('2'));
      expect(fa.accountDevices(2, 5), contains('5'));
      expect(ar.accountDevices(2, 5), contains('2'));
      expect(ar.accountDevices(2, 5), contains('5'));
      expect(kk.accountDevices(2, 5), contains('2'));
      expect(kk.accountDevices(2, 5), contains('5'));
    });

    test('делегат поддерживает ru, en, ur, tr, fa, ar и kk, en-US → en',
        () async {
      const delegate = AppLocalizations.delegate;

      expect(delegate.isSupported(const Locale('ru')), isTrue);
      expect(delegate.isSupported(const Locale('en')), isTrue);
      expect(delegate.isSupported(const Locale('ur')), isTrue);
      expect(delegate.isSupported(const Locale('tr')), isTrue);
      expect(delegate.isSupported(const Locale('fa')), isTrue);
      expect(delegate.isSupported(const Locale('ar')), isTrue);
      expect(delegate.isSupported(const Locale('kk')), isTrue);
      expect(delegate.isSupported(const Locale('fr')), isFalse);

      final loaded = await delegate.load(const Locale('en', 'US'));
      expect(loaded.localeName, 'en');

      final urdu = await delegate.load(const Locale('ur', 'PK'));
      expect(urdu.localeName, 'ur');

      final turkish = await delegate.load(const Locale('tr', 'TR'));
      expect(turkish.localeName, 'tr');

      final persian = await delegate.load(const Locale('fa', 'IR'));
      expect(persian.localeName, 'fa');

      final arabic = await delegate.load(const Locale('ar', 'EG'));
      expect(arabic.localeName, 'ar');

      final kazakh = await delegate.load(const Locale('kk', 'KZ'));
      expect(kazakh.localeName, 'kk');
    });
  });
}
