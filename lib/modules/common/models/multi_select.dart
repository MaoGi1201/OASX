/// 多选值的通用操作。
///
/// 放在 common 而不是 args 里：多选面板（`app_popup_menu.dart`）和参数表单
/// （`modules/args`）都要用同一套「勾选/取消」规则，两边各写一份早晚会走偏。

/// 勾选 / 取消一个选项。
///
/// **顺序有语义**：后端 `List[Enum]` 字段（如活动启用项 `task_sequence`）的
/// 数组顺序就是执行顺序，所以这里不能排序也不能整体重建 —— 已有项保持原位，
/// 新勾选的追加到末尾，取消的直接摘掉。
List<T> toggleMultiValue<T>(List<T> current, T value, bool selected) {
  final next = List<T>.of(current);
  if (selected) {
    if (!next.contains(value)) {
      next.add(value);
    }
  } else {
    next.removeWhere((item) => item == value);
  }
  return next;
}
