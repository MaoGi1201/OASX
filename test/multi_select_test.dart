import 'package:flutter_test/flutter_test.dart';
import 'package:oasx/modules/args/index.dart';
import 'package:oasx/modules/common/models/multi_select.dart';

void main() {
  group('parseMultiSelectValue', () {
    test('原生列表按顺序保留', () {
      expect(
        parseMultiSelectValue(<dynamic>['探索', '伪神', '爬塔']),
        ['探索', '伪神', '爬塔'],
      );
    });

    test('后端回传的 JSON 文本也能解开', () {
      expect(parseMultiSelectValue('["探索", "爬塔"]'), ['探索', '爬塔']);
    });

    test('旧式逗号文本按分隔符切开（中英文标点都认）', () {
      expect(parseMultiSelectValue('探索, 爬塔；伪神\n首领'), ['探索', '爬塔', '伪神', '首领']);
    });

    test('嵌套列表会展平（后端 normalize_multi_select 同款口径）', () {
      expect(
        parseMultiSelectValue(<dynamic>[
          ['探索'],
          '伪神',
          <dynamic>['爬塔', '首领'],
        ]),
        ['探索', '伪神', '爬塔', '首领'],
      );
    });

    test('空值不产生空字符串项', () {
      expect(parseMultiSelectValue(null), isEmpty);
      expect(parseMultiSelectValue(''), isEmpty);
      expect(parseMultiSelectValue(<dynamic>[]), isEmpty);
    });
  });

  group('toggleMultiValue', () {
    test('新勾选的追加到末尾，已有顺序不动', () {
      expect(toggleMultiValue(['探索', '首领'], '伪神', true), [
        '探索',
        '首领',
        '伪神',
      ]);
    });

    test('取消只摘掉自己', () {
      expect(toggleMultiValue(['探索', '伪神', '首领'], '伪神', false), [
        '探索',
        '首领',
      ]);
    });

    test('重复勾选不会产生重复项', () {
      expect(toggleMultiValue(['探索'], '探索', true), ['探索']);
    });

    test('不修改传入的列表（原始值用于判断脏字段）', () {
      final original = ['探索'];
      toggleMultiValue(original, '伪神', true);
      expect(original, ['探索']);
    });
  });

  group('ArgumentModel.multiValue', () {
    ArgumentModel build(dynamic value) => ArgumentModel.fromJson({
          'name': 'task_sequence',
          'value': value,
          'type': 'multi_enum',
          'enumEnum': ['探索', '伪神', '爬塔'],
        });

    test('列表值原样读出', () {
      expect(build(['伪神', '探索']).multiValue, ['伪神', '探索']);
    });

    test('非多选字段不误报', () {
      final model = ArgumentModel.fromJson({
        'name': 'enable',
        'value': true,
        'type': 'boolean',
      });
      expect(model.multiValue, isEmpty);
    });
  });

  group('validateArgument（multi_enum）', () {
    final controller = ArgsController();
    final model = ArgumentModel.fromJson({
      'name': 'task_sequence',
      'value': <dynamic>[],
      'type': 'multi_enum',
      'enumEnum': ['探索', '伪神', '爬塔'],
    });

    test('空列表合法', () {
      expect(controller.validateArgument(model, <String>[]), isNull);
    });

    test('全部在枚举范围内合法', () {
      expect(
        controller.validateArgument(model, <String>['探索', '爬塔']),
        isNull,
      );
    });

    test('出现未知选项时报错', () {
      expect(
        controller.validateArgument(model, <String>['探索', '已删除的玩法']),
        isNotNull,
      );
    });
  });
}
