import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bluetooth/ble_service.dart';
import 'training_repository.dart';
import '../../core/l10n.dart';

/// 화면(탭)과 상관없이 저장 결과를 알리기 위한 키
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void showMessage(String message, {SnackBarAction? action}) {
  messengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: action,
        duration: const Duration(seconds: 5),
        // 버튼(취소)이 있으면 기본적으로 계속 떠 있으므로 꺼 준다.
        persist: false,
      ),
    );
}

/// 측정을 끝내고 기록을 저장한다. 1회 측정 = 1세트.
Future<void> stopAndSaveMeasurement() async {
  final controller = CruxBleController.instance;
  final repo = TrainingRepository.instance;
  final startedAt = controller.measurementStartedAt;
  controller.stopMeasurement();

  final grip = repo.selectedGrip;
  final peak = controller.maxKg;

  if (!controller.isCalibrated) {
    showMessage(
      tr(
        '캘리브레이션 전이라 기록이 저장되지 않았습니다.',
        'Not calibrated, so the record was not saved.',
      ),
    );
    return;
  }
  if (grip == null) {
    showMessage(tr('그립을 선택해야 기록이 저장됩니다.', 'Select a grip to save records.'));
    return;
  }
  if (startedAt == null || peak == null || peak <= 0) {
    showMessage(
      tr(
        '하중이 감지되지 않아 기록하지 않았습니다.',
        'No load detected, so nothing was recorded.',
      ),
    );
    return;
  }

  final hand = repo.selectedHand;
  final previousBest = repo.bestPeakFor(grip, hand: hand);
  final record = await repo.addRecord(
    grip: grip,
    hand: hand,
    reps: List.of(controller.reps),
    startedAt: startedAt,
    duration: DateTime.now().difference(startedAt),
    peakKg: peak,
    avgKg: controller.averageLoadedKg,
  );

  final isBest = previousBest == null || peak > previousBest;
  showMessage(
    '${gripLabel(grip)} · ${hand.label} · SET ${repo.setNumberOf(record)} · '
    '${record.reps.length}${tr('회', ' reps')} · ${peak.toStringAsFixed(1)} kg ${tr('저장', 'saved')}'
    '${isBest ? tr(' · 최고 기록!', ' · New best!') : ''}',
    action: SnackBarAction(
      label: tr('취소', 'Undo'),
      onPressed: () => repo.deleteRecord(record.id),
    ),
  );
}

/// waiting: 시작 기준을 기다림 → running: 운동 → resting: 휴식 → waiting
enum IntervalPhase { idle, waiting, running, resting }

/// 인터벌 훈련. 설정한 rep 수를 채우면 1세트로 저장하고 끝난다.
class IntervalSession extends ChangeNotifier {
  IntervalSession._() {
    CruxBleController.instance.addListener(_onDevice);
  }

  static final IntervalSession instance = IntervalSession._();

  static const _enabledKey = 'interval_enabled';
  static const _runKey = 'interval_run_seconds';
  static const _restKey = 'interval_rest_seconds';
  static const _repsKey = 'interval_reps';

  /// threshold의 이 비율에 도달하면 운동 시작
  static const startRatio = 0.9;
  static const _thresholdPrefix = 'interval_threshold_';

  bool enabled = false;
  int runSeconds = 7;
  int restSeconds = 3;
  int repCount = 6;

  IntervalPhase phase = IntervalPhase.idle;

  /// 운동/휴식이 끝나는 시각
  DateTime? phaseEndsAt;
  Timer? _timer;

  /// 직접 지정한 threshold (그립+손별)
  final Map<String, double> _custom = {};

  bool get isActive => phase != IntervalPhase.idle;

  String get _key {
    final repo = TrainingRepository.instance;
    return '${repo.selectedHand.code}_${repo.selectedGrip}';
  }

  bool get hasCustomThreshold => _custom.containsKey(_key);

  /// 현재 그립+손의 threshold. 직접 지정한 값이 없으면 이전 best.
  double? get threshold {
    final custom = _custom[_key];
    if (custom != null) return custom;

    final repo = TrainingRepository.instance;
    final grip = repo.selectedGrip;
    if (grip == null) return null;
    return repo.bestPeakFor(grip, hand: repo.selectedHand);
  }

