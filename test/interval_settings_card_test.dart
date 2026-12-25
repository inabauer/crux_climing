import 'package:crux/features/measurement/interval_settings_card.dart';
import 'package:crux/features/training/interval_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('휠을 밀어서 RUN 시간을 바꾼다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final interval = IntervalSession.instance;
    await interval.load();
    await interval.setEnabled(true);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: IntervalSettingsCard(locked: false)),
      ),
    );

    await tester.tap(find.text('RUN'));
    await tester.pumpAndSettle();
    // 위로 두 칸(44px씩) 밀면 7초 → 9초
    await tester.drag(
      find.byType(ListWheelScrollView),
      const Offset(0, -88),
      touchSlopY: 0,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(interval.runSeconds, 9);
  });
}
