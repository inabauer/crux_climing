import 'dart:async';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_web_bluetooth/flutter_web_bluetooth.dart';
import 'package:flutter_web_bluetooth/js_web_bluetooth.dart';

import 'ble_service.dart';

FlutterReactiveBle createBle() => _WebBle();

/// flutter_reactive_ble은 웹을 지원하지 않아서, CruxBleController가 쓰는
/// 기능만 Web Bluetooth로 구현한다.
class _WebBle implements FlutterReactiveBle {
  final Map<String, BluetoothDevice> _devices = {};

  @override
  Stream<BleStatus> get statusStream => Stream.value(BleStatus.ready);

  /// 브라우저는 목록을 직접 검색할 수 없다. 브라우저의 선택 창에서 고른
  /// 기기 하나를 돌려준다.
  @override
  Stream<DiscoveredDevice> scanForDevices({
    required List<Uuid> withServices,
    ScanMode scanMode = ScanMode.balanced,
    bool requireLocationServicesEnabled = true,
  }) async* {
    final BluetoothDevice device;
    try {
      device = await FlutterWebBluetooth.instance.requestDevice(
        RequestOptionsBuilder(
          [
            RequestFilterBuilder(
              namePrefix: CruxBleController.deviceNamePrefix,
            ),
          ],
          optionalServices: [CruxBleController.serviceUuid.toString()],
        ),
      );
    } on UserCancelledDialogError {
      return;
    } on DeviceNotFoundError {
      return;
    }

    _devices[device.id] = device;
    yield DiscoveredDevice(
      id: device.id,
      name: device.name ?? '',
      serviceData: const {},
      manufacturerData: Uint8List(0),
      rssi: 0, // 웹에서는 알 수 없다.
      serviceUuids: const [],
    );
  }

  @override
  Stream<ConnectionStateUpdate> connectToDevice({
    required String id,
    Map<Uuid, List<Uuid>>? servicesWithCharacteristicsToDiscover,
    Duration? connectionTimeout,
  }) {
    final device = _devices[id]!;
    StreamSubscription<bool>? subscription;
    late final StreamController<ConnectionStateUpdate> controller;

    void emit(DeviceConnectionState state) => controller.add(
      ConnectionStateUpdate(
        deviceId: id,
        connectionState: state,
        failure: null,
      ),
    );

    controller = StreamController(
      onListen: () async {
        emit(DeviceConnectionState.connecting);
        try {
          await device.connect(timeout: connectionTimeout);
        } catch (e) {
          if (!controller.isClosed) controller.addError(e);
          return;
        }
        if (!controller.hasListener) return device.disconnect();
        subscription = device.connected.listen(
          (connected) => emit(
            connected
                ? DeviceConnectionState.connected
                : DeviceConnectionState.disconnected,
          ),
        );
      },
      onCancel: () {
        subscription?.cancel();
        device.disconnect();
      },
    );
    return controller.stream;
  }

  Future<BluetoothCharacteristic> _find(QualifiedCharacteristic target) async {
    final services = await _devices[target.deviceId]!.discoverServices();
    return services
        .firstWhere((s) => s.uuid.toLowerCase() == target.serviceId.toString())
        .getCharacteristic(target.characteristicId.toString());
  }

  @override
  Future<List<int>> readCharacteristic(
    QualifiedCharacteristic characteristic,
  ) async => _bytes(await (await _find(characteristic)).readValue());

  @override
  Stream<List<int>> subscribeToCharacteristic(
    QualifiedCharacteristic characteristic,
  ) async* {
    final target = await _find(characteristic);
    await target.startNotifications();
    yield* target.value.map(_bytes);
  }

  static List<int> _bytes(ByteData data) =>
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
