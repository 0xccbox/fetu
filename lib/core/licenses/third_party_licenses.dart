/// Регистрация лицензий внешних транспортных модулей в [LicenseRegistry].
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _olcRtcLicenseAsset = 'assets/licenses/OlcRTC-LICENSE.txt';
const _olcRtcNoticeAsset = 'assets/licenses/OlcRTC-NOTICE.txt';
const _stormDnsLicenseAsset = 'assets/licenses/StormDNS-LICENSE.txt';

bool _registered = false;

/// Добавляет тексты лицензий OlcRTC и StormDNS на страницу открытых лицензий.
void registerThirdPartyLicenses() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    final olcRtcLicense = await rootBundle.loadString(_olcRtcLicenseAsset);
    yield LicenseEntryWithLineBreaks(const ['OlcRTC'], olcRtcLicense);
    final olcRtcNotice = await rootBundle.loadString(_olcRtcNoticeAsset);
    yield LicenseEntryWithLineBreaks(
      const ['OlcRTC third-party notices'],
      olcRtcNotice,
    );
    final stormDnsLicense = await rootBundle.loadString(_stormDnsLicenseAsset);
    yield LicenseEntryWithLineBreaks(const ['StormDNS'], stormDnsLicense);
  });
}
