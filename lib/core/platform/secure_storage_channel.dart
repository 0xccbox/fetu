/// Канал аварийного сброса защищённого хранилища Android.
library;

import 'package:flutter/services.dart';

import 'platform_capabilities.dart';

const _channel = MethodChannel('com.fetu.app/method_channel');

/// Стирает защищённое хранилище Android напрямую, включая повреждённый
/// ключ Keystore. Возвращает false вне Android или если канал недоступен.
Future<bool> resetAndroidSecureStorage() async {
  if (!PlatformCapabilities.current().supportsAndroidSecureStorage) {
    return false;
  }
  try {
    return await _channel.invokeMethod<bool>('resetSecureStorage') == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
