import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'training_repository.dart';
import '../../core/l10n.dart';

/// 그립 선택/추가/삭제 바텀시트
Future<void> showGripPicker(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => const _GripPickerSheet(),
  );
}

class _GripPickerSheet extends StatefulWidget {
  const _GripPickerSheet();

  @override
  State<_GripPickerSheet> createState() => _GripPickerSheetState();
}

class _GripPickerSheetState extends State<_GripPickerSheet> {
  final _nameController = TextEditingController();
  final _repo = TrainingRepository.instance;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final error = await _repo.addGrip(_nameController.text);
    setState(() => _error = error);
    if (error == null) _nameController.clear();
  }

  Future<void> _remove(String grip) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('그립 삭제', 'Delete grip')),
        content: Text(
          tr(
            "'$grip'을(를) 목록에서 지울까요?\n기존 기록은 History에 남아 있습니다.",
            "Remove '${gripLabel(grip)}' from the list?\nPast records stay in History.",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('취소', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('삭제', 'Delete')),
          ),
        ],
      ),
    );
    if (confirmed == true) await _repo.removeGrip(grip);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // 키보드가 올라와도 입력창이 가려지지 않게
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ListenableBuilder(
        listenable: _repo,
        builder: (context, _) {
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.75,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
                  child: Text(
                    tr('그립 선택', 'Select grip'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final grip in _repo.grips)
                        ListTile(
                          leading: Icon(
                            grip == _repo.selectedGrip
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: grip == _repo.selectedGrip
                                ? AppTheme.accent
                                : AppTheme.textSecondary,
                          ),
                          title: Text(gripLabel(grip)),
                          subtitle: _repo.bestPeakFor(grip) == null
                              ? null
                              : Text(
                                  tr(
                                    '최고 ${_repo.bestPeakFor(grip)!.toStringAsFixed(1)} kg',
                                    'Best ${_repo.bestPeakFor(grip)!.toStringAsFixed(1)} kg',
                                  ),
                                ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            color: AppTheme.textSecondary,
                            onPressed: () => _remove(grip),
                          ),
                          onTap: () {
                            _repo.selectGrip(grip);
                            Navigator.pop(context);
                          },
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            hintText: tr(
                              '새 그립 (예: 15mm 3핑거 드래그)',
                              'New grip (e.g. 15mm 3-finger drag)',
                            ),
                            errorText: _error,
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          onSubmitted: (_) => _add(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _add,
                        child: Text(tr('추가', 'Add')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
