/// Превращает исключение операции туннеля в код ошибки для экрана.
///
/// Пользователю показывается только то, что переведено на его язык и
/// подсказывает следующий шаг; сырой текст исключения остаётся в отладочном
/// журнале.
library;

import '../../../core/platform/vpn_method_channel.dart';
import '../models/config_generation_exception.dart';
import '../models/connection_error.dart';
import 'tunnel_live_switcher.dart';

/// Таблица «исключение → код ошибки подключения».
abstract final class ConnectionErrorMapper {
  /// Код по исключению; незнакомое — [ConnectionError.connectFailed].
  static ConnectionError codeFor(Object error) => switch (error) {
        LiveSwitchFailure() => error.cause is DnsConfigGenerationException
            ? ConnectionError.dnsUnsupported
            : ConnectionError.switchFailed,
        DnsConfigGenerationException() => ConnectionError.dnsUnsupported,
        // Ядро выбрано вручную, а правила для него не собрать: запасного ядра
        // нет, и пользователь должен понять, что менять — ядро или правила.
        ConfigGenerationException(
          failure: ConfigGenerationFailure.unsupportedRouting,
        ) =>
          ConnectionError.rulesUnsupported,
        VpnChannelException() => ConnectionError.fromNativeCode(error.code) ??
            ConnectionError.connectFailed,
        _ => ConnectionError.connectFailed,
      };
}
