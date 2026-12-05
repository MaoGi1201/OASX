part of args;

/// 多选（`type: multi_enum`）的值处理。
///
/// 后端 `module/config/multi_select.py` 的 `normalize_multi_select` 允许
/// 原生列表、JSON 列表、单项字符串以及旧文本分隔符几种形态。这里保持同一口径，
/// 否则同一份配置在不同入口（`/args` 回包、导入的 JSON、手写 YAML）里会读不出值。

/// 把任意形态的多选值归一化成 `List<String>`。
///
/// - `null` / 空串 → 空列表
/// - `List`（含嵌套）→ 展平后逐项归一
/// - JSON 文本（`["a", "b"]`、`"a"`）→ 解码后再归一
/// - 其它文本 → 按中英文逗号、分号、换行切分
List<String> parseMultiSelectValue(dynamic value) {
  if (value == null) {
    return const <String>[];
  }
  if (value is Iterable) {
    final result = <String>[];
    for (final item in value) {
      result.addAll(parseMultiSelectValue(item));
    }
    return result;
  }
  final text = value.toString().trim();
  if (text.isEmpty) {
    return const <String>[];
  }
  if (text.startsWith('[') || text.startsWith('"')) {
    try {
      return parseMultiSelectValue(jsonDecode(text));
    } catch (_) {
      // 不是合法 JSON 就按普通文本走分隔符，别把用户输入整段吞掉。
    }
  }
  return text
      .split(RegExp(r'[,，;；\n\r]+'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList(growable: false);
}

/// 闭合态展示文案：按存储顺序用顿号连接，并逐项走翻译表。
String formatMultiSelect(List<String> values) {
  return values.map((item) => item.tr).join('、');
}
