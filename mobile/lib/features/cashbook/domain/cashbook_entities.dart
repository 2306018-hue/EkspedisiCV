class CashbookValidationException implements Exception {
  const CashbookValidationException(this.message);
  final String message;
}

class TripExpenseRecord {
  const TripExpenseRecord({
    required this.id,
    required this.category,
    required this.description,
    required this.amount,
    required this.createdAt,
  });

  final int id;
  final String category;
  final String description;
  final int amount;
  final String createdAt;

  factory TripExpenseRecord.fromMap(Map<String, Object?> map) {
    return TripExpenseRecord(
      id: map['id'] as int,
      category: map['category'] as String,
      description: map['description'] as String,
      amount: map['amount'] as int,
      createdAt: map['created_at'] as String,
    );
  }
}

class TripCashSummary {
  const TripCashSummary({
    required this.tripId,
    required this.tripCode,
    required this.openingCash,
    required this.cashNewInvoices,
    required this.cashOldReceivables,
    required this.totalExpenses,
    required this.pendingTransferTotal,
    required this.bsDeductionTotal,
    required this.depositUsedTotal,
    required this.expenses,
  });

  final int tripId;
  final String tripCode;
  final int openingCash;
  final int cashNewInvoices; // T_baru
  final int cashOldReceivables; // T_lama
  final int totalExpenses; // E
  final int pendingTransferTotal;
  final int bsDeductionTotal;
  final int depositUsedTotal;
  final List<TripExpenseRecord> expenses;

  int get kasWajibSetor =>
      openingCash + cashNewInvoices + cashOldReceivables - totalExpenses;
}
