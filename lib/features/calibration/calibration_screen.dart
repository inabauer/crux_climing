import 'package:flutter/material.dart';

import '../../core/settings/keep_screen_on.dart';
import '../../core/theme/app_theme.dart';
import '../bluetooth/ble_service.dart';
import 'developer_options_screen.dart';

/// 로드셀 캘리브레이션 화면
/// 1) 아무것도 걸지 않고 영점 설정 → 2) 무게를 아는 추를 걸고 보정
class CalibrationScreen extends StatefulWidget {
  const CalibrationScreen({super.key});

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  final _weightController = TextEditingController();
  final _controller = CruxBleController.instance;

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _tare() async {
    await _controller.tare();
    _showMessage('영점이 설정되었습니다.');
  }

  Future<void> _calibrate() async {
    FocusScope.of(context).unfocus();

    final kg = double.tryParse(_weightController.text.replaceAll(',', '.'));
    if (kg == null) {
      _showMessage('추의 무게(kg)를 숫자로 입력하세요.');
      return;
    }

    final error = await _controller.calibrateWithKnownWeight(kg);
    _showMessage(error ?? '보정이 완료되었습니다.');
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('캘리브레이션 초기화'),
        content: const Text('저장된 영점과 보정 값을 모두 지울까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('초기화'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _controller.resetCalibration();
      _showMessage('캘리브레이션이 초기화되었습니다.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final c = _controller;
        final canAct = c.isConnected && c.hasEnoughSamples;

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'CALIBRATION',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 24),

              ValueListenableBuilder(
                valueListenable: KeepScreenOn.enabled,
                builder: (context, enabled, _) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('화면 항상 켜짐'),
                  subtitle: const Text(
                    '앱을 보고 있는 동안 화면이 꺼지지 않습니다.',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: enabled,
                  onChanged: KeepScreenOn.set,
                ),
              ),
              const SizedBox(height: 16),

              _buildLiveValues(c),
              const SizedBox(height: 24),

              if (!c.isConnected)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Text(
                    '장치를 먼저 연결하세요. (Measure 탭 하단의 CRUX DEVICE)',
                    style: TextStyle(color: AppTheme.danger),
                  ),
                ),

              _StepCard(
                step: 1,
                title: '영점 설정',
                description: '로드셀에 아무것도 걸지 않은 상태에서 값이 안정되면 누르세요.',
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: canAct ? _tare : null,
                    child: const Text('영점 설정 (0 kg)'),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              _StepCard(
                step: 2,
                title: '무게 보정',
                description: '무게를 정확히 아는 추(또는 물체)를 걸고, 그 무게를 입력한 뒤 누르세요.',
                child: Column(
                  children: [
                    TextField(
                      controller: _weightController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: '추 무게',
                        suffixText: 'kg',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: canAct ? _calibrate : null,
                        child: const Text('보정하기'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              _buildSavedValues(c),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _reset,
                child: const Text(
                  '캘리브레이션 초기화',
                  style: TextStyle(color: AppTheme.danger),
                ),
              ),
              TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const DeveloperOptionsScreen(),
                  ),
                ),
                icon: const Icon(Icons.developer_mode, size: 18),
                label: const Text('개발자 옵션'),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLiveValues(CruxBleController c) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: _valueTile('RAW (평균)', c.averageRaw.toStringAsFixed(0)),
          ),
          Expanded(
            child: _valueTile(
              '무게',
              c.isCalibrated ? '${c.currentKg.toStringAsFixed(2)} kg' : '--',
              highlight: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedValues(CruxBleController c) {
    final source = switch (c.calibrationSource) {
      'device' => 'ESP32에서 불러옴',
      'app' => '앱에서 보정함',
      'manual' => '개발자 옵션 직접 입력',
      _ => '없음',
    };
    final lockNote =
        c.calibrationSource == null || c.calibrationSource == 'device'
        ? ''
        : c.manualLock
        ? ' · 고정됨'
        : ' (재연결 시 ESP32 값으로 바뀜)';

    return Text(
      '출처: $source$lockNote\n'
      'offset: ${c.offset.toStringAsFixed(1)}'
      '  ·  scale: ${c.scale?.toStringAsFixed(2) ?? '미보정'} raw/kg'
      '  ·  deadband: ${c.deadband.toStringAsFixed(0)}',
      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
    );
  }

  Widget _valueTile(String label, String value, {bool highlight = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: highlight ? AppTheme.accent : AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  final int step;
  final String title;
  final String description;
  final Widget child;

  const _StepCard({
    required this.step,
    required this.title,
    required this.description,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STEP $step  ·  $title',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
