class StockValidationException implements Exception {
  const StockValidationException(this.message);
  final String message;
}

String formatPakWithBal(int qtyPak, int pakPerBal) {
  if (pakPerBal <= 1 || qtyPak < pakPerBal) {
    return '$qtyPak Pak';
  }
  final bal = qtyPak ~/ pakPerBal;
  final rem = qtyPak % pakPerBal;
  if (rem == 0) {
    return '$bal Bal ($qtyPak Pak)';
  }
  return '$bal Bal $rem Pak ($qtyPak Pak)';
}

class VehicleStockBalance {
  const VehicleStockBalance({
    required this.vehicleId,
    required this.vehicleCode,
    required this.vehicleName,
    required this.deductionPriority,
    required this.qtyPak,
    this.movingAvgCostPak,
  });

  final int vehicleId;
  final String vehicleCode;
  final String vehicleName;
  final int deductionPriority;
  final int qtyPak;

  /// Strictly null when viewed by Kru (TC-01 RBAC).
  final int? movingAvgCostPak;
}

class ProductFleetStock {
  const ProductFleetStock({
    required this.productId,
    required this.productCode,
    required this.productName,
    this.warehouseName,
    this.description,
    required this.pakPerBal,
    this.pakPerDus,
    required this.defaultSellPricePak,
    this.imageLocalPath,
    this.imageUrl,
    required this.vehicleStocks,
  });

  final int productId;
  final String productCode;
  final String productName;
  final String? warehouseName;
  final String? description;
  final int pakPerBal;
  final int? pakPerDus;
  final int defaultSellPricePak;
  final String? imageLocalPath;
  final String? imageUrl;
  final List<VehicleStockBalance> vehicleStocks;

  int get totalQtyPak => vehicleStocks.fold(0, (s, v) => s + v.qtyPak);
  int get sellPriceBal => defaultSellPricePak * pakPerBal;

  int qtyForVehicle(int vehicleId) {
    for (final v in vehicleStocks) {
      if (v.vehicleId == vehicleId) return v.qtyPak;
    }
    return 0;
  }
}

class StockTransferRecord {
  const StockTransferRecord({
    required this.id,
    required this.fromVehicleName,
    required this.toVehicleName,
    required this.productName,
    required this.productCode,
    required this.pakPerBal,
    required this.qtyPak,
    this.unitCostPak,
    this.notes,
    required this.createdAt,
  });

  final int id;
  final String fromVehicleName;
  final String toVehicleName;
  final String productName;
  final String productCode;
  final int pakPerBal;
  final int qtyPak;

  /// Strictly null when viewed by Kru.
  final int? unitCostPak;
  final String? notes;
  final String createdAt;
}
