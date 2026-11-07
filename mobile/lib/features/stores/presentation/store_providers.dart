import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_store_repository.dart';
import '../domain/store_entities.dart';

class StoresNotifier extends AsyncNotifier<List<StoreEntity>> {
  @override
  Future<List<StoreEntity>> build() {
    return ref.read(storeRepositoryProvider).getStores();
  }

  Future<int> save(StoreEntity store) async {
    final id = await ref.read(storeRepositoryProvider).saveStore(store);
    ref.invalidateSelf();
    ref.invalidate(storeDetailProvider(id));
    return id;
  }
}

final storesProvider =
    AsyncNotifierProvider<StoresNotifier, List<StoreEntity>>(
  StoresNotifier.new,
);

final storeDetailProvider = FutureProvider.family<StoreEntity?, int>((
  ref,
  storeId,
) {
  ref.watch(storesProvider);
  return ref.read(storeRepositoryProvider).getStoreById(storeId);
});

final storeSpecialPricesProvider =
    FutureProvider.family<List<StoreSpecialPriceEntity>, int>((ref, storeId) {
  return ref.read(storeRepositoryProvider).getStoreSpecialPrices(storeId);
});

final storeHistoryProvider =
    FutureProvider.family<StoreHistoryBundle, int>((ref, storeId) {
  return ref.read(storeRepositoryProvider).getStoreHistory(storeId);
});
