import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../trips/presentation/trip_providers.dart';
import '../data/local_purchase_repository.dart';
import '../domain/purchase_entities.dart';

final warehouseObligationProvider =
    FutureProvider.family<WarehouseObligationSummary, int>((ref, warehouseId) {
  return ref.read(purchaseRepositoryProvider).getWarehouseObligation(warehouseId);
});

final tripPurchasesProvider =
    FutureProvider.family<List<WarehousePurchaseSummary>, int>((ref, tripId) {
  ref.watch(currentTripProvider);
  return ref.read(purchaseRepositoryProvider).getTripPurchases(tripId);
});

final purchaseDetailProvider =
    FutureProvider.family<WarehousePurchaseDetail?, int>((ref, purchaseId) {
  return ref.read(purchaseRepositoryProvider).getPurchaseDetail(purchaseId);
});
