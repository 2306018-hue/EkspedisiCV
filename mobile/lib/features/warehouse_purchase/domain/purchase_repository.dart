import 'purchase_entities.dart';

abstract interface class PurchaseRepository {
  Future<WarehouseObligationSummary> getWarehouseObligation(int warehouseId);
  Future<void> settleWarehouseObligation(int warehouseId);
  Future<List<WarehousePurchaseSummary>> getTripPurchases(int tripId);
  Future<WarehousePurchaseDetail?> getPurchaseDetail(int purchaseId);
  Future<int> createManualPurchase(WarehousePurchaseInput input);
}
