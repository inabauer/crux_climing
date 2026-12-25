import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../bluetooth/ble_service.dart';
import '../bluetooth/ble_scan_screen.dart';
import '../training/grip_picker.dart';
import '../training/training_record.dart';
import '../training/training_repository.dart';

class MeasurementScreen extends StatelessWidget {
  const MeasurementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = CruxBleController.instance;
    final repo = TrainingRepository.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([controller, repo]),
      builder: (context, child) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(controller),

                const SizedBox(height: 36),

                _buildForceDisplay(controller),

                const SizedBox(height: 28),

                _buildGraph(controller, repo),

                const SizedBox(height: 24),

                _buildGripSelector(context, controller, repo),

                const SizedBox(height: 12),

                _buildHandSelector(controller, repo),

                const SizedBox(height: 12),

                _buildStartButton(context, controller, repo),

                const SizedBox(height: 24),

                _buildDeviceInfo(context, controller),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(CruxBleController controller) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'CRUX',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            letterSpacing: 3,
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Icon(
                controller.isConnected
                    ? Icons.bluetooth_connected
                    : Icons.bluetooth_disabled,
                color: controller.isConnected
                    ? AppTheme.accent
                    : AppTheme.textSecondary,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                controller.isConnected ? 'Connected' : 'Disconnected',
                style: TextStyle(
                  fontSize: 12,
                  color: controller.isConnected
                      ? AppTheme.accent
                      : AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildForceDisplay(CruxBleController controller) {
    final calibrated = controller.isCalibrated;
    final unit = calibrated ? 'kg' : 'RAW';
    final currentText = calibrated
        ? controller.currentKg.toStringAsFixed(1)
        : controller.currentRaw.toString();
    final maxText = calibrated
        ? (controller.maxKg?.toStringAsFixed(1) ?? '--')
        : (controller.maxRaw?.toString() ?? '--');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              calibrated ? 'CURRENT FORCE' : 'CURRENT RAW (미보정)',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const Spacer(),
            if (calibrated)
              TextButton.icon(
                onPressed: controller.isConnected && controller.hasEnoughSamples
                    ? controller.tare
                    : null,
                icon: const Icon(Icons.exposure_zero, size: 16),
                label: const Text('영점'),
              ),
          ],
        ),

        const SizedBox(height: 8),

        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  currentText,
                  style: const TextStyle(
                    fontSize: 68,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -3,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              unit,
              style: const TextStyle(
                fontSize: 18,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),

        const SizedBox(height: 8),

        Row(
          children: [
            const Icon(
              Icons.emoji_events_outlined,
              color: AppTheme.accent,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              calibrated ? 'MAX FORCE' : 'MAX RAW',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
            const Spacer(),
            Text(
              calibrated ? '$maxText kg' : maxText,
              style: const TextStyle(
                color: AppTheme.accent,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ],
        ),

        if (calibrated) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.repeat, color: AppTheme.accent, size: 18),
              const SizedBox(width: 8),
              const Text(
                'REPS',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
              const Spacer(),
              Text(
                // 진행 중인 반복이 있으면 "+1"로 표시
                '${controller.reps.length}'
                '${controller.isMeasuring && controller.isInRep ? ' (+1)' : ''}',
                style: const TextStyle(
                  color: AppTheme.accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildGraph(CruxBleController controller, TrainingRepository repo) {
    final grip = repo.selectedGrip;
    // 현재 그립 + 손의 이전 최고 기록을 기준선으로 표시
    final best = controller.isCalibrated && grip != null
        ? repo.bestPeakFor(grip, hand: repo.selectedHand)
        : null;

    return Container(
      width: double.infinity,
      height: 210,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 타이머가 나타나도 그래프 크기가 변하지 않도록 제목 줄 높이를 고정
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Text(
                  controller.isCalibrated ? 'FORCE GRAPH (kg)' : 'RAW GRAPH',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const Spacer(),
                if (controller.isMeasuring)
                  _ElapsedTime(controller.measurementStartedAt!),
              ],
            ),
          ),

          const SizedBox(height: 4),

          Expanded(
            child: CustomPaint(
              painter: ForceGraphPainter(
                controller.isCalibrated
                    ? controller.samplesKg
                    : List<double>.of(controller.samples),
                referenceValue: best,
                referenceLabel: best == null
                    ? null
                    : 'BEST ${best.toStringAsFixed(1)} kg',
                includeZero: controller.isCalibrated,
              ),
              size: Size.infinite,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGripSelector(
    BuildContext context,
    CruxBleController controller,
    TrainingRepository repo,
  ) {
    final grip = repo.selectedGrip;
    final best = grip == null
        ? null
        : repo.bestPeakFor(grip, hand: repo.selectedHand);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      // 측정 중에는 그립을 바꿀 수 없음
      onTap: controller.isMeasuring ? null : () => showGripPicker(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.back_hand_outlined, color: AppTheme.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GRIP',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    grip ?? '그립을 선택하세요',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            if (best != null)
              Text(
                'BEST ${best.toStringAsFixed(1)} kg',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
            if (!controller.isMeasuring)
              const Icon(Icons.expand_more, color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildHandSelector(
    CruxBleController controller,
    TrainingRepository repo,
  ) {
    final grip = repo.selectedGrip;

    return Row(
      children: [
        Expanded(
          child: SegmentedButton<Hand>(
            segments: [
              for (final h in Hand.values)
                ButtonSegment(value: h, label: Text(h.label)),
            ],
            selected: {repo.selectedHand},
            showSelectedIcon: false,
            // 측정 중에는 손을 바꿀 수 없음
            onSelectionChanged: controller.isMeasuring
                ? null
                : (s) => repo.selectHand(s.first),
          ),
        ),
        if (grip != null) ...[
          const SizedBox(width: 12),
          Text(
            controller.isMeasuring
                ? 'SET ${repo.nextSetNumber(grip, repo.selectedHand)}'
                : '다음 SET ${repo.nextSetNumber(grip, repo.selectedHand)}',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _stopAndSave(
    BuildContext context,
    CruxBleController controller,
    TrainingRepository repo,
  ) async {
    final startedAt = controller.measurementStartedAt;
    controller.stopMeasurement();

    final messenger = ScaffoldMessenger.of(context);
    void show(String message, {SnackBarAction? action}) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message), action: action));
    }

    final grip = repo.selectedGrip;
    final peak = controller.maxKg;

    if (!controller.isCalibrated) {
      show('캘리브레이션 전이라 기록이 저장되지 않았습니다.');
      return;
    }
    if (grip == null) {
      show('그립을 선택해야 기록이 저장됩니다.');
      return;
    }
    if (startedAt == null || peak == null || peak <= 0) {
      show('하중이 감지되지 않아 기록하지 않았습니다.');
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
    show(
      '$grip · ${hand.label} · SET ${repo.setNumberOf(record)} · '
      '${record.reps.length}회 · ${peak.toStringAsFixed(1)} kg 저장'
      '${isBest ? ' · 최고 기록!' : ''}',
      action: SnackBarAction(
        label: '취소',
        onPressed: () => repo.deleteRecord(record.id),
      ),
    );
  }

  Widget _buildStartButton(
    BuildContext context,
    CruxBleController controller,
    TrainingRepository repo,
  ) {
    final connected = controller.isConnected;

    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton(
        onPressed: !connected
            ? null
            : controller.isMeasuring
            ? () => _stopAndSave(context, controller, repo)
            : controller.startMeasurement,
        style: ElevatedButton.styleFrom(
          backgroundColor: controller.isMeasuring
              ? AppTheme.danger
              : AppTheme.accent,
          disabledBackgroundColor: AppTheme.surfaceLight,
          foregroundColor: AppTheme.background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          !connected
              ? 'CONNECT DEVICE FIRST'
              : controller.isMeasuring
              ? 'STOP MEASUREMENT'
              : 'START MEASUREMENT',
          style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1),
        ),
      ),
    );
  }

  Widget _buildDeviceInfo(BuildContext context, CruxBleController controller) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const BleScanScreen()),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(Icons.memory, color: AppTheme.textSecondary),
            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CRUX DEVICE',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    controller.connectedDeviceName ?? 'No device connected',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            Icon(
              controller.isConnected ? Icons.check_circle : Icons.chevron_right,
              color: controller.isConnected
                  ? AppTheme.accent
                  : AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// 측정 시작 후 경과 시간(초:밀리초). BLE 데이터가 안 들어와도 계속 갱신된다.
class _ElapsedTime extends StatefulWidget {
  const _ElapsedTime(this.startedAt);

  final DateTime startedAt;

  @override
  State<_ElapsedTime> createState() => _ElapsedTimeState();
}

class _ElapsedTimeState extends State<_ElapsedTime> {
  late final Timer _timer = Timer.periodic(
    const Duration(milliseconds: 30),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _timer; // late 필드를 여기서 만들어 타이머를 시작
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = DateTime.now().difference(widget.startedAt);
    final seconds = elapsed.inSeconds.toString().padLeft(2, '0');
    final millis = (elapsed.inMilliseconds % 1000).toString().padLeft(3, '0');

    return Text(
      '$seconds:$millis',
      style: const TextStyle(
        color: AppTheme.accent,
        fontSize: 32,
        fontWeight: FontWeight.bold,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
    );
  }
}

class ForceGraphPainter extends CustomPainter {
  final List<double> samples;

  /// 기준선 값 (예: 이전 최고 기록). null이면 그리지 않는다.
  final double? referenceValue;
  final String? referenceLabel;

  /// true면 y축 범위에 0을 포함 (kg 그래프가 0 기준으로 안정되게)
  final bool includeZero;

  ForceGraphPainter(
    this.samples, {
    this.referenceValue,
    this.referenceLabel,
    this.includeZero = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppTheme.surfaceLight
      ..strokeWidth = 1;

    for (int i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // y축 범위: 샘플 + 기준선 (+ 0)
    final values = [...samples, ?referenceValue, if (includeZero) 0.0];
    if (values.isEmpty) return;

    var minValue = values.reduce((a, b) => a < b ? a : b);
    var maxValue = values.reduce((a, b) => a > b ? a : b);
    if (maxValue == minValue) {
      maxValue += 1;
      minValue -= includeZero ? 0 : 1;
    }
    // 위쪽 10% 여유 (기준선 라벨 공간)
    maxValue += (maxValue - minValue) * 0.1;
    final range = maxValue - minValue;

    double yOf(double v) => size.height - (v - minValue) / range * size.height;

    if (referenceValue != null) {
      _drawReference(canvas, size, yOf(referenceValue!));
    }

    if (samples.length < 2) return;

    final path = Path();
    for (int i = 0; i < samples.length; i++) {
      final x = size.width * i / (samples.length - 1);
      final y = yOf(samples[i]);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final linePaint = Paint()
      ..color = AppTheme.accent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, linePaint);
  }

  void _drawReference(Canvas canvas, Size size, double y) {
    const color = Color(0xFFFFC857);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;

    // 점선
    const dash = 6.0, gap = 4.0;
    for (double x = 0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, y),
        Offset((x + dash).clamp(0, size.width), y),
        paint,
      );
    }

    if (referenceLabel == null) return;
    final tp = TextPainter(
      text: TextSpan(
        text: referenceLabel,
        style: const TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // 선 바로 위 오른쪽에 라벨
    final labelY = (y - tp.height - 2).clamp(0.0, size.height - tp.height);
    tp.paint(canvas, Offset(size.width - tp.width, labelY));
  }

  @override
  bool shouldRepaint(covariant ForceGraphPainter oldDelegate) {
    return !identical(oldDelegate.samples, samples) ||
        oldDelegate.referenceValue != referenceValue ||
        oldDelegate.includeZero != includeZero;
  }
}
