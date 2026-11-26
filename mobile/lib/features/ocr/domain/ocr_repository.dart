import 'ocr_entities.dart';

abstract interface class OcrRepository {
  Future<List<ProductAliasEntity>> getAliases({int? warehouseId});
  Future<Map<String, int>> getAliasMapForWarehouse(int warehouseId);
  Future<void> upsertAlias({
    required int warehouseId,
    required String rawAlias,
    required int productId,
  });
  Future<void> deleteAlias(int id);

  Future<List<OcrDraftEntity>> getDrafts(int tripId);
  Future<int> saveDraft({
    int? draftId,
    required int tripId,
    required int warehouseId,
    String? invoiceNo,
    String? photoPath,
    required String rawOcrText,
    required List<OcrVerificationLine> lines,
  });
  Future<void> deleteDraft(int draftId);

  Future<int> finalizeOcrPurchase({
    int? draftId,
    required int tripId,
    required int warehouseId,
    String? invoiceNo,
    String? photoPath,
    required String paymentStatus,
    required int paidAmount,
    required bool acknowledgeArrearsOverride,
    required List<OcrVerificationLine> lines,
  });
}
