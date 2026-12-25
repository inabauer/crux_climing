import 'dart:math';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../training/interval_session.dart';
import '../../core/l10n.dart';

/// 인터벌 모드 스위치와 threshold / run / rest / reps 설정
class IntervalSettingsCard extends StatelessWidget {
  const IntervalSettingsCard({super.key, required this.locked});

  /// 측정 중에는 변경 불가
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final interval = IntervalSession.instance;
    final editable = !locked && !interval.isActive;
    final target = interval.threshold;
    final source = interval.hasCustomThreshold ? tr('직접 지정', 'custom') : 'BEST';

    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        children: [
          SwitchListTile(
            title: Text(
              tr('인터벌 모드', 'Interval mode'),
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            value: interval.enabled,
            onChanged: editable ? interval.setEnabled : null,
          ),
          if (interval.enabled) ...[
            _row(
              'THRESHOLD',
              target == null
                  ? tr('직접 입력', 'Enter manually')
                  : '${target.toStringAsFixed(1)} kg ($source) · '
                        '${tr('${interval.startKg!.toStringAsFixed(1)} kg 시작', 'starts at ${interval.startKg!.toStringAsFixed(1)} kg')}',
              editable ? () => _editThreshold(context) : null,
            ),
            _row(
              'RUN',
              tr('${interval.runSeconds}초', '${interval.runSeconds} s'),
              editable
                  ? () => _editCount(
                      context,
                      tr('RUN (초)', 'RUN (s)'),
                      interval.runSeconds,
                      180,
                      (v) => interval.setPlan(run: v),
                    )
                  : null,
            ),
            _row(
              'REST',
              tr('${interval.restSeconds}초', '${interval.restSeconds} s'),
              editable
                  ? () => _editCount(
                      context,
                      tr('REST (초)', 'REST (s)'),
                      interval.restSeconds,
                      600,
                      (v) => interval.setPlan(rest: v),
                    )
                  : null,
            ),
            _row(
              'REPS',
              tr('${interval.repCount}회', '${interval.repCount}'),
              editable
                  ? () => _editCount(
                      context,
                      tr('REPS (회)', 'REPS'),
                      interval.repCount,
                      50,
                      (v) => interval.setPlan(reps: v),
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, VoidCallback? onTap) {
    return ListTile(
      dense: true,
      title: Text(label),
      trailing: Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
      onTap: onTap,
    );
  }

  Future<void> _editThreshold(BuildContext context) async {
    final interval = IntervalSession.instance;
    final text = await _ask(
      context,
      'THRESHOLD (kg)',
      interval.threshold?.toStringAsFixed(1) ?? '',
      resetLabel: tr('BEST 사용', 'Use BEST'),
    );
    if (text == null) return;
    if (text.isEmpty) return interval.setThreshold(null);

    final kg = double.tryParse(text.replaceAll(',', '.'));
    if (kg == null || kg <= 0) {
      return showMessage(
        tr('0보다 큰 숫자를 입력하세요.', 'Enter a number greater than 0.'),
      );
    }
    await interval.setThreshold(kg);
  }

  /// 1 ~ max 사이의 값을 휠에서 고른다.
  Future<void> _editCount(
    BuildContext context,
    String title,
    int current,
    int limit,
    Future<void> Function(int) save,
  ) async {
    final count = await showDialog<int>(
      context: context,
      builder: (context) => _WheelDialog(
        title: title,
        initial: current,
        // 예전에 더 큰 값을 직접 입력했어도 그대로 보이게 한다.
        max: max(limit, current),
      ),
    );
    if (count != null) await save(count);
  }

  /// 취소하면 null, 초기화 버튼을 누르면 빈 문자열
  Future<String?> _ask(
    BuildContext context,
    String title,
    String initial, {
    String? resetLabel,
  }) {
    var value = initial;
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) => value = v,
        ),
        actions: [
          if (resetLabel != null)
            TextButton(
              onPressed: () => Navigator.pop(context, ''),
              child: Text(resetLabel),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('취소', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, value.trim()),
            child: Text(tr('확인', 'OK')),
          ),
        ],
      ),
    );
  }
}

class _WheelDialog extends StatefulWidget {
  const _WheelDialog({
    required this.title,
    required this.initial,
    required this.max,
  });

  final String title;
  final int initial;
  final int max;

  @override
  State<_WheelDialog> createState() => _WheelDialogState();
}

class _WheelDialogState extends State<_WheelDialog> {
  static const _itemHeight = 44.0;

  late int _value = widget.initial;
  late final _controller = FixedExtentScrollController(
    initialItem: widget.initial - 1,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 160,
        height: _itemHeight * 5,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: _itemHeight,
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            ScrollConfiguration(
              // PC 웹에서도 마우스로 끌어서 고를 수 있게 한다.
              behavior: ScrollConfiguration.of(context)
                  .copyWith(dragDevices: PointerDeviceKind.values.toSet()),
              child: ListWheelScrollView.useDelegate(
                controller: _controller,
                itemExtent: _itemHeight,
                physics: const FixedExtentScrollPhysics(),
                overAndUnderCenterOpacity: 0.35,
                onSelectedItemChanged: (i) => _value = i + 1,
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: widget.max,
                  builder: (context, i) => Center(
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('취소', 'Cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _value),
          child: Text(tr('확인', 'OK')),
        ),
      ],
    );
  }
}
