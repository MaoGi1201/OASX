import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oasx/config/app_colors.dart';
import 'package:oasx/modules/common/models/multi_select.dart';

/// 全应用统一下拉的视觉参数。
///
/// 之所以不用 Material 自带的 `PopupMenuItem`：它每行 48px 高、左右 16px 内边距，
/// 选中项还会被 `_PopupMenu` 刷成一条通栏矩形（`Theme.highlightColor` 的
/// `ColoredBox`），在面板里看起来就是一块「长方框」，和这里 26~34px、圆角 7~10 的
/// chip / 任务行完全不是一套语言。
const double _kMenuRadius = 10.0;
const double _kItemRadius = 7.0;
const double _kItemHeight = 30.0;
const double _kItemGap = 1.0;

/// 菜单面板内边距，必须与 `theme.dart` 里的 `popupMenuTheme.menuPadding` 一致：
/// 那层 padding 是 `showMenu` 内部给 `SingleChildScrollView` 加的，改不到这里。
const double kAppMenuInset = 6.0;

/// 下拉菜单最多一次显示多少行，超出后滚动。
const int kAppMenuMaxVisibleItems = 8;

/// 菜单与锚点之间的垂直间隙，避免菜单顶边贴着按钮底边。
const double _kAnchorGap = 2.0;

/// 菜单面板的最小宽度（图标按钮的菜单靠这个值撑开）。
const double _kMenuMinWidth = 120.0;

/// 菜单相对锚点的水平对齐方式。
enum AppMenuAnchor {
  /// Material 默认规则：锚点离窗口哪侧更近，菜单就从哪侧展开。
  auto,

  /// 菜单左缘对齐锚点左缘、向右展开。适合左栏里靠右的 chip
  /// （右边没空间，但左边有别的控件，不能让菜单盖住）。
  start,

  /// 菜单右缘对齐锚点右缘、向左展开。适合卡片/工具栏右端的图标按钮：
  /// 菜单落在内容区内部，不会伸到旁边那一栏去。
  end,
}

/// 下拉菜单的一项。
@immutable
class AppMenuOption<T> {
  /// Creates a menu option.
  const AppMenuOption({
    required this.value,
    required this.label,
    this.icon,
    this.color,
  });

  /// Value returned by [showAppMenu] when this option is picked.
  final T value;

  /// Text shown on the row.
  final String label;

  /// Optional leading icon.
  final IconData? icon;

  /// Optional text/icon color, e.g. red for destructive actions.
  final Color? color;
}

/// 锚点组件在 overlay 坐标系里的矩形，以及 overlay 自身尺寸。
///
/// 单选菜单用 [RelativeRect] 交给 `showMenu`，多选面板是自己摆 `Positioned`，
/// 两边都要这段换算，放在一处避免各算一套后偏移不一致。
({Rect rect, Size overlaySize})? _resolveAnchor(BuildContext context) {
  final anchorBox = context.findRenderObject() as RenderBox?;
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (anchorBox == null || overlay == null || !anchorBox.hasSize) {
    return null;
  }
  final anchorRect = Rect.fromPoints(
    anchorBox.localToGlobal(Offset.zero, ancestor: overlay),
    anchorBox.localToGlobal(
      anchorBox.size.bottomRight(Offset.zero),
      ancestor: overlay,
    ),
  );
  return (rect: anchorRect, overlaySize: overlay.size);
}

