import 'dart:math' as math;

class FinanceValidationException implements Exception {
  const FinanceValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

class TransferCollisionException implements Exception {
  const TransferCollisionException({
    required this.paymentId,
    required this.invoiceNo,
    required this.storeName,
    required this.transferAmount,
    required this.invoiceNetPayable,
    required this.invoicePaidAmount,
    required this.excessAmount,
  });

  final int paymentId;
  final String invoiceNo;
  final String storeName;
  final int transferAmount;
  final int invoiceNetPayable;
  final int invoicePaidAmount;
  final int excessAmount;
}

class BankTransferItem {
  const BankTransferItem({
    required this.paymentId,
    required this.tripId,
    required this.tripCode,
    required this.tripStatus,
    required this.storeId,
    required this.storeCode,
    required this.storeName,
    required this.invoiceId,
    required this.invoiceNo,
    required this.invoiceNetPayable,
    required this.invoicePaidAmount,
    required this.paymentScope,
    required this.amount,
    required this.validationStatus,
    required this.createdAt,
  });

  final int paymentId;
  final int tripId;
  final String tripCode;
  final String tripStatus;
  final int storeId;
  final String storeCode;
  final String storeName;
  final int invoiceId;
  final String invoiceNo;
  final int invoiceNetPayable;
  final int invoicePaidAmount;
  final String paymentScope;
  final int amount;
  final String validationStatus; // 'pending' | 'confirmed' | 'rejected'
  final String createdAt;

  bool get isClosedTrip => tripStatus == 'closed';

  int get remainingDebt =>
      invoiceNetPayable > invoicePaidAmount ? invoiceNetPayable - invoicePaidAmount : 0;

  int get excessIfApproved {
    if (validationStatus != 'pending') return 0;
    final over = (invoicePaidAmount + amount) - invoiceNetPayable;
    if (over <= 0) return 0;
    return math.min(amount, over);
  }

  bool get wouldCollide => excessIfApproved > 0;
}

class BsCategoryRecapLine {
  const BsCategoryRecapLine({
    required this.categoryName,
    required this.qtyPak,
    required this.totalValue,
  });

  final String categoryName;
  final int qtyPak;
  final int totalValue;

  factory BsCategoryRecapLine.fromJson(Map<String, dynamic> map) {
    return BsCategoryRecapLine(
      categoryName: (map['category_name'] as String?) ?? '-',
      qtyPak: (map['qty_pak'] as int?) ?? 0,
      totalValue: (map['total_value'] as int?) ?? 0,
    );
  }

  Map<String, Object?> toJson() => {
    'category_name': categoryName,
    'qty_pak': qtyPak,
    'total_value': totalValue,
  };
}

class BsWarehouseRecapGroup {
  const BsWarehouseRecapGroup({
    required this.warehouseId,
    required this.warehouseName,
    required this.totalQtyPak,
    required this.totalValue,
    required this.categories,
  });

  final int? warehouseId;
  final String warehouseName;
  final int totalQtyPak;
  final int totalValue;
  final List<BsCategoryRecapLine> categories;

  factory BsWarehouseRecapGroup.fromJson(Map<String, dynamic> map) {
    final cats = (map['categories'] as List<dynamic>? ?? const [])
        .map((c) => BsCategoryRecapLine.fromJson(c as Map<String, dynamic>))
        .toList();
    return BsWarehouseRecapGroup(
      warehouseId: map['warehouse_id'] as int?,
      warehouseName: (map['warehouse_name'] as String?) ?? 'Gudang Umum',
      totalQtyPak: (map['total_qty_pak'] as int?) ?? 0,
      totalValue: (map['total_value'] as int?) ?? 0,
      categories: cats,
    );
  }

  Map<String, Object?> toJson() => {
    'warehouse_id': warehouseId,
    'warehouse_name': warehouseName,
    'total_qty_pak': totalQtyPak,
    'total_value': totalValue,
    'categories': categories.map((c) => c.toJson()).toList(),
  };
}

class BsDetailedItemLine {
  const BsDetailedItemLine({
    this.productId,
    this.productCode,
    required this.productName,
    this.pakPerBal,
    required this.categoryName,
    required this.warehouseName,
    required this.storeName,
    required this.qtyPak,
    required this.totalValue,
    this.notes,
  });

  final int? productId;
  final String? productCode;
  final String productName;
  final int? pakPerBal;
  final String categoryName;
  final String warehouseName;
  final String storeName;
  final int qtyPak;
  final int totalValue;
  final String? notes;

