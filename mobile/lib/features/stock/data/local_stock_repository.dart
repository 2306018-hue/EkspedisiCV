import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../../../core/utils/cost_math.dart';
import '../domain/stock_entities.dart';
import '../domain/stock_repository.dart';

class LocalStockRepository implements StockRepository {
  LocalStockRepository(this._dbService);

  final DatabaseService _dbService;

  @override
  Future<List<ProductFleetStock>> getFleetStock(int tripId) async {
    final session = await _dbService.getLocalSession();
    final includeCost = session.isBos;
    final db = await _dbService.database;

    final tvRows = await db.rawQuery(
      '''
      SELECT tv.vehicle_id, tv.deduction_priority,
             v.code AS vehicle_code, v.name AS vehicle_name
      FROM trip_vehicles tv
      INNER JOIN vehicles v ON v.id = tv.vehicle_id
      WHERE tv.trip_id = ?
      ORDER BY tv.deduction_priority ASC
      ''',
      [tripId],
    );
    if (tvRows.isEmpty) return const [];

    final mutationRows = await db.rawQuery(
      '''
      SELECT product_id, vehicle_id,
             COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS saldo
      FROM stock_mutations
      WHERE trip_id = ?
      GROUP BY product_id, vehicle_id
      ''',
      [tripId],
    );

    final saldoMap = <(int, int), int>{};
    final activeProductIds = <int>{};
    for (final row in mutationRows) {
      final pid = row['product_id'] as int;
      final vid = row['vehicle_id'] as int;
      final saldo = (row['saldo'] as int?) ?? 0;
      saldoMap[(pid, vid)] = saldo;
      if (saldo > 0) {
        activeProductIds.add(pid);
      }
    }

    if (activeProductIds.isEmpty) return const [];

    final costMap = <(int, int), int>{};
    if (includeCost) {
      final costRows = await db.rawQuery(
        '''
        SELECT m.product_id, m.vehicle_id, m.unit_cost_pak
        FROM stock_mutations m
        INNER JOIN (
          SELECT product_id, vehicle_id, MAX(id) AS max_id
          FROM stock_mutations
          WHERE trip_id = ? AND direction = 'in' AND unit_cost_pak IS NOT NULL
          GROUP BY product_id, vehicle_id
        ) latest ON latest.max_id = m.id
        ''',
        [tripId],
      );
      for (final row in costRows) {
        final pid = row['product_id'] as int;
        final vid = row['vehicle_id'] as int;
        final cost = row['unit_cost_pak'] as int?;
        if (cost != null) {
          costMap[(pid, vid)] = cost;
        }
      }
    }

    final placeholders = List.filled(activeProductIds.length, '?').join(',');
    final productRows = await db.rawQuery(
      '''
      SELECT p.*, w.name AS warehouse_name
      FROM products p
      LEFT JOIN warehouses w ON w.id = p.warehouse_id
      WHERE p.id IN ($placeholders)
      ORDER BY p.name ASC
      ''',
      activeProductIds.toList(),
    );

    final result = <ProductFleetStock>[];
    for (final p in productRows) {
      final pid = p['id'] as int;
      final vehicleStocks = <VehicleStockBalance>[];
      for (final tv in tvRows) {
        final vid = tv['vehicle_id'] as int;
        final qty = saldoMap[(pid, vid)] ?? 0;
        vehicleStocks.add(
          VehicleStockBalance(
            vehicleId: vid,
            vehicleCode: tv['vehicle_code'] as String,
            vehicleName: tv['vehicle_name'] as String,
            deductionPriority: tv['deduction_priority'] as int,
            qtyPak: qty,
            movingAvgCostPak: includeCost && qty > 0 ? costMap[(pid, vid)] : null,
          ),
        );
      }

      result.add(
        ProductFleetStock(
          productId: pid,
          productCode: p['code'] as String,
          productName: p['name'] as String,
          warehouseName: p['warehouse_name'] as String?,
          description: p['description'] as String?,
          pakPerBal: p['pak_per_bal'] as int,
          pakPerDus: p['pak_per_dus'] as int?,
          defaultSellPricePak: p['default_sell_price_pak'] as int,
          imageLocalPath: p['image_local_path'] as String?,
          imageUrl: p['image_url'] as String?,
          vehicleStocks: vehicleStocks,
        ),
      );
    }

    return result;
  }

