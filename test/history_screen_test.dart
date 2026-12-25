import 'package:crux/features/training/history_screen.dart';
import 'package:crux/features/training/training_record.dart';
import 'package:crux/features/training/training_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('기록을 밀어서 손을 바꾸고 삭제한다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = TrainingRepository.instance;
    await repo.load();
    await repo.addRecord(
      grip: '핀치',
      hand: Hand.left,
      startedAt: DateTime(2026, 12, 1, 10),
      duration: const Duration(seconds: 7),
      peakKg: 30,
    );

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: HistoryScreen())),
    );

    Future<void> swipe() async {
      await tester.drag(find.text('30.0 kg'), const Offset(-500, 0));
      await tester.pumpAndSettle();
    }

    await swipe();
    await tester.tap(find.text('손 변경'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, '오른손'));
    await tester.pumpAndSettle();
    expect(repo.records.single.hand, Hand.right);

    await swipe();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '삭제'));
    await tester.pumpAndSettle();
    expect(repo.records, isEmpty);
  });
}