  String get packSizeLabel =>
      (pakPerBal != null && pakPerBal! > 0) ? 'Isi $pakPerBal/Bal' : 'Campur/Umum';
}

class StoreDebtSummaryLine {
  const StoreDebtSummaryLine({
    required this.storeId,
    required this.storeCode,
    required this.storeName,
    required this.unpaidInvoiceCount,
    required this.tripNewDebt,
    required this.totalOutstandingDebt,
    required this.overdueDebt,
    this.nearestDueDate,
  });

  final int storeId;
  final String storeCode;
  final String storeName;
  final int unpaidInvoiceCount;
  final int tripNewDebt;
  final int totalOutstandingDebt;
  final int overdueDebt;
  final String? nearestDueDate;

  bool get hasOverdue => overdueDebt > 0;

  factory StoreDebtSummaryLine.fromJson(Map<String, dynamic> map) {
    return StoreDebtSummaryLine(
      storeId: (map['store_id'] as int?) ?? 0,
      storeCode: (map['store_code'] as String?) ?? '-',
      storeName: (map['store_name'] as String?) ?? '-',
      unpaidInvoiceCount: (map['unpaid_invoice_count'] as int?) ?? 0,
      tripNewDebt: (map['trip_new_debt'] as int?) ?? 0,
      totalOutstandingDebt: (map['total_outstanding_debt'] as int?) ?? 0,
      overdueDebt: (map['overdue_debt'] as int?) ?? 0,
      nearestDueDate: map['nearest_due_date'] as String?,
    );
  }

  Map<String, Object?> toJson() => {
    'store_id': storeId,
    'store_code': storeCode,
    'store_name': storeName,
    'unpaid_invoice_count': unpaidInvoiceCount,
    'trip_new_debt': tripNewDebt,
    'total_outstanding_debt': totalOutstandingDebt,
    'overdue_debt': overdueDebt,
    'nearest_due_date': nearestDueDate,
  };
}

class RemainingVehicleQty {
  const RemainingVehicleQty({
    required this.vehicleId,
    required this.vehicleCode,
    required this.vehicleName,
    required this.qtyPak,
  });

  final int vehicleId;
  final String vehicleCode;
  final String vehicleName;
  final int qtyPak;
}

class RemainingTripStockItem {
  const RemainingTripStockItem({
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.pakPerBal,
    required this.totalQtyPak,
    required this.hppValueTotal,
    required this.vehicleBreakdown,
  });

  final int productId;
  final String productCode;
  final String productName;
  final int pakPerBal;
  final int totalQtyPak;
  final int hppValueTotal;
  final List<RemainingVehicleQty> vehicleBreakdown;
}

class TripReconciliationReport {
  const TripReconciliationReport({
    required this.tripId,
    required this.tripCode,
    required this.tripStatus,
    required this.openingCash,
    required this.cashNewInvoices,
    required this.cashOldReceivables,
    required this.totalExpenses,
    required this.kasWajibSetor,
    required this.grossRevenue,
    required this.totalHpp,
    required this.grossProfit,
    required this.bsVarianceTotal,
    required this.totalBsQtyPak,
    required this.totalBsReturnValue,
    required this.transitDamageCost,
    required this.crewCommission,
    required this.netProfit,
    this.reconciliationNote,
    required this.pendingTransferCount,
    this.pendingTransferTotal = 0,
    this.confirmedTransferTotal = 0,
    required this.pendingSyncCount,
    this.closedAt,
    required this.isSnapshotLocked,
    required this.bsRecap,
    this.bsDetailedItems = const [],
    this.storeDebts = const [],
    this.remainingStocks = const [],
  });

  final int tripId;
  final String tripCode;
  final String tripStatus;
  final int openingCash;
  final int cashNewInvoices;
  final int cashOldReceivables;
  final int totalExpenses;
  final int kasWajibSetor;
  final int grossRevenue;
  final int totalHpp;
  final int grossProfit;
  final int bsVarianceTotal;
  final int totalBsQtyPak;
  final int totalBsReturnValue;
  final int transitDamageCost;
  final int crewCommission;
  final int netProfit;
  final String? reconciliationNote;
  final int pendingTransferCount;
  final int pendingTransferTotal;
  final int confirmedTransferTotal;
  final int pendingSyncCount;
  final String? closedAt;
  final bool isSnapshotLocked;
  final List<BsWarehouseRecapGroup> bsRecap;
  final List<BsDetailedItemLine> bsDetailedItems;
  final List<StoreDebtSummaryLine> storeDebts;
  final List<RemainingTripStockItem> remainingStocks;

