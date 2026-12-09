/// Константы failover: канарейка и эскалация при исчерпании каналов.
abstract final class FailoverConstants {
  /// Окно подтверждения «сервер тихо умер»: честная ошибка вместо
  /// зелёного туннеля ставится только если канал мёртв всё это время.
  static const Duration deadEndConfirmationWindow = Duration(seconds: 15);

  /// Таймаут TCP-зонда в обход туннеля (до узла и до независимого хоста).
  static const Duration bypassProbeTimeout = Duration(seconds: 3);

  /// Независимый хост канарейки 2-го слоя: «жив ли интернет вообще».
  ///
  /// Anycast-адрес Cloudflare: отвечает TCP на 443 почти из любой сети и
  /// не связан с узлами подписки.
  static const String referenceProbeHost = '1.1.1.1';

  /// Порт независимого хоста канарейки.
  static const int referenceProbePort = 443;
}
