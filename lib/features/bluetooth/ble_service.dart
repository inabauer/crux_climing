import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../training/training_record.dart';
import '../../core/l10n.dart';
import 'ble_platform.dart' if (dart.library.js_interop) 'ble_platform_web.dart';

class CruxBleController extends ChangeNotifier {
  CruxBleController._();

  static final CruxBleController instance = CruxBleController._();

  // late: 처음 쓸 때 생성 (BLE 플러그인이 없는 테스트에서도 컨트롤러를 만들 수 있게)
  late final FlutterReactiveBle _ble = createBle();

  static const deviceNamePrefix = 'StrengthMeter';

  static final Uuid serviceUuid = Uuid.parse(
    '12345678-1234-1234-1234-1234567890ab',
  );

  static final Uuid characteristicUuid = Uuid.parse(
    '12345678-1234-1234-1234-1234567890ac',
  );

  /// ESP32 캘리브레이션 값 (READ, ASCII "offset,factor,deadband")
  static final Uuid calibrationCharacteristicUuid = Uuid.parse(
    '12345678-1234-1234-1234-1234567890ae',
  );

  StreamSubscription<DiscoveredDevice>? _scanSubscription;
  StreamSubscription<ConnectionStateUpdate>? _connectionSubscription;
  StreamSubscription<List<int>>? _notifySubscription;

  final Map<String, DiscoveredDevice> devices = {};

  bool isScanning = false;
  bool isConnecting = false;
  bool isConnected = false;
  bool isMeasuring = false;

  /// 언어를 바꾸면 바로 반영되도록 문장 대신 만드는 함수를 저장한다.
  String Function() _message = () => tr('연결되지 않음', 'Not connected');

  String get connectionMessage => _message();
  String? connectedDeviceId;
  String? connectedDeviceName;

  int currentRaw = 0;
  int? maxRaw;
  int? minRaw;

  /// 측정 중 raw 값 (그래프용, 최근 120개)
  List<double> samples = [];

  /// true면 측정 중이 아니어도 그래프를 계속 그린다 (인터벌의 대기/휴식)
  bool liveGraph = false;

  /// false면 하중으로 rep을 세지 않고, 운동 구간 하나를 1 rep으로 기록한다 (인터벌)
  bool _detectReps = true;
  DateTime? _segmentStartedAt;
  double _segmentPeakKg = 0;

  /// 측정 시작 시각과 하중이 걸린 구간(kg > 0)의 평균 계산용 누적값
  DateTime? measurementStartedAt;
  double _loadedKgSum = 0;
  int _loadedKgCount = 0;

  double? get averageLoadedKg =>
      _loadedKgCount == 0 ? null : _loadedKgSum / _loadedKgCount;

  // ───────── 반복(rep) 감지 ─────────
  // 하중이 repStartKg 이상이 되면 반복 시작, repEndKg 미만으로 내려가면 종료.
  // 두 값을 다르게 둬서(히스테리시스) 경계에서 값이 흔들려도 여러 번 세지 않는다.
  static const double repStartKg = 2.0;
  static const double repEndKg = 1.0;

  /// 이보다 짧은 반복은 충격/노이즈로 보고 버린다.
  static const Duration minRepDuration = Duration(milliseconds: 300);

  final List<TrainingRep> reps = [];
  DateTime? _repStartedAt;
  double _repPeakKg = 0;

  bool get isInRep => _repStartedAt != null;

  void _updateRep(double kg) {
    final now = DateTime.now();

    if (_repStartedAt == null) {
      if (kg >= repStartKg) {
        _repStartedAt = now;
        _repPeakKg = kg;
      }
      return;
    }

    if (kg > _repPeakKg) _repPeakKg = kg;
    if (kg < repEndKg) _finishRep(now);
  }

  void _finishRep(DateTime now) {
    final startedAt = _repStartedAt;
    if (startedAt == null) return;

    final duration = now.difference(startedAt);
    if (duration >= minRepDuration) {
      reps.add(TrainingRep(peakKg: _repPeakKg, duration: duration));
    }
    _repStartedAt = null;
    _repPeakKg = 0;
  }

