import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../../../core/hardware/product_photo_helper.dart';
import '../../../core/network/dio_client.dart';
import '../domain/master_entities.dart';
import '../domain/master_repository.dart';

class LocalMasterRepository implements MasterRepository {
  LocalMasterRepository(this._dbService, [this._dioClient]);

  final DatabaseService _dbService;
  final DioClient? _dioClient;

  Future<void> _assertBosAccess() async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated || !session.isBos) {
      throw const MasterValidationException(
        'Akses ditolak. Hanya Bos yang dapat mengelola Data Master.',
      );
    }
    if (!session.isPrimaryWriter) {
      throw const MasterValidationException(
        'Perangkat ini dalam Mode Lihat. Perubahan Data Master hanya dapat dilakukan dari HP Utama.',
      );
    }
  }

  String _normalizeCode(String raw) => raw.trim().toUpperCase();

  String _normalizePlate(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');

  String _compactPlate(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');

  Future<bool> _existsDuplicate(
    Database db, {
    required String table,
    required String column,
    required String value,
    int? excludeId,
    bool compactSpaces = false,
  }) async {
    final expr = compactSpaces
        ? "REPLACE(UPPER(TRIM($column)), ' ', '')"
        : 'UPPER(TRIM($column))';
    final target = compactSpaces ? _compactPlate(value) : value.trim().toUpperCase();
    final where = excludeId == null ? '$expr = ?' : '$expr = ? AND id != ?';
    final args = excludeId == null ? [target] : [target, excludeId];
    final rows = await db.query(table, columns: ['id'], where: where, whereArgs: args, limit: 1);
    return rows.isNotEmpty;
  }

  @override
  Future<List<WarehouseEntity>> getWarehouses() async {
    final db = await _dbService.database;
    final rows = await db.query(
      'warehouses',
      orderBy: 'is_active DESC, name ASC',
    );
    return rows.map(WarehouseEntity.fromMap).toList();
  }

  @override
  Future<void> saveWarehouse(WarehouseEntity warehouse) async {
    await _assertBosAccess();
    final code = _normalizeCode(warehouse.code);
    final name = warehouse.name.trim();

    if (code.isEmpty) {
      throw const MasterValidationException('Kode gudang wajib diisi.');
    }
    if (name.isEmpty) {
      throw const MasterValidationException('Nama gudang wajib diisi.');
    }

    final db = await _dbService.database;
    if (await _existsDuplicate(
      db,
      table: 'warehouses',
      column: 'code',
      value: code,
      excludeId: warehouse.id,
    )) {
      throw const MasterValidationException('Kode gudang sudah digunakan.');
    }

    final payload = {
      'code': code,
      'name': name,
      'address': warehouse.address?.trim().isEmpty == true
          ? null
          : warehouse.address?.trim(),
      'phone': warehouse.phone?.trim().isEmpty == true
          ? null
          : warehouse.phone?.trim(),
      'is_active': warehouse.isActive ? 1 : 0,
      'updated_at': DateTime.now().toIso8601String(),
    };

    await db.transaction((txn) async {
      final int entityId;
      if (warehouse.id == null) {
        entityId = await txn.insert('warehouses', {...payload, 'payable_balance': 0});
      } else {
        entityId = warehouse.id!;
        await txn.update(
          'warehouses',
          payload,
          where: 'id = ?',
          whereArgs: [entityId],
        );
      }
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'master_warehouse',
        entityId: entityId,
        httpMethod: warehouse.id == null ? 'POST' : 'PUT',
        endpoint: warehouse.id == null
            ? '/api/v1/warehouses'
            : '/api/v1/warehouses/$entityId',
        payload: {'warehouse_id': entityId, ...payload},
      );
    });
  }

  @override
  Future<void> setWarehouseActive(int id, bool isActive) async {
    await _assertBosAccess();
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.update(
        'warehouses',
        {
          'is_active': isActive ? 1 : 0,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'master_warehouse',
        entityId: id,
        httpMethod: 'PUT',
        endpoint: '/api/v1/warehouses/$id',
        payload: {'warehouse_id': id, 'is_active': isActive},
      );
    });
  }

  @override
  Future<List<ProductEntity>> getProducts({required bool includeModal}) async {
    final session = await _dbService.getLocalSession();
    final allowModal = includeModal && session.isBos;

    final db = await _dbService.database;
    final rows = await db.rawQuery('''
      SELECT p.*, w.name AS warehouse_name
      FROM products p
      LEFT JOIN warehouses w ON w.id = p.warehouse_id
      ORDER BY p.is_active DESC, p.name ASC
    ''');
    return rows
        .map((r) => ProductEntity.fromMap(r, includeModal: allowModal))
        .toList();
  }

  @override
  Future<ProductEntity> saveProduct(ProductEntity product) async {
    await _assertBosAccess();
    final code = _normalizeCode(product.code);
    final name = product.name.trim();

    if (product.warehouseId <= 0) {
      throw const MasterValidationException('Gudang asal produk wajib dipilih.');
    }
    if (code.isEmpty) {
      throw const MasterValidationException('Kode produk wajib diisi.');
    }
    if (name.isEmpty) {
      throw const MasterValidationException('Nama produk wajib diisi.');
    }
    if (product.pakPerBal <= 0) {
      throw const MasterValidationException('Isi per Bal harus lebih dari 0 Pak.');
    }
    if (product.pakPerDus != null && product.pakPerDus! <= 0) {
      throw const MasterValidationException('Isi per Dus harus lebih dari 0 Pak.');
    }
    final modal = product.defaultModalPak ?? -1;
    if (modal < 0) {
      throw const MasterValidationException('Modal per Pak tidak boleh negatif.');
    }
    if (product.defaultSellPricePak <= 0) {
      throw const MasterValidationException('Harga jual per Pak wajib lebih dari Rp0.');
    }

    final db = await _dbService.database;
    final whRows = await db.query(
      'warehouses',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [product.warehouseId],
      limit: 1,
    );
    if (whRows.isEmpty) {
      throw const MasterValidationException('Gudang asal tidak ditemukan.');
    }

    if (await _existsDuplicate(
      db,
      table: 'products',
      column: 'code',
      value: code,
      excludeId: product.id,
    )) {
      throw const MasterValidationException('Kode produk sudah digunakan.');
    }

    final nowIso = DateTime.now().toIso8601String();
    final localPath = product.imageLocalPath?.trim();
    final remoteUrl = product.imageUrl?.trim();
    final cleanDesc = product.description?.trim();
    final payload = {
      'warehouse_id': product.warehouseId,
      'code': code,
      'name': name,
      'description': (cleanDesc == null || cleanDesc.isEmpty) ? null : cleanDesc,
      'pak_per_bal': product.pakPerBal,
      'pak_per_dus': product.pakPerDus,
      'default_modal_pak': modal,
      'default_sell_price_pak': product.defaultSellPricePak,
      'image_local_path': (localPath == null || localPath.isEmpty) ? null : localPath,
      'image_url': (remoteUrl == null || remoteUrl.isEmpty) ? null : remoteUrl,
      'is_active': product.isActive ? 1 : 0,
      'updated_at': nowIso,
    };

    late final int savedEntityId;
    await db.transaction((txn) async {
      final int entityId;
      if (product.id == null) {
        entityId = await txn.insert('products', payload);
      } else {
        entityId = product.id!;
        await txn.update(
          'products',
          payload,
          where: 'id = ?',
          whereArgs: [entityId],
        );
      }
      savedEntityId = entityId;
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'master_product',
        entityId: entityId,
        httpMethod: product.id == null ? 'POST' : 'PUT',
        endpoint: product.id == null
            ? '/api/v1/products'
            : '/api/v1/products/$entityId',
        payload: {'product_id': entityId, ...payload},
      );
    });

    // If online with a real Sanctum token and a local photo needs uploading,
    // upload it in the background-safe path without blocking offline saves.
    final needsPhotoUpload =
        localPath != null &&
        localPath.isNotEmpty &&
        (remoteUrl == null || remoteUrl.isEmpty);
    final session = await _dbService.getLocalSession();
    final hasServerToken =
        session.authToken != null &&
        session.authToken!.isNotEmpty &&
        !session.authToken!.startsWith('local-token-');

    String? uploadedServerUrl = remoteUrl;
    if (needsPhotoUpload &&
        session.isOnlineSimulated &&
        hasServerToken &&
        _dioClient != null) {
      try {
        final multipart = await createProductPhotoMultipart(localPath);
        if (multipart != null) {
          final formData = FormData.fromMap({
            'product_code': code,
            'photo': multipart,
          });
          final resp = await _dioClient.dio.post<Map<String, dynamic>>(
            '/products/upload-photo',
            data: formData,
          );
          final data = resp.data?['data'] as Map<String, dynamic>?;
          final serverUrl = data?['image_url'] as String?;
          if (serverUrl != null && serverUrl.isNotEmpty) {
            uploadedServerUrl = serverUrl;
            await db.update(
              'products',
              {
                'image_url': serverUrl,
                'updated_at': DateTime.now().toIso8601String(),
              },
              where: 'id = ?',
              whereArgs: [savedEntityId],
            );
          }
        }
      } catch (_) {
        // Offline-first guarantee: keep local photo if upload fails or network drops.
      }
    }

    return product.copyWith(
      id: savedEntityId,
      code: code,
      name: name,
      description: (cleanDesc == null || cleanDesc.isEmpty) ? null : cleanDesc,
      defaultModalPak: modal,
      imageLocalPath:
          (localPath == null || localPath.isEmpty) ? null : localPath,
      imageUrl:
          (uploadedServerUrl == null || uploadedServerUrl.isEmpty)
              ? null
              : uploadedServerUrl,
    );
  }

  @override
  Future<void> setProductActive(int id, bool isActive) async {
    await _assertBosAccess();
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.update(
        'products',
        {
          'is_active': isActive ? 1 : 0,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'master_product',
        entityId: id,
        httpMethod: 'PUT',
        endpoint: '/api/v1/products/$id',
        payload: {'product_id': id, 'is_active': isActive},
      );
    });
  }

  @override
  Future<List<BsCategoryEntity>> getBsCategories() async {
    final db = await _dbService.database;
    final rows = await db.rawQuery('''
      SELECT c.*, w.name AS default_warehouse_name
      FROM bs_categories c
      LEFT JOIN warehouses w ON w.id = c.default_warehouse_id
      ORDER BY c.is_active DESC, c.name ASC
    ''');
    return rows.map(BsCategoryEntity.fromMap).toList();
  }

  @override
  Future<void> saveBsCategory(BsCategoryEntity category) async {
    await _assertBosAccess();
    final code = _normalizeCode(category.code);
    final name = category.name.trim();

    if (code.isEmpty) {
      throw const MasterValidationException('Kode kategori BS wajib diisi.');
    }
    if (name.isEmpty) {
      throw const MasterValidationException('Nama kategori BS wajib diisi.');
    }
    // TC-02: deduction_value must be strictly valid (> 0, non-negative).
    if (category.deductionValue <= 0) {
      throw const MasterValidationException(
        'Nilai potongan BS wajib diisi lebih dari Rp0.',
      );
    }

    final db = await _dbService.database;
    if (await _existsDuplicate(
      db,
      table: 'bs_categories',
      column: 'code',
      value: code,
      excludeId: category.id,
    )) {
      throw const MasterValidationException('Kode kategori BS sudah digunakan.');
    }

    final payload = {
      'code': code,
      'name': name,
      'default_warehouse_id': category.defaultWarehouseId,
      'deduction_value': category.deductionValue,
      'is_active': category.isActive ? 1 : 0,
      'updated_at': DateTime.now().toIso8601String(),
    };

    await db.transaction((txn) async {
      final int entityId;
      if (category.id == null) {
        entityId = await txn.insert('bs_categories', payload);
      } else {
        entityId = category.id!;
        await txn.update(
          'bs_categories',
          payload,
          where: 'id = ?',
          whereArgs: [entityId],
        );
      }
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'master_bs_category',
        entityId: entityId,
        httpMethod: category.id == null ? 'POST' : 'PUT',
        endpoint: category.id == null
            ? '/api/v1/bs-categories'
            : '/api/v1/bs-categories/$entityId',
        payload: {'bs_category_id': entityId, ...payload},
      );
    });
  }

  @override
  Future<void> setBsCategoryActive(int id, bool isActive) async {
    await _assertBosAccess();
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.update(
        'bs_categories',
        {
          'is_active': isActive ? 1 : 0,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'master_bs_category',
        entityId: id,
        httpMethod: 'PUT',
        endpoint: '/api/v1/bs-categories/$id',
        payload: {'bs_category_id': id, 'is_active': isActive},
      );
    });
  }

  @override
  Future<List<VehicleEntity>> getVehicles() async {
    final db = await _dbService.database;
    final rows = await db.query(
      'vehicles',
      orderBy: 'is_active DESC, code ASC',
    );
    return rows.map(VehicleEntity.fromMap).toList();
  }

  @override
  Future<void> saveVehicle(VehicleEntity vehicle) async {
    await _assertBosAccess();
    final code = _normalizeCode(vehicle.code);
    final name = vehicle.name.trim();
    final plate = _normalizePlate(vehicle.plateNumber);

    if (code.isEmpty) {
      throw const MasterValidationException('Kode armada wajib diisi.');
    }
    if (name.isEmpty) {
      throw const MasterValidationException('Nama armada wajib diisi.');
    }
    if (plate.isEmpty) {
      throw const MasterValidationException('Plat nomor armada wajib diisi.');
    }

    final db = await _dbService.database;
    // TC-03: Prevent duplicate vehicle code or duplicate plate number.
    if (await _existsDuplicate(
      db,
      table: 'vehicles',
      column: 'code',
      value: code,
      excludeId: vehicle.id,
    )) {
      throw const MasterValidationException('Kode armada sudah digunakan.');
    }
    if (await _existsDuplicate(
      db,
      table: 'vehicles',
      column: 'plate_number',
      value: plate,
      excludeId: vehicle.id,
      compactSpaces: true,
    )) {
      throw const MasterValidationException(
        'Plat nomor sudah terdaftar pada armada lain.',
      );
    }

    final payload = {
      'code': code,
      'name': name,
      'plate_number': plate,
      'vehicle_type': vehicle.vehicleType.trim().isEmpty
          ? 'Box'
          : vehicle.vehicleType.trim(),
      'is_active': vehicle.isActive ? 1 : 0,
      'updated_at': DateTime.now().toIso8601String(),
    };

    await db.transaction((txn) async {
      final int entityId;
      if (vehicle.id == null) {
        entityId = await txn.insert('vehicles', payload);
      } else {
        entityId = vehicle.id!;
        await txn.update(
          'vehicles',
          payload,
          where: 'id = ?',
          whereArgs: [entityId],
        );
      }
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'master_vehicle',
        entityId: entityId,
        httpMethod: vehicle.id == null ? 'POST' : 'PUT',
        endpoint: vehicle.id == null
            ? '/api/v1/vehicles'
            : '/api/v1/vehicles/$entityId',
        payload: {'vehicle_id': entityId, ...payload},
      );
    });
  }

  @override
  Future<void> setVehicleActive(int id, bool isActive) async {
    await _assertBosAccess();
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.update(
        'vehicles',
        {
          'is_active': isActive ? 1 : 0,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'master_vehicle',
        entityId: id,
        httpMethod: 'PUT',
        endpoint: '/api/v1/vehicles/$id',
        payload: {'vehicle_id': id, 'is_active': isActive},
      );
    });
  }
}

final masterRepositoryProvider = Provider<MasterRepository>((ref) {
  return LocalMasterRepository(
    ref.watch(databaseServiceProvider),
    ref.watch(dioClientProvider),
  );
});
