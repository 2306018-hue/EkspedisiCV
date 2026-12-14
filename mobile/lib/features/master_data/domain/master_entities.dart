class MasterValidationException implements Exception {
  const MasterValidationException(this.message);
  final String message;
}

class WarehouseEntity {
  const WarehouseEntity({
    this.id,
    required this.code,
    required this.name,
    this.address,
    this.phone,
    this.payableBalance = 0,
    this.isActive = true,
  });

  final int? id;
  final String code;
  final String name;
  final String? address;
  final String? phone;
  final int payableBalance;
  final bool isActive;

  factory WarehouseEntity.fromMap(Map<String, Object?> map) {
    return WarehouseEntity(
      id: map['id'] as int?,
      code: map['code'] as String,
      name: map['name'] as String,
      address: map['address'] as String?,
      phone: map['phone'] as String?,
      payableBalance: (map['payable_balance'] as int?) ?? 0,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
    );
  }
}

class ProductEntity {
  const ProductEntity({
    this.id,
    required this.warehouseId,
    this.warehouseName,
    required this.code,
    required this.name,
    this.description,
    required this.pakPerBal,
    this.pakPerDus,
    this.defaultModalPak,
    required this.defaultSellPricePak,
    this.imageLocalPath,
    this.imageUrl,
    this.isActive = true,
  });

  final int? id;
  final int warehouseId;
  final String? warehouseName;
  final String code;
  final String name;
  final String? description;
  final int pakPerBal;
  final int? pakPerDus;

  /// Strictly null when viewed by Kru (TC-01 RBAC isolation).
  final int? defaultModalPak;
  final int defaultSellPricePak;
  final String? imageLocalPath;
  final String? imageUrl;
  final bool isActive;

  int get defaultSellPriceBal => defaultSellPricePak * pakPerBal;

  ProductEntity copyWith({
    int? id,
    int? warehouseId,
    String? warehouseName,
    String? code,
    String? name,
    String? description,
    int? pakPerBal,
    int? pakPerDus,
    int? defaultModalPak,
    int? defaultSellPricePak,
    String? imageLocalPath,
    String? imageUrl,
    bool? isActive,
  }) {
    return ProductEntity(
      id: id ?? this.id,
      warehouseId: warehouseId ?? this.warehouseId,
      warehouseName: warehouseName ?? this.warehouseName,
      code: code ?? this.code,
      name: name ?? this.name,
      description: description ?? this.description,
      pakPerBal: pakPerBal ?? this.pakPerBal,
      pakPerDus: pakPerDus ?? this.pakPerDus,
      defaultModalPak: defaultModalPak ?? this.defaultModalPak,
      defaultSellPricePak: defaultSellPricePak ?? this.defaultSellPricePak,
      imageLocalPath: imageLocalPath ?? this.imageLocalPath,
      imageUrl: imageUrl ?? this.imageUrl,
      isActive: isActive ?? this.isActive,
    );
  }

  factory ProductEntity.fromMap(
    Map<String, Object?> map, {
    required bool includeModal,
  }) {
    return ProductEntity(
      id: map['id'] as int?,
      warehouseId: (map['warehouse_id'] as int?) ?? 0,
      warehouseName: map['warehouse_name'] as String?,
      code: map['code'] as String,
      name: map['name'] as String,
      description: map['description'] as String?,
      pakPerBal: map['pak_per_bal'] as int,
      pakPerDus: map['pak_per_dus'] as int?,
      defaultModalPak: includeModal ? map['default_modal_pak'] as int? : null,
      defaultSellPricePak: map['default_sell_price_pak'] as int,
      imageLocalPath: map['image_local_path'] as String?,
      imageUrl: map['image_url'] as String?,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
    );
  }
}

class BsCategoryEntity {
  const BsCategoryEntity({
    this.id,
    required this.code,
    required this.name,
    this.defaultWarehouseId,
    this.defaultWarehouseName,
    required this.deductionValue,
    this.isActive = true,
  });

  final int? id;
  final String code;
  final String name;
  final int? defaultWarehouseId;
  final String? defaultWarehouseName;
  final int deductionValue;
  final bool isActive;

  factory BsCategoryEntity.fromMap(Map<String, Object?> map) {
    return BsCategoryEntity(
      id: map['id'] as int?,
      code: map['code'] as String,
      name: map['name'] as String,
      defaultWarehouseId: map['default_warehouse_id'] as int?,
      defaultWarehouseName: map['default_warehouse_name'] as String?,
      deductionValue: (map['deduction_value'] as int?) ?? 0,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
    );
  }
}

class VehicleEntity {
  const VehicleEntity({
    this.id,
    required this.code,
    required this.name,
    required this.plateNumber,
    this.vehicleType = 'Box',
    this.isActive = true,
  });

  final int? id;
  final String code;
  final String name;
  final String plateNumber;
  final String vehicleType;
  final bool isActive;

  factory VehicleEntity.fromMap(Map<String, Object?> map) {
    return VehicleEntity(
      id: map['id'] as int?,
      code: map['code'] as String,
      name: map['name'] as String,
      plateNumber: (map['plate_number'] as String?) ?? '',
      vehicleType: (map['vehicle_type'] as String?) ?? 'Box',
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
    );
  }
}