  bool get isClosed => tripStatus == 'closed';
  int get netProfitBeforeCommission => grossProfit + bsVarianceTotal - totalExpenses;
  int get totalStoreDebtOutstanding =>
      storeDebts.fold(0, (s, d) => s + d.totalOutstandingDebt);
  int get totalTripNewDebt => storeDebts.fold(0, (s, d) => s + d.tripNewDebt);
  int get totalRemainingPak =>
      remainingStocks.fold(0, (s, r) => s + r.totalQtyPak);
  int get totalRemainingHppValue =>
      remainingStocks.fold(0, (s, r) => s + r.hppValueTotal);
}

class ClosedTripSummaryItem {
  const ClosedTripSummaryItem({
    required this.tripId,
    required this.tripCode,
    required this.closedAt,
    required this.kasWajibSetor,
    required this.netProfit,
    required this.crewCommission,
    required this.vehicleCount,
  });

  final int tripId;
  final String tripCode;
  final String closedAt;
  final int kasWajibSetor;
  final int netProfit;
  final int crewCommission;
  final int vehicleCount;
}

class SyncQueueEntry {
  const SyncQueueEntry({
    required this.id,
    required this.clientUuid,
    required this.entityType,
    required this.entityId,
    required this.httpMethod,
    required this.endpoint,
    required this.status,
    required this.retryCount,
    this.lastError,
    required this.createdAt,
    this.syncedAt,
  });

  final int id;
  final String clientUuid;
  final String entityType;
  final int entityId;
  final String httpMethod;
  final String endpoint;
  final String status; // 'pending' | 'syncing' | 'synced' | 'failed'
  final int retryCount;
  final String? lastError;
  final String createdAt;
  final String? syncedAt;

  String get entityLabel => switch (entityType) {
    'invoice' => 'Nota Penjualan Toko',
    'invoice_revision' => 'Revisi Nota Toko',
    'bs_return' => 'Retur BS Toko',
    'receivable_payment' => 'Pelunasan Piutang',
    'bank_transfer_approve' => 'Persetujuan Transfer Bank',
    'bank_transfer_reject' => 'Penolakan Transfer Bank',
    'stock_transfer' => 'Pindah Stok Antar-Mobil',
    'transit_damage' => 'Barang Rusak di Mobil',
    'trip_expense' => 'Biaya Operasional Jalan',
    'warehouse_purchase' => 'Pembelian Gudang',
    'product_alias' => 'Kamus Alias Nota Gudang',
    'store' => 'Pendaftaran Toko Baru',
    'store_update' => 'Pembaruan Data Toko',
    'store_special_price' => 'Harga Khusus Toko',
    'store_special_price_delete' => 'Hapus Harga Khusus Toko',
    'trip_create' => 'Pembuatan Perjalanan',
    'trip_activate' => 'Mulai Perjalanan',
    'trip_priorities' => 'Urutan Prioritas Mobil',
    'trip_prep_vehicles' => 'Ubah Armada Persiapan',
    'trip_close' => 'Penutupan Perjalanan',
    _ => entityType,
  };

  String get shortUuid =>
      clientUuid.length > 8 ? clientUuid.substring(0, 8) : clientUuid;
}

class SyncRunResult {
  const SyncRunResult({
    required this.syncedCount,
    required this.deduplicatedCount,
    required this.failedCount,
    required this.message,
  });

  final int syncedCount;
  final int deduplicatedCount;
  final int failedCount;
  final String message;
}

class HandoverStatusInfo {
  const HandoverStatusInfo({
    required this.deviceId,
    required this.isPrimaryWriter,
    required this.isBos,
    required this.isOnline,
    this.openTripCode,
    this.openTripStatus,
    this.openTripPrimaryDeviceId,
    required this.pendingSyncCount,
    required this.failedSyncCount,
  });

  final String deviceId;
  final bool isPrimaryWriter;
  final bool isBos;
  final bool isOnline;
  final String? openTripCode;
  final String? openTripStatus;
  final String? openTripPrimaryDeviceId;
  final int pendingSyncCount;
  final int failedSyncCount;
}

class BackupExportResult {
  const BackupExportResult({
    required this.jsonString,
    required this.schemaVersion,
    required this.exportedAt,
    required this.tableCounts,
    required this.totalRows,
  });

  final String jsonString;
  final int schemaVersion;
  final String exportedAt;
  final Map<String, int> tableCounts;
  final int totalRows;
}

class RestoreResult {
  const RestoreResult({
    required this.restoredTables,
    required this.skippedTables,
    required this.warnings,
    required this.totalRowsRestored,
  });

  final Map<String, int> restoredTables;
  final List<String> skippedTables;
  final List<String> warnings;
  final int totalRowsRestored;
}
