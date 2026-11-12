import 'stock_entities.dart';

abstract interface class StockRepository {
  Future<List<ProductFleetStock>> getFleetStock(int tripId);
  Future<List<StockTransferRecord>> getTransfers(int tripId);
  Future<void> transferStock({
    required int tripId,
    required int fromVehicleId,
    required int toVehicleId,
    required int productId,
    required int qtyPak,
    String? notes,
  });

  Future<void> recordTransitDamage({
    required int tripId,
    required int vehicleId,
    required int productId,
    required int qtyPak,
    required String reason,
  });
}
