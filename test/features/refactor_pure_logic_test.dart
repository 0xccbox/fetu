// Чистые правки правил раздельного туннелирования и разбор ошибок загрузки
// подписки: вынесены из контроллеров, поэтому проверяются без хранилища.

import 'package:dio/dio.dart';
import 'package:fetu/features/split_tunnel/models/rule_action.dart';
import 'package:fetu/features/split_tunnel/models/rule_type.dart';
import 'package:fetu/features/split_tunnel/models/split_tunnel_error.dart';
import 'package:fetu/features/split_tunnel/services/split_rule_edits.dart';
import 'package:fetu/features/subscription/models/subscription_error.dart';
import 'package:fetu/features/subscription/services/subscription_load_pipeline.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SplitRuleEdits', () {
    test('add добавляет правило и отвергает дубль', () {
      final first = SplitRuleEdits.add(
        const [],
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.direct,
      );
      expect(first.rules, hasLength(1));
      expect(first.error, isNull);

      final duplicate = SplitRuleEdits.add(
        first.rules!,
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.direct,
      );
      expect(duplicate.rules, isNull);
      expect(duplicate.error, isNotNull);
    });

    test('update несуществующего правила — ruleNotFound', () {
      final edit = SplitRuleEdits.update(
        const [],
        'missing',
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.proxy,
      );
      expect(edit.error, SplitTunnelError.ruleNotFound);
    });

    test('remove / setEnabled / clear меняют список', () {
      final added = SplitRuleEdits.add(
        const [],
        type: RuleType.domainSuffix,
        pattern: 'example.com',
        action: RuleAction.proxy,
      ).rules!;
      final id = added.single.id;

      expect(
        SplitRuleEdits.setEnabled(added, id, false).rules!.single.enabled,
        isFalse,
      );
      expect(SplitRuleEdits.remove(added, id).rules, isEmpty);
      expect(SplitRuleEdits.clear().rules, isEmpty);
    });

    test('неизвестный пресет — presetUnknown, удаление — без изменений', () {
      expect(
        SplitRuleEdits.applyPreset(const [], 'nope').error,
        SplitTunnelError.presetUnknown,
      );
      expect(SplitRuleEdits.removePreset(const [], 'nope').isUnchanged, isTrue);
      expect(SplitRuleEdits.isPresetApplied(const [], 'nope'), isFalse);
    });

    test('пустые правила провайдера — noProviderRules', () {
      expect(
        SplitRuleEdits.applyProviderRules(const [], const []).error,
        SplitTunnelError.noProviderRules,
      );
    });

    test('некорректный домен в быстром добавлении — invalidDomain', () {
      expect(
        SplitRuleEdits.addQuickSite(const [], '   ', RuleAction.proxy).error,
        SplitTunnelError.invalidDomain,
      );
    });
  });

  group('SubscriptionLoadPipeline.describeError', () {
    test('сетевая ошибка Dio → network', () {
      final info = SubscriptionLoadPipeline.describeError(
        DioException(
          requestOptions: RequestOptions(path: '/'),
          type: DioExceptionType.connectionError,
        ),
      );
      expect(info.code, SubscriptionError.network);
    });

    test('неизвестная ошибка → loadFailed без утечки деталей в сообщение', () {
      final info = SubscriptionLoadPipeline.describeError(StateError('secret'));
      expect(info.code, SubscriptionError.loadFailed);
      expect(info.message.contains('secret'), isFalse);
    });
  });
}
