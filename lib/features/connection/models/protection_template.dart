/// Готовые шаблоны режима работы VPN для нижней полосы дашборда.
///
/// Единый источник правды между дашбордом и меню щита («Полная защита»):
/// [maximum] включает строгую изоляцию поверх маршрутизации, не затирая
/// прежний выбор между [smart] и [selective].
library;

import 'package:meta/meta.dart';

/// Три встроенных шаблона, которые переключаются на главном экране.
enum ProtectionTemplate {
  /// «Кроме местного»: банки и местные сайты напрямую, остальное через VPN.
  smart,

  /// «Максимум»: весь трафик через VPN и полная защита от утечек.
  maximum,

  /// «Мой список»: через VPN только выбранные пользователем сайты и приложения.
  selective,
}

/// Удобные переходы по порядку полосы на дашборде.
extension ProtectionTemplateNavigation on ProtectionTemplate {
  /// Шаблон для сдвига на [step] (-1 или +1) с остановкой на краях.
  ///
  /// На краях список не зацикливается, чтобы двойной свайп случайно не
  /// перебросил человека из «Моего списка» в «Кроме местного».
  ProtectionTemplate shiftBy(int step) {
    const values = ProtectionTemplate.values;
    final nextIndex = (index + step).clamp(0, values.length - 1);
    return values[nextIndex];
  }
}

/// Результат переключения шаблона для понятного уведомления в интерфейсе.
@immutable
class ProtectionTemplateApplyResult {
  /// Создаёт результат переключения.
  const ProtectionTemplateApplyResult({
    required this.template,
    required this.changed,
    required this.tunnelActive,
    this.selectiveEmpty = false,
    this.partial = false,
  });

  /// Шаблон, который пользователь выбрал.
  final ProtectionTemplate template;

  /// Изменилось ли фактическое состояние настроек.
  final bool changed;

  /// Был ли VPN подключён в момент переключения (при выключенном — только выбор).
  final bool tunnelActive;

  /// Включён «Мой список», но в нём пока нет ни одного правила через VPN.
  final bool selectiveEmpty;

  /// Часть настроек не удалось применить (при выходе из «Максимума» защита осталась).
  final bool partial;
}
