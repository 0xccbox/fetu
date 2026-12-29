/// Единый координатор трёх встроенных шаблонов защиты на главном экране.
///
/// Связывает [SettingsController] (полная защита) и [SplitTunnelController]
/// (режим маршрутизации) без кросс-импортов между фичами. Не запускает и не
/// обрывает VPN: при выключенном туннеле только сохраняет выбор, при активном —
/// применяет изменения через Zero-Drop reload.
library;

import 'dart:async';

import 'package:fetu/core/diagnostics/core_event_log.dart';
import 'package:fetu/features/connection/models/protection_template.dart';
import 'package:fetu/features/settings/controllers/settings_controller.dart';
import 'package:fetu/features/split_tunnel/controllers/split_tunnel_controller.dart';
import 'package:fetu/features/split_tunnel/models/routing_mode.dart';
import 'package:fetu/features/split_tunnel/models/routing_pack.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:flutter/foundation.dart';

/// Контроллер переключения шаблонов «Кроме местного / Максимум / Мой список».
class ProtectionTemplateController extends ChangeNotifier {
  /// Создаёт координатор поверх уже зарегистрированных контроллеров.
  ProtectionTemplateController({
    required SettingsController settings,
    required SplitTunnelController splitTunnel,
    required bool Function() isTunnelActive,
  })  : _settings = settings,
        _splitTunnel = splitTunnel,
        _isTunnelActive = isTunnelActive {
    _lastActive = active;
    _lastHasSelectiveRules = hasSelectiveRules;
    _settings.addListener(_onDependencyChanged);
    _splitTunnel.addListener(_onDependencyChanged);
  }

  final SettingsController _settings;
  final SplitTunnelController _splitTunnel;
  final bool Function() _isTunnelActive;

  ProtectionTemplate? _lastActive;
  bool _lastHasSelectiveRules = false;
  bool _inFlight = false;
  ProtectionTemplate? _pendingTemplate;
  Completer<ProtectionTemplateApplyResult>? _activeCompleter;
  Completer<ProtectionTemplateApplyResult>? _pendingCompleter;

  /// Шаблон, который запросил владелец [_pendingCompleter] (аудит A41).
  /// Раньше предыдущий ожидающий получал результат с НОВЫМ шаблоном.
  ProtectionTemplate? _pendingCompleterTemplate;
  bool _disposed = false;

  /// Активный шаблон или `null`, если включён ручной режим «Всё через VPN»
  /// без полной защиты (чтобы не подписывать его как «Максимум» нечестно).
  ProtectionTemplate? get active {
    if (_settings.strictIsolationEnabled) return ProtectionTemplate.maximum;
    return switch (_splitTunnel.mode) {
      RoutingMode.smart => ProtectionTemplate.smart,
      RoutingMode.selective => ProtectionTemplate.selective,
      RoutingMode.global => null,
    };
  }

  /// Есть ли сейчас хотя бы одно включённое правило/пакет «через VPN».
  bool get hasSelectiveRules {
    for (final rule in _splitTunnel.rules) {
      if (rule.enabled && rule.action == RuleAction.proxy) return true;
    }
    for (final pack in _splitTunnel.availablePacks) {
      if (_splitTunnel.isPackEnabled(pack) && _packHasProxyRule(pack)) {
        return true;
      }
    }
    return false;
  }

  /// Идёт ли прямо сейчас переключение шаблона.
  bool get isApplying => _inFlight;

  /// Выбирает шаблон [template] без запуска или остановки VPN.
  ///
  /// Быстрые последовательные свайпы склеиваются: промежуточные цели
  /// пропускаются, а в силу всегда вступает последний выбор пользователя.
  Future<ProtectionTemplateApplyResult> select(ProtectionTemplate template) {
    if (_disposed) {
      return Future<ProtectionTemplateApplyResult>.value(
        ProtectionTemplateApplyResult(
          template: template,
          changed: false,
          tunnelActive: false,
        ),
      );
    }

    if (_inFlight) {
      final previous = _pendingCompleter;
      final previousTemplate = _pendingCompleterTemplate;
      _pendingTemplate = template;
      final completer = Completer<ProtectionTemplateApplyResult>();
      _pendingCompleter = completer;
      _pendingCompleterTemplate = template;
      if (previous != null && !previous.isCompleted) {
        // Промежуточный ожидающий получает СВОЙ шаблон, а не новый выбор.
        previous.complete(
          ProtectionTemplateApplyResult(
            template: previousTemplate ?? template,
            changed: false,
            tunnelActive: _isTunnelActive(),
          ),
        );
      }
      return completer.future;
    }

    return _runQueue(template);
  }

