import 'package:crux/features/bluetooth/ble_service.dart';
import 'package:crux/features/training/interval_session.dart';
import 'package:crux/features/training/training_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('threshold → run → rest → 대기, 끊기면 저장', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final ble = CruxBleController.instance
      ..isConnected = true
      ..scale = 1;
    final repo = TrainingRepository.instance;
    await repo.load();
    final session = IntervalSession.instance;
    await session.setThreshold(10);
    void pull(int kg) => ble.onRawReceived('$kg'.codeUnits);

    await session.setPlan(reps: 2);

    // rep 2개 = 1세트. 시작 기준은 threshold 10 kg의 90%
    session.start();
    pull(8);
    expect(session.phase, IntervalPhase.waiting);
    expect(ble.samples, [8], reason: '대기 중에도 그래프 출력');

    pull(9);
    expect(session.phase, IntervalPhase.running);
    pull(12);
    await tester.pump(const Duration(seconds: 7));
    expect(session.phase, IntervalPhase.resting);
    expect(repo.records, isEmpty);

    pull(20); // 휴식 중: 시작하지 않고, 기록에는 안 들어가며, 그래프에는 나온다
    pull(0);
    expect(ble.samples, [8, 9, 12, 20, 0]);
    await tester.pump(const Duration(seconds: 3));
    expect(session.phase, IntervalPhase.waiting);

    pull(11);
    await tester.pump(const Duration(seconds: 7));
    expect(session.phase, IntervalPhase.idle);
    expect(repo.records.single.peakKg, 12);
    expect(repo.records.single.reps.map((r) => r.peakKg), [12, 11]);

    // 도중에 연결이 끊겨도 저장
    session.start();
    pull(10);
    ble.isConnected = false;
    pull(10);
    await tester.pump();
    expect(session.phase, IntervalPhase.idle);
    expect(repo.records.length, 2);
    expect(repo.records.first.reps.length, 1);
  });
}
