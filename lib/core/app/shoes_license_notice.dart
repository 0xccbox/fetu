/// Уведомления о лицензиях ядра shoes на общей странице лицензий.
///
/// Распространение бинарника shoes (libshoes.so) требует сохранять
/// LICENSE, THIRD_PARTY_NOTICES.md и licenses/ (v0.3.8). Файлы лежат в
/// ассетах и подгружаются лениво — только когда пользователь открыл
/// страницу лицензий. Регистрация выполняется в сборке с этим ядром
/// (`--dart-define=FETU_TUNNEL_CORE=shoes`).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Имена файлов уведомлений (структура повторяет upstream-репозиторий).
const List<String> _shoesNoticeFiles = [
  'LICENSE',
  'THIRD_PARTY_NOTICES.md',
  'licenses/MPL-2.0.txt',
  'licenses/gotatun-CLOUDFLARE.txt',
  'licenses/dependencies.txt',
  'licenses/rust-1.100.0-COPYRIGHT-library.html',
  'licenses/rust-1.100.0-compiler-builtins.txt',
  'licenses/rust-1.100.0-sysroot-supplement.txt',
];

const String _buildFlag = String.fromEnvironment('FETU_TUNNEL_CORE');

/// `true`, если сборка содержит ядро shoes (флаг разработчика).
bool get isShoesBuild => _buildFlag.trim().toLowerCase() == 'shoes';

/// Регистрирует файлы уведомлений shoes в [LicenseRegistry].
void registerShoesLicenseNotices() {
  if (!isShoesBuild) return;
  LicenseRegistry.addLicense(() async* {
    for (final file in _shoesNoticeFiles) {
      final text = await _loadNotice(file);
      if (text != null) {
        yield LicenseEntryWithLineBreaks(const ['shoes'], text);
      }
    }
  });
}

Future<String?> _loadNotice(String file) async {
  try {
    return await rootBundle.loadString('assets/licenses/shoes/$file');
  } on Object {
    // Ассет недоступен (сборка без лицензий) — молча пропускаем:
    // страница лицензий не должна падать из-за необязательного файла.
    return null;
  }
}