  @override
  Future<List<StockTransferRecord>> getTransfers(int tripId) async {
    final session = await _dbService.getLocalSession();
    final includeCost = session.isBos;
    final db = await _dbService.database;

    final rows = await db.rawQuery(
      '''
      SELECT st.*,
             vf.name AS from_vehicle_name,
             vt.name AS to_vehicle_name,
             p.name AS product_name,
             p.code AS product_code,
             p.pak_per_bal
      FROM stock_transfers st
      INNER JOIN vehicles vf ON vf.id = st.from_vehicle_id
      INNER JOIN vehicles vt ON vt.id = st.to_vehicle_id
      INNER JOIN products p ON p.id = st.product_id
      WHERE st.trip_id = ?
      ORDER BY st.id DESC
      ''',
      [tripId],
    );

    return rows.map((r) {
      return StockTransferRecord(
        id: r['id'] as int,
        fromVehicleName: r['from_vehicle_name'] as String,
        toVehicleName: r['to_vehicle_name'] as String,
        productName: r['product_name'] as String,
        productCode: r['product_code'] as String,
        pakPerBal: (r['pak_per_bal'] as int?) ?? 1,
        qtyPak: r['qty_pak'] as int,
        unitCostPak: includeCost ? r['unit_cost_pak'] as int? : null,
        notes: r['notes'] as String?,
        createdAt: r['created_at'] as String,
      );
    }).toList();
  }

