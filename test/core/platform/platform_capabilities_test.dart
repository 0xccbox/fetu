import 'dart:io';

import 'package:fetu/core/constants/desktop_constants.dart';
import 'package:fetu/core/constants/windows_core_constants.dart';
import 'package:fetu/core/platform/deep_link_channel.dart';
import 'package:fetu/core/platform/desktop_apps_channel.dart';
import 'package:fetu/core/platform/desktop_power_channel.dart';
import 'package:fetu/core/platform/platform_capabilities.dart';
import 'package:fetu/core/platform/service/service_endpoint.dart';
import 'package:fetu/core/platform/service/service_vpn_channel.dart';
import 'package:fetu/core/platform/vpn_channel_factory.dart';
import 'package:fetu/core/platform/vpn_method_channel.dart';
import 'package:fetu/core/platform/windows/windows_vpn_channel.dart';
import 'package:fetu/features/connection/services/background_protection_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlatformCapabilities матрица платформ', () {
    final expected = <PlatformKind, Map<String, bool>>{
      PlatformKind.android: {
        'isAndroid': true,
        'isIOS': false,
        'isWindows': false,
        'isLinux': false,
        'isMacOS': false,
        'isWeb': false,
        'isMobile': true,
        'isDesktop': false,
        'vpnMethod': true,
        'vpnService': false,
        'windowsCore': false,
        'background': true,
        'appRouting': true,
        'desktopApps': false,
        'power': false,
        'deepLinks': true,
        'desktopShell': false,
        'androidShell': true,
        'filePicker': true,
        'sensitive': true,
        'secureStorage': true,
        'appSignature': true,
      },
      PlatformKind.ios: {
        'isAndroid': false,
        'isIOS': true,
        'isWindows': false,
        'isLinux': false,
        'isMacOS': false,
        'isWeb': false,
        'isMobile': true,
        'isDesktop': false,
        'vpnMethod': true,
        'vpnService': false,
        'windowsCore': false,
        'background': false,
        'appRouting': false,
        'desktopApps': false,
        'power': false,
        'deepLinks': true,
        'desktopShell': false,
        'androidShell': false,
        'filePicker': false,
        'sensitive': false,
        'secureStorage': false,
        'appSignature': false,
      },
      PlatformKind.macos: {
        'isAndroid': false,
        'isIOS': false,
        'isWindows': false,
        'isLinux': false,
        'isMacOS': true,
        'isWeb': false,
        'isMobile': false,
        'isDesktop': true,
        'vpnMethod': false,
        'vpnService': true,
        'windowsCore': false,
        'background': false,
        'appRouting': false,
        'desktopApps': false,
        'power': false,
        'deepLinks': false,
        'desktopShell': true,
        'androidShell': false,
        'filePicker': false,
        'sensitive': false,
        'secureStorage': false,
        'appSignature': false,
      },
      PlatformKind.windows: {
        'isAndroid': false,
        'isIOS': false,
        'isWindows': true,
        'isLinux': false,
        'isMacOS': false,
        'isWeb': false,
        'isMobile': false,
        'isDesktop': true,
        'vpnMethod': false,
        'vpnService': true,
        'windowsCore': true,
        'background': false,
        'appRouting': true,
        'desktopApps': true,
        'power': true,
        'deepLinks': true,
        'desktopShell': true,
        'androidShell': false,
        'filePicker': false,
        'sensitive': false,
        'secureStorage': false,
        'appSignature': false,
      },
      PlatformKind.linux: {
        'isAndroid': false,
        'isIOS': false,
        'isWindows': false,
        'isLinux': true,
        'isMacOS': false,
        'isWeb': false,
        'isMobile': false,
        'isDesktop': true,
        'vpnMethod': false,
        'vpnService': true,
        'windowsCore': false,
        'background': false,
        'appRouting': true,
        'desktopApps': true,
        'power': false,
        'deepLinks': false,
        'desktopShell': true,
        'androidShell': false,
        'filePicker': false,
        'sensitive': false,
        'secureStorage': false,
        'appSignature': false,
      },
      PlatformKind.fuchsia: {
        'isAndroid': false,
        'isIOS': false,
        'isWindows': false,
        'isLinux': false,
        'isMacOS': false,
        'isWeb': false,
        'isMobile': false,
        'isDesktop': false,
        'vpnMethod': false,
        'vpnService': false,
        'windowsCore': false,
        'background': false,
        'appRouting': false,
        'desktopApps': false,
        'power': false,
        'deepLinks': false,
        'desktopShell': false,
        'androidShell': false,
        'filePicker': false,
        'sensitive': false,
        'secureStorage': false,
        'appSignature': false,
      },
      PlatformKind.web: {
        'isAndroid': false,
        'isIOS': false,
        'isWindows': false,
        'isLinux': false,
        'isMacOS': false,
        'isWeb': true,
        'isMobile': false,
        'isDesktop': false,
        'vpnMethod': false,
        'vpnService': false,
        'windowsCore': false,
        'background': false,
        'appRouting': false,
        'desktopApps': false,
        'power': false,
        'deepLinks': false,
        'desktopShell': false,
        'androidShell': false,
        'filePicker': false,
        'sensitive': false,
        'secureStorage': false,
        'appSignature': false,
      },
    };

    for (final kind in PlatformKind.values) {
      test('$kind: возможности соответствуют матрице', () {
        final caps = PlatformCapabilities(kind);
        final row = expected[kind]!;
        expect(caps.isAndroid, row['isAndroid']);
        expect(caps.isIOS, row['isIOS']);
        expect(caps.isWindows, row['isWindows']);
        expect(caps.isLinux, row['isLinux']);
        expect(caps.isMacOS, row['isMacOS']);
        expect(caps.isWeb, row['isWeb']);
        expect(caps.isMobile, row['isMobile']);
        expect(caps.isDesktop, row['isDesktop']);
        expect(caps.supportsVpnMethodChannel, row['vpnMethod']);
        expect(caps.supportsVpnSystemService, row['vpnService']);
        expect(caps.supportsWindowsDirectCore, row['windowsCore']);
        expect(caps.supportsBackgroundProtection, row['background']);
        expect(caps.supportsAppRouting, row['appRouting']);
        expect(caps.supportsDesktopApps, row['desktopApps']);
        expect(caps.supportsDesktopPowerEvents, row['power']);
        expect(caps.supportsDeepLinks, row['deepLinks']);
        expect(caps.supportsDesktopShell, row['desktopShell']);
        expect(caps.supportsAndroidShell, row['androidShell']);
        expect(caps.supportsSubscriptionFilePicker, row['filePicker']);
        expect(caps.supportsSensitiveContent, row['sensitive']);
        expect(caps.supportsAndroidSecureStorage, row['secureStorage']);
        expect(caps.supportsAppSignature, row['appSignature']);
      });
    }

    test('подписи платформ для диагностики', () {
      expect(
        const PlatformCapabilities(PlatformKind.android).platformLabel,
        'Android',
      );
      expect(const PlatformCapabilities(PlatformKind.ios).platformLabel, 'iOS');
      expect(
        const PlatformCapabilities(PlatformKind.macos).platformLabel,
        'macOS',
      );
      expect(
        const PlatformCapabilities(PlatformKind.windows).platformLabel,
        'Windows',
      );
      expect(
        const PlatformCapabilities(PlatformKind.linux).platformLabel,
        'Linux',
      );
      expect(const PlatformCapabilities(PlatformKind.web).platformLabel, 'Web');
    });

    test('current() определяет реальную ОС хоста', () {
      final expectedKind = Platform.isAndroid
          ? PlatformKind.android
          : Platform.isIOS
              ? PlatformKind.ios
              : Platform.isMacOS
                  ? PlatformKind.macos
                  : Platform.isWindows
                      ? PlatformKind.windows
                      : Platform.isLinux
                          ? PlatformKind.linux
                          : PlatformKind.fuchsia;
      expect(PlatformCapabilities.current().kind, expectedKind);
    });
  });

  group('Платформенные каналы используют PlatformCapabilities', () {
    test('defaultVpnChannel выбирает канал по возможностям', () {
      forceMethodChannelForTests = false;
      addTearDown(() => forceMethodChannelForTests = false);
      expect(
        defaultVpnChannel(
          capabilities: const PlatformCapabilities(PlatformKind.android),
        ),
        same(VpnMethodChannel.instance),
      );
      expect(
        defaultVpnChannel(
          capabilities: const PlatformCapabilities(PlatformKind.ios),
        ),
        same(VpnMethodChannel.instance),
      );
      expect(
        defaultVpnChannel(
          capabilities: const PlatformCapabilities(PlatformKind.web),
        ),
        same(VpnMethodChannel.instance),
      );
      expect(
        defaultVpnChannel(
          capabilities: const PlatformCapabilities(PlatformKind.linux),
        ),
        same(ServiceVpnChannel.instance),
      );
      if (readServiceEndpoint() == null) {
        expect(
          defaultVpnChannel(
            capabilities: const PlatformCapabilities(PlatformKind.windows),
          ),
          same(WindowsVpnChannel.instance),
        );
      }
    });

    test('фоновая защита создаёт канал только на Android', () async {
      const channel = MethodChannel('com.fetu.app/method_channel');
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls++;
        if (call.method == 'isIgnoringBatteryOptimizations') return true;
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final android = BackgroundProtectionService(
        capabilities: const PlatformCapabilities(PlatformKind.android),
      );
      expect(await android.isBatteryOptimizationIgnored(), isTrue);
      expect(calls, 1);

      calls = 0;
      final linux = BackgroundProtectionService(
        capabilities: const PlatformCapabilities(PlatformKind.linux),
      );
      expect(await linux.isBatteryOptimizationIgnored(), isTrue);
      expect(calls, 0);
    });

    test('DeepLinkChannel слушает канал только на поддерживаемых ОС', () async {
      const channel = MethodChannel(DeepLinkChannel.channelName);
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls++;
        if (call.method == 'consumePendingDeepLink') {
          return 'fetu://tv?h=1.2.3.4';
        }
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final android = DeepLinkChannel(
        capabilities: const PlatformCapabilities(PlatformKind.android),
      );
      addTearDown(android.dispose);
      expect(await android.consumePendingLink(), 'fetu://tv?h=1.2.3.4');
      expect(calls, 1);

      calls = 0;
      final linux = DeepLinkChannel(
        capabilities: const PlatformCapabilities(PlatformKind.linux),
      );
      addTearDown(linux.dispose);
      expect(await linux.consumePendingLink(), isNull);
      expect(calls, 0);
    });

    test('DesktopAppsChannel создаёт канал только на Windows/Linux', () async {
      const channel = MethodChannel(DesktopConstants.appsChannelName);
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls++;
        if (call.method == 'listInstalledPrograms') {
          return [
            {
              'path': r'C:\Apps\app.exe',
              'label': 'App',
              'iconKey': 'app',
              'description': 'Demo',
            },
          ];
        }
        return null;
      });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final windows = DesktopAppsChannel(
        capabilities: const PlatformCapabilities(PlatformKind.windows),
      );
      final programs = await windows.listInstalledPrograms();
      expect(programs.single.label, 'App');
      expect(calls, 1);

      calls = 0;
      final macos = DesktopAppsChannel(
        capabilities: const PlatformCapabilities(PlatformKind.macos),
      );
      expect(await macos.listInstalledPrograms(), isEmpty);
      expect(calls, 0);
    });

    test('DesktopPowerChannel слушает события только на Windows', () async {
      final windows = DesktopPowerChannel(
        capabilities: const PlatformCapabilities(PlatformKind.windows),
      );
      addTearDown(windows.dispose);
      final events = <DesktopPowerEvent>[];
      final sub = windows.events.listen(events.add);
      addTearDown(sub.cancel);

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        WindowsCoreConstants.desktopPowerChannelName,
        const StandardMethodCodec()
            .encodeMethodCall(const MethodCall('onPowerEvent', 'suspend')),
        (_) {},
      );
      await Future<void>.delayed(Duration.zero);
      expect(events, [DesktopPowerEvent.suspend]);

      final linux = DesktopPowerChannel(
        capabilities: const PlatformCapabilities(PlatformKind.linux),
      );
      addTearDown(linux.dispose);
      final linuxEvents = <DesktopPowerEvent>[];
      final linuxSub = linux.events.listen(linuxEvents.add);
      addTearDown(linuxSub.cancel);
      await Future<void>.delayed(Duration.zero);
      expect(linuxEvents, isEmpty);
    });
  });
}
