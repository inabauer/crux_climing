import 'package:flutter/material.dart';

import '../../core/settings/keep_screen_on.dart';
import '../../core/theme/app_theme.dart';
import '../bluetooth/ble_service.dart';
import 'developer_options_screen.dart';
import '../../core/l10n.dart';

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
    _showMessage(tr('영점이 설정되었습니다.', 'Zero has been set.'));
  }

  Future<void> _calibrate() async {
    FocusScope.of(context).unfocus();

    final kg = double.tryParse(_weightController.text.replaceAll(',', '.'));
    if (kg == null) {
      _showMessage(
        tr('추의 무게(kg)를 숫자로 입력하세요.', 'Enter the weight (kg) as a number.'),
      );
      return;
    }

    final error = await _controller.calibrateWithKnownWeight(kg);
    _showMessage(error ?? tr('보정이 완료되었습니다.', 'Calibration complete.'));
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('캘리브레이션 초기화', 'Reset calibration')),
        content: Text(
          tr(
            '저장된 영점과 보정 값을 모두 지울까요?',
            'Delete the saved zero and calibration values?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('취소', 'Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('초기화', 'Reset')),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _controller.resetCalibration();
      _showMessage(tr('캘리브레이션이 초기화되었습니다.', 'Calibration has been reset.'));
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

              Row(
                children: [
                  const Expanded(child: Text('언어 / Language')),
                  SegmentedButton<AppLanguage>(
                    segments: [
                      for (final l in AppLanguage.values)
                        ButtonSegment(value: l, label: Text(l.label)),
                    ],
                    selected: {L10n.language.value},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => L10n.set(s.first),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              ValueListenableBuilder(
                valueListenable: KeepScreenOn.enabled,
                builder: (context, enabled, _) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('화면 항상 켜짐', 'Keep screen on')),
                  subtitle: Text(
                    tr(
                      '앱을 보고 있는 동안 화면이 꺼지지 않습니다.',
                      'The screen stays on while the app is visible.',
                    ),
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
                Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Text(
                    tr(
                      '장치를 먼저 연결하세요. (Measure 탭 하단의 CRUX DEVICE)',
                      'Connect a device first. (CRUX DEVICE at the bottom of the Measure tab)',
                    ),
                    style: TextStyle(color: AppTheme.danger),
                  ),
                ),

              _StepCard(
                step: 1,
                title: tr('영점 설정', 'Set zero'),
                description: tr(
                  '로드셀에 아무것도 걸지 않은 상태에서 값이 안정되면 누르세요.',
                  'With nothing on the load cell, press once the value is stable.',
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: canAct ? _tare : null,
                    child: Text(tr('영점 설정 (0 kg)', 'Set zero (0 kg)')),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              _StepCard(
                step: 2,
                title: tr('무게 보정', 'Weight calibration'),
                description: tr(
                  '무게를 정확히 아는 추(또는 물체)를 걸고, 그 무게를 입력한 뒤 누르세요.',
                  'Hang an object of known weight, enter the weight, then press.',
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: _weightController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: tr('추 무게', 'Weight'),
                        suffixText: 'kg',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: canAct ? _calibrate : null,
                        child: Text(tr('보정하기', 'Calibrate')),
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
                child: Text(
                  tr('캘리브레이션 초기화', 'Reset calibration'),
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
                label: Text(tr('개발자 옵션', 'Developer options')),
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
            child: _valueTile(
              tr('RAW (평균)', 'RAW (avg)'),
              c.averageRaw.toStringAsFixed(0),
            ),
          ),
          Expanded(
            child: _valueTile(
              tr('무게', 'Weight'),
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
      'device' => tr('ESP32에서 불러옴', 'Loaded from ESP32'),
      'app' => tr('앱에서 보정함', 'Calibrated in app'),
      'manual' => tr('개발자 옵션 직접 입력', 'Entered in developer options'),
      _ => tr('없음', 'None'),
    };
    final lockNote =
        c.calibrationSource == null || c.calibrationSource == 'device'
        ? ''
        : c.manualLock
        ? tr(' · 고정됨', ' · locked')
        : tr(
            ' (재연결 시 ESP32 값으로 바뀜)',
            ' (replaced by ESP32 value on reconnect)',
          );

    return Text(
      '${tr('출처', 'Source')}: $source$lockNote\n'
      'offset: ${c.offset.toStringAsFixed(1)}'
      '  ·  scale: ${c.scale?.toStringAsFixed(2) ?? tr('미보정', 'not calibrated')} raw/kg'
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
