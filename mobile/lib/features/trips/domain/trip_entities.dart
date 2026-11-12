class TripValidationException implements Exception {
  const TripValidationException(this.message);
  final String message;
}

class TripVehicleEntity {
  const TripVehicleEntity({
    required this.vehicleId,
    required this.vehicleCode,
    required this.vehicleName,
    required this.plateNumber,
    this.vehicleType = 'Box',
    required this.deductionPriority,
  });

  final int vehicleId;
  final String vehicleCode;
  final String vehicleName;
  final String plateNumber;
  final String vehicleType;
  final int deductionPriority;

  factory TripVehicleEntity.fromMap(Map<String, Object?> map) {
    return TripVehicleEntity(
      vehicleId: map['vehicle_id'] as int,
      vehicleCode: map['vehicle_code'] as String,
      vehicleName: map['vehicle_name'] as String,
      plateNumber: (map['plate_number'] as String?) ?? '',
      vehicleType: (map['vehicle_type'] as String?) ?? 'Box',
      deductionPriority: map['deduction_priority'] as int,
    );
  }
}

class TripEntity {
  const TripEntity({
    required this.id,
    required this.tripCode,
    required this.status,
    required this.openingCash,
    this.primaryDeviceId,
    this.startedAt,
    this.closedAt,
    required this.vehicles,
    required this.carryOverPakTotal,
    required this.purchaseCount,
    required this.purchaseCostTotal,
    required this.normalStockPakTotal,
  });

  final int id;
  final String tripCode;
  final String status; // 'prep' | 'active' | 'closed'
  final int openingCash;
  final String? primaryDeviceId;
  final String? startedAt;
  final String? closedAt;
  final List<TripVehicleEntity> vehicles;
  final int carryOverPakTotal;
  final int purchaseCount;
  final int? purchaseCostTotal; // null for Kru
  final int normalStockPakTotal;

  bool get isPrep => status == 'prep';
  bool get isActive => status == 'active';
  int get vehicleCount => vehicles.length;
}
