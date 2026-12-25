import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'ble_service.dart';
import '../../core/l10n.dart';

class BleScanScreen extends StatefulWidget {
  const BleScanScreen({super.key});

  @override
  State<BleScanScreen> createState() => _BleScanScreenState();
}

class _BleScanScreenState extends State<BleScanScreen> {
  final controller = CruxBleController.instance;
  late bool _wasConnected = controller.isConnected;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  /// 연결 안 됨 → 연결됨으로 바뀌는 순간 Measure 화면으로 돌아간다.
  void _onControllerChanged() {
    final connected = controller.isConnected;
    final justConnected = connected && !_wasConnected;
    _wasConnected = connected;

    if (!justConnected || !mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(controller.connectionMessage)));
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        // 신호 세기로 정렬하면 누르려는 순간 순서가 바뀌므로 발견 순서를 쓴다.
        final devices = controller.devices.values.toList();

        return Scaffold(
          appBar: AppBar(title: Text(tr('CRUX BLE 연결', 'CRUX BLE Connect'))),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  controller.connectionMessage,
                  style: TextStyle(
                    color: controller.isConnected
                        ? Colors.green
                        : Colors.orange,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 16),

                if (controller.isConnected)
                  OutlinedButton.icon(
                    onPressed: controller.disconnect,
                    icon: const Icon(Icons.bluetooth_disabled),
                    label: Text(tr('연결 해제', 'Disconnect')),
                  ),

                FilledButton.icon(
                  onPressed: controller.isScanning
                      ? controller.stopScan
                      : controller.startScan,
                  icon: Icon(
                    controller.isScanning
                        ? Icons.stop
                        : Icons.bluetooth_searching,
                  ),
                  label: Text(
                    controller.isScanning
                        ? tr('검색 중지', 'Stop Scan')
                        : tr('장치 검색', 'Scan'),
                  ),
                ),

                const SizedBox(height: 16),

                Text(
                  tr(
                    '검색된 장치 (${devices.length})',
                    'Devices found (${devices.length})',
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),

                const SizedBox(height: 8),

                Expanded(
                  child: devices.isEmpty
                      ? Center(
                          child: Text(
                            tr(
                              'StrengthMeter 장치가 없습니다.',
                              'No StrengthMeter devices.',
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: devices.length,
                          itemBuilder: (context, index) {
                            final device = devices[index];
                            final isConnected =
                                controller.connectedDeviceId == device.id;

                            return Card(
                              child: ListTile(
                                leading: Icon(
                                  Icons.bluetooth,
                                  color: isConnected ? Colors.green : null,
                                ),
                                title: Text(device.name),
                                subtitle: Text(
                                  kIsWeb
                                      ? device.id
                                      : '${device.id}\nRSSI: ${device.rssi} dBm',
                                ),
                                isThreeLine: !kIsWeb,
                                trailing: isConnected
                                    ? const Icon(
                                        Icons.check_circle,
                                        color: Colors.green,
                                      )
                                    : const Icon(Icons.arrow_forward_ios),
                                onTap: controller.isConnecting
                                    ? null
                                    : () => controller.connect(device),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
