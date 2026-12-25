import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../bluetooth/ble_service.dart';
import '../../core/l10n.dart';

/// 개발자 옵션: zero offset / calibration factor / deadband 직접 지정
class DeveloperOptionsScreen extends StatefulWidget {
  const DeveloperOptionsScreen({super.key});

  @override
  State<DeveloperOptionsScreen> createState() => _DeveloperOptionsScreenState();
}

class _DeveloperOptionsScreenState extends State<DeveloperOptionsScreen> {
  final _c = CruxBleController.instance;

  late final _offsetCtrl = TextEditingController(text: _fmt(_c.offset));
  late final _factorCtrl = TextEditingController(
    text: _c.scale == null ? '' : _fmt(_c.scale!),
  );
  late final _deadbandCtrl = TextEditingController(text: _fmt(_c.deadband));
  late bool _lock = _c.manualLock;

  @override
  void initState() {
    super.initState();
    // 입력할 때마다 미리보기 갱신
    for (final ctrl in [_offsetCtrl, _factorCtrl, _deadbandCtrl]) {
      ctrl.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _offsetCtrl.dispose();
    _factorCtrl.dispose();
    _deadbandCtrl.dispose();
    super.dispose();
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  static double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  void _show(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 입력 값 기준 kg 미리보기 (적용 전)
  String _previewKg() {
    final offset = _parse(_offsetCtrl);
    final factor = _parse(_factorCtrl);
    final deadband = _parse(_deadbandCtrl) ?? 0;
    if (offset == null || factor == null || factor == 0) return '--';

    final corrected = _c.averageRaw - offset;
    final kg = corrected.abs() < deadband ? 0.0 : corrected / factor;
    return '${kg.toStringAsFixed(2)} kg';
  }

  Future<void> _apply() async {
    FocusScope.of(context).unfocus();

    final offset = _parse(_offsetCtrl);
    final factor = _parse(_factorCtrl);
    final deadband = _parse(_deadbandCtrl);

    if (offset == null || factor == null || deadband == null) {
      _show(tr('세 값을 모두 숫자로 입력하세요.', 'Enter all three values as numbers.'));
      return;
    }

    final error = await _c.setManualCalibration(
      offset: offset,
      factor: factor,
      deadband: deadband,
      lock: _lock,
    );
    _show(error ?? tr('적용되었습니다.', 'Applied.'));
  }

  void _fillFromCurrentRaw() {
    _offsetCtrl.text = _c.averageRaw.toStringAsFixed(0);
  }

  void _fillFromDevice() {
    final d = _c.lastDeviceCalibration;
    if (d == null) return;
    _offsetCtrl.text = _fmt(d.offset);
    _factorCtrl.text = _fmt(d.factor);
    _deadbandCtrl.text = _fmt(d.deadband);
  }

  Future<void> _restoreDevice() async {
    final ok = await _c.restoreDeviceCalibration();
    if (!ok) {
      _show(
        tr(
          'ESP32 값을 아직 읽지 못했습니다. 기기를 연결하세요.',
          'ESP32 values not read yet. Connect the device.',
        ),
      );
      return;
    }
    setState(() => _lock = false);
    _fillFromDevice();
    _show(tr('ESP32 값으로 되돌렸습니다.', 'Restored ESP32 values.'));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('개발자 옵션', 'Developer options'))),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final device = _c.lastDeviceCalibration;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _section(
                tr('현재 상태', 'Current status'),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _row(
                      tr('RAW (평균)', 'RAW (avg)'),
                      _c.averageRaw.toStringAsFixed(0),
                    ),
                    _row(
                      tr('적용 중인 값', 'Applied value'),
                      _c.isCalibrated
                          ? '${_c.currentKg.toStringAsFixed(2)} kg'
                          : tr('미보정', 'Not calibrated'),
                    ),
                    _row(
                      tr('입력 값 미리보기', 'Input preview'),
                      _previewKg(),
                      highlight: true,
                    ),
                    const Divider(height: 24),
                    _row(
                      tr('출처', 'Source'),
                      _c.calibrationSource ?? tr('없음', 'None'),
                    ),
                    _row('offset', _fmt(_c.offset)),
                    _row('factor', _c.scale == null ? '--' : _fmt(_c.scale!)),
                    _row('deadband', _fmt(_c.deadband)),
                    const Divider(height: 24),
                    _row(
                      tr('ESP32 값', 'ESP32 values'),
                      device == null
                          ? tr('읽지 않음', 'Not read')
                          : '${_fmt(device.offset)} / ${_fmt(device.factor)} / ${_fmt(device.deadband)}',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _section(
                tr('직접 지정', 'Manual values'),
                Column(
                  children: [
                    _numberField(
                      _offsetCtrl,
                      'Zero offset',
                      'raw',
                      suffixButton: TextButton(
                        onPressed: _c.hasEnoughSamples
                            ? _fillFromCurrentRaw
                            : null,
                        child: Text(tr('현재 RAW', 'Current RAW')),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _numberField(_factorCtrl, 'Calibration factor', 'raw/kg'),
                    const SizedBox(height: 12),
                    _numberField(_deadbandCtrl, 'Zero deadband', 'raw'),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(tr('수동 값 고정', 'Lock manual values')),
                      subtitle: Text(
                        tr(
                          '켜면 다시 연결해도 ESP32 값으로 덮어쓰지 않습니다.',
                          'When on, reconnecting will not overwrite with ESP32 values.',
                        ),
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _lock,
                      onChanged: (v) => setState(() => _lock = v),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _apply,
                        child: Text(tr('적용', 'Apply')),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: device == null ? null : _fillFromDevice,
                      child: Text(tr('ESP32 값 불러오기', 'Load ESP32 values')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: device == null ? null : _restoreDevice,
                      child: Text(tr('ESP32 값으로 복원', 'Restore ESP32 values')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'kg = (raw − offset) / factor\n'
                '${tr('|raw − offset| < deadband 이면 0 kg', '0 kg if |raw − offset| < deadband')}\n'
                '${tr('여기서 바꾼 값은 앱에만 저장되며 ESP32에는 전송되지 않습니다.', 'Changes here are saved in the app only, not sent to the ESP32.')}',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
    String suffix, {
    Widget? suffixButton,
  }) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(
              signed: true,
              decimal: true,
            ),
            decoration: InputDecoration(
              labelText: label,
              suffixText: suffix,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        ?suffixButton,
      ],
    );
  }

  Widget _section(String title, Widget child) {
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
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: highlight ? AppTheme.accent : AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