/// 弹出统一样式的下拉菜单，锚定在 [context] 对应的组件下方。
///
/// 返回用户选中的值；点空白处或按 Esc 关闭时返回 null。
Future<T?> showAppMenu<T>(
  BuildContext context, {
  required List<AppMenuOption<T>> options,
  T? selected,
  AppMenuAnchor anchor = AppMenuAnchor.auto,
  int maxVisibleItems = kAppMenuMaxVisibleItems,
  bool matchAnchorWidth = false,
}) async {
  if (options.isEmpty) {
    return null;
  }
  final resolved = _resolveAnchor(context);
  if (resolved == null) {
    return null;
  }
  final anchorRect = resolved.rect;
  final overlaySize = resolved.overlaySize;
  final left = anchorRect.left;
  final right = overlaySize.width - anchorRect.right;
  // 垂直方向钉在锚点下方：showMenu 默认把菜单顶边对齐锚点顶边，
  // 对 32px 的图标按钮来说等于把按钮整个盖住，看起来像「菜单浮在按钮上」。
  final top = anchorRect.bottom + _kAnchorGap;
  final bottom = math.max(0.0, overlaySize.height - top);

  var position = RelativeRect.fromLTRB(left, top, right, bottom);
  switch (anchor) {
    case AppMenuAnchor.auto:
      break;
    case AppMenuAnchor.start:
      // 左右边距相等时 `popup_menu.dart` 走「沿阅读方向展开」分支，
      // 即左缘对齐锚点左缘向右长；右边界不够时它会自己平移回来。
      position = RelativeRect.fromLTRB(left, top, left, bottom);
    case AppMenuAnchor.end:
      // 该分支只在 `position.left > position.right` 时右缘对齐；
      // 锚点在窗口左半边时把 left 顶到 right 右侧 1px 来强制走这一支，
      // 展开宽度仍然由 right 决定，所以菜单右缘正好压在锚点右缘。
      if (left <= right) {
        position = RelativeRect.fromLTRB(right + 1, top, right, bottom);
      }
  }

  return showMenu<T>(
    context: context,
    position: position,
    // 不传 initialValue：一旦传了，_PopupMenu 会给选中项包一层通栏
    // `ColoredBox(highlightColor)`，选中样式改由 _AppMenuRow 自己画。
    color: AppColors.panel,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_kMenuRadius),
      side: BorderSide(color: AppColors.border),
    ),
    constraints: BoxConstraints(
      // 输入框式的下拉（enum、模板）让菜单和锚点同宽，看起来才像同一个 select；
      // 图标按钮的菜单维持 120 的最小宽度。
      minWidth: matchAnchorWidth
          ? math.max(anchorRect.width, _kMenuMinWidth)
          : _kMenuMinWidth,
      maxHeight:
          maxVisibleItems * (_kItemHeight + _kItemGap) + kAppMenuInset * 2,
    ),
    items: [
      for (final option in options)
        _AppMenuItem<T>(option: option, selected: option.value == selected),
    ],
  );
}

class _AppMenuItem<T> extends PopupMenuEntry<T> {
  const _AppMenuItem({required this.option, required this.selected});

  final AppMenuOption<T> option;
  final bool selected;

  @override
  double get height => _kItemHeight + _kItemGap;

  @override
  bool represents(T? value) => value == option.value;

  @override
  State<_AppMenuItem<T>> createState() => _AppMenuItemState<T>();
}

