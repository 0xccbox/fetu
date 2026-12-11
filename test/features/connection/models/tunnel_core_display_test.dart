import 'package:fetu/features/connection/models/server_node.dart';
import 'package:fetu/features/connection/models/tunnel_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ядро показывает имя и вшитую версию для платформы по умолчанию', () {
    // В тестах defaultTargetPlatform — Android.
    expect(TunnelCore.singBox.displayName, 'sing-box');
    expect(TunnelCore.singBox.version, '1.14.7');
    expect(TunnelCore.shoes.displayName, 'shoes');
    expect(TunnelCore.shoes.version, '0.3.8');
  });

  test('на Windows sing-box показывает desktop-версию, умолчание — shoes', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(TunnelCore.singBox.version, '1.14.4');
    expect(TunnelCore.platformDefault, TunnelCore.shoes);
    expect(TunnelCore.shoes.version, '0.3.8');
  });

  test('у каждого протокола есть короткая метка', () {
    final labels = {for (final p in ProtocolType.values) p.shortLabel};
    expect(labels.length, ProtocolType.values.length);
    expect(labels.every((label) => label.isNotEmpty), isTrue);
    expect(ProtocolType.hysteria2.shortLabel, 'HY2');
    expect(ProtocolType.vlessReality.shortLabel, 'Reality');
  });

  test('shoes на desktop не заявляет Reality-маскировку в протоколах', () {
    // Протоколы shoes не включают AmneziaWG — это отображается в «О приложении».
    expect(
      TunnelCore.shoes.capabilities.protocols,
      isNot(contains(ProtocolType.amneziaWg)),
    );
    expect(
      TunnelCore.shoes.capabilities.protocols,
      contains(ProtocolType.hysteria2),
    );
  });
}
