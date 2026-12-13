class PosValidationException implements Exception {
  const PosValidationException(this.message);
  final String message;
}

class StoreConditionSummary {
  const StoreConditionSummary({
    required this.storeId,
    required this.storeCode,
    required this.qrToken,
    required this.storeName,
    this.ownerName,
    this.address,
    required this.depositBalance,
    required this.outstandingDebt,
    required this.unpaidInvoiceCount,
    required this.overdueDebt,
    required this.overdueInvoiceCount,
    this.lastInvoiceNo,
    this.lastInvoiceAmount,
    this.lastInvoiceDate,
  });

  final int storeId;
  final String storeCode;
  final String qrToken;
  final String storeName;
  final String? ownerName;
  final String? address;
  final int depositBalance;
  final int outstandingDebt;
  final int unpaidInvoiceCount;
  final int overdueDebt;
  final int overdueInvoiceCount;
  final String? lastInvoiceNo;
  final int? lastInvoiceAmount;
  final String? lastInvoiceDate;

  /// TC-11: Hard block new sale when store has overdue unpaid arrears.
  bool get hasArrears => overdueDebt > 0 || overdueInvoiceCount > 0;
  bool get hasNonOverdueUnpaid => outstandingDebt > overdueDebt;
  bool get hasDeposit => depositBalance > 0;
}

class PosCatalogItem {
  const PosCatalogItem({
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.pakPerBal,
    required this.standardSellPricePak,
    required this.effectiveSellPricePak,
    required this.hasSpecialPrice,
    required this.totalAvailablePak,
    required this.vehicleBreakdownLabel,
    this.imageLocalPath,
    this.imageUrl,
  });

  final int productId;
  final String productCode;
  final String productName;
  final int pakPerBal;
  final int standardSellPricePak;
  final int effectiveSellPricePak;
  final bool hasSpecialPrice;
  final int totalAvailablePak;
  final String vehicleBreakdownLabel;
  final String? imageLocalPath;
  final String? imageUrl;

  int get effectiveSellPriceBal => effectiveSellPricePak * pakPerBal;
}

class PosCartLine {
  const PosCartLine({
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.pakPerBal,
    required this.sellPricePak,
    required this.hasSpecialPrice,
    required this.qtyBal,
    required this.qtyPakRemainder,
    required this.maxAvailablePak,
  });

  final int productId;
  final String productCode;
  final String productName;
  final int pakPerBal;
  final int sellPricePak;
  final bool hasSpecialPrice;
  final int qtyBal;
  final int qtyPakRemainder;
  final int maxAvailablePak;

  int get qtyPakTotal => (qtyBal * pakPerBal) + qtyPakRemainder;
  int get subtotal => qtyPakTotal * sellPricePak;

  PosCartLine copyWith({int? qtyBal, int? qtyPakRemainder}) {
    return PosCartLine(
      productId: productId,
      productCode: productCode,
      productName: productName,
      pakPerBal: pakPerBal,
      sellPricePak: sellPricePak,
      hasSpecialPrice: hasSpecialPrice,
      qtyBal: qtyBal ?? this.qtyBal,
      qtyPakRemainder: qtyPakRemainder ?? this.qtyPakRemainder,
      maxAvailablePak: maxAvailablePak,
    );
  }
}

class PosBsReturnLine {
  const PosBsReturnLine({
    required this.bsCategoryId,
    required this.bsCategoryName,
    this.productId,
    this.productName,
    this.warehouseId,
    required this.qtyPak,
    required this.unitValue,
    this.notes,
  });

  final int bsCategoryId;
  final String bsCategoryName;
  final int? productId;
  final String? productName;
  final int? warehouseId;
  final int qtyPak;
  final int unitValue;
  final String? notes;

  int get subtotalValue => qtyPak * unitValue;
}

class PosCheckoutInput {
  const PosCheckoutInput({
    required this.tripId,
    required this.storeId,
    required this.visitMode, // 'new_sale' | 'bs_return_only'
    required this.entryMethod, // 'qr_scan' | 'manual_code'
    this.manualCodeReason,
    this.arrearsOverrideReason,
    required this.startedAt,
    required this.cartLines,
    required this.bsLines,
    required this.useDeposit,
    required this.paymentMethod, // 'cash' | 'bank_transfer' | 'credit'
    required this.cashReceived,
    this.dueDate,
  });

  final int tripId;
  final int storeId;
  final String visitMode;
  final String entryMethod;
  final String? manualCodeReason;
  final String? arrearsOverrideReason;
  final String startedAt;
  final List<PosCartLine> cartLines;
  final List<PosBsReturnLine> bsLines;
  final bool useDeposit;
  final String paymentMethod;
  final int cashReceived;
  final String? dueDate;
}

class PosCheckoutResult {
  const PosCheckoutResult({
    this.invoiceId,
    this.bsReturnId,
  });

  final int? invoiceId;
  final int? bsReturnId;
}

class ReceiptItemLine {
  const ReceiptItemLine({
    required this.invoiceItemId,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.qtyBal,
    required this.qtyPakRemainder,
    required this.qtyPakTotal,
    required this.pakPerBal,
    required this.sellPricePak,
    required this.subtotal,
  });

  final int invoiceItemId;
  final int productId;
  final String productCode;
  final String productName;
  final int qtyBal;
  final int qtyPakRemainder;
  final int qtyPakTotal;
  final int pakPerBal;
  final int sellPricePak;
  final int subtotal;
}