  // ───────── 캘리브레이션 ─────────
  // kg = (raw - offset) / scale
  static const _offsetKey = 'calibration_offset';
  static const _scaleKey = 'calibration_scale';
  static const _deadbandKey = 'calibration_deadband';
  static const _sourceKey = 'calibration_source';
  static const _manualLockKey = 'calibration_manual_lock';
  static const int _averageWindow = 10;

  double offset = 0;

  /// 1kg당 raw 변화량. null이면 아직 보정 전.
  double? scale;

  /// |raw - offset| 가 이 값보다 작으면 0kg으로 표시 (ESP32와 동일한 규칙)
  double deadband = 0;

  /// 캘리브레이션 값의 출처:
  /// 'device'(ESP32에서 읽음) / 'app'(앱에서 보정) / 'manual'(개발자 옵션 직접 입력)
  String? calibrationSource;

  /// true면 연결 시 ESP32 값을 적용하지 않고 수동 입력 값을 유지한다.
  bool manualLock = false;

  /// 마지막으로 ESP32에서 읽은 값 (적용 여부와 무관, 개발자 옵션 표시용)
  ({double offset, double factor, double deadband})? lastDeviceCalibration;

  bool get isCalibrated => scale != null && scale != 0;

  /// 최근 raw 값 (영점/보정 시 평균용, 측정 여부와 무관하게 유지)
  final List<int> _recentRaw = [];

  bool get hasEnoughSamples => _recentRaw.length >= _averageWindow ~/ 2;

  double get averageRaw => _recentRaw.isEmpty
      ? currentRaw.toDouble()
      : _recentRaw.reduce((a, b) => a + b) / _recentRaw.length;

  double toKg(num raw) {
    if (!isCalibrated) return 0;
    final corrected = raw - offset;
    if (corrected.abs() < deadband) return 0;
    return corrected / scale!;
  }

  double get currentKg => toKg(currentRaw);

  /// scale이 음수(로드셀 방향이 반대)여도 최대 하중이 나오도록 처리
  double? get maxKg {
    if (!isCalibrated || maxRaw == null) return null;
    return scale! > 0 ? toKg(maxRaw!) : toKg(minRaw!);
  }

  List<double> get samplesKg => samples.map(toKg).toList();

  Future<void> loadCalibration() async {
    final prefs = await SharedPreferences.getInstance();
    offset = prefs.getDouble(_offsetKey) ?? 0;
    scale = prefs.getDouble(_scaleKey);
    deadband = prefs.getDouble(_deadbandKey) ?? 0;
    calibrationSource = prefs.getString(_sourceKey);
    manualLock = prefs.getBool(_manualLockKey) ?? false;
    notifyListeners();
  }

