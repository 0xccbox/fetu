import 'package:flutter/services.dart';

import 'platform_capabilities.dart';

const _channel = MethodChannel('com.fetu.app/method_channel');

/// SHA-256 отпечаток сертификата подписи APK на Android, либо `null`.
///
/// На других платформах и при сбое канала возвращает `null`: экран фактов
/// просто не показывает отпечаток, а не выдумывает его.
Future<String?> androidSigningCertificateSha256() async {
  if (!PlatformCapabilities.current().supportsAppSignature) return null;
  try {
    final value = await _channel.invokeMethod<String>(
      'getSigningCertificateSha256',
    );
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
