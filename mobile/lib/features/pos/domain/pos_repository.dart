import 'pos_entities.dart';

abstract interface class PosRepository {
  Future<StoreConditionSummary?> getStoreConditionByQr(String qrToken);
  Future<StoreConditionSummary?> getStoreConditionById(int storeId);
  Future<List<PosCatalogItem>> getStoreCatalog({
    required int tripId,
    required int storeId,
  });

  Future<PosCheckoutResult> submitCheckout(PosCheckoutInput input);

  Future<int> submitStandaloneBsReturn({
    required int tripId,
    required int storeId,
    required String entryMethod,
    String? manualCodeReason,
    required String startedAt,
    required List<PosBsReturnLine> bsLines,
  });

  Future<void> submitOldReceivablePayment({
    required int tripId,
    required int storeId,
    required int invoiceId,
    required String entryMethod,
    String? manualCodeReason,
    required String startedAt,
    required String method, // 'cash' | 'bank_transfer'
    required int cashReceived,
  });

  Future<InvoiceReceiptData?> getInvoiceReceipt(int invoiceId);
  Future<void> markInvoicePrinted(int invoiceId);
  Future<void> reviseInvoice({
    required int invoiceId,
    required String reason,
    required List<InvoiceRevisionItemInput> updatedItems,
  });
  Future<List<InvoiceRevisionLogEntry>> getInvoiceRevisions(int invoiceId);
  Future<List<TripInvoiceListItem>> getTripInvoices(int tripId);
  Future<List<TripReceivableItem>> getAllReceivables();
  Future<List<TripBsGroupedItem>> getTripBsGrouped(int tripId);
  Future<TripPosMetrics> getTripMetrics(int tripId);
}
