class VehicleSettings {
  final int levelIndex;
  final bool bleFeelOnOff;
  final int nearUnlockIndex;
  final bool feelVolume;

  final bool acidBattery;
  final int voltageId;

  final bool autoLock;
  final int feelRangeIndex;

  const VehicleSettings({
    required this.levelIndex,
    required this.bleFeelOnOff,
    required this.nearUnlockIndex,
    required this.feelVolume,
    required this.acidBattery,
    required this.voltageId,
    required this.autoLock,
    required this.feelRangeIndex,
  });

  String get voltageName {
    switch (voltageId) {
      case 14:
        return '48V';
      case 26:
        return '60V';
      case 46:
        return '72V';
      default:
        return '--';
    }
  }

  int get voltageIndex {
    switch (voltageId) {
      case 14:
        return 0;
      case 26:
        return 1;
      case 46:
        return 2;
      default:
        return 0;
    }
  }
}