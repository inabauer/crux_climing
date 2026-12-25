import '../../core/l10n.dart';

/// 측정 손
enum Hand {
  left('L', '왼손', 'Left'),
  right('R', '오른손', 'Right'),
  both('B', '양손', 'Both');

  const Hand(this.code, this._ko, this._en);

  final String code;
  final String _ko;
  final String _en;

  String get label => tr(_ko, _en);

  static Hand? fromCode(String? code) {
    for (final h in Hand.values) {
      if (h.code == code) return h;
    }
    return null;
  }
}

/// 세트 안의 반복 1회 (하중이 걸렸다가 풀릴 때까지)
class TrainingRep {
  final double peakKg;
  final Duration duration;

  const TrainingRep({required this.peakKg, required this.duration});

  Map<String, dynamic> toJson() => {
    'peakKg': peakKg,
    'durationMs': duration.inMilliseconds,
  };

  factory TrainingRep.fromJson(Map<String, dynamic> json) => TrainingRep(
    peakKg: (json['peakKg'] as num).toDouble(),
    duration: Duration(milliseconds: json['durationMs'] as int),
  );
}

/// 측정 1회(= 1세트)의 기록
class TrainingRecord {
  final String id;
  final String grip;

  /// 이전 버전 기록은 손 정보가 없어 null
  final Hand? hand;
  final DateTime startedAt;
  final Duration duration;
  final double peakKg;

  /// 하중이 걸린 구간(kg > 0)의 평균. 데이터가 없으면 null.
  final double? avgKg;

  /// 세트 안의 반복 목록 (이전 버전 기록은 빈 목록)
  final List<TrainingRep> reps;

  const TrainingRecord({
    required this.id,
    required this.grip,
    required this.startedAt,
    required this.duration,
    required this.peakKg,
    this.hand,
    this.avgKg,
    this.reps = const [],
  });

  /// 손만 바꾼 사본. null이면 손 정보를 지운다.
  TrainingRecord withHand(Hand? hand) => TrainingRecord(
    id: id,
    grip: grip,
    hand: hand,
    startedAt: startedAt,
    duration: duration,
    peakKg: peakKg,
    avgKg: avgKg,
    reps: reps,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'grip': grip,
    'hand': hand?.code,
    'startedAt': startedAt.toIso8601String(),
    'durationMs': duration.inMilliseconds,
    'peakKg': peakKg,
    'avgKg': avgKg,
    'reps': reps.map((r) => r.toJson()).toList(),
  };

  factory TrainingRecord.fromJson(Map<String, dynamic> json) => TrainingRecord(
    id: json['id'] as String,
    grip: json['grip'] as String,
    hand: Hand.fromCode(json['hand'] as String?),
    startedAt: DateTime.parse(json['startedAt'] as String),
    duration: Duration(milliseconds: json['durationMs'] as int),
    peakKg: (json['peakKg'] as num).toDouble(),
    avgKg: (json['avgKg'] as num?)?.toDouble(),
    reps: ((json['reps'] as List?) ?? [])
        .map((e) => TrainingRep.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}
