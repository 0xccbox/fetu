/// Канал аварийного сброса защищённого хранилища Android.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.fetu.app/method_channel');

/// Стирает защищённое хранилище Android напрямую, включая повреждённый
/// ключ Keystore. Возвращает false вне Android или если канал недоступен.
Future<bool> resetAndroidSecureStorage() async {
  if (kIsWeb || !Platform.isAndroid) return false;
  try {
    return await _channel.invokeMethod<bool>('resetSecureStorage') == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
