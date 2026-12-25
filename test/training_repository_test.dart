import 'dart:convert';

import 'package:crux/features/training/training_record.dart';
import 'package:crux/features/training/training_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('그립/손별 기록, 세트 번호, 반복 저장 후 다시 불러오기', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = TrainingRepository.instance;
    await repo.load();

    expect(repo.grips, contains('핀치'));
    expect(await repo.addGrip('15mm 3핑거'), isNull);
    expect(await repo.addGrip('15mm 3핑거'), isNotNull); // 중복

    await repo.selectHand(Hand.left);

    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day, 10);
    final r1 = await repo.addRecord(
      grip: '핀치',
      hand: Hand.left,
      startedAt: start,
      duration: const Duration(seconds: 7),
      peakKg: 30.5,
      avgKg: 25,
      reps: const [
        TrainingRep(peakKg: 30.5, duration: Duration(seconds: 3)),
        TrainingRep(peakKg: 28.0, duration: Duration(seconds: 3)),
      ],
    );
    final r2 = await repo.addRecord(
      grip: '핀치',
      hand: Hand.left,
      startedAt: start.add(const Duration(minutes: 5)),
      duration: const Duration(seconds: 7),
      peakKg: 32.1,
    );
    await repo.addRecord(
      grip: '핀치',
      hand: Hand.right,
      startedAt: start,
      duration: const Duration(seconds: 7),
      peakKg: 35,
    );

    expect(repo.setNumberOf(r1), 1);
    expect(repo.setNumberOf(r2), 2);
    expect(repo.nextSetNumber('핀치', Hand.left), 3);
    expect(repo.nextSetNumber('핀치', Hand.right), 2);

    await repo.load(); // 저장소에서 다시 읽기

    expect(repo.selectedHand, Hand.left);
    expect(repo.bestPeakFor('핀치', hand: Hand.left), 32.1);
    expect(repo.bestPeakFor('핀치', hand: Hand.right), 35);
    expect(repo.bestPeakFor('핀치'), 35);
    expect(repo.recordsFor('핀치', hand: Hand.left).length, 2);

    final loaded = repo.records.firstWhere((r) => r.id == r1.id);
    expect(loaded.reps.length, 2);
    expect(loaded.reps[1].peakKg, 28.0);
    expect(loaded.reps[1].duration, const Duration(seconds: 3));

    // 손 변경/지우기는 저장되고, 나머지 값은 그대로다.
    await repo.setRecordHand(r1.id, Hand.right);
    await repo.setRecordHand(r2.id, null);
    await repo.load();
    final changed = repo.records.firstWhere((r) => r.id == r1.id);
    expect(changed.hand, Hand.right);
    expect(changed.reps.length, 2);
    expect(changed.avgKg, 25);
    expect(repo.records.firstWhere((r) => r.id == r2.id).hand, isNull);
    expect(repo.recordsFor('핀치', hand: Hand.left), isEmpty);
  });

  test('손/반복 정보가 없는 이전 버전 기록도 불러온다', () async {
    SharedPreferences.setMockInitialValues({
      'training_records': jsonEncode([
        {
          'id': 'old',
          'grip': '핀치',
          'startedAt': '2026-12-01T10:00:00.000',
          'durationMs': 5000,
          'peakKg': 20.0,
          'avgKg': null,
        },
      ]),
    });
    final repo = TrainingRepository.instance;
    await repo.load();

    final r = repo.records.single;
    expect(r.hand, isNull);
    expect(r.reps, isEmpty);
    expect(repo.bestPeakFor('핀치'), 20.0);
    expect(repo.bestPeakFor('핀치', hand: Hand.left), isNull);
  });
}
