import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../domain/trip_entities.dart';
import '../domain/trip_repository.dart';

class LocalTripRepository implements TripRepository {
  LocalTripRepository(this._dbService);

  final DatabaseService _dbService;

  Future<LocalSessionRecord> _assertBosPrimaryWriter() async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated || !session.isBos) {
      throw const TripValidationException(
        'Akses ditolak. Hanya Bos yang dapat mengatur perjalanan.',
      );
    }
    if (!session.isPrimaryWriter) {
      throw const TripValidationException(
        'Perangkat ini dalam Mode Lihat. Pengaturan perjalanan hanya dari HP Utama.',
      );
    }
    return session;
  }

  Future<TripEntity?> _loadTripById(
    DatabaseExecutor db,
    int tripId, {
    required bool includeCost,
  }) async {
    final tripRows = await db.query(
      'trips',
      where: 'id = ?',
      whereArgs: [tripId],
      limit: 1,
    );
    if (tripRows.isEmpty) return null;
    final tripRow = tripRows.first;

    final vehicleRows = await db.rawQuery(
      '''
      SELECT tv.vehicle_id, tv.deduction_priority,
             v.code AS vehicle_code, v.name AS vehicle_name,
             v.plate_number, v.vehicle_type
      FROM trip_vehicles tv
      INNER JOIN vehicles v ON v.id = tv.vehicle_id
      WHERE tv.trip_id = ?
      ORDER BY tv.deduction_priority ASC
      ''',
      [tripId],
    );

    final carryRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(qty_pak), 0) AS cnt
      FROM stock_mutations
      WHERE trip_id = ? AND type = 'carry_over'
      ''',
      [tripId],
    );

    final stockRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS bal
      FROM stock_mutations
      WHERE trip_id = ?
      ''',
      [tripId],
    );

    final purchaseRows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt, COALESCE(SUM(total_cost), 0) AS total_cost
      FROM warehouse_purchases
      WHERE trip_id = ?
      ''',
      [tripId],
    );

    return TripEntity(
      id: tripRow['id'] as int,
      tripCode: tripRow['trip_code'] as String,
      status: tripRow['status'] as String,
      openingCash: (tripRow['opening_cash'] as int?) ?? 0,
      primaryDeviceId: tripRow['primary_device_id'] as String?,
      startedAt: tripRow['started_at'] as String?,
      closedAt: tripRow['closed_at'] as String?,
      vehicles: vehicleRows.map(TripVehicleEntity.fromMap).toList(),
      carryOverPakTotal: (carryRows.first['cnt'] as int?) ?? 0,
      purchaseCount: (purchaseRows.first['cnt'] as int?) ?? 0,
      purchaseCostTotal: includeCost
          ? ((purchaseRows.first['total_cost'] as int?) ?? 0)
          : null,
      normalStockPakTotal: (stockRows.first['bal'] as int?) ?? 0,
    );
  }

  @override
  Future<TripEntity?> getCurrentTrip() async {
    final session = await _dbService.getLocalSession();
    final db = await _dbService.database;
    final rows = await db.query(
      'trips',
      where: "status IN ('prep', 'active')",
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final tripId = rows.first['id'] as int;
    return _loadTripById(db, tripId, includeCost: session.isBos);
  }

  @override
  Future<Map<int, int>> getPreviousCarryOverByVehicle() async {
    final db = await _dbService.database;
    final prevClosed = await db.query(
      'trips',
      columns: ['id'],
      where: "status = 'closed'",
      orderBy: 'id DESC',
      limit: 1,
    );
    if (prevClosed.isEmpty) return const {};
    final prevTripId = prevClosed.first['id'] as int;

    final rows = await db.rawQuery(
      '''
      SELECT vehicle_id,
             SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END) AS saldo
      FROM stock_mutations
      WHERE trip_id = ?
      GROUP BY vehicle_id
      HAVING saldo > 0
      ''',
      [prevTripId],
    );

    return {
      for (final r in rows) r['vehicle_id'] as int: r['saldo'] as int,
    };
  }

  @override
  Future<TripEntity> createTrip({
    required List<int> orderedVehicleIds,
    required int openingCash,
  }) async {
    final session = await _assertBosPrimaryWriter();
    if (orderedVehicleIds.isEmpty) {
      throw const TripValidationException(
        'Pilih minimal 1 armada mobil untuk memulai perjalanan.',
      );
    }
    if (openingCash < 0) {
      throw const TripValidationException(
        'Uang jalan / kas awal tidak boleh negatif.',
      );
    }

    final db = await _dbService.database;
    final existingOpen = await db.query(
      'trips',
      columns: ['id'],
      where: "status IN ('prep', 'active')",
      limit: 1,
    );
    if (existingOpen.isNotEmpty) {
      throw const TripValidationException(
        'Masih ada perjalanan yang belum ditutup.',
      );
    }

    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final datePart =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    final createdTripId = await db.transaction((txn) async {
      final countRow = await txn.rawQuery('SELECT COUNT(*) AS cnt FROM trips');
      final seq = ((countRow.first['cnt'] as int?) ?? 0) + 1;
      final tripCode = 'TRP-$datePart-${seq.toString().padLeft(3, '0')}';

      final tripUuid = const Uuid().v4();
      final tripId = await txn.insert('trips', {
        'client_uuid': tripUuid,
        'trip_code': tripCode,
        'status': 'prep',
        'opening_cash': openingCash,
        'primary_device_id': session.deviceId,
        'created_by': session.userId ?? 1,
        'updated_at': nowIso,
      });

      final uniqueVehicleIds = orderedVehicleIds.toSet().toList();
      for (var i = 0; i < uniqueVehicleIds.length; i++) {
        await txn.insert('trip_vehicles', {
          'trip_id': tripId,
          'vehicle_id': uniqueVehicleIds[i],
          'deduction_priority': i + 1,
        });
      }

      await SyncQueueWriter.enqueue(
        txn,
        clientUuid: tripUuid,
        entityType: 'trip_create',
        entityId: tripId,
        httpMethod: 'POST',
        endpoint: '/api/v1/trips',
        payload: {
          'client_uuid': tripUuid,
          'trip_code': tripCode,
          'opening_cash': openingCash,
          'ordered_vehicle_ids': uniqueVehicleIds,
        },
        createdAt: nowIso,
      );

      // TC-09: Carry-over normal stock once from the latest closed trip (never BS).
      final prevClosed = await txn.query(
        'trips',
        columns: ['id'],
        where: "status = 'closed'",
        orderBy: 'id DESC',
        limit: 1,
      );
      if (prevClosed.isNotEmpty) {
        final prevTripId = prevClosed.first['id'] as int;
        final placeholders = List.filled(uniqueVehicleIds.length, '?').join(',');
        final balances = await txn.rawQuery(
          '''
          SELECT product_id, vehicle_id,
                 SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END) AS saldo
          FROM stock_mutations
          WHERE trip_id = ? AND vehicle_id IN ($placeholders)
          GROUP BY product_id, vehicle_id
          HAVING saldo > 0
          ''',
          [prevTripId, ...uniqueVehicleIds],
        );

        for (final row in balances) {
          final productId = row['product_id'] as int;
          final vehicleId = row['vehicle_id'] as int;
          final saldo = row['saldo'] as int;

          final lastCostRow = await txn.query(
            'stock_mutations',
            columns: ['unit_cost_pak'],
            where:
                "trip_id = ? AND product_id = ? AND vehicle_id = ? AND direction = 'in' AND unit_cost_pak IS NOT NULL",
            whereArgs: [prevTripId, productId, vehicleId],
            orderBy: 'id DESC',
            limit: 1,
          );
          final unitCost = lastCostRow.isNotEmpty
              ? (lastCostRow.first['unit_cost_pak'] as int?) ?? 0
              : 0;

          await txn.insert('stock_mutations', {
            'client_uuid': const Uuid().v4(),
            'trip_id': tripId,
            'product_id': productId,
            'vehicle_id': vehicleId,
            'direction': 'in',
            'type': 'carry_over',
            'qty_pak': saldo,
            'unit_cost_pak': unitCost,
            'reference_type': 'trip_carry_over',
            'reference_id': tripId,
            'reason': 'Stok sisa kemarin dari perjalanan sebelumnya',
            'created_by': session.userId ?? 1,
            'created_at': nowIso,
          });
        }
      }

      await txn.update(
        'local_session',
        {'active_trip_id': tripId},
        where: 'id = 1',
      );

      return tripId;
    });

    final created = await _loadTripById(db, createdTripId, includeCost: true);
    return created!;
  }

  @override
  Future<void> updateVehiclePriorities({
    required int tripId,
    required List<int> orderedVehicleIds,
  }) async {
    await _assertBosPrimaryWriter();
    if (orderedVehicleIds.isEmpty) {
      throw const TripValidationException('Minimal 1 mobil harus aktif.');
    }

    final db = await _dbService.database;
    await db.transaction((txn) async {
      final tripRows = await txn.query(
        'trips',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (tripRows.isEmpty || tripRows.first['status'] == 'closed') {
        throw const TripValidationException(
          'Perjalanan sudah ditutup dan tidak dapat diubah.',
        );
      }

      for (var i = 0; i < orderedVehicleIds.length; i++) {
        await txn.update(
          'trip_vehicles',
          {'deduction_priority': i + 1},
          where: 'trip_id = ? AND vehicle_id = ?',
          whereArgs: [tripId, orderedVehicleIds[i]],
        );
      }

      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'trip_priorities',
        entityId: tripId,
        httpMethod: 'PUT',
        endpoint: '/api/v1/trips/$tripId/vehicle-priorities',
        payload: {
          'trip_id': tripId,
          'ordered_vehicle_ids': orderedVehicleIds,
        },
      );
    });
  }

  @override
  Future<void> updatePrepTripVehicles({
    required int tripId,
    required List<int> orderedVehicleIds,
  }) async {
    final session = await _assertBosPrimaryWriter();
    if (orderedVehicleIds.isEmpty) {
      throw const TripValidationException(
        'Pilih minimal 1 armada mobil untuk perjalanan ini.',
      );
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();
    final uniqueIds = orderedVehicleIds.toSet().toList();

    await db.transaction((txn) async {
      final tripRows = await txn.query(
        'trips',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (tripRows.isEmpty || tripRows.first['status'] != 'prep') {
        throw const TripValidationException(
          'Daftar armada hanya bisa ditambah/kurangi saat perjalanan masih berstatus Persiapan.',
        );
      }

      final existingRows = await txn.query(
        'trip_vehicles',
        columns: ['vehicle_id'],
        where: 'trip_id = ?',
        whereArgs: [tripId],
      );
      final existingIds = {
        for (final r in existingRows) r['vehicle_id'] as int,
      };
      final removedIds = existingIds.difference(uniqueIds.toSet());

      for (final remId in removedIds) {
        final stockRows = await txn.rawQuery(
          '''
          SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS bal
          FROM stock_mutations
          WHERE trip_id = ? AND vehicle_id = ?
          ''',
          [tripId, remId],
        );
        final bal = (stockRows.first['bal'] as int?) ?? 0;
        if (bal > 0) {
          throw TripValidationException(
            'Mobil sudah memiliki muatan/sisa stok $bal Pak pada persiapan ini. Pindahkan stok terlebih dahulu sebelum melepas mobil.',
          );
        }
      }

      await txn.delete(
        'trip_vehicles',
        where: 'trip_id = ?',
        whereArgs: [tripId],
      );

      for (var i = 0; i < uniqueIds.length; i++) {
        await txn.insert('trip_vehicles', {
          'trip_id': tripId,
          'vehicle_id': uniqueIds[i],
          'deduction_priority': i + 1,
        });
      }

      // Seed carry-over for any newly added vehicles if they weren't carried over yet.
      final addedIds = uniqueIds.toSet().difference(existingIds);
      if (addedIds.isNotEmpty) {
        final prevClosed = await txn.query(
          'trips',
          columns: ['id'],
          where: "status = 'closed'",
          orderBy: 'id DESC',
          limit: 1,
        );
        if (prevClosed.isNotEmpty) {
          final prevTripId = prevClosed.first['id'] as int;
          for (final addId in addedIds) {
            final alreadyRows = await txn.rawQuery(
              "SELECT COUNT(*) AS cnt FROM stock_mutations WHERE trip_id = ? AND vehicle_id = ? AND type = 'carry_over'",
              [tripId, addId],
            );
            if (((alreadyRows.first['cnt'] as int?) ?? 0) > 0) continue;

            final balances = await txn.rawQuery(
              '''
              SELECT product_id,
                     SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END) AS saldo
              FROM stock_mutations
              WHERE trip_id = ? AND vehicle_id = ?
              GROUP BY product_id
              HAVING saldo > 0
              ''',
              [prevTripId, addId],
            );
            for (final row in balances) {
              final productId = row['product_id'] as int;
              final saldo = row['saldo'] as int;
              final lastCostRow = await txn.query(
                'stock_mutations',
                columns: ['unit_cost_pak'],
                where:
                    "trip_id = ? AND product_id = ? AND vehicle_id = ? AND direction = 'in' AND unit_cost_pak IS NOT NULL",
                whereArgs: [prevTripId, productId, addId],
                orderBy: 'id DESC',
                limit: 1,
              );
              final unitCost = lastCostRow.isNotEmpty
                  ? (lastCostRow.first['unit_cost_pak'] as int?) ?? 0
                  : 0;

              await txn.insert('stock_mutations', {
                'client_uuid': const Uuid().v4(),
                'trip_id': tripId,
                'product_id': productId,
                'vehicle_id': addId,
                'direction': 'in',
                'type': 'carry_over',
                'qty_pak': saldo,
                'unit_cost_pak': unitCost,
                'reference_type': 'trip_carry_over',
                'reference_id': tripId,
                'reason': 'Stok sisa kemarin saat penambahan armada persiapan',
                'created_by': session.userId ?? 1,
                'created_at': nowIso,
              });
            }
          }
        }
      }
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'trip_prep_vehicles',
        entityId: tripId,
        httpMethod: 'PUT',
        endpoint: '/api/v1/trips/$tripId/vehicles',
        payload: {
          'trip_id': tripId,
          'ordered_vehicle_ids': uniqueIds,
        },
      );
    });
  }

  @override
  Future<void> activateTrip(int tripId) async {
    final session = await _assertBosPrimaryWriter();
    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final rows = await txn.query(
        'trips',
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const TripValidationException('Perjalanan tidak ditemukan.');
      }
      if (rows.first['status'] != 'prep') {
        throw const TripValidationException(
          'Hanya perjalanan berstatus Persiapan yang dapat dimulai.',
        );
      }

      final stockCheck = await txn.rawQuery(
        '''
        SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS bal
        FROM stock_mutations
        WHERE trip_id = ?
        ''',
        [tripId],
      );
      final totalLoadedPak = (stockCheck.first['bal'] as int?) ?? 0;
      if (totalLoadedPak <= 0) {
        throw const TripValidationException(
          'Belum ada barang dimuat ke mobil. Pindai nota gudang (OCR) atau input pembelian manual terlebih dahulu sebelum memberangkatkan konvoi.',
        );
      }

      await txn.update(
        'trips',
        {
          'status': 'active',
          'primary_device_id': session.deviceId,
          'started_at': nowIso,
          'updated_at': nowIso,
        },
        where: 'id = ?',
        whereArgs: [tripId],
      );

      await txn.update(
        'local_session',
        {'active_trip_id': tripId},
        where: 'id = 1',
      );

      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'trip_activate',
        entityId: tripId,
        httpMethod: 'POST',
        endpoint: '/api/v1/trips/$tripId/activate',
        payload: {
          'trip_id': tripId,
          'primary_device_id': session.deviceId,
          'started_at': nowIso,
        },
      );
    });
  }
}

final tripRepositoryProvider = Provider<TripRepository>((ref) {
  return LocalTripRepository(ref.watch(databaseServiceProvider));
});
