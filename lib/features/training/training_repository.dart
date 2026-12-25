import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'training_record.dart';
import '../../core/l10n.dart';

/// 그립 목록과 훈련 기록을 폰에 저장/관리한다.
class TrainingRepository extends ChangeNotifier {
  TrainingRepository._();

  static final TrainingRepository instance = TrainingRepository._();

  static const _gripsKey = 'training_grips';
  static const _selectedGripKey = 'training_selected_grip';
  static const _recordsKey = 'training_records';
  static const _selectedHandKey = 'training_selected_hand';

  static const List<String> defaultGrips = [
    '10mm 하프 크림프',
    '20mm 하프 크림프',
    '10mm 오픈 핸드',
    '20mm 오픈 핸드',
    '풀 크림프',
    '핀치',
    '슬로퍼',
  ];

  List<String> grips = List.of(defaultGrips);
  String? selectedGrip;
  Hand selectedHand = Hand.right;

  /// 최신 기록이 앞에 오도록 정렬
  List<TrainingRecord> records = [];

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    grips = prefs.getStringList(_gripsKey) ?? List.of(defaultGrips);
    selectedGrip = prefs.getString(_selectedGripKey);
    if (!grips.contains(selectedGrip)) {
      selectedGrip = grips.isEmpty ? null : grips.first;
    }
    selectedHand =
        Hand.fromCode(prefs.getString(_selectedHandKey)) ?? Hand.right;

    final raw = prefs.getString(_recordsKey);
    if (raw != null) {
      try {
        records = (jsonDecode(raw) as List)
            .map((e) => TrainingRecord.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (e) {
        debugPrint('훈련 기록 불러오기 실패: $e');
        records = [];
      }
    }
    records.sort((a, b) => b.startedAt.compareTo(a.startedAt));

    notifyListeners();
  }

  Future<void> _saveGrips() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_gripsKey, grips);
    if (selectedGrip == null) {
      await prefs.remove(_selectedGripKey);
    } else {
      await prefs.setString(_selectedGripKey, selectedGrip!);
    }
    await prefs.setString(_selectedHandKey, selectedHand.code);
  }

  Future<void> _saveRecords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _recordsKey,
      jsonEncode(records.map((r) => r.toJson()).toList()),
    );
  }

  // ───────── 그립 ─────────

  Future<void> selectGrip(String grip) async {
    selectedGrip = grip;
    notifyListeners();
    await _saveGrips();
  }

  Future<void> selectHand(Hand hand) async {
    selectedHand = hand;
    notifyListeners();
    await _saveGrips();
  }

  /// 성공하면 null, 실패하면 오류 메시지
  Future<String?> addGrip(String name) async {
    final grip = name.trim();
    if (grip.isEmpty) return tr('그립 이름을 입력하세요.', 'Enter a grip name.');
    // 영어로 보이는 기본 그립 이름과도 겹치지 않게 한다.
    final lower = grip.toLowerCase();
    if (grips.any(
      (g) => g == grip || defaultGripEnglish[g]?.toLowerCase() == lower,
    )) {
      return tr('이미 있는 그립입니다.', 'That grip already exists.');
    }

    grips = [...grips, grip];
    selectedGrip = grip;
    notifyListeners();
    await _saveGrips();
    return null;
  }

  /// 그립을 목록에서만 지운다. 해당 그립의 기존 기록은 남겨둔다.
  Future<void> removeGrip(String grip) async {
    grips = grips.where((g) => g != grip).toList();
    if (selectedGrip == grip) {
      selectedGrip = grips.isEmpty ? null : grips.first;
    }
    notifyListeners();
    await _saveGrips();
  }

  // ───────── 기록 ─────────

  Future<TrainingRecord> addRecord({
    required String grip,
    required Hand hand,
    required DateTime startedAt,
    required Duration duration,
    required double peakKg,
    double? avgKg,
    List<TrainingRep> reps = const [],
  }) async {
    final record = TrainingRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      grip: grip,
      hand: hand,
      startedAt: startedAt,
      duration: duration,
      peakKg: peakKg,
      avgKg: avgKg,
      reps: reps,
    );

    records = [record, ...records];
    notifyListeners();
    await _saveRecords();
    return record;
  }

  /// 기록의 손을 바꾼다. null이면 손 정보를 지운다.
  Future<void> setRecordHand(String id, Hand? hand) async {
    records = [for (final r in records) r.id == id ? r.withHand(hand) : r];
    notifyListeners();
    await _saveRecords();
  }

  Future<void> deleteRecord(String id) async {
    records = records.where((r) => r.id != id).toList();
    notifyListeners();
    await _saveRecords();
  }

  /// 기록이 있는 그립 + 현재 그립 목록 (삭제된 그립의 기록도 볼 수 있게)
  List<String> get gripsWithRecords {
    final result = <String>[...grips];
    for (final r in records) {
      if (!result.contains(r.grip)) result.add(r.grip);
    }
    return result;
  }

  /// grip / hand 가 null이면 해당 조건은 거르지 않는다.
  List<TrainingRecord> recordsFor(String? grip, {Hand? hand}) => records
      .where(
        (r) =>
            (grip == null || r.grip == grip) &&
            (hand == null || r.hand == hand),
      )
      .toList();

  double? bestPeakFor(String grip, {Hand? hand}) {
    double? best;
    for (final r in recordsFor(grip, hand: hand)) {
      if (best == null || r.peakKg > best) best = r.peakKg;
    }
    return best;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// 같은 날, 같은 그립, 같은 손 기준으로 몇 번째 세트인지 (1부터)
  int setNumberOf(TrainingRecord record) => records
      .where(
        (r) =>
            r.grip == record.grip &&
            r.hand == record.hand &&
            _sameDay(r.startedAt, record.startedAt) &&
            !r.startedAt.isAfter(record.startedAt),
      )
      .length;

  /// 다음에 측정하면 오늘 몇 번째 세트가 되는지
  int nextSetNumber(String grip, Hand hand) {
    final now = DateTime.now();
    return records
            .where(
              (r) =>
                  r.grip == grip &&
                  r.hand == hand &&
                  _sameDay(r.startedAt, now),
            )
            .length +
        1;
  }
}
