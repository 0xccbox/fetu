/// Дополнительные модели пакета `.fetu`, кандидатов импорта и диагностики сети.
library;

import 'package:meta/meta.dart';

import 'share_models.dart';

/// Кандидат подписки для умного чек-листа импорта (текст / файл / `.fetu`).
@immutable
class ImportCandidateItem {
  /// Создаёт кандидата на добавление.
  const ImportCandidateItem({
    required this.url,
    this.name = '',
    this.serverCount = 0,
    this.alreadyAdded = false,
  });

  /// Проверенный HTTPS-адрес.
  final String url;

  /// Необязательное имя (из файла `.fetu` или домена).
  final String name;

  /// Число серверов (из `.fetu`, если известно).
  final int serverCount;

  /// Совпадает ли с уже добавленной подпиской («Обновится»).
  final bool alreadyAdded;
}

/// Содержимое расшифрованного файла `.fetu`.
@immutable
class DecryptedSubscriptionBundle {
  /// Создаёт результат расшифровки.
  const DecryptedSubscriptionBundle({
    required this.items,
    required this.createdAt,
  });

  /// Выбранные провайдеры из файла.
  final List<ShareItemPayload> items;

  /// Когда файл был создан.
  final DateTime createdAt;
}

/// Короткий итог диагностики домашней сети при сбое передачи.
enum ShareNetworkDiagnosis {
  /// Сбой не связан с сетью или причина неизвестна.
  unknown,

  /// Нет ни Wi-Fi, ни Ethernet.
  offline,

  /// Телефон сидит только на мобильной сети.
  cellularOnly,

  /// Обе стороны в локальной сети, но роутер или брандмауэр режет связь.
  isolatedOrFirewall,

  /// Включён VPN, который может перехватывать или блокировать локальный обмен.
  vpnActive,
}