class _AppMenuItemState<T> extends State<_AppMenuItem<T>> {
  @override
  Widget build(BuildContext context) {
    final option = widget.option;
    final selected = widget.selected;
    final foreground =
        option.color ?? (selected ? AppColors.teal : AppColors.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: _kItemGap),
      child: Material(
        color: selected ? AppColors.tealDim : Colors.transparent,
        borderRadius: BorderRadius.circular(_kItemRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop<T>(context, option.value),
          hoverColor: AppColors.surface2,
          splashColor: AppColors.teal.withValues(alpha: 0.10),
          child: SizedBox(
            height: _kItemHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  if (option.icon != null) ...[
                    Icon(option.icon, size: 14, color: foreground),
                    const SizedBox(width: 7),
                  ],
                  Expanded(
                    child: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: foreground,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.check_rounded, size: 14, color: AppColors.teal),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 多选面板底部操作行的高度。
const double _kFooterHeight = 34.0;

/// 多选面板的最小宽度。
const double _kMultiMenuMinWidth = 200.0;

/// 弹出统一样式的多选面板，锚定在 [context] 对应的组件下方。
///
/// 和 [showAppMenu] 的差别是「不点一下就关」：勾选/取消即时生效、面板常驻，
/// 按 [doneLabel] 才回传，点空白处视为取消并返回 null。
/// 返回值的顺序 = 调用方传入的 [selected] 顺序 + 新勾选追加，不重新排序
/// （后端 `List[Enum]` 的顺序就是执行顺序）。
Future<List<T>?> showAppMultiMenu<T>(
  BuildContext context, {
  required List<AppMenuOption<T>> options,
  List<T> selected = const [],
  AppMenuAnchor anchor = AppMenuAnchor.auto,
  int maxVisibleItems = kAppMenuMaxVisibleItems,
  bool matchAnchorWidth = false,
  String doneLabel = '完成',
  String clearLabel = '清空',
  String reorderHint = '已选 · 拖动排序',
}) async {
  if (options.isEmpty) {
    return null;
  }
  final resolved = _resolveAnchor(context);
  if (resolved == null) {
    return null;
  }
  final rect = resolved.rect;
  final overlaySize = resolved.overlaySize;

  final availableWidth = math.max(120.0, overlaySize.width - 16);
  final width = math.min(
    matchAnchorWidth
        ? math.max(rect.width, _kMultiMenuMinWidth)
        : _kMultiMenuMinWidth,
    availableWidth,
  );
  // 面板分「已选（可拖拽）」和「可选」两块：行数可能比 maxVisibleItems 多一行，
  // 再算上分区标题与分隔线，宁可估高一点也别让面板顶出屏幕。
  final panelHeight = (maxVisibleItems + 1) * (_kItemHeight + _kItemGap) +
      _kSectionHeaderHeight +
      _kSectionDividerSpace +
      _kFooterHeight +
      kAppMenuInset * 2;
  // 与单选菜单同一条规则：钉在锚点下方；下方放不下就整体上移，仍从顶部兜底。
  final top = math.min(
    rect.bottom + _kAnchorGap,
    math.max(8.0, overlaySize.height - panelHeight - 8),
  );
  final leftEdge = switch (anchor) {
    AppMenuAnchor.end => rect.right - width,
    _ => rect.left,
  };
  final left = math.min(
    math.max(leftEdge, 8.0),
    math.max(8.0, overlaySize.width - width - 8),
  );

  return showGeneralDialog<List<T>>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'app-multi-menu',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 90),
    pageBuilder: (dialogContext, _, __) => SizedBox.expand(
      child: Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: width,
            child: _AppMultiMenuPanel<T>(
              options: options,
              initialValues: selected,
              maxVisibleItems: maxVisibleItems,
              doneLabel: doneLabel,
              clearLabel: clearLabel,
              reorderHint: reorderHint,
            ),
          ),
        ],
      ),
    ),
    transitionBuilder: (dialogContext, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

class _AppMultiMenuPanel<T> extends StatefulWidget {
  const _AppMultiMenuPanel({
    required this.options,
    required this.initialValues,
    required this.maxVisibleItems,
    required this.doneLabel,
    required this.clearLabel,
    required this.reorderHint,
  });

  final List<AppMenuOption<T>> options;
  final List<T> initialValues;
  final int maxVisibleItems;
  final String doneLabel;
  final String clearLabel;
  final String reorderHint;

  @override
  State<_AppMultiMenuPanel<T>> createState() => _AppMultiMenuPanelState<T>();
}

/// 已选区 / 可选区各自最多显示的行数，超出后该区自己滚动。
const int _kMultiSectionRows = 5;

/// 分区小标题高度（只有已选区非空时才出现）。
const double _kSectionHeaderHeight = 20.0;

/// 两个分区之间「留白 + 1px 分隔线 + 留白」占用的高度。
const double _kSectionDividerSpace = 13.0;

class _AppMultiMenuPanelState<T> extends State<_AppMultiMenuPanel<T>> {
  late List<T> _values = List<T>.of(widget.initialValues);

  List<AppMenuOption<T>> get _available => [
        for (final option in widget.options)
          if (!_values.contains(option.value)) option,
      ];

  /// 已选项的展示信息。后端把某个枚举值删掉后旧配置里可能残留它：
  /// 这种值仍然列出来，让人看得见、删得掉，而不是只能靠「清空」。
  AppMenuOption<T> _optionOf(T value) {
    for (final option in widget.options) {
      if (option.value == value) {
        return option;
      }
    }
    return AppMenuOption<T>(value: value, label: '$value');
  }

  void _toggle(T value, bool checked) {
    setState(() => _values = toggleMultiValue<T>(_values, value, checked));
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      // ReorderableListView 回调给的是「插入位置」：往下拖时要先减一才是目标下标。
      final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
      final moved = _values.removeAt(oldIndex);
      _values.insert(target, moved);
    });
  }

  @override
  Widget build(BuildContext context) {
    final available = _available;
    const rowHeight = _kItemHeight + _kItemGap;
    final sectionCap =
        math.min(widget.maxVisibleItems, _kMultiSectionRows).toDouble();
    final selectedRows = math.min(_values.length, sectionCap);
    final availableRows = math.min(available.length, sectionCap);

    return Material(
      color: AppColors.panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_kMenuRadius),
        side: BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(kAppMenuInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_values.isNotEmpty) ...[
              SizedBox(
                height: _kSectionHeaderHeight,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.reorderHint,
                    style: TextStyle(fontSize: 10.5, color: AppColors.text3),
                  ),
                ),
              ),
              SizedBox(
                height: selectedRows * rowHeight,
                child: ReorderableListView.builder(
                  // 自己画手柄：默认手柄在桌面端是右侧一整条，和这里的 30px 行不搭。
                  buildDefaultDragHandles: false,
                  padding: EdgeInsets.zero,
                  itemCount: _values.length,
                  onReorder: _reorder,
                  itemBuilder: (context, index) => _buildSelectedRow(index),
                ),
              ),
              if (available.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(height: 1, color: AppColors.border),
                const SizedBox(height: 6),
              ],
            ],
            if (available.isNotEmpty)
              ConstrainedBox(
                constraints:
                    BoxConstraints(maxHeight: availableRows * rowHeight),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final option in available)
                        _buildAvailableRow(option),
                    ],
                  ),
                ),
              ),
            SizedBox(
              height: _kFooterHeight,
              child: Row(
                children: [
                  TextButton(
                    onPressed: _values.isEmpty
                        ? null
                        : () => setState(() => _values = <T>[]),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      widget.clearLabel,
                      style: TextStyle(fontSize: 12, color: AppColors.text3),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop<List<T>>(context, _values),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      widget.doneLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.teal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 已选行：左边是拖拽手柄，右边是移除。
  ///
  /// 拖动要用 [ReorderableDragStartListener] 而不是整行长按 —— 面板里还有
  /// 「完成 / 清空」和可选区，长按整行容易和滚动、点击打架。
  Widget _buildSelectedRow(int index) {
    final option = _optionOf(_values[index]);
    return Padding(
      key: ValueKey<Object>(option.value as Object),
      padding: const EdgeInsets.only(bottom: _kItemGap),
      child: Material(
        color: AppColors.tealDim,
        borderRadius: BorderRadius.circular(_kItemRadius),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: _kItemHeight,
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: SizedBox(
                    width: 26,
                    height: _kItemHeight,
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      size: 15,
                      color: AppColors.text3,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: option.color ?? AppColors.teal,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              InkWell(
                onTap: () => _toggle(option.value, false),
                child: SizedBox(
                  width: 26,
                  height: _kItemHeight,
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: AppColors.text3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 可选行：点一下追加到「已选」末尾。
  Widget _buildAvailableRow(AppMenuOption<T> option) {
    return Padding(
      padding: const EdgeInsets.only(bottom: _kItemGap),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(_kItemRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _toggle(option.value, true),
          hoverColor: AppColors.surface2,
          splashColor: AppColors.teal.withValues(alpha: 0.10),
          child: SizedBox(
            height: _kItemHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.check_box_outline_blank_rounded,
                    size: 15,
                    color: AppColors.text3,
                  ),
                  const SizedBox(width: 7),
                  if (option.icon != null) ...[
                    Icon(option.icon, size: 14, color: AppColors.text),
                    const SizedBox(width: 7),
                  ],
                  Expanded(
                    child: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: option.color ?? AppColors.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