  Future<ProtectionTemplateApplyResult> _runQueue(
    ProtectionTemplate initial,
  ) async {
    _inFlight = true;
    _notifySafe();
    var target = initial;
    final initialCompleter = Completer<ProtectionTemplateApplyResult>();
    _activeCompleter = initialCompleter;

    try {
      while (true) {
        ProtectionTemplateApplyResult result;
        try {
          result = await _applySingle(target);
        } catch (_) {
          // Ошибка внутри применения (например, сбой сохранения настройки):
          // не роняем Future наружу, а честно помечаем результат как частичный
          // и логируем обезличенным кодом (аудит A42).
          CoreEventLog.instance.recordSubsystemIssue('settings_save_failed');
          result = ProtectionTemplateApplyResult(
            template: target,
            changed: false,
            tunnelActive: _isTunnelActive(),
            partial: true,
          );
        }
        if (_disposed) {
          _completeQuietly(
            _activeCompleter,
            ProtectionTemplateApplyResult(
              template: target,
              changed: false,
              tunnelActive: false,
            ),
          );
          return result;
        }
        final next = _pendingTemplate;
        if (next == null) {
          _completeQuietly(_activeCompleter, result);
          _activeCompleter = null;
          return result;
        }
        // Подавляем промежуточное уведомление: в силу сразу пойдёт последний выбор.
        _completeQuietly(
          _activeCompleter,
          ProtectionTemplateApplyResult(
            template: target,
            changed: false,
            tunnelActive: result.tunnelActive,
          ),
        );
        target = next;
        _activeCompleter = _pendingCompleter;
        _pendingTemplate = null;
        _pendingCompleter = null;
        _pendingCompleterTemplate = null;
      }
    } finally {
      _inFlight = false;
      _completeQuietly(
        _activeCompleter,
        ProtectionTemplateApplyResult(
          template: target,
          changed: false,
          tunnelActive: false,
        ),
      );
      _activeCompleter = null;
      _completeQuietly(
        _pendingCompleter,
        ProtectionTemplateApplyResult(
          template: _pendingCompleterTemplate ?? target,
          changed: false,
          tunnelActive: false,
        ),
      );
      _pendingCompleter = null;
      _pendingCompleterTemplate = null;
      _pendingTemplate = null;
      _lastActive = active;
      _lastHasSelectiveRules = hasSelectiveRules;
      _notifySafe();
    }
  }

  static void _completeQuietly(
    Completer<ProtectionTemplateApplyResult>? completer,
    ProtectionTemplateApplyResult result,
  ) {
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
  }

  Future<ProtectionTemplateApplyResult> _applySingle(
    ProtectionTemplate target,
  ) async {
    final beforeStrict = _settings.strictIsolationEnabled;
    final beforeMode = _splitTunnel.mode;
    final tunnelActive = _isTunnelActive();

    if (target == ProtectionTemplate.maximum) {
      if (!beforeStrict) {
        await _settings.setStrictIsolationEnabled(true);
      }
      final changed = beforeStrict != _settings.strictIsolationEnabled;
      final partial = !_settings.strictIsolationEnabled;
      return ProtectionTemplateApplyResult(
        template: target,
        changed: changed,
        tunnelActive: tunnelActive,
        partial: partial,
      );
    }

    final targetMode = target == ProtectionTemplate.selective
        ? RoutingMode.selective
        : RoutingMode.smart;

    // Сначала обновляем базовый режим маршрута, пока ещё держится полная
    // защита: при переходе «Максимум → Мой список» туннель не пройдёт через
    // промежуточный режим «Кроме местного». При любой неразрешённой ошибке
    // маршрутизации (включая повторное нажатие) остаёмся в полной защите.
    if (_splitTunnel.mode != targetMode) {
      await _splitTunnel.setRoutingMode(targetMode);
      if (_disposed) {
        return ProtectionTemplateApplyResult(
          template: target,
          changed: false,
          tunnelActive: tunnelActive,
        );
      }
    }
    if (_splitTunnel.mode != targetMode || _splitTunnel.errorCode != null) {
      return ProtectionTemplateApplyResult(
        template: target,
        changed: beforeMode != _splitTunnel.mode,
        tunnelActive: tunnelActive,
        partial: true,
      );
    }

    // Если человек уже успел свайпнуть дальше, не дёргаем полную защиту зря.
    if (_pendingTemplate != null) {
      return ProtectionTemplateApplyResult(
        template: target,
        changed: false,
        tunnelActive: tunnelActive,
      );
    }

    if (_settings.strictIsolationEnabled) {
      await _settings.setStrictIsolationEnabled(false);
    }

    final changed = beforeStrict != _settings.strictIsolationEnabled ||
        beforeMode != _splitTunnel.mode;
    final partial =
        _settings.strictIsolationEnabled || _splitTunnel.mode != targetMode;
    return ProtectionTemplateApplyResult(
      template: target,
      changed: changed,
      tunnelActive: tunnelActive,
      selectiveEmpty:
          target == ProtectionTemplate.selective && !hasSelectiveRules,
      partial: partial,
    );
  }

  static bool _packHasProxyRule(RoutingPack pack) {
    if (pack.action == RuleAction.proxy) return true;
    for (final source in pack.effectiveRuleSetSources) {
      if (source.action == RuleAction.proxy) return true;
    }
    for (final rule in pack.inlineRules) {
      if (rule.enabled && rule.action == RuleAction.proxy) return true;
    }
    return false;
  }

  void _onDependencyChanged() {
    if (_disposed) return;
    final nextActive = active;
    final nextHasSelective = hasSelectiveRules;
    if (nextActive == _lastActive &&
        nextHasSelective == _lastHasSelectiveRules) {
      return;
    }
    _lastActive = nextActive;
    _lastHasSelectiveRules = nextHasSelective;
    _notifySafe();
  }

  void _notifySafe() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _settings.removeListener(_onDependencyChanged);
    _splitTunnel.removeListener(_onDependencyChanged);
    final cancelled = ProtectionTemplateApplyResult(
      template: _pendingTemplate ?? active ?? ProtectionTemplate.smart,
      changed: false,
      tunnelActive: false,
    );
    _completeQuietly(_activeCompleter, cancelled);
    _activeCompleter = null;
    _completeQuietly(_pendingCompleter, cancelled);
    _pendingCompleter = null;
    _pendingCompleterTemplate = null;
    super.dispose();
  }
}
