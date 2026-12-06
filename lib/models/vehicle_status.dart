
class VehicleStatus {
  final int mileage;
  final double voltage;

  final bool isUnlock;
  final bool isSetLock;
  final bool isPowerOn;
  final bool isFindCar;

  const VehicleStatus({
    this.mileage = 0,
    this.voltage = 0,
    this.isUnlock = false,
    this.isSetLock = false,
    this.isPowerOn = false,
    this.isFindCar = false,
  });

  static const VehicleStatus initial = VehicleStatus();

  VehicleStatus copyWith({
    int? mileage,
    double? voltage,
    bool? isUnlock,
    bool? isSetLock,
    bool? isPowerOn,
    bool? isFindCar,
  }) {
    return VehicleStatus(
      mileage: mileage ?? this.mileage,
      voltage: voltage ?? this.voltage,
      isUnlock: isUnlock ?? this.isUnlock,
      isSetLock: isSetLock ?? this.isSetLock,
      isPowerOn: isPowerOn ?? this.isPowerOn,
      isFindCar: isFindCar ?? this.isFindCar,
    );
  }

  String get voltageText => voltage.toStringAsFixed(2);
}
