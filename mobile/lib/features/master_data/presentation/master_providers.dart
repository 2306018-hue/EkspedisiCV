import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shell/app_session_provider.dart';
import '../../stock/presentation/stock_providers.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_master_repository.dart';
import '../domain/master_entities.dart';

class WarehousesNotifier extends AsyncNotifier<List<WarehouseEntity>> {
  @override
  Future<List<WarehouseEntity>> build() {
    return ref.read(masterRepositoryProvider).getWarehouses();
  }

  Future<void> save(WarehouseEntity warehouse) async {
    await ref.read(masterRepositoryProvider).saveWarehouse(warehouse);
    ref.invalidateSelf();
    ref.invalidate(productsProvider);
    ref.invalidate(bsCategoriesProvider);
  }

  Future<void> setActive(int id, bool isActive) async {
    await ref.read(masterRepositoryProvider).setWarehouseActive(id, isActive);
    ref.invalidateSelf();
    ref.invalidate(productsProvider);
    ref.invalidate(bsCategoriesProvider);
  }
}

class ProductsNotifier extends AsyncNotifier<List<ProductEntity>> {
  @override
  Future<List<ProductEntity>> build() {
    final isBos = ref.watch(appSessionProvider).value?.isBos ?? false;
    return ref.read(masterRepositoryProvider).getProducts(includeModal: isBos);
  }

  Future<ProductEntity> save(ProductEntity product) async {
    final saved = await ref.read(masterRepositoryProvider).saveProduct(product);
    ref.invalidateSelf();
    ref.invalidate(fleetStockProvider);
    return saved;
  }

  Future<void> setActive(int id, bool isActive) async {
    await ref.read(masterRepositoryProvider).setProductActive(id, isActive);
    ref.invalidateSelf();
    ref.invalidate(fleetStockProvider);
  }
}

class BsCategoriesNotifier extends AsyncNotifier<List<BsCategoryEntity>> {
  @override
  Future<List<BsCategoryEntity>> build() {
    return ref.read(masterRepositoryProvider).getBsCategories();
  }

  Future<void> save(BsCategoryEntity category) async {
    await ref.read(masterRepositoryProvider).saveBsCategory(category);
    ref.invalidateSelf();
  }

  Future<void> setActive(int id, bool isActive) async {
    await ref.read(masterRepositoryProvider).setBsCategoryActive(id, isActive);
    ref.invalidateSelf();
  }
}

class VehiclesNotifier extends AsyncNotifier<List<VehicleEntity>> {
  @override
  Future<List<VehicleEntity>> build() {
    return ref.read(masterRepositoryProvider).getVehicles();
  }

  Future<void> save(VehicleEntity vehicle) async {
    await ref.read(masterRepositoryProvider).saveVehicle(vehicle);
    ref.invalidateSelf();
    ref.invalidate(currentTripProvider);
    ref.invalidate(fleetStockProvider);
  }

  Future<void> setActive(int id, bool isActive) async {
    await ref.read(masterRepositoryProvider).setVehicleActive(id, isActive);
    ref.invalidateSelf();
    ref.invalidate(currentTripProvider);
    ref.invalidate(fleetStockProvider);
  }
}

final warehousesProvider =
    AsyncNotifierProvider<WarehousesNotifier, List<WarehouseEntity>>(
  WarehousesNotifier.new,
);

final productsProvider =
    AsyncNotifierProvider<ProductsNotifier, List<ProductEntity>>(
  ProductsNotifier.new,
);

final bsCategoriesProvider =
    AsyncNotifierProvider<BsCategoriesNotifier, List<BsCategoryEntity>>(
  BsCategoriesNotifier.new,
);

final vehiclesProvider =
    AsyncNotifierProvider<VehiclesNotifier, List<VehicleEntity>>(
  VehiclesNotifier.new,
);
