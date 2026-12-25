/// Константы failover: канарейка и эскалация при исчерпании каналов.
abstract final class FailoverConstants {
  /// Окно подтверждения «сервер тихо умер»: честная ошибка вместо
  /// зелёного туннеля ставится только если канал мёртв всё это время.
  static const Duration deadEndConfirmationWindow = Duration(seconds: 15);

  /// Таймаут TCP-зонда в обход туннеля (до узла и до независимых точек).
  static const Duration bypassProbeTimeout = Duration(seconds: 3);

  /// Независимые точки канарейки «жив ли интернет вообще» (слой 1).
  ///
  /// Только IP-адреса: имя домена пришлось бы разрешать через DNS, а при
  /// мёртвом туннеле DNS уходит в туннель и молчит — интернет при этом может
  /// быть. Сначала российские сайты разных сетей: в РФ их не блокируют, и они
  /// отвечают, когда зарубежный адрес недоступен. Затем два зарубежных
  /// резолвера — для пользователей вне РФ. Ответила хотя бы одна — интернет
  /// есть. Это не узлы VPN: список адресов для проверки связи, обновляется
  /// вручную; смена адреса одного сайта не ломает проверку.
  static const List<({String host, int port})> referenceProbePoints = [
    ...domesticProbePoints,
    ...foreignProbePoints,
  ];

  /// Местные точки для стран с активной фильтрацией: отвечают, когда
  /// зарубежные адреса уже заблокированы. Наборы разных регионов объединены,
  /// поэтому детектор не привязан к одной стране: в РФ срабатывают Яндекс/VK/
  /// Ozon, в Иране — Shecan/Begzar, в Китае — AliDNS/DNSPod.
  static const List<({String host, int port})> domesticProbePoints = [
    (host: '77.88.8.8', port: 443), // Яндекс DNS (RU)
    (host: '87.240.137.164', port: 443), // VK (RU)
    (host: '185.73.194.82', port: 443), // Ozon (RU)
    (host: '178.22.122.100', port: 443), // Shecan (IR)
    (host: '185.55.226.26', port: 443), // Begzar (IR)
    (host: '223.5.5.5', port: 443), // AliDNS (CN)
    (host: '119.29.29.29', port: 443), // DNSPod (CN)
  ];

  /// Зарубежные точки: при ограничении оператора молчат, пока местные живы.
  static const List<({String host, int port})> foreignProbePoints = [
    (host: '1.1.1.1', port: 443), // Cloudflare
    (host: '8.8.8.8', port: 443), // Google
    (host: '9.9.9.9', port: 443), // Quad9
    (host: '208.67.222.222', port: 443), // OpenDNS
  ];

  /// Пауза между двумя замерами, прежде чем объявить «оператор ограничил
  /// доступ»: одна потеря пакета не должна пугать человека.
  static const Duration restrictionConfirmDelay = Duration(seconds: 8);

  /// Окно устаканивания сети после смены пути или возврата из потери.
  ///
  /// За это время ядро перебиндит endpoint'ы (`rebindStaleEndpoints`), сбросит
  /// DNS/маршруты (`resetNetwork` через ~1,5 с в мосте) и ОС подтвердит
  /// доступность интернета. Проверки здоровья и failover протоколов в этом окне
  /// не запускаются, чтобы не сжигать живой канал на мёртвых старых сокетах.
  static const Duration networkHandoverGracePeriod = Duration(seconds: 8);

  /// Во сколько раз общий предел времени на одну точку больше таймаута
  /// соединения. Имя домена сначала разрешается через DNS, и это время не
  /// входит в таймаут соединения, поэтому нужен запас.
  static const int probeDeadlineFactor = 2;

  /// Предел времени на чтение состояния ОС (слой 2) и признака портала.
  ///
  /// Чтение идёт через платформенный канал и обычно мгновенно; предел нужен,
  /// чтобы зависший канал не заблокировал проверку целиком.
  static const Duration systemStateTimeout = Duration(seconds: 2);

  /// Сколько точек владельца подписки опрашивать в слое 3.
  static const int maxProviderProbePoints = 3;

  /// Общий предел времени кнопки «Починить»: проверка сети, другой канал и
  /// другой DNS должны уложиться в полминуты, иначе человек не будет ждать.
  static const Duration connectionFixTotalBudget = Duration(seconds: 30);

  /// Сколько ждать подтверждения подключения после повторной попытки
  /// «Починить» (нативный подъём TUN + зонд трафика).
  static const Duration connectionFixSettleTimeout = Duration(seconds: 15);

  /// Сколько даём уже начатому шагу «Починить» на откат после таймаута:
  /// отмена сообщает действию, что пора вернуть настройки, но не может
  /// оборвать уже отправленный в ядро `connect`.
  static const Duration connectionFixAbortGrace = Duration(seconds: 5);

  /// Пауза перед повторной проверкой, что текущий failover завершился:
  /// обновление подписки не должно перезапускать монитор посреди операции.
  static const Duration failoverIdlePollInterval = Duration(milliseconds: 100);

  /// Общий предел времени на preflight ограничений сети при смене Wi-Fi ↔ сотовая.
  static const Duration networkHandoverPreflightTimeout = Duration(seconds: 3);

  /// Предел времени на обновление bootstrap-DNS при смене физической сети.
  static const Duration networkHandoverDnsTimeout =
      Duration(milliseconds: 1800);
}
