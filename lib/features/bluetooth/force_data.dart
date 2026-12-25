class ForceData {
  final int currentRaw;
  final DateTime timestamp;

  const ForceData({required this.currentRaw, required this.timestamp});

  factory ForceData.fromBle(List<int> bytes) {
    final message = String.fromCharCodes(bytes).trim();

    final raw = int.parse(message);

    return ForceData(currentRaw: raw, timestamp: DateTime.now());
  }
}