class ReceiptBsLine {
  const ReceiptBsLine({
    required this.categoryName,
    this.productName,
    required this.qtyPak,
    required this.unitValue,
    required this.subtotalValue,
  });

  final String categoryName;
  final String? productName;
  final int qtyPak;
  final int unitValue;
  final int subtotalValue;
}

class InvoiceReceiptData {
  const InvoiceReceiptData({
    required this.invoiceId,
    required this.tripId,
    required this.storeId,
    required this.invoiceNo,
    required this.storeName,
    required this.storeCode,
    this.storeAddress,
    this.cashierName = 'Kasir',
    this.vehicleCode = '',
    required this.createdAt,
    this.printedAt,
    required this.grossTotal,
    required this.bsDeductionTotal,
    required this.excessToDeposit,
    required this.depositUsed,
    required this.netPayable,
    required this.paidAmount,
    required this.cashReceived,
    required this.changeAmount,
    required this.paymentStatus,
    required this.paymentMethod,
    this.dueDate,
    required this.isRevised,
    required this.revisionCashRefund,
    required this.items,
    required this.bsItems,
  });

  final int invoiceId;
  final int tripId;
  final int storeId;
  final String invoiceNo;
  final String storeName;
  final String storeCode;
  final String? storeAddress;
  final String cashierName;
  final String vehicleCode;
  final String createdAt;
  final String? printedAt;
  final int grossTotal;
  final int bsDeductionTotal;
  final int excessToDeposit;
  final int depositUsed;
  final int netPayable;
  final int paidAmount;
  final int cashReceived;
  final int changeAmount;
  final String paymentStatus;
  final String paymentMethod;
  final String? dueDate;
  final bool isRevised;
  final int revisionCashRefund;
  final List<ReceiptItemLine> items;
  final List<ReceiptBsLine> bsItems;

  int get remainingDebt =>
      netPayable > paidAmount ? netPayable - paidAmount : 0;
}

class TripInvoiceListItem {
  const TripInvoiceListItem({
    required this.id,
    required this.invoiceNo,
    required this.storeName,
    required this.netPayable,
    required this.paidAmount,
    required this.paymentStatus,
    required this.paymentMethod,
    required this.isRevised,
    this.printedAt,
    required this.createdAt,
  });

  final int id;
  final String invoiceNo;
  final String storeName;
  final int netPayable;
  final int paidAmount;
  final String paymentStatus;
  final String paymentMethod;
  final bool isRevised;
  final String? printedAt;
  final String createdAt;
}

class TripPosMetrics {
  const TripPosMetrics({
    required this.visitedStoreCount,
    required this.cashFromNewInvoices,
    required this.cashFromOldReceivables,
    required this.totalExpenses,
    required this.pendingTransferCount,
    required this.overdueStoreCount,
    this.estimatedProfit = 0,
  });

  final int visitedStoreCount;
  final int cashFromNewInvoices;
  final int cashFromOldReceivables;
  final int totalExpenses;
  final int pendingTransferCount;
  final int overdueStoreCount;
  final int estimatedProfit;
}

class InvoiceRevisionItemInput {
  const InvoiceRevisionItemInput({
    required this.invoiceItemId,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.pakPerBal,
    required this.sellPricePak,
    required this.originalQtyPak,
    required this.newQtyBal,
    required this.newQtyPakRemainder,
  });

  final int invoiceItemId;
  final int productId;
  final String productCode;
  final String productName;
  final int pakPerBal;
  final int sellPricePak;
  final int originalQtyPak;
  final int newQtyBal;
  final int newQtyPakRemainder;

  int get newQtyPakTotal => (newQtyBal * pakPerBal) + newQtyPakRemainder;
  int get newSubtotal => newQtyPakTotal * sellPricePak;
}

class TripReceivableItem {
  const TripReceivableItem({
    required this.invoiceId,
    required this.invoiceNo,
    required this.storeId,
    required this.storeCode,
    required this.storeName,
    required this.netPayable,
    required this.paidAmount,
    required this.remainingDebt,
    this.dueDate,
    required this.daysUntilDue,
  });

  final int invoiceId;
  final String invoiceNo;
  final int storeId;
  final String storeCode;
  final String storeName;
  final int netPayable;
  final int paidAmount;
  final int remainingDebt;
  final String? dueDate;

  /// Negative = overdue by abs(days), 0 = due today, positive = days left.
  final int daysUntilDue;

  bool get isOverdue => daysUntilDue < 0;
  bool get isDueSoon => daysUntilDue >= 0 && daysUntilDue <= 3;
}

class TripBsGroupedItem {
  const TripBsGroupedItem({
    required this.warehouseName,
    required this.categoryName,
    required this.totalQtyPak,
    required this.totalValue,
    required this.returnCount,
  });

  final String warehouseName;
  final String categoryName;
  final int totalQtyPak;
  final int totalValue;
  final int returnCount;
}

class InvoiceRevisionLogEntry {
  const InvoiceRevisionLogEntry({
    required this.id,
    required this.actorName,
    required this.reason,
    required this.beforeGross,
    required this.beforeNet,
    required this.afterGross,
    required this.afterNet,
    required this.createdAt,
  });

  final int id;
  final String actorName;
  final String reason;
  final int beforeGross;
  final int beforeNet;
  final int afterGross;
  final int afterNet;
  final String createdAt;
}
