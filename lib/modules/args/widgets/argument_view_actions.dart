// ignore_for_file: invalid_use_of_protected_member
part of args;

extension _ArgumentViewActions on _ArgumentViewState {
  ArgsController get _argsController => Get.find<ArgsController>();

  bool get _isDraftMode => _argsController.isDraftMode.value;

  void onCheckboxChanged(bool? value) {
    _applyValue(value ?? false, 'boolean', useSetState: true);
  }

  void onStringChanged(String? value) {
    _applyValue(value ?? '', 'string');
  }

  void onNumberChanged(String? value) {
    _applyValue(value ?? '', 'number');
  }

  void onIntegerChanged(String? value) {
    _applyValue(value ?? '', 'integer');
  }

  void onEnumChanged(String? value) {
    _applyValue(value ?? '', 'enum', useSetState: true);
  }

  /// 多选枚举：面板回传的是按存储顺序排好的列表，不能转成字符串再存回去，
  /// 否则后端拿到的就是 "[a, b]" 这种字面量（顺序语义也随之丢失）。
  void onMultiEnumChanged(List<String> value) {
    _applyValue(List<String>.of(value), 'multi_enum', useSetState: true);
  }

  void onDateTimeChanged(String? value) {
    _applyValue(value ?? '', 'date_time', useSetState: true);
  }

  void onTimeDeltaChanged(String? value) {
    _applyValue(value ?? '', 'time_delta', useSetState: true);
  }

  void onTimeChanged(String? value) {
    _applyValue(value ?? '', 'time', useSetState: true);
  }

  void _applyValue(
    dynamic value,
    String type, {
    bool useSetState = false,
  }) {
    if (_isProtectedImmediateScheduleField) {
      return;
    }
    if (_isDraftMode) {
      if (useSetState) {
        setState(() {
          model.value = value;
        });
      } else {
        model.value = value;
      }
      _argsController.stageArgumentChange(
        widget.getGroupName(),
        model.title,
        value,
        type,
      );
      return;
    }
    if (useSetState) {
      setState(() {
        model.value = value;
      });
    } else {
      model.value = value;
    }
    widget.setArgument(
      widget.scriptName,
      widget.taskName,
      widget.getGroupName(),
      model.title,
      type,
      value,
    );
    showSnakbar(value);
  }

  void showSnakbar(dynamic value) {
    // 列表直接插值会变成 "[a, b]"，多选按顿号连成可读文案（逐项已翻译）。
    final text = value is List
        ? formatMultiSelect(parseMultiSelectValue(value))
        : '$value'.tr;
    showToast(
      I18n.settingSaved.tr,
      text,
      duration: const Duration(seconds: 1),
    );
  }
}
