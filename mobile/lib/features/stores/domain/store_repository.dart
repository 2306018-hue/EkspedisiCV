import 'store_entities.dart';

abstract interface class StoreRepository {
  Future<List<StoreEntity>> getStores();
  Future<StoreEntity?> getStoreById(int id);
  Future<int> saveStore(StoreEntity store);

  Future<List<StoreSpecialPriceEntity>> getStoreSpecialPrices(int storeId);
  Future<void> saveStoreSpecialPrice({
    required int storeId,
    required int productId,
    required int sellPricePak,
  });
  Future<void> deleteStoreSpecialPrice(int id);

  Future<StoreHistoryBundle> getStoreHistory(int storeId);
}