  Future<void> _saveCalibration() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_offsetKey, offset);
    if (scale == null) {
      await prefs.remove(_scaleKey);
    } else {
      await prefs.setDouble(_scaleKey, scale!);
    }
    await prefs.setDouble(_deadbandKey, deadband);
    if (calibrationSource == null) {
      await prefs.remove(_sourceKey);
    } else {
      await prefs.setString(_sourceKey, calibrationSource!);
    }
    await prefs.setBool(_manualLockKey, manualLock);
  }

  /// 연결 직후 ESP32에 저장된 캘리브레이션 값을 읽어 적용한다.
  /// 펌웨어에 해당 characteristic이 없으면 기존(앱에 저장된) 값을 그대로 쓴다.
  Future<void> _readDeviceCalibration(String deviceId) async {
    try {
      final bytes = await _ble.readCharacteristic(
        QualifiedCharacteristic(
          serviceId: serviceUuid,
          characteristicId: calibrationCharacteristicUuid,
          deviceId: deviceId,
        ),
      );

      final parts = String.fromCharCodes(bytes)
          .trim()
          .split(RegExp(r'[\s,;]+'))
          .map(double.tryParse)
          .toList();

      if (parts.length < 2 || parts[0] == null || parts[1] == null) {
        debugPrint('캘리브레이션 데이터 형식 오류: ${String.fromCharCodes(bytes)}');
        return;
      }
      if (parts[1] == 0) return;

      lastDeviceCalibration = (
        offset: parts[0]!,
        factor: parts[1]!,
        deadband: parts.length > 2 ? (parts[2] ?? 0) : 0,
      );

      if (manualLock) {
        notifyListeners();
        return;
      }

      offset = lastDeviceCalibration!.offset;
      scale = lastDeviceCalibration!.factor;
      deadband = lastDeviceCalibration!.deadband;
      calibrationSource = 'device';
      notifyListeners();
      await _saveCalibration();
    } catch (e) {
      debugPrint('기기 캘리브레이션 읽기 실패: $e');
    }
  }

  /// 영점 설정: 아무것도 걸지 않은 상태의 평균 raw를 0kg으로 지정
  Future<void> tare() async {
    offset = averageRaw;
    calibrationSource = 'app';
    notifyListeners();
    await _saveCalibration();
  }

  /// 무게를 아는 추를 건 상태에서 호출. 성공하면 null, 실패하면 오류 메시지 반환.
  Future<String?> calibrateWithKnownWeight(double knownKg) async {
    if (knownKg <= 0) {
      return tr('0보다 큰 무게를 입력하세요.', 'Enter a weight greater than 0.');
    }

    final diff = averageRaw - offset;
    if (diff.abs() < 1) {
      return tr(
        'raw 값 변화가 없습니다. 영점 설정 후 추를 걸었는지 확인하세요.',
        'The raw value did not change. Check that you set zero, then hung the weight.',
      );
    }

    scale = diff / knownKg;
    calibrationSource = 'app';
    notifyListeners();
    await _saveCalibration();
    return null;
  }

  /// 개발자 옵션: offset / factor / deadband 직접 지정
  Future<String?> setManualCalibration({
    required double offset,
    required double factor,
    required double deadband,
    required bool lock,
  }) async {
    if (factor == 0) {
      return tr(
        'Calibration factor는 0이 될 수 없습니다.',
        'Calibration factor cannot be 0.',
      );
    }
    if (deadband < 0) {
      return tr('Deadband는 0 이상이어야 합니다.', 'Deadband must be 0 or greater.');
    }

    this.offset = offset;
    scale = factor;
    this.deadband = deadband;
    manualLock = lock;
    calibrationSource = 'manual';
    notifyListeners();
    await _saveCalibration();
    return null;
  }

  Future<void> setManualLock(bool value) async {
    manualLock = value;
    notifyListeners();
    await _saveCalibration();
  }

  /// 마지막으로 읽은 ESP32 값으로 되돌리고 수동 고정을 해제한다.
  Future<bool> restoreDeviceCalibration() async {
    final d = lastDeviceCalibration;
    if (d == null) return false;
    offset = d.offset;
    scale = d.factor;
    deadband = d.deadband;
    manualLock = false;
    calibrationSource = 'device';
    notifyListeners();
    await _saveCalibration();
    return true;
  }

  Future<void> resetCalibration() async {
    offset = 0;
    scale = null;
    deadband = 0;
    manualLock = false;
    calibrationSource = null;
    notifyListeners();
    await _saveCalibration();
  }

  Future<bool> requestPermissions() async {
    // 웹은 브라우저의 기기 선택 창이 권한을 대신한다.
    if (kIsWeb) return true;

    // 아래 권한은 Android 전용이라 iOS에서 요청하면 항상 거부된다.
    // iOS는 블루투스를 처음 쓸 때 시스템이 직접 물어본다.
    if (defaultTargetPlatform == TargetPlatform.iOS) return true;

    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ].request();

    return statuses.values.every((status) => status.isGranted);
  }

  Future<void> startScan() async {
    final granted = await requestPermissions();

    if (!granted) {
      _message = () =>
          tr('Bluetooth 권한이 필요합니다.', 'Bluetooth permission is required.');
      notifyListeners();
      return;
    }

    await stopScan();

    // 블루투스가 준비되기 전에 검색하면 실패한다 (특히 iOS의 첫 실행).
    try {
      await _ble.statusStream
          .firstWhere((status) => status == BleStatus.ready)
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      _message = () => tr(
        '블루투스가 켜져 있는지, 앱에 블루투스 권한이 있는지 확인하세요.',
        'Check that Bluetooth is on and the app has Bluetooth permission.',
      );
      notifyListeners();
      return;
    }

    devices.clear();
    isScanning = true;
    _message = () => tr('BLE 장치 검색 중...', 'Scanning for BLE devices...');
    notifyListeners();

    _scanSubscription = _ble
        .scanForDevices(withServices: [], scanMode: ScanMode.lowLatency)
        .listen(
          (device) {
            // 우리 기기만 목록에 올린다. 처음 발견된 순서가 그대로 유지된다.
            if (!device.name.startsWith(deviceNamePrefix)) return;
            devices[device.id] = device;
            notifyListeners();
          },
          onError: (error) {
            isScanning = false;
            _message = () => tr('검색 오류: $error', 'Scan error: $error');
            notifyListeners();
          },
          // 웹은 선택 창이 닫히면 검색이 끝난다.
          onDone: () {
            isScanning = false;
            _message = () => devices.isEmpty
                ? tr('연결되지 않음', 'Not connected')
                : tr('장치를 눌러 연결하세요.', 'Tap a device to connect.');
            notifyListeners();
          },
        );
  }

  Future<void> stopScan() async {
    await _scanSubscription?.cancel();
    _scanSubscription = null;

    isScanning = false;
    notifyListeners();
  }

  Future<void> connect(DiscoveredDevice device) async {
    await stopScan();

    await _notifySubscription?.cancel();
    _notifySubscription = null;

    await _connectionSubscription?.cancel();
    _connectionSubscription = null;

    isConnecting = true;
    isConnected = false;
    connectedDeviceId = null;
    connectedDeviceName = null;
    _message = () =>
        tr('${device.name} 연결 중...', 'Connecting to ${device.name}...');
    notifyListeners();

    _connectionSubscription = _ble
        .connectToDevice(
          id: device.id,
          servicesWithCharacteristicsToDiscover: {
            serviceUuid: [characteristicUuid, calibrationCharacteristicUuid],
          },
          connectionTimeout: const Duration(seconds: 10),
        )
        .listen(
          (update) {
            switch (update.connectionState) {
              case DeviceConnectionState.connecting:
                isConnecting = true;
                _message = () => tr('연결 중...', 'Connecting...');
                break;

              case DeviceConnectionState.connected:
                isConnecting = false;
                isConnected = true;
                connectedDeviceId = device.id;
                connectedDeviceName = device.name;
                _message = () =>
                    tr('${device.name} 연결 완료', 'Connected to ${device.name}');

                _readDeviceCalibration(device.id)
                    .whenComplete(() => _startNotify(device.id));
                break;

              case DeviceConnectionState.disconnecting:
                _message = () => tr('연결 해제 중...', 'Disconnecting...');
                break;

              case DeviceConnectionState.disconnected:
                isConnecting = false;
                isConnected = false;
                connectedDeviceId = null;
                connectedDeviceName = null;
                isMeasuring = false;
                _message = () => tr('연결이 끊어졌습니다.', 'Connection lost.');

                _notifySubscription?.cancel();
                _notifySubscription = null;
                _connectionSubscription?.cancel();
                _connectionSubscription = null;
                break;
            }

            notifyListeners();
          },
          onError: (error) {
            isConnecting = false;
            isConnected = false;
            connectedDeviceId = null;
            connectedDeviceName = null;
            isMeasuring = false;
            _message = () => tr('연결 실패: $error', 'Connection failed: $error');
            notifyListeners();
          },
        );
  }

  Future<void> _startNotify(String deviceId) async {
    await _notifySubscription?.cancel();

    final characteristic = QualifiedCharacteristic(
      serviceId: serviceUuid,
      characteristicId: characteristicUuid,
      deviceId: deviceId,
    );

    _notifySubscription = _ble
        .subscribeToCharacteristic(characteristic)
        .listen(
          onRawReceived,
          onError: (error) {
            _message = () => tr('데이터 수신 오류: $error', 'Data error: $error');
            notifyListeners();
          },
        );
  }

  void _recordSample(int raw) {
    if (maxRaw == null || raw > maxRaw!) maxRaw = raw;
    if (minRaw == null || raw < minRaw!) minRaw = raw;

    final kg = toKg(raw);
    if (kg > 0) {
      _loadedKgSum += kg;
      _loadedKgCount++;
    }
    if (kg > _segmentPeakKg) _segmentPeakKg = kg;
    if (isCalibrated && _detectReps) _updateRep(kg);
  }

  @visibleForTesting
  void onRawReceived(List<int> bytes) {
    // ESP32는 정수 raw 값을 ASCII 문자열로 전송 (예: "12345", "-321\n").
    // 한 패킷에 여러 값이 묶여 올 수 있으므로 공백/줄바꿈 기준으로 분리한다.
    final tokens = String.fromCharCodes(bytes)
        .split(RegExp(r'[\s,;]+'))
        .where((t) => t.isNotEmpty);

    var updated = false;

    for (final token in tokens) {
      final raw = int.tryParse(token);
      if (raw == null) continue;

      currentRaw = raw;
      updated = true;

      _recentRaw.add(raw);
      if (_recentRaw.length > _averageWindow) _recentRaw.removeAt(0);

      if (isMeasuring) _recordSample(raw);
      if (isMeasuring || liveGraph) samples.add(raw.toDouble());
    }

    if (!updated) return;

    if (isMeasuring || liveGraph) {
      // 그래프 메모리 사용량 제한. 새 리스트로 교체해 그래프가 다시 그려지게 한다.
      samples = samples.length > 120
          ? samples.sublist(samples.length - 120)
          : List<double>.of(samples);
    }

    notifyListeners();
  }

  void _clearMeasurement() {
    maxRaw = null;
    minRaw = null;
    _loadedKgSum = 0;
    _loadedKgCount = 0;
    reps.clear();
    _repStartedAt = null;
    _repPeakKg = 0;
  }

  void startMeasurement({bool detectReps = true}) {
    if (!isConnected) return;

    _clearMeasurement();
    if (!liveGraph) samples = [];
    _detectReps = detectReps;
    measurementStartedAt = DateTime.now();
    resumeMeasurement(includeCurrent: false);
  }

  /// includeCurrent: 방금 받은 값(시작 기준을 넘긴 값)도 기록에 포함
  void resumeMeasurement({bool includeCurrent = true}) {
    _segmentStartedAt = DateTime.now();
    _segmentPeakKg = 0;
    isMeasuring = true;
    if (includeCurrent) _recordSample(currentRaw);

    notifyListeners();
  }

  /// 운동 구간 하나를 1 rep으로 남기고 측정을 잠시 멈춘다.
  void pauseMeasurement() {
    _addSegmentRep();
    isMeasuring = false;
    notifyListeners();
  }

  void _addSegmentRep() {
    final startedAt = _segmentStartedAt;
    if (startedAt == null) return;
    reps.add(
      TrainingRep(
        peakKg: _segmentPeakKg,
        duration: DateTime.now().difference(startedAt),
      ),
    );
    _segmentStartedAt = null;
  }

  /// 인터벌 시작: 이전 측정 표시를 지우고 그래프를 계속 그린다.
  void startLiveGraph() {
    _clearMeasurement();
    samples = [];
    liveGraph = true;
    notifyListeners();
  }

  void stopMeasurement() {
    // 하중을 건 채로 멈췄다면 진행 중인 반복도 기록
    if (_detectReps) {
      _finishRep(DateTime.now());
    } else if (isMeasuring) {
      _addSegmentRep();
    }
    isMeasuring = false;
    notifyListeners();
  }

  Future<void> disconnect() async {
    await _notifySubscription?.cancel();
    _notifySubscription = null;

    await _connectionSubscription?.cancel();
    _connectionSubscription = null;

    isConnected = false;
    isConnecting = false;
    connectedDeviceId = null;
    connectedDeviceName = null;
    isMeasuring = false;
    _message = () => tr('연결되지 않음', 'Not connected');

    notifyListeners();
  }
}
