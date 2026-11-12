import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../../../core/utils/cost_math.dart';
import '../domain/purchase_entities.dart';
import '../domain/purchase_repository.dart';

class LocalPurchaseRepository implements PurchaseRepository {
  LocalPurchaseRepository(this._dbService);

  final DatabaseService _dbService;

  Future<LocalSessionRecord> _assertBosPrimaryWriter() async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated || !session.isBos) {
      throw const PurchaseValidationException(
        'Akses ditolak. Hanya Bos yang dapat mencatat pembelian gudang.',
      );
    }
    if (!session.isPrimaryWriter) {
      throw const PurchaseValidationException(
        'Perangkat ini dalam Mode Lihat. Pembelian gudang hanya dapat dicatat dari HP Utama.',
      );
    }
    return session;
  }

  @override
  Future<WarehouseObligationSummary> getWarehouseObligation(
    int warehouseId,
  ) async {
    final db = await _dbService.database;
    final whRows = await db.query(
      'warehouses',
      columns: ['name', 'payable_balance'],
      where: 'id = ?',
      whereArgs: [warehouseId],
      limit: 1,
    );
    if (whRows.isEmpty) {
      throw const PurchaseValidationException('Gudang tidak ditemukan.');
    }

    final purchaseRows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt,
             COALESCE(SUM(CASE WHEN total_cost > paid_amount THEN total_cost - paid_amount ELSE 0 END), 0) AS unpaid_sum
      FROM warehouse_purchases
      WHERE warehouse_id = ? AND payment_status IN ('unpaid', 'partial')
      ''',
      [warehouseId],
    );

    final storedBalance = (whRows.first['payable_balance'] as int?) ?? 0;
    final derivedUnpaid = (purchaseRows.first['unpaid_sum'] as int?) ?? 0;
    final totalObligation =
        derivedUnpaid > storedBalance ? derivedUnpaid : storedBalance;

    return WarehouseObligationSummary(
      warehouseId: warehouseId,
      warehouseName: whRows.first['name'] as String,
      unpaidPurchaseCount: (purchaseRows.first['cnt'] as int?) ?? 0,
      totalObligation: totalObligation,
    );
  }

  @override
  Future<void> settleWarehouseObligation(int warehouseId) async {
    await _assertBosPrimaryWriter();
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.rawUpdate(
        '''
        UPDATE warehouse_purchases
        SET paid_amount = COALESCE(total_cost, 0),
            payment_status = 'paid'
        WHERE warehouse_id = ? AND payment_status IN ('unpaid', 'partial')
        ''',
        [warehouseId],
      );
      await txn.update(
        'warehouses',
        {
          'payable_balance': 0,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [warehouseId],
      );
    });
  }

  @override
  Future<List<WarehousePurchaseSummary>> getTripPurchases(int tripId) async {
    final session = await _dbService.getLocalSession();
    if (!session.isBos) {
      return const [];
    }

    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT wp.*, w.name AS warehouse_name,
             COUNT(wpi.id) AS item_count,
             COALESCE(SUM(wpi.qty_pak_total), 0) AS total_pak
      FROM warehouse_purchases wp
      INNER JOIN warehouses w ON w.id = wp.warehouse_id
      LEFT JOIN warehouse_purchase_items wpi ON wpi.purchase_id = wp.id
      WHERE wp.trip_id = ?
      GROUP BY wp.id
      ORDER BY wp.id DESC
      ''',
      [tripId],
    );

    return rows.map((r) {
      return WarehousePurchaseSummary(
        id: r['id'] as int,
        warehouseName: r['warehouse_name'] as String,
        invoiceNo: r['invoice_no'] as String?,
        sourceType: r['source_type'] as String,
        totalCost: (r['total_cost'] as int?) ?? 0,
        paidAmount: (r['paid_amount'] as int?) ?? 0,
        paymentStatus: (r['payment_status'] as String?) ?? 'paid',
        bsOriginTotal: (r['bs_origin_total'] as int?) ?? 0,
        bsCreditActual: (r['bs_credit_actual'] as int?) ?? 0,
        bsVariance: (r['bs_variance'] as int?) ?? 0,
        itemCount: (r['item_count'] as int?) ?? 0,
        totalPak: (r['total_pak'] as int?) ?? 0,
        purchasedAt: r['purchased_at'] as String,
      );
    }).toList();
  }

  @override
  Future<WarehousePurchaseDetail?> getPurchaseDetail(int purchaseId) async {
    final session = await _dbService.getLocalSession();
    if (!session.isBos) return null;

    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT wp.*, w.name AS warehouse_name
      FROM warehouse_purchases wp
      INNER JOIN warehouses w ON w.id = wp.warehouse_id
      WHERE wp.id = ?
      LIMIT 1
      ''',
      [purchaseId],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;

    final itemRows = await db.rawQuery(
      '''
      SELECT wpi.*, p.code AS product_code, p.name AS product_name, p.pak_per_bal,
             v.name AS vehicle_name
      FROM warehouse_purchase_items wpi
      INNER JOIN products p ON p.id = wpi.product_id
      INNER JOIN vehicles v ON v.id = wpi.vehicle_id
      WHERE wpi.purchase_id = ?
      ORDER BY wpi.id ASC
      ''',
      [purchaseId],
    );

    final items = itemRows.map((ir) {
      return WarehousePurchaseItemDetail(
        productCode: ir['product_code'] as String,
        productName: ir['product_name'] as String,
        vehicleName: ir['vehicle_name'] as String,
        pakPerBal: (ir['pak_per_bal'] as int?) ?? 1,
        qtyPakTotal: ir['qty_pak_total'] as int,
        unitCostPak: (ir['unit_cost_pak'] as int?) ?? 0,
        subtotalCost: (ir['subtotal_cost'] as int?) ?? 0,
      );
    }).toList();

    final totalPak = items.fold(0, (sum, i) => sum + i.qtyPakTotal);
    return WarehousePurchaseDetail(
      summary: WarehousePurchaseSummary(
        id: r['id'] as int,
        warehouseName: r['warehouse_name'] as String,
        invoiceNo: r['invoice_no'] as String?,
        sourceType: r['source_type'] as String,
        totalCost: (r['total_cost'] as int?) ?? 0,
        paidAmount: (r['paid_amount'] as int?) ?? 0,
        paymentStatus: (r['payment_status'] as String?) ?? 'paid',
        bsOriginTotal: (r['bs_origin_total'] as int?) ?? 0,
        bsCreditActual: (r['bs_credit_actual'] as int?) ?? 0,
        bsVariance: (r['bs_variance'] as int?) ?? 0,
        itemCount: items.length,
        totalPak: totalPak,
        purchasedAt: r['purchased_at'] as String,
      ),
      items: items,
    );
  }

  @override
  Future<int> createManualPurchase(WarehousePurchaseInput input) async {
    final session = await _assertBosPrimaryWriter();
    final db = await _dbService.database;
    return db.transaction(
      (txn) => createManualPurchaseInTxn(txn, session, input),
    );
  }

  /// Transaction-scoped purchase creation shared with atomic OCR finalization.
  Future<int> createManualPurchaseInTxn(
    Transaction txn,
    LocalSessionRecord session,
    WarehousePurchaseInput input,
  ) async {
    if (input.warehouseId <= 0) {
      throw const PurchaseValidationException('Gudang pemasok wajib dipilih.');
    }
    if (input.items.isEmpty) {
      throw const PurchaseValidationException(
        'Tambahkan minimal 1 barang pembelian.',
      );
    }

    var totalCost = 0;
    for (final item in input.items) {
      if (item.qtyBal < 0 || item.qtyDus < 0 || item.qtyPakRemainder < 0) {
        throw PurchaseValidationException(
          'Jumlah Bal, Dus, dan Pak untuk ${item.productName} tidak boleh negatif.',
        );
      }
      if (item.qtyPakTotal <= 0) {
        throw PurchaseValidationException(
          'Jumlah barang ${item.productName} harus lebih dari 0 Pak.',
        );
      }
      if (item.unitCostPak < 0) {
        throw PurchaseValidationException(
          'Harga beli ${item.productName} tidak boleh negatif.',
        );
      }
      if (item.vehicleId <= 0) {
        throw PurchaseValidationException(
          'Pilih mobil tujuan untuk ${item.productName}.',
        );
      }
      totalCost += item.subtotalCost;
    }

    final int paidAmount;
    switch (input.paymentStatus) {
      case 'paid':
        paidAmount = totalCost;
      case 'unpaid':
        paidAmount = 0;
      case 'partial':
        if (input.paidAmount <= 0 || input.paidAmount >= totalCost) {
          throw const PurchaseValidationException(
            'Nominal bayar sebagian harus lebih dari Rp0 dan kurang dari total nota.',
          );
        }
        paidAmount = input.paidAmount;
      default:
        throw const PurchaseValidationException('Status pembayaran tidak valid.');
    }

    final bsOrigin = input.hasBsRedemption ? input.bsOriginTotal : 0;
    final bsActual = input.hasBsRedemption ? input.bsCreditActual : 0;
    if (bsOrigin < 0 || bsActual < 0) {
      throw const PurchaseValidationException(
        'Nominal penebusan BS tidak boleh negatif.',
      );
    }
    final bsVariance = bsActual - bsOrigin;

    final whRows = await txn.query(
      'warehouses',
      columns: ['name', 'payable_balance'],
      where: 'id = ?',
      whereArgs: [input.warehouseId],
      limit: 1,
    );
    if (whRows.isEmpty) {
      throw const PurchaseValidationException('Gudang pemasok tidak ditemukan.');
    }
    final warehouseName = whRows.first['name'] as String;
    final payableBalance = (whRows.first['payable_balance'] as int?) ?? 0;

    final unpaidPurchaseRows = await txn.rawQuery(
      '''
      SELECT COALESCE(SUM(CASE WHEN total_cost > paid_amount THEN total_cost - paid_amount ELSE 0 END), 0) AS unpaid
      FROM warehouse_purchases
      WHERE warehouse_id = ? AND payment_status IN ('unpaid', 'partial')
      ''',
      [input.warehouseId],
    );
    final totalObligation = math.max(
      payableBalance,
      (unpaidPurchaseRows.first['unpaid'] as int?) ?? 0,
    );

    if (totalObligation > 0 && !input.acknowledgeArrearsOverride) {
      throw const PurchaseValidationException(
        'Gudang masih memiliki tunggakan. Lunasi dahulu atau centang konfirmasi lanjut.',
      );
    }

    final nowIso = DateTime.now().toIso8601String();
    final tripRows = await txn.query(
      'trips',
      columns: ['status'],
      where: 'id = ?',
      whereArgs: [input.tripId],
      limit: 1,
    );
    if (tripRows.isEmpty || tripRows.first['status'] == 'closed') {
      throw const PurchaseValidationException(
        'Perjalanan tidak aktif atau sudah ditutup.',
      );
    }

    final purchaseUuid = const Uuid().v4();
    final purchaseId = await txn.insert('warehouse_purchases', {
      'client_uuid': purchaseUuid,
      'trip_id': input.tripId,
      'warehouse_id': input.warehouseId,
      'invoice_no': input.invoiceNo?.trim().isEmpty == true
          ? null
          : input.invoiceNo?.trim(),
      'source_type': input.sourceType,
      'total_cost': totalCost,
      'paid_amount': paidAmount,
      'payment_status': input.paymentStatus,
      'bs_origin_total': bsOrigin,
      'bs_credit_actual': bsActual,
      'bs_variance': bsVariance,
      'purchased_at': nowIso,
      'created_by': session.userId ?? 1,
    });

    await SyncQueueWriter.enqueue(
      txn,
      clientUuid: purchaseUuid,
      entityType: 'warehouse_purchase',
      entityId: purchaseId,
      httpMethod: 'POST',
      endpoint: '/api/v1/trips/${input.tripId}/warehouse-purchases',
      payload: {
        'client_uuid': purchaseUuid,
        'trip_id': input.tripId,
        'warehouse_id': input.warehouseId,
        'source_type': input.sourceType,
        'total_cost': totalCost,
      },
      createdAt: nowIso,
    );

    final newUnpaid = totalCost - paidAmount;
    if (newUnpaid > 0) {
      await txn.rawUpdate(
        '''
        UPDATE warehouses
        SET payable_balance = payable_balance + ?, updated_at = ?
        WHERE id = ?
        ''',
        [newUnpaid, nowIso, input.warehouseId],
      );
    }

    if (totalObligation > 0 && input.acknowledgeArrearsOverride) {
      await txn.insert('audit_logs', {
        'actor_id': session.userId ?? 1,
        'action': 'warehouse_obligation_override',
        'target_type': 'warehouse_purchase',
        'target_id': purchaseId,
        'reason':
            'Lanjut pembelian baru saat gudang memiliki tunggakan $totalObligation',
        'before_json': jsonEncode({
          'warehouse_id': input.warehouseId,
          'warehouse_name': warehouseName,
          'unpaid_obligation': totalObligation,
        }),
        'after_json': jsonEncode({
          'purchase_id': purchaseId,
          'total_cost': totalCost,
          'payment_status': input.paymentStatus,
        }),
        'device_id': session.deviceId,
        'created_at': nowIso,
      });
    }

    for (final item in input.items) {
      final qtyPak = item.qtyPakTotal;
      final balOnlyRemainder = qtyPak % item.pakPerBal;
      final balCount = qtyPak ~/ item.pakPerBal;

      final balRows = await txn.rawQuery(
        '''
        SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS saldo
        FROM stock_mutations
        WHERE trip_id = ? AND product_id = ? AND vehicle_id = ?
        ''',
        [input.tripId, item.productId, item.vehicleId],
      );
      final oldQty = (balRows.first['saldo'] as int?) ?? 0;

      final lastCostRows = await txn.query(
        'stock_mutations',
        columns: ['unit_cost_pak'],
        where:
            "trip_id = ? AND product_id = ? AND vehicle_id = ? AND direction = 'in' AND unit_cost_pak IS NOT NULL",
        whereArgs: [input.tripId, item.productId, item.vehicleId],
        orderBy: 'id DESC',
        limit: 1,
      );
      final oldHpp = lastCostRows.isNotEmpty
          ? (lastCostRows.first['unit_cost_pak'] as int?) ?? 0
          : 0;

      final newHpp = computeMovingAverageCost(
        oldQty: oldQty,
        oldHpp: oldHpp,
        addQty: qtyPak,
        addCost: item.unitCostPak,
      );

      await txn.insert('warehouse_purchase_items', {
        'purchase_id': purchaseId,
        'product_id': item.productId,
        'vehicle_id': item.vehicleId,
        'qty_bal': balCount,
        'qty_pak_remainder': balOnlyRemainder,
        'qty_pak_total': qtyPak,
        'unit_cost_pak': item.unitCostPak,
        'subtotal_cost': item.subtotalCost,
      });

      // Unique client_uuid per stock_mutation row; BS redemption never enters normal stock.
      await txn.insert('stock_mutations', {
        'client_uuid': const Uuid().v4(),
        'trip_id': input.tripId,
        'product_id': item.productId,
        'vehicle_id': item.vehicleId,
        'direction': 'in',
        'type': 'purchase_in',
        'qty_pak': qtyPak,
        'unit_cost_pak': newHpp,
        'reference_type': 'warehouse_purchase',
        'reference_id': purchaseId,
        'reason': input.sourceType == 'ocr'
            ? 'Pembelian gudang (OCR)'
            : 'Pembelian gudang manual',
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
      });
    }

    return purchaseId;
  }
}

final purchaseRepositoryProvider = Provider<PurchaseRepository>((ref) {
  return LocalPurchaseRepository(ref.watch(databaseServiceProvider));
});