  @override
  Future<void> transferStock({
    required int tripId,
    required int fromVehicleId,
    required int toVehicleId,
    required int productId,
    required int qtyPak,
    String? notes,
  }) async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated) {
      throw const StockValidationException('Silakan masuk aplikasi terlebih dahulu.');
    }
    if (!session.isPrimaryWriter) {
      throw const StockValidationException(
        'Perangkat ini dalam Mode Lihat. Pindah stok hanya dapat dicatat dari HP Utama.',
      );
    }
    if (fromVehicleId <= 0 || toVehicleId <= 0) {
      throw const StockValidationException('Pilih mobil asal dan mobil tujuan.');
    }
    if (fromVehicleId == toVehicleId) {
      throw const StockValidationException(
        'Mobil asal dan mobil tujuan tidak boleh sama.',
      );
    }
    if (productId <= 0) {
      throw const StockValidationException('Pilih produk yang akan dipindahkan.');
    }
    if (qtyPak <= 0) {
      throw const StockValidationException(
        'Jumlah pindah harus lebih dari 0 Pak.',
      );
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final tripRows = await txn.query(
        'trips',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (tripRows.isEmpty) {
        throw const StockValidationException('Perjalanan tidak ditemukan.');
      }
      final status = tripRows.first['status'] as String;
      if (status == 'closed') {
        throw const StockValidationException(
          'Perjalanan sudah ditutup dan terkunci.',
        );
      }
      if (!session.isBos && status != 'active') {
        throw const StockValidationException(
          'Kru hanya dapat memindahkan stok saat perjalanan berstatus Aktif.',
        );
      }

      // TC-10: Verify source vehicle balance strictly before transfer.
      final balRows = await txn.rawQuery(
        '''
        SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS saldo
        FROM stock_mutations
        WHERE trip_id = ? AND product_id = ? AND vehicle_id = ?
        ''',
        [tripId, productId, fromVehicleId],
      );
      final sourceBalance = (balRows.first['saldo'] as int?) ?? 0;
      if (qtyPak > sourceBalance) {
        throw StockValidationException(
          'Jumlah pindah ($qtyPak Pak) melebihi sisa stok mobil asal ($sourceBalance Pak).',
        );
      }

      // Carry original acquisition cost (HPP), never selling price.
      final hppRows = await txn.query(
        'stock_mutations',
        columns: ['unit_cost_pak'],
        where:
            "trip_id = ? AND product_id = ? AND vehicle_id = ? AND direction = 'in' AND unit_cost_pak IS NOT NULL",
        whereArgs: [tripId, productId, fromVehicleId],
        orderBy: 'id DESC',
        limit: 1,
      );
      final sourceHpp = hppRows.isNotEmpty
          ? (hppRows.first['unit_cost_pak'] as int?) ?? 0
          : 0;

      // Compute weighted moving average HPP for destination vehicle (round half up).
      final destBalRows = await txn.rawQuery(
        '''
        SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS saldo
        FROM stock_mutations
        WHERE trip_id = ? AND product_id = ? AND vehicle_id = ?
        ''',
        [tripId, productId, toVehicleId],
      );
      final destOldQty = (destBalRows.first['saldo'] as int?) ?? 0;
      final destHppRows = await txn.query(
        'stock_mutations',
        columns: ['unit_cost_pak'],
        where:
            "trip_id = ? AND product_id = ? AND vehicle_id = ? AND direction = 'in' AND unit_cost_pak IS NOT NULL",
        whereArgs: [tripId, productId, toVehicleId],
        orderBy: 'id DESC',
        limit: 1,
      );
      final destOldHpp = destHppRows.isNotEmpty
          ? (destHppRows.first['unit_cost_pak'] as int?) ?? 0
          : 0;
      final destNewHpp = computeMovingAverageCost(
        oldQty: destOldQty,
        oldHpp: destOldHpp,
        addQty: qtyPak,
        addCost: sourceHpp,
      );

      final transferUuid = const Uuid().v4();
      final transferId = await txn.insert('stock_transfers', {
        'client_uuid': transferUuid,
        'trip_id': tripId,
        'from_vehicle_id': fromVehicleId,
        'to_vehicle_id': toVehicleId,
        'product_id': productId,
        'qty_pak': qtyPak,
        'unit_cost_pak': sourceHpp,
        'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
      });

      final reasonText = notes?.trim().isNotEmpty == true
          ? notes!.trim()
          : 'Pindah stok antar-mobil';

      await txn.insert('stock_mutations', {
        'client_uuid': const Uuid().v4(),
        'trip_id': tripId,
        'product_id': productId,
        'vehicle_id': fromVehicleId,
        'direction': 'out',
        'type': 'transfer_out',
        'qty_pak': qtyPak,
        'unit_cost_pak': sourceHpp,
        'reference_type': 'stock_transfer',
        'reference_id': transferId,
        'reason': reasonText,
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
      });

      await txn.insert('stock_mutations', {
        'client_uuid': const Uuid().v4(),
        'trip_id': tripId,
        'product_id': productId,
        'vehicle_id': toVehicleId,
        'direction': 'in',
        'type': 'transfer_in',
        'qty_pak': qtyPak,
        'unit_cost_pak': destNewHpp,
        'reference_type': 'stock_transfer',
        'reference_id': transferId,
        'reason': reasonText,
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
      });

      await SyncQueueWriter.enqueue(
        txn,
        clientUuid: transferUuid,
        entityType: 'stock_transfer',
        entityId: transferId,
        httpMethod: 'POST',
        endpoint: '/api/v1/trips/$tripId/transfers',
        payload: {
          'client_uuid': transferUuid,
          'trip_id': tripId,
          'from_vehicle_id': fromVehicleId,
          'to_vehicle_id': toVehicleId,
          'product_id': productId,
          'qty_pak': qtyPak,
        },
        createdAt: nowIso,
      );
    });
  }

  @override
  Future<void> recordTransitDamage({
    required int tripId,
    required int vehicleId,
    required int productId,
    required int qtyPak,
    required String reason,
  }) async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated) {
      throw const StockValidationException('Silakan masuk aplikasi terlebih dahulu.');
    }
    if (!session.isPrimaryWriter) {
      throw const StockValidationException(
        'Perangkat ini dalam Mode Lihat. Catat barang rusak hanya dari HP Utama.',
      );
    }
    if (vehicleId <= 0 || productId <= 0) {
      throw const StockValidationException('Pilih mobil dan produk terlebih dahulu.');
    }
    if (qtyPak <= 0) {
      throw const StockValidationException('Jumlah rusak harus lebih dari 0 Pak.');
    }
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const StockValidationException('Alasan kerusakan barang wajib diisi.');
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final tripRows = await txn.query(
        'trips',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (tripRows.isEmpty || tripRows.first['status'] == 'closed') {
        throw const StockValidationException(
          'Perjalanan sudah ditutup dan terkunci.',
        );
      }
      if (!session.isBos && tripRows.first['status'] != 'active') {
        throw const StockValidationException(
          'Kru hanya dapat mencatat rusak di mobil saat perjalanan Aktif.',
        );
      }

      final balRows = await txn.rawQuery(
        '''
        SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS saldo
        FROM stock_mutations
        WHERE trip_id = ? AND product_id = ? AND vehicle_id = ?
        ''',
        [tripId, productId, vehicleId],
      );
      final avail = (balRows.first['saldo'] as int?) ?? 0;
      if (qtyPak > avail) {
        throw StockValidationException(
          'Jumlah rusak ($qtyPak Pak) melebihi sisa stok di mobil ($avail Pak).',
        );
      }

      final hppRows = await txn.query(
        'stock_mutations',
        columns: ['unit_cost_pak'],
        where:
            "trip_id = ? AND product_id = ? AND vehicle_id = ? AND direction = 'in' AND unit_cost_pak IS NOT NULL",
        whereArgs: [tripId, productId, vehicleId],
        orderBy: 'id DESC',
        limit: 1,
      );
      final unitCost = hppRows.isNotEmpty
          ? (hppRows.first['unit_cost_pak'] as int?) ?? 0
          : 0;

      final damageUuid = const Uuid().v4();
      final mutationId = await txn.insert('stock_mutations', {
        'client_uuid': damageUuid,
        'trip_id': tripId,
        'product_id': productId,
        'vehicle_id': vehicleId,
        'direction': 'out',
        'type': 'transit_damage',
        'qty_pak': qtyPak,
        'unit_cost_pak': unitCost,
        'reference_type': 'transit_damage',
        'reference_id': tripId,
        'reason': trimmedReason,
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
      });

      await txn.insert('audit_logs', {
        'actor_id': session.userId ?? 1,
        'action': 'transit_damage',
        'target_type': 'stock_mutation',
        'target_id': mutationId,
        'reason': trimmedReason,
        'before_json': jsonEncode({'vehicle_id': vehicleId, 'qty_pak': avail}),
        'after_json': jsonEncode({
          'vehicle_id': vehicleId,
          'qty_pak': avail - qtyPak,
        }),
        'device_id': session.deviceId,
        'created_at': nowIso,
      });

      await SyncQueueWriter.enqueue(
        txn,
        clientUuid: damageUuid,
        entityType: 'transit_damage',
        entityId: mutationId,
        httpMethod: 'POST',
        endpoint: '/api/v1/trips/$tripId/transit-damage',
        payload: {
          'client_uuid': damageUuid,
          'trip_id': tripId,
          'vehicle_id': vehicleId,
          'product_id': productId,
          'qty_pak': qtyPak,
          'reason': trimmedReason,
        },
        createdAt: nowIso,
      );
    });
  }
}

final stockRepositoryProvider = Provider<StockRepository>((ref) {
  return LocalStockRepository(ref.watch(databaseServiceProvider));
});
