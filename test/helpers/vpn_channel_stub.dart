import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Имя канала нативного VPN в Android/iOS-раннере.
const String vpnMethodChannelName = 'com.fetu.app/method_channel';

/// Отвечает «отключено» на опрос состояния в тестах, которым VPN не нужен.
///
/// Без заглушки вызов `getStatus()` ждёт ответа платформы до 20-секундного
/// таймаута. В widget-тестах часы виртуальные: незавершённый таймер роняет
/// тест при уничтожении дерева. Заглушка также защищает от настоящего
/// VPN-канала на тестовом хосте.
void stubDisconnectedVpnChannel(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel(vpnMethodChannelName),
    (call) async => call.method == 'getStatus' ? 'disconnected' : null,
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(
      const MethodChannel(vpnMethodChannelName),
      null,
    ),
  );
}
