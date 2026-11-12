class PurchaseValidationException implements Exception {
  const PurchaseValidationException(this.message);
  final String message;
}

class WarehouseObligationSummary {
  const WarehouseObligationSummary({
    required this.warehouseId,
    required this.warehouseName,
    required this.unpaidPurchaseCount,
    required this.totalObligation,
  });

  final int warehouseId;
  final String warehouseName;
  final int unpaidPurchaseCount;
  final int totalObligation;

  bool get hasObligation => totalObligation > 0;
}

class PurchaseLineInput {
  const PurchaseLineInput({
    required this.productId,
    required this.productName,
    required this.productCode,
    required this.vehicleId,
    required this.vehicleName,
    required this.pakPerBal,
    this.pakPerDus,
    required this.qtyBal,
    required this.qtyDus,
    required this.qtyPakRemainder,
    required this.unitCostPak,
  });

  final int productId;
  final String productName;
  final String productCode;
  final int vehicleId;
  final String vehicleName;
  final int pakPerBal;
  final int? pakPerDus;
  final int qtyBal;
  final int qtyDus;
  final int qtyPakRemainder;
  final int unitCostPak;

  int get qtyPakTotal =>
      (qtyBal * pakPerBal) +
      (qtyDus * (pakPerDus ?? 0)) +
      qtyPakRemainder;

  int get subtotalCost => qtyPakTotal * unitCostPak;
}

class WarehousePurchaseInput {
  const WarehousePurchaseInput({
    required this.tripId,
    required this.warehouseId,
    this.invoiceNo,
    this.sourceType = 'manual',
    required this.paymentStatus, // 'paid' | 'partial' | 'unpaid'
    required this.paidAmount,
    required this.acknowledgeArrearsOverride,
    required this.hasBsRedemption,
    required this.bsOriginTotal,
    required this.bsCreditActual,
    required this.items,
  });

  final int tripId;
  final int warehouseId;
  final String? invoiceNo;
  final String sourceType;
  final String paymentStatus;
  final int paidAmount;
  final bool acknowledgeArrearsOverride;
  final bool hasBsRedemption;
  final int bsOriginTotal;
  final int bsCreditActual;
  final List<PurchaseLineInput> items;
}

class WarehousePurchaseSummary {
  const WarehousePurchaseSummary({
    required this.id,
    required this.warehouseName,
    this.invoiceNo,
    required this.sourceType,
    required this.totalCost,
    required this.paidAmount,
    required this.paymentStatus,
    required this.bsOriginTotal,
    required this.bsCreditActual,
    required this.bsVariance,
    required this.itemCount,
    required this.totalPak,
    required this.purchasedAt,
  });

  final int id;
  final String warehouseName;
  final String? invoiceNo;
  final String sourceType;
  final int totalCost;
  final int paidAmount;
  final String paymentStatus;
  final int bsOriginTotal;
  final int bsCreditActual;
  final int bsVariance;
  final int itemCount;
  final int totalPak;
  final String purchasedAt;

  int get remainingPayable => totalCost > paidAmount ? totalCost - paidAmount : 0;
}

class WarehousePurchaseItemDetail {
  const WarehousePurchaseItemDetail({
    required this.productCode,
    required this.productName,
    required this.vehicleName,
    required this.pakPerBal,
    required this.qtyPakTotal,
    required this.unitCostPak,
    required this.subtotalCost,
  });

  final String productCode;
  final String productName;
  final String vehicleName;
  final int pakPerBal;
  final int qtyPakTotal;
  final int unitCostPak;
  final int subtotalCost;
}

class WarehousePurchaseDetail {
  const WarehousePurchaseDetail({
    required this.summary,
    required this.items,
  });

  final WarehousePurchaseSummary summary;
  final List<WarehousePurchaseItemDetail> items;
}
