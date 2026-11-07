class StoreValidationException implements Exception {
  const StoreValidationException(this.message);
  final String message;
}

class StoreEntity {
  const StoreEntity({
    this.id,
    this.clientUuid = '',
    required this.code,
    this.qrToken = '',
    required this.name,
    this.ownerName,
    this.phone,
    this.address,
    this.depositBalance = 0,
    this.outstandingDebt = 0,
    this.isActive = true,
  });

  final int? id;
  final String clientUuid;
  final String code;
  final String qrToken;
  final String name;
  final String? ownerName;
  final String? phone;
  final String? address;
  final int depositBalance;
  final int outstandingDebt;
  final bool isActive;

  bool get hasDebt => outstandingDebt > 0;
  bool get hasDeposit => depositBalance > 0;

  factory StoreEntity.fromMap(Map<String, Object?> map) {
    return StoreEntity(
      id: map['id'] as int?,
      clientUuid: (map['client_uuid'] as String?) ?? '',
      code: map['code'] as String,
      qrToken: (map['qr_token'] as String?) ?? '',
      name: map['name'] as String,
      ownerName: map['owner_name'] as String?,
      phone: map['phone'] as String?,
      address: map['address'] as String?,
      depositBalance: (map['deposit_balance'] as int?) ?? 0,
      outstandingDebt: (map['outstanding_debt'] as int?) ?? 0,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
    );
  }
}

class StoreSpecialPriceEntity {
  const StoreSpecialPriceEntity({
    required this.id,
    required this.storeId,
    required this.productId,
    required this.productCode,
    required this.productName,
    required this.pakPerBal,
    required this.defaultSellPricePak,
    required this.specialSellPricePak,
  });

  final int id;
  final int storeId;
  final int productId;
  final String productCode;
  final String productName;
  final int pakPerBal;
  final int defaultSellPricePak;
  final int specialSellPricePak;

  int get specialSellPriceBal => specialSellPricePak * pakPerBal;
  int get diffPerPak => defaultSellPricePak - specialSellPricePak;

  factory StoreSpecialPriceEntity.fromMap(Map<String, Object?> map) {
    return StoreSpecialPriceEntity(
      id: map['id'] as int,
      storeId: map['store_id'] as int,
      productId: map['product_id'] as int,
      productCode: map['product_code'] as String,
      productName: map['product_name'] as String,
      pakPerBal: (map['pak_per_bal'] as int?) ?? 1,
      defaultSellPricePak: map['default_sell_price_pak'] as int,
      specialSellPricePak: map['special_sell_price_pak'] as int,
    );
  }
}

class StoreInvoiceSummary {
  const StoreInvoiceSummary({
    required this.id,
    required this.invoiceNo,
    required this.netPayable,
    required this.paidAmount,
    required this.paymentStatus,
    this.dueDate,
    required this.createdAt,
  });

  final int id;
  final String invoiceNo;
  final int netPayable;
  final int paidAmount;
  final String paymentStatus;
  final String? dueDate;
  final String createdAt;

  int get remainingDebt =>
      netPayable > paidAmount ? netPayable - paidAmount : 0;

  factory StoreInvoiceSummary.fromMap(Map<String, Object?> map) {
    return StoreInvoiceSummary(
      id: map['id'] as int,
      invoiceNo: map['invoice_no'] as String,
      netPayable: map['net_payable'] as int,
      paidAmount: (map['paid_amount'] as int?) ?? 0,
      paymentStatus: map['payment_status'] as String,
      dueDate: map['due_date'] as String?,
      createdAt: map['created_at'] as String,
    );
  }
}

class StoreDepositEvent {
  const StoreDepositEvent({
    required this.id,
    required this.direction,
    required this.amount,
    required this.referenceType,
    required this.createdAt,
  });

  final int id;
  final String direction;
  final int amount;
  final String referenceType;
  final String createdAt;

  factory StoreDepositEvent.fromMap(Map<String, Object?> map) {
    return StoreDepositEvent(
      id: map['id'] as int,
      direction: map['direction'] as String,
      amount: map['amount'] as int,
      referenceType: map['reference_type'] as String,
      createdAt: map['created_at'] as String,
    );
  }
}

class StoreBsSummary {
  const StoreBsSummary({
    required this.id,
    required this.totalBsValue,
    required this.deductedToInvoice,
    required this.excessToDeposit,
    required this.createdAt,
  });

  final int id;
  final int totalBsValue;
  final int deductedToInvoice;
  final int excessToDeposit;
  final String createdAt;

  factory StoreBsSummary.fromMap(Map<String, Object?> map) {
    return StoreBsSummary(
      id: map['id'] as int,
      totalBsValue: map['total_bs_value'] as int,
      deductedToInvoice: (map['deducted_to_invoice'] as int?) ?? 0,
      excessToDeposit: (map['excess_to_deposit'] as int?) ?? 0,
      createdAt: map['created_at'] as String,
    );
  }
}

class StoreHistoryBundle {
  const StoreHistoryBundle({
    required this.invoices,
    required this.receivables,
    required this.depositEvents,
    required this.bsReturns,
  });

  final List<StoreInvoiceSummary> invoices;
  final List<StoreInvoiceSummary> receivables;
  final List<StoreDepositEvent> depositEvents;
  final List<StoreBsSummary> bsReturns;
}
