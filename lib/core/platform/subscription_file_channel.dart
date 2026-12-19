import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('com.fetu.app/method_channel');

/// Открывает системный выбор файла Android и возвращает его текст.
///
/// `null` — пользователь отменил выбор или файл не прочитался. На других
/// платформах выбор файла недоступен без отдельной зависимости, поэтому тоже
/// возвращается `null`; форма подписки в этом случае просто не показывает
/// кнопку.
Future<String?> pickSubscriptionFileText() async {
  if (kIsWeb || !Platform.isAndroid) return null;
  try {
    final value = await _channel.invokeMethod<String>('pickSubscriptionFile');
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : value;
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