  /// 운동이 시작되는 하중
  double? get startKg {
    final target = threshold;
    return target == null ? null : target * startRatio;
  }

  /// 지금 진행 중인(또는 다음) rep 번호
  int get currentRep {
    final done = CruxBleController.instance.reps.length;
    return phase == IntervalPhase.resting ? done : done + 1;
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    enabled = prefs.getBool(_enabledKey) ?? false;
    runSeconds = prefs.getInt(_runKey) ?? 7;
    restSeconds = prefs.getInt(_restKey) ?? 3;
    repCount = prefs.getInt(_repsKey) ?? 6;
    _custom.clear();
    for (final k in prefs.getKeys()) {
      if (k.startsWith(_thresholdPrefix)) {
        _custom[k.substring(_thresholdPrefix.length)] = prefs.getDouble(k)!;
      }
    }
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    enabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  Future<void> setPlan({int? run, int? rest, int? reps}) async {
    repCount = reps ?? repCount;
    runSeconds = run ?? runSeconds;
    restSeconds = rest ?? restSeconds;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_runKey, runSeconds);
    await prefs.setInt(_restKey, restSeconds);
    await prefs.setInt(_repsKey, repCount);
  }

  /// null이면 직접 지정을 지우고 best를 따른다.
  Future<void> setThreshold(double? kg) async {
    final key = _key;
    if (kg == null) {
      _custom.remove(key);
    } else {
      _custom[key] = kg;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (kg == null) {
      await prefs.remove('$_thresholdPrefix$key');
    } else {
      await prefs.setDouble('$_thresholdPrefix$key', kg);
    }
  }

  void start() {
    final controller = CruxBleController.instance;
    if (!controller.isConnected) return;
    if (!controller.isCalibrated) {
      showMessage(tr('캘리브레이션을 먼저 해주세요.', 'Calibrate first.'));
      return;
    }
    if (TrainingRepository.instance.selectedGrip == null) {
      showMessage(tr('그립을 선택해 주세요.', 'Select a grip.'));
      return;
    }
    if (threshold == null) {
      showMessage(
        tr(
          '이전 기록이 없습니다. THRESHOLD를 직접 입력해 주세요.',
          'No previous record. Enter a THRESHOLD.',
        ),
      );
      return;
    }
    controller.startLiveGraph();
    phase = IntervalPhase.waiting;
    notifyListeners();
    _onDevice();
  }

  Future<void> stop() async {
    final controller = CruxBleController.instance;
    final hasSet =
        isActive && (controller.isMeasuring || controller.reps.isNotEmpty);
    _timer?.cancel();
    phaseEndsAt = null;
    phase = IntervalPhase.idle;
    controller.liveGraph = false;
    notifyListeners();
    if (hasSet) await stopAndSaveMeasurement();
  }

  void _enter(IntervalPhase next, int seconds, VoidCallback onEnd) {
    final duration = Duration(seconds: seconds);
    phase = next;
    phaseEndsAt = DateTime.now().add(duration);
    _timer?.cancel();
    _timer = Timer(duration, onEnd);
    notifyListeners();
  }

  void _onDevice() {
    if (!isActive) return;
    final controller = CruxBleController.instance;

    if (!controller.isConnected) {
      // 연결이 끊겨도 진행 중이던 세트는 저장한다.
      stop();
      return;
    }
    if (phase != IntervalPhase.waiting) return;

    final target = startKg;
    if (target == null || controller.currentKg < target) return;

    _enter(IntervalPhase.running, runSeconds, _finishRun);
    if (controller.reps.isEmpty) {
      controller.startMeasurement(detectReps: false);
    }
    controller.resumeMeasurement();
  }

  Future<void> _finishRun() async {
    final controller = CruxBleController.instance;
    // 마지막 rep이면 휴식 없이 저장하고 끝낸다.
    if (controller.reps.length + 1 >= repCount) return stop();

    _enter(IntervalPhase.resting, restSeconds, () {
      phaseEndsAt = null;
      phase = IntervalPhase.waiting;
      notifyListeners();
      _onDevice();
    });
    controller.pauseMeasurement();
  }
}
