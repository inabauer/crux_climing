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

  Future<void> _editCount(
    BuildContext context,
    String title,
    int current,
    Future<void> Function(int) save,
  ) async {
    final text = await _ask(context, title, '$current');
    if (text == null) return;

    final count = int.tryParse(text);
    if (count == null || count <= 0) {
      return showMessage(
        tr('1 이상의 정수를 입력하세요.', 'Enter a whole number of 1 or more.'),
      );
    }
    await save(count);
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
