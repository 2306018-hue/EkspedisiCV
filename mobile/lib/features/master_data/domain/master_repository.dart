import 'master_entities.dart';

abstract interface class MasterRepository {
  Future<List<WarehouseEntity>> getWarehouses();
  Future<void> saveWarehouse(WarehouseEntity warehouse);
  Future<void> setWarehouseActive(int id, bool isActive);

  Future<List<ProductEntity>> getProducts({required bool includeModal});
  Future<ProductEntity> saveProduct(ProductEntity product);
  Future<void> setProductActive(int id, bool isActive);

  Future<List<BsCategoryEntity>> getBsCategories();
  Future<void> saveBsCategory(BsCategoryEntity category);
  Future<void> setBsCategoryActive(int id, bool isActive);

  Future<List<VehicleEntity>> getVehicles();
  Future<void> saveVehicle(VehicleEntity vehicle);
  Future<void> setVehicleActive(int id, bool isActive);
}
