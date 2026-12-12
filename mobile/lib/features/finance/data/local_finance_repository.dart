import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/local_schema.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../../../core/hardware/product_photo_helper.dart';
import '../../../core/network/dio_client.dart';
import '../domain/finance_entities.dart';
import '../domain/finance_repository.dart';
import 'sync_payload_hydrator.dart';

class LocalFinanceRepository implements FinanceRepository {
  LocalFinanceRepository(this._dbService, this._dioClient);

  final DatabaseService _dbService;
  final DioClient _dioClient;

  /// Topological parent-first table order so backup/restore obeys all FKs.
  static const List<String> _orderedTables = [
    'users',
    'warehouses',
    'products',
    'bs_categories',
    'vehicles',
    'stores',
    'store_product_prices',
    'trips',
    'trip_vehicles',
    'warehouse_purchases',
    'warehouse_purchase_items',
    'stock_mutations',
    'stock_transfers',
    'store_visits',
    'invoices',
    'invoice_items',
    'invoice_item_allocations',
    'bs_returns',
    'bs_return_items',
    'store_deposit_mutations',
    'payments',
    'trip_expenses',
    'audit_logs',
    'product_aliases',
    'ocr_drafts',
    'trip_closings',
    'sync_server_receipts',
    'sync_queue',
  ];

  static const Set<String> _requiredBackupTables = {
    'users',
    'warehouses',
    'products',
    'bs_categories',
    'vehicles',
    'stores',
    'trips',
    'invoices',
    'payments',
    'stock_mutations',
  };

  Future<LocalSessionRecord> _assertBos() async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated || !session.isBos) {
      throw const FinanceValidationException(
        'Akses ditolak. Fitur ini khusus untuk Bos.',
      );
    }
    return session;
  }

  Future<LocalSessionRecord> _assertBosPrimaryWriter() async {
    final session = await _assertBos();
    if (!session.isPrimaryWriter) {
      throw const FinanceValidationException(
        'Perangkat ini dalam Mode Lihat. Perubahan keuangan dan penutupan trip hanya dari HP Utama.',
      );
    }
    return session;
  }

  @override
  Future<List<BankTransferItem>> getBankTransfers({
    required String statusFilter,
  }) async {
    await _assertBos();
    final db = await _dbService.database;
    final dbStatus = switch (statusFilter) {
      'Disetujui' => 'confirmed',
      'Ditolak' => 'rejected',
      _ => 'pending',
    };

    final rows = await db.rawQuery(
      '''
      SELECT p.id AS payment_id, p.trip_id, p.store_id, p.invoice_id,
             p.payment_scope, p.amount, p.validation_status, p.created_at,
             t.trip_code, t.status AS trip_status,
             s.code AS store_code, s.name AS store_name,
             i.invoice_no, i.net_payable, i.paid_amount
      FROM payments p
      INNER JOIN trips t ON t.id = p.trip_id
      INNER JOIN stores s ON s.id = p.store_id
      INNER JOIN invoices i ON i.id = p.invoice_id
      WHERE p.method = 'bank_transfer'
        AND p.validation_status = ?
      ORDER BY p.id DESC
      ''',
      [dbStatus],
    );

    return rows.map((r) {
      return BankTransferItem(
        paymentId: r['payment_id'] as int,
        tripId: r['trip_id'] as int,
        tripCode: r['trip_code'] as String,
        tripStatus: r['trip_status'] as String,
        storeId: r['store_id'] as int,
        storeCode: r['store_code'] as String,
        storeName: r['store_name'] as String,
        invoiceId: r['invoice_id'] as int,
        invoiceNo: r['invoice_no'] as String,
        invoiceNetPayable: r['net_payable'] as int,
        invoicePaidAmount: (r['paid_amount'] as int?) ?? 0,
        paymentScope: r['payment_scope'] as String,
        amount: r['amount'] as int,
        validationStatus: r['validation_status'] as String,
        createdAt: r['created_at'] as String,
      );
    }).toList();
  }

  @override
  Future<void> approveBankTransfer({
    required int paymentId,
    String? collisionResolution,
    String? collisionReason,
  }) async {
    final session = await _assertBosPrimaryWriter();
    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final pRows = await txn.rawQuery(
        '''
        SELECT p.*, i.invoice_no, i.net_payable, i.paid_amount,
               i.payment_status AS inv_payment_status, i.due_date,
               s.name AS store_name, s.deposit_balance
        FROM payments p
        INNER JOIN invoices i ON i.id = p.invoice_id
        INNER JOIN stores s ON s.id = p.store_id
        WHERE p.id = ?
        LIMIT 1
        ''',
        [paymentId],
      );
      if (pRows.isEmpty) {
        throw const FinanceValidationException('Data transfer tidak ditemukan.');
      }
      final row = pRows.first;
      if (row['method'] != 'bank_transfer') {
        throw const FinanceValidationException(
          'Pembayaran ini bukan transfer bank.',
        );
      }
      if (row['validation_status'] != 'pending') {
        throw const FinanceValidationException(
          'Transfer ini sudah divalidasi sebelumnya.',
        );
      }

      final invoiceId = row['invoice_id'] as int;
      final storeId = row['store_id'] as int;
      final transferTripId = row['trip_id'] as int;
      final invoiceNo = row['invoice_no'] as String;
      final storeName = row['store_name'] as String;
      final transferAmount = row['amount'] as int;
      final netPayable = row['net_payable'] as int;
      final oldPaid = (row['paid_amount'] as int?) ?? 0;
      final oldDeposit = (row['deposit_balance'] as int?) ?? 0;

      final over = (oldPaid + transferAmount) - netPayable;
      final excessAmount = over > 0 ? math.min(transferAmount, over) : 0;

      if (excessAmount > 0 && collisionResolution == null) {
        throw TransferCollisionException(
          paymentId: paymentId,
          invoiceNo: invoiceNo,
          storeName: storeName,
          transferAmount: transferAmount,
          invoiceNetPayable: netPayable,
          invoicePaidAmount: oldPaid,
          excessAmount: excessAmount,
        );
      }

      if (excessAmount > 0 &&
          (collisionReason == null || collisionReason.trim().isEmpty)) {
        throw const FinanceValidationException(
          'Alasan penyelesaian kelebihan bayar wajib diisi.',
        );
      }

      final appliedToInvoice = transferAmount - excessAmount;
      final newPaid = oldPaid + appliedToInvoice;
      final newInvStatus = newPaid >= netPayable ? 'paid' : 'partial';

      await txn.update(
        'payments',
        {'validation_status': 'confirmed'},
        where: 'id = ?',
        whereArgs: [paymentId],
      );

      await txn.update(
        'invoices',
        {
          'paid_amount': newPaid,
          'payment_status': newInvStatus,
          'due_date': newInvStatus == 'paid' ? null : row['due_date'],
        },
        where: 'id = ?',
        whereArgs: [invoiceId],
      );

      if (excessAmount > 0) {
        final trimmedReason = collisionReason!.trim();
        if (collisionResolution == 'store_deposit') {
          await txn.insert('store_deposit_mutations', {
            'client_uuid': const Uuid().v4(),
            'store_id': storeId,
            'trip_id': transferTripId,
            'direction': 'credit',
            'amount': excessAmount,
            'reference_type': 'transfer_collision_deposit',
            'reference_id': paymentId,
            'created_at': nowIso,
          });
          await txn.update(
            'stores',
            {
              'deposit_balance': oldDeposit + excessAmount,
              'updated_at': nowIso,
            },
            where: 'id = ?',
            whereArgs: [storeId],
          );
        } else if (collisionResolution == 'cash_refund') {
          final openTripRows = await txn.query(
            'trips',
            columns: ['id'],
            where: "status IN ('prep', 'active')",
            orderBy: 'id DESC',
            limit: 1,
          );
          final refundTripId = openTripRows.isNotEmpty
              ? openTripRows.first['id'] as int
              : transferTripId;

          await txn.insert('payments', {
            'client_uuid': const Uuid().v4(),
            'trip_id': refundTripId,
            'store_id': storeId,
            'visit_id': row['visit_id'],
            'invoice_id': invoiceId,
            'method': 'cash',
            'payment_scope': 'old_receivable',
            'amount': -excessAmount,
            'cash_received': 0,
            'change_amount': excessAmount,
            'validation_status': 'confirmed',
            'created_by': session.userId ?? 1,
            'created_at': nowIso,
          });
        } else {
          throw const FinanceValidationException(
            'Pilihan penyelesaian bentrok pembayaran tidak valid.',
          );
        }

        await txn.insert('audit_logs', {
          'actor_id': session.userId ?? 1,
          'action': 'transfer_collision_resolve',
          'target_type': 'payment',
          'target_id': paymentId,
          'reason': trimmedReason,
          'before_json': jsonEncode({
            'invoice_no': invoiceNo,
            'old_paid_amount': oldPaid,
            'transfer_amount': transferAmount,
            'excess_amount': excessAmount,
          }),
          'after_json': jsonEncode({
            'resolution': collisionResolution,
            'new_paid_amount': newPaid,
            'excess_amount': excessAmount,
          }),
          'device_id': session.deviceId,
          'created_at': nowIso,
        });
      } else {
        await txn.insert('audit_logs', {
          'actor_id': session.userId ?? 1,
          'action': 'bank_transfer_approve',
          'target_type': 'payment',
          'target_id': paymentId,
          'reason': 'Transfer disetujui untuk nota $invoiceNo ($storeName)',
          'before_json': jsonEncode({'paid_amount': oldPaid}),
          'after_json': jsonEncode({'paid_amount': newPaid}),
          'device_id': session.deviceId,
          'created_at': nowIso,
        });
      }

      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'bank_transfer_approve',
        entityId: paymentId,
        httpMethod: 'POST',
        endpoint: '/api/v1/payments/$paymentId/approve-transfer',
        payload: {
          'payment_id': paymentId,
          'invoice_id': invoiceId,
          'collision_resolution': collisionResolution,
          'excess_amount': excessAmount,
          'reason': collisionReason?.trim(),
        },
      );
    });
  }

  @override
  Future<void> rejectBankTransfer({
    required int paymentId,
    required String reason,
  }) async {
    final session = await _assertBosPrimaryWriter();
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const FinanceValidationException(
        'Alasan penolakan transfer wajib diisi.',
      );
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final rows = await txn.query(
        'payments',
        where: 'id = ?',
        whereArgs: [paymentId],
        limit: 1,
      );
      if (rows.isEmpty || rows.first['method'] != 'bank_transfer') {
        throw const FinanceValidationException('Data transfer tidak ditemukan.');
      }
      if (rows.first['validation_status'] != 'pending') {
        throw const FinanceValidationException(
          'Transfer ini sudah divalidasi sebelumnya.',
        );
      }

      await txn.update(
        'payments',
        {'validation_status': 'rejected'},
        where: 'id = ?',
        whereArgs: [paymentId],
      );

      await txn.insert('audit_logs', {
        'actor_id': session.userId ?? 1,
        'action': 'bank_transfer_reject',
        'target_type': 'payment',
        'target_id': paymentId,
        'reason': trimmedReason,
        'before_json': jsonEncode({'validation_status': 'pending'}),
        'after_json': jsonEncode({'validation_status': 'rejected'}),
        'device_id': session.deviceId,
        'created_at': nowIso,
      });

      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'bank_transfer_reject',
        entityId: paymentId,
        httpMethod: 'POST',
        endpoint: '/api/v1/payments/$paymentId/reject-transfer',
        payload: {'payment_id': paymentId, 'reason': trimmedReason},
      );
    });
  }

  Future<List<BsWarehouseRecapGroup>> _queryBsRecapForTrip(
    DatabaseExecutor db,
    int tripId,
  ) async {
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(bri.warehouse_id, bc.default_warehouse_id) AS warehouse_id,
             COALESCE(w.name, 'Gudang Belum Ditentukan') AS warehouse_name,
             bc.name AS category_name,
             SUM(bri.qty_pak) AS qty_pak,
             SUM(bri.subtotal_value) AS total_value
      FROM bs_return_items bri
      INNER JOIN bs_returns br ON br.id = bri.bs_return_id
      INNER JOIN bs_categories bc ON bc.id = bri.bs_category_id
      LEFT JOIN warehouses w ON w.id = COALESCE(bri.warehouse_id, bc.default_warehouse_id)
      WHERE br.trip_id = ?
      GROUP BY COALESCE(bri.warehouse_id, bc.default_warehouse_id),
               COALESCE(w.name, 'Gudang Belum Ditentukan'),
               bc.name
      ORDER BY warehouse_name ASC, category_name ASC
      ''',
      [tripId],
    );

    final byWarehouse = <String, List<Map<String, Object?>>>{};
    for (final r in rows) {
      final whKey = '${r['warehouse_id'] ?? -1}|${r['warehouse_name']}';
      byWarehouse.putIfAbsent(whKey, () => []).add(r);
    }

    return byWarehouse.values.map((groupRows) {
      final first = groupRows.first;
      var totalPak = 0;
      var totalValue = 0;
      final cats = <BsCategoryRecapLine>[];
      for (final r in groupRows) {
        final pak = (r['qty_pak'] as int?) ?? 0;
        final val = (r['total_value'] as int?) ?? 0;
        totalPak += pak;
        totalValue += val;
        cats.add(
          BsCategoryRecapLine(
            categoryName: r['category_name'] as String,
            qtyPak: pak,
            totalValue: val,
          ),
        );
      }
      return BsWarehouseRecapGroup(
        warehouseId: first['warehouse_id'] as int?,
        warehouseName: first['warehouse_name'] as String,
        totalQtyPak: totalPak,
        totalValue: totalValue,
        categories: cats,
      );
    }).toList();
  }

  Future<List<BsDetailedItemLine>> _queryBsDetailedItems(
    DatabaseExecutor db,
    int tripId,
  ) async {
    final rows = await db.rawQuery(
      '''
      SELECT bri.product_id,
             p.code AS product_code,
             COALESCE(p.name, 'Umum / Non-Produk') AS product_name,
             p.pak_per_bal,
             bc.name AS category_name,
             COALESCE(w.name, 'Gudang Belum Ditentukan') AS warehouse_name,
             COALESCE(s.name, 'Toko') AS store_name,
             bri.qty_pak,
             bri.subtotal_value,
             bri.notes
      FROM bs_return_items bri
      INNER JOIN bs_returns br ON br.id = bri.bs_return_id
      INNER JOIN bs_categories bc ON bc.id = bri.bs_category_id
      LEFT JOIN stores s ON s.id = br.store_id
      LEFT JOIN products p ON p.id = bri.product_id
      LEFT JOIN warehouses w ON w.id = COALESCE(bri.warehouse_id, bc.default_warehouse_id, p.warehouse_id)
      WHERE br.trip_id = ?
      ORDER BY CASE WHEN p.pak_per_bal IS NULL THEN 1 ELSE 0 END ASC,
               p.pak_per_bal ASC,
               product_name ASC,
               bc.name ASC
      ''',
      [tripId],
    );

    return rows.map((r) {
      return BsDetailedItemLine(
        productId: r['product_id'] as int?,
        productCode: r['product_code'] as String?,
        productName: r['product_name'] as String,
        pakPerBal: r['pak_per_bal'] as int?,
        categoryName: r['category_name'] as String,
        warehouseName: r['warehouse_name'] as String,
        storeName: r['store_name'] as String,
        qtyPak: (r['qty_pak'] as int?) ?? 0,
        totalValue: (r['subtotal_value'] as int?) ?? 0,
        notes: r['notes'] as String?,
      );
    }).toList();
  }

  Future<List<StoreDebtSummaryLine>> _queryStoreDebts(
    DatabaseExecutor db,
    int tripId,
  ) async {
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await db.rawQuery(
      '''
      SELECT s.id AS store_id,
             s.code AS store_code,
             s.name AS store_name,
             COUNT(i.id) AS unpaid_count,
             SUM(CASE WHEN i.trip_id = ? AND i.net_payable > i.paid_amount
                      THEN i.net_payable - i.paid_amount ELSE 0 END) AS trip_new_debt,
             SUM(CASE WHEN i.net_payable > i.paid_amount
                      THEN i.net_payable - i.paid_amount ELSE 0 END) AS total_debt,
             SUM(CASE WHEN i.net_payable > i.paid_amount
                           AND i.due_date IS NOT NULL
                           AND TRIM(i.due_date) != ''
                           AND i.due_date <= ?
                      THEN i.net_payable - i.paid_amount ELSE 0 END) AS overdue_debt,
             MIN(CASE WHEN i.due_date IS NOT NULL AND TRIM(i.due_date) != ''
                      THEN i.due_date ELSE NULL END) AS nearest_due_date
      FROM invoices i
      INNER JOIN stores s ON s.id = i.store_id
      WHERE i.net_payable > i.paid_amount
      GROUP BY s.id, s.code, s.name
      HAVING total_debt > 0
      ORDER BY overdue_debt DESC, total_debt DESC, s.name ASC
      ''',
      [tripId, todayStr],
    );

    return rows.map((r) {
      return StoreDebtSummaryLine(
        storeId: r['store_id'] as int,
        storeCode: r['store_code'] as String,
        storeName: r['store_name'] as String,
        unpaidInvoiceCount: (r['unpaid_count'] as int?) ?? 0,
        tripNewDebt: (r['trip_new_debt'] as int?) ?? 0,
        totalOutstandingDebt: (r['total_debt'] as int?) ?? 0,
        overdueDebt: (r['overdue_debt'] as int?) ?? 0,
        nearestDueDate: r['nearest_due_date'] as String?,
      );
    }).toList();
  }

  Future<List<RemainingTripStockItem>> _queryRemainingTripStock(
    DatabaseExecutor db,
    int tripId,
  ) async {
    final tvRows = await db.rawQuery(
      '''
      SELECT tv.vehicle_id, v.code AS vehicle_code, v.name AS vehicle_name
      FROM trip_vehicles tv
      INNER JOIN vehicles v ON v.id = tv.vehicle_id
      WHERE tv.trip_id = ?
      ORDER BY tv.deduction_priority ASC
      ''',
      [tripId],
    );
    if (tvRows.isEmpty) return const [];

    final balRows = await db.rawQuery(
      '''
      SELECT m.product_id,
             m.vehicle_id,
             SUM(CASE WHEN m.direction = 'in' THEN m.qty_pak ELSE -m.qty_pak END) AS saldo
      FROM stock_mutations m
      WHERE m.trip_id = ?
      GROUP BY m.product_id, m.vehicle_id
      HAVING saldo > 0
      ''',
      [tripId],
    );
    if (balRows.isEmpty) return const [];

    final saldoMap = <(int, int), int>{};
    final productIds = <int>{};
    for (final r in balRows) {
      final pid = r['product_id'] as int;
      final vid = r['vehicle_id'] as int;
      final saldo = (r['saldo'] as int?) ?? 0;
      if (saldo > 0) {
        saldoMap[(pid, vid)] = saldo;
        productIds.add(pid);
      }
    }
    if (productIds.isEmpty) return const [];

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
    final costMap = <(int, int), int>{
      for (final c in costRows)
        if (c['unit_cost_pak'] != null)
          (c['product_id'] as int, c['vehicle_id'] as int):
              c['unit_cost_pak'] as int,
    };

    final placeholders = List.filled(productIds.length, '?').join(',');
    final pRows = await db.rawQuery(
      '''
      SELECT id, code, name, pak_per_bal, default_modal_pak
      FROM products
      WHERE id IN ($placeholders)
      ORDER BY name ASC
      ''',
      productIds.toList(),
    );

    final result = <RemainingTripStockItem>[];
    for (final p in pRows) {
      final pid = p['id'] as int;
      final defaultModal = (p['default_modal_pak'] as int?) ?? 0;
      var totalQty = 0;
      var totalHppVal = 0;
      final breakdown = <RemainingVehicleQty>[];

      for (final tv in tvRows) {
        final vid = tv['vehicle_id'] as int;
        final qty = saldoMap[(pid, vid)] ?? 0;
        if (qty > 0) {
          totalQty += qty;
          final cost = costMap[(pid, vid)] ?? defaultModal;
          totalHppVal += qty * cost;
          breakdown.add(
            RemainingVehicleQty(
              vehicleId: vid,
              vehicleCode: tv['vehicle_code'] as String,
              vehicleName: tv['vehicle_name'] as String,
              qtyPak: qty,
            ),
          );
        }
      }
      if (totalQty > 0) {
        result.add(
          RemainingTripStockItem(
            productId: pid,
            productCode: p['code'] as String,
            productName: p['name'] as String,
            pakPerBal: (p['pak_per_bal'] as int?) ?? 1,
            totalQtyPak: totalQty,
            hppValueTotal: totalHppVal,
            vehicleBreakdown: breakdown,
          ),
        );
      }
    }
    return result;
  }

  Future<TripReconciliationReport> _computeLiveReport(
    DatabaseExecutor db,
    Map<String, Object?> tripRow,
  ) async {
    final tripId = tripRow['id'] as int;
    final openingCash = (tripRow['opening_cash'] as int?) ?? 0;

    final newCashRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE trip_id = ? AND method = 'cash' AND payment_scope = 'new_invoice' AND validation_status = 'confirmed'
      ''',
      [tripId],
    );
    final oldCashRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE trip_id = ? AND method = 'cash' AND payment_scope = 'old_receivable' AND validation_status = 'confirmed'
      ''',
      [tripId],
    );
    final expRow = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS total FROM trip_expenses WHERE trip_id = ?',
      [tripId],
    );
    final revRow = await db.rawQuery(
      'SELECT COALESCE(SUM(gross_total), 0) AS total FROM invoices WHERE trip_id = ?',
      [tripId],
    );
    final hppRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(iia.qty_pak * COALESCE(iia.unit_cost_pak, p.default_modal_pak, 0)), 0) AS total
      FROM invoice_item_allocations iia
      INNER JOIN invoice_items ii ON ii.id = iia.invoice_item_id
      INNER JOIN invoices i ON i.id = ii.invoice_id
      INNER JOIN products p ON p.id = ii.product_id
      WHERE i.trip_id = ?
      ''',
      [tripId],
    );
    final bsVarRow = await db.rawQuery(
      'SELECT COALESCE(SUM(bs_variance), 0) AS total FROM warehouse_purchases WHERE trip_id = ?',
      [tripId],
    );
    final bsRetRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(br.total_bs_value), 0) AS total_val,
             COALESCE((
               SELECT SUM(bri.qty_pak)
               FROM bs_return_items bri
               INNER JOIN bs_returns br2 ON br2.id = bri.bs_return_id
               WHERE br2.trip_id = ?
             ), 0) AS total_qty
      FROM bs_returns br
      WHERE br.trip_id = ?
      ''',
      [tripId, tripId],
    );
    final dmgRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(qty_pak * COALESCE(unit_cost_pak, 0)), 0) AS total
      FROM stock_mutations
      WHERE trip_id = ? AND type = 'transit_damage'
      ''',
      [tripId],
    );
    final pendingTransferRow = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt, COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE trip_id = ? AND method = 'bank_transfer' AND validation_status = 'pending'
      ''',
      [tripId],
    );
    final confirmedTransferRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE trip_id = ? AND method = 'bank_transfer' AND validation_status = 'confirmed'
      ''',
      [tripId],
    );
    final pendingSyncRow = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM sync_queue WHERE status IN ('pending', 'failed', 'syncing')",
    );

    final cashNew = (newCashRow.first['total'] as int?) ?? 0;
    final cashOld = (oldCashRow.first['total'] as int?) ?? 0;
    final expenses = (expRow.first['total'] as int?) ?? 0;
    final kasSetor = openingCash + cashNew + cashOld - expenses;

    final grossRevenue = (revRow.first['total'] as int?) ?? 0;
    final totalHpp = (hppRow.first['total'] as int?) ?? 0;
    final grossProfit = grossRevenue - totalHpp;
    final bsVariance = (bsVarRow.first['total'] as int?) ?? 0;
    final totalBsRet = (bsRetRow.first['total_val'] as int?) ?? 0;
    final totalBsQty = (bsRetRow.first['total_qty'] as int?) ?? 0;
    final dmgCost = (dmgRow.first['total'] as int?) ?? 0;
    final netProfit = grossProfit + bsVariance - expenses;

    final bsRecap = await _queryBsRecapForTrip(db, tripId);
    final bsDetailed = await _queryBsDetailedItems(db, tripId);
    final storeDebts = await _queryStoreDebts(db, tripId);
    final remainingStocks = await _queryRemainingTripStock(db, tripId);

    return TripReconciliationReport(
      tripId: tripId,
      tripCode: tripRow['trip_code'] as String,
      tripStatus: tripRow['status'] as String,
      openingCash: openingCash,
      cashNewInvoices: cashNew,
      cashOldReceivables: cashOld,
      totalExpenses: expenses,
      kasWajibSetor: kasSetor,
      grossRevenue: grossRevenue,
      totalHpp: totalHpp,
      grossProfit: grossProfit,
      bsVarianceTotal: bsVariance,
      totalBsQtyPak: totalBsQty,
      totalBsReturnValue: totalBsRet,
      transitDamageCost: dmgCost,
      crewCommission: 0,
      netProfit: netProfit,
      pendingTransferCount: (pendingTransferRow.first['cnt'] as int?) ?? 0,
      pendingTransferTotal: (pendingTransferRow.first['total'] as int?) ?? 0,
      confirmedTransferTotal:
          (confirmedTransferRow.first['total'] as int?) ?? 0,
      pendingSyncCount: (pendingSyncRow.first['cnt'] as int?) ?? 0,
      closedAt: tripRow['closed_at'] as String?,
      isSnapshotLocked: false,
      bsRecap: bsRecap,
      bsDetailedItems: bsDetailed,
      storeDebts: storeDebts,
      remainingStocks: remainingStocks,
    );
  }

  @override
  Future<TripReconciliationReport> getTripReconciliation(int tripId) async {
    await _assertBos();
    final db = await _dbService.database;
    final tripRows = await db.query(
      'trips',
      where: 'id = ?',
      whereArgs: [tripId],
      limit: 1,
    );
    if (tripRows.isEmpty) {
      throw const FinanceValidationException('Perjalanan tidak ditemukan.');
    }
    final tripRow = tripRows.first;

    if (tripRow['status'] == 'closed') {
      final snapRows = await db.query(
        'trip_closings',
        where: 'trip_id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (snapRows.isNotEmpty) {
        final s = snapRows.first;
        final pendingTransferRow = await db.rawQuery(
          '''
          SELECT COUNT(*) AS cnt, COALESCE(SUM(amount), 0) AS total
          FROM payments
          WHERE trip_id = ? AND method = 'bank_transfer' AND validation_status = 'pending'
          ''',
          [tripId],
        );
        final confirmedTransferRow = await db.rawQuery(
          '''
          SELECT COALESCE(SUM(amount), 0) AS total
          FROM payments
          WHERE trip_id = ? AND method = 'bank_transfer' AND validation_status = 'confirmed'
          ''',
          [tripId],
        );
        final pendingSyncRow = await db.rawQuery(
          "SELECT COUNT(*) AS cnt FROM sync_queue WHERE status IN ('pending', 'failed', 'syncing')",
        );
        final bsList =
            (jsonDecode((s['bs_recap_json'] as String?) ?? '[]') as List<dynamic>)
                .map(
                  (e) => BsWarehouseRecapGroup.fromJson(
                    e as Map<String, dynamic>,
                  ),
                )
                .toList();
        final dmgRow = await db.rawQuery(
          '''
          SELECT COALESCE(SUM(qty_pak * COALESCE(unit_cost_pak, 0)), 0) AS total
          FROM stock_mutations
          WHERE trip_id = ? AND type = 'transit_damage'
          ''',
          [tripId],
        );
        final bsRetRow = await db.rawQuery(
          '''
          SELECT COALESCE(SUM(br.total_bs_value), 0) AS total_val,
                 COALESCE((
                   SELECT SUM(bri.qty_pak)
                   FROM bs_return_items bri
                   INNER JOIN bs_returns br2 ON br2.id = bri.bs_return_id
                   WHERE br2.trip_id = ?
                 ), 0) AS total_qty
          FROM bs_returns br
          WHERE br.trip_id = ?
          ''',
          [tripId, tripId],
        );
        final bsDetailed = await _queryBsDetailedItems(db, tripId);
        final remainingStocks = await _queryRemainingTripStock(db, tripId);

        List<StoreDebtSummaryLine>? snapshotDebts;
        final auditRows = await db.query(
          'audit_logs',
          columns: ['after_json'],
          where: "action = 'trip_close' AND target_type = 'trip' AND target_id = ?",
          whereArgs: [tripId],
          orderBy: 'id DESC',
          limit: 1,
        );
        if (auditRows.isNotEmpty) {
          final rawAfter = auditRows.first['after_json'] as String?;
          if (rawAfter != null && rawAfter.isNotEmpty) {
            try {
              final decoded = jsonDecode(rawAfter) as Map<String, dynamic>;
              final debtsList = decoded['store_debts'] as List<dynamic>?;
              if (debtsList != null) {
                snapshotDebts = debtsList
                    .whereType<Map<String, dynamic>>()
                    .map(StoreDebtSummaryLine.fromJson)
                    .toList();
              }
            } catch (_) {}
          }
        }
        snapshotDebts ??= await _queryStoreDebts(db, tripId);

        return TripReconciliationReport(
          tripId: tripId,
          tripCode: tripRow['trip_code'] as String,
          tripStatus: 'closed',
          openingCash: s['opening_cash'] as int,
          cashNewInvoices: s['cash_new_invoices'] as int,
          cashOldReceivables: s['cash_old_receivables'] as int,
          totalExpenses: s['total_expenses'] as int,
          kasWajibSetor: s['kas_wajib_setor'] as int,
          grossRevenue: s['gross_revenue'] as int,
          totalHpp: s['total_hpp'] as int,
          grossProfit: s['gross_profit'] as int,
          bsVarianceTotal: s['bs_variance_total'] as int,
          totalBsQtyPak: (bsRetRow.first['total_qty'] as int?) ?? 0,
          totalBsReturnValue: (bsRetRow.first['total_val'] as int?) ?? 0,
          transitDamageCost: (dmgRow.first['total'] as int?) ?? 0,
          crewCommission: s['crew_commission'] as int,
          netProfit: s['net_profit'] as int,
          reconciliationNote: s['reconciliation_note'] as String?,
          pendingTransferCount:
              (pendingTransferRow.first['cnt'] as int?) ?? 0,
          pendingTransferTotal:
              (pendingTransferRow.first['total'] as int?) ?? 0,
          confirmedTransferTotal:
              (confirmedTransferRow.first['total'] as int?) ?? 0,
          pendingSyncCount: (pendingSyncRow.first['cnt'] as int?) ?? 0,
          closedAt: s['closed_at'] as String?,
          isSnapshotLocked: true,
          bsRecap: bsList,
          bsDetailedItems: bsDetailed,
          storeDebts: snapshotDebts,
          remainingStocks: remainingStocks,
        );
      }
    }

    return _computeLiveReport(db, tripRow);
  }

  @override
  Future<void> closeTrip({
    required int tripId,
    required int crewCommission,
    String? reconciliationNote,
  }) async {
    final session = await _assertBosPrimaryWriter();
    if (crewCommission < 0) {
      throw const FinanceValidationException(
        'Komisi kru tidak boleh bernilai negatif.',
      );
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();
    final note = reconciliationNote?.trim().isEmpty == true
        ? null
        : reconciliationNote?.trim();

    await db.transaction((txn) async {
      final tripRows = await txn.query(
        'trips',
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (tripRows.isEmpty) {
        throw const FinanceValidationException('Perjalanan tidak ditemukan.');
      }
      final tripRow = tripRows.first;
      if (tripRow['status'] == 'closed') {
        throw const FinanceValidationException(
          'Perjalanan ini sudah ditutup dan terkunci permanen.',
        );
      }

      final live = await _computeLiveReport(txn, tripRow);
      final netProfit =
          live.grossProfit +
          live.bsVarianceTotal -
          live.totalExpenses -
          crewCommission;
      final bsJson = jsonEncode(live.bsRecap.map((b) => b.toJson()).toList());

      final closingUuid = const Uuid().v4();
      final closingId = await txn.insert('trip_closings', {
        'client_uuid': closingUuid,
        'trip_id': tripId,
        'opening_cash': live.openingCash,
        'cash_new_invoices': live.cashNewInvoices,
        'cash_old_receivables': live.cashOldReceivables,
        'total_expenses': live.totalExpenses,
        'kas_wajib_setor': live.kasWajibSetor,
        'gross_revenue': live.grossRevenue,
        'total_hpp': live.totalHpp,
        'gross_profit': live.grossProfit,
        'bs_variance_total': live.bsVarianceTotal,
        'crew_commission': crewCommission,
        'net_profit': netProfit,
        'reconciliation_note': note,
        'bs_recap_json': bsJson,
        'closed_by': session.userId ?? 1,
        'closed_at': nowIso,
      });

      await txn.update(
        'trips',
        {
          'status': 'closed',
          'closed_at': nowIso,
          'updated_at': nowIso,
        },
        where: 'id = ?',
        whereArgs: [tripId],
      );

      await txn.insert('audit_logs', {
        'actor_id': session.userId ?? 1,
        'action': 'trip_close',
        'target_type': 'trip',
        'target_id': tripId,
        'reason': note ?? 'Penutupan perjalanan ${live.tripCode}',
        'before_json': jsonEncode({'status': live.tripStatus}),
        'after_json': jsonEncode({
          'status': 'closed',
          'kas_wajib_setor': live.kasWajibSetor,
          'crew_commission': crewCommission,
          'net_profit': netProfit,
          'total_bs_qty_pak': live.totalBsQtyPak,
          'total_bs_value': live.totalBsReturnValue,
          'total_store_debt': live.totalStoreDebtOutstanding,
          'total_remaining_pak': live.totalRemainingPak,
          'store_debts': live.storeDebts.map((d) => d.toJson()).toList(),
        }),
        'device_id': session.deviceId,
        'created_at': nowIso,
      });

      await SyncQueueWriter.enqueue(
        txn,
        clientUuid: closingUuid,
        entityType: 'trip_close',
        entityId: closingId,
        httpMethod: 'POST',
        endpoint: '/api/v1/trips/$tripId/close',
        payload: {
          'client_uuid': closingUuid,
          'trip_id': tripId,
          'kas_wajib_setor': live.kasWajibSetor,
          'crew_commission': crewCommission,
          'net_profit': netProfit,
          'reconciliation_note': note,
        },
        createdAt: nowIso,
      );
    });
  }

  @override
  Future<List<ClosedTripSummaryItem>> getClosedTrips() async {
    await _assertBos();
    final db = await _dbService.database;
    final rows = await db.rawQuery('''
      SELECT t.id AS trip_id, t.trip_code, COALESCE(tc.closed_at, t.closed_at, t.updated_at) AS closed_at,
             COALESCE(tc.kas_wajib_setor, 0) AS kas_wajib_setor,
             COALESCE(tc.net_profit, 0) AS net_profit,
             COALESCE(tc.crew_commission, 0) AS crew_commission,
             COUNT(DISTINCT tv.vehicle_id) AS vehicle_count
      FROM trips t
      LEFT JOIN trip_closings tc ON tc.trip_id = t.id
      LEFT JOIN trip_vehicles tv ON tv.trip_id = t.id
      WHERE t.status = 'closed'
      GROUP BY t.id
      ORDER BY t.id DESC
    ''');

    return rows.map((r) {
      return ClosedTripSummaryItem(
        tripId: r['trip_id'] as int,
        tripCode: r['trip_code'] as String,
        closedAt: r['closed_at'] as String,
        kasWajibSetor: (r['kas_wajib_setor'] as int?) ?? 0,
        netProfit: (r['net_profit'] as int?) ?? 0,
        crewCommission: (r['crew_commission'] as int?) ?? 0,
        vehicleCount: (r['vehicle_count'] as int?) ?? 0,
      );
    }).toList();
  }

  @override
  Future<List<SyncQueueEntry>> getSyncQueue() async {
    final db = await _dbService.database;
    final rows = await db.query('sync_queue', orderBy: 'id DESC', limit: 200);
    return rows.map((r) {
      return SyncQueueEntry(
        id: r['id'] as int,
        clientUuid: r['client_uuid'] as String,
        entityType: r['entity_type'] as String,
        entityId: r['entity_id'] as int,
        httpMethod: r['http_method'] as String,
        endpoint: r['endpoint'] as String,
        status: r['status'] as String,
        retryCount: (r['retry_count'] as int?) ?? 0,
        lastError: r['last_error'] as String?,
        createdAt: r['created_at'] as String,
        syncedAt: r['synced_at'] as String?,
      );
    }).toList();
  }

  Future<bool> _sendIdempotentItem(
    Transaction txn,
    Map<String, Object?> item,
    String nowIso,
  ) async {
    final uuid = item['client_uuid'] as String;
    final existing = await txn.query(
      'sync_server_receipts',
      where: 'client_uuid = ?',
      whereArgs: [uuid],
      limit: 1,
    );

    final bool deduplicated;
    if (existing.isNotEmpty) {
      final prevCount = (existing.first['received_count'] as int?) ?? 1;
      await txn.update(
        'sync_server_receipts',
        {'received_count': prevCount + 1, 'last_received_at': nowIso},
        where: 'client_uuid = ?',
        whereArgs: [uuid],
      );
      deduplicated = true;
    } else {
      await txn.insert('sync_server_receipts', {
        'client_uuid': uuid,
        'entity_type': item['entity_type'] as String,
        'entity_id': item['entity_id'] as int,
        'received_count': 1,
        'first_received_at': nowIso,
        'last_received_at': nowIso,
      });
      deduplicated = false;
    }

    await txn.update(
      'sync_queue',
      {
        'status': 'synced',
        'last_error': null,
        'synced_at': nowIso,
      },
      where: 'id = ?',
      whereArgs: [item['id']],
    );

    return deduplicated;
  }

  @override
  Future<SyncRunResult> processSyncQueue() async {
    final session = await _dbService.getLocalSession();
    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    final pendingRows = await db.query(
      'sync_queue',
      where: "status IN ('pending', 'failed')",
      orderBy: 'id ASC',
    );
    if (pendingRows.isEmpty) {
      return const SyncRunResult(
        syncedCount: 0,
        deduplicatedCount: 0,
        failedCount: 0,
        message: 'Semua data sudah terkirim. Tidak ada antrean tertunda.',
      );
    }

    if (!session.isOnlineSimulated) {
      await db.transaction((txn) async {
        for (final row in pendingRows) {
          final retries = ((row['retry_count'] as int?) ?? 0) + 1;
          await txn.update(
            'sync_queue',
            {
              'status': 'failed',
              'retry_count': retries,
              'last_error':
                  'Tidak ada koneksi internet. Data tetap aman menunggu sinyal.',
            },
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      });
      return SyncRunResult(
        syncedCount: 0,
        deduplicatedCount: 0,
        failedCount: pendingRows.length,
        message:
            'Koneksi sedang Offline. ${pendingRows.length} data tetap aman di antrean.',
      );
    }

    final hasServerToken = session.authToken != null &&
        session.authToken!.isNotEmpty &&
        !session.authToken!.startsWith('local-token-');

    if (hasServerToken) {
      final operations = <Map<String, dynamic>>[];
      for (final row in pendingRows) {
        final hydrated = await SyncPayloadHydrator.hydrate(db, row);
        if (hydrated != null) {
          operations.add(hydrated);
        }
      }

      if (operations.isEmpty) {
        return const SyncRunResult(
          syncedCount: 0,
          deduplicatedCount: 0,
          failedCount: 0,
          message: 'Tidak ada muatan data yang perlu disinkronkan.',
        );
      }

      try {
        final response = await _dioClient.dio.post<Map<String, dynamic>>(
          '/sync/push',
          data: {'operations': operations},
        );
        final data = response.data?['data'] as Map<String, dynamic>?;
        final results = (data?['results'] as List?) ?? const [];

        var synced = 0;
        var deduped = 0;
        var failed = 0;

        await db.transaction((txn) async {
          for (final raw in results.whereType<Map>()) {
            final uuid = raw['client_uuid'] as String?;
            final status = raw['status'] as String?;
            final replay = raw['idempotent_replay'] == true;
            final msg = raw['message'] as String?;
            if (uuid == null) continue;

            final matchingRow = pendingRows.firstWhere(
              (r) => r['client_uuid'] == uuid,
              orElse: () => <String, Object?>{},
            );

            if (status == 'synced') {
              await txn.update(
                'sync_queue',
                {'status': 'synced', 'last_error': null, 'synced_at': nowIso},
                where: 'client_uuid = ?',
                whereArgs: [uuid],
              );
              if (matchingRow.isNotEmpty) {
                await txn.insert(
                  'sync_server_receipts',
                  {
                    'client_uuid': uuid,
                    'entity_type': matchingRow['entity_type'] as String,
                    'entity_id': matchingRow['entity_id'] as int,
                    'received_count': replay ? 2 : 1,
                    'first_received_at': nowIso,
                    'last_received_at': nowIso,
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
              }
              if (replay) {
                deduped++;
              } else {
                synced++;
              }
            } else {
              failed++;
              final prevRetry = (matchingRow['retry_count'] as int?) ?? 0;
              await txn.update(
                'sync_queue',
                {
                  'status': 'failed',
                  'retry_count': prevRetry + 1,
                  'last_error': msg ?? 'Gagal sinkron ke server.',
                },
                where: 'client_uuid = ?',
                whereArgs: [uuid],
              );
            }
          }
        });

        // Upload any offline-captured product photos that do not yet have a server image_url.
        if (session.isBos) {
          final pendingPhotoProducts = await db.query(
            'products',
            columns: ['id', 'code', 'image_local_path'],
            where:
                "image_local_path IS NOT NULL AND TRIM(image_local_path) != '' AND (image_url IS NULL OR TRIM(image_url) = '')",
          );
          for (final prod in pendingPhotoProducts) {
            final localPhotoPath = prod['image_local_path'] as String?;
            final prodCode = prod['code'] as String?;
            if (localPhotoPath == null || prodCode == null) continue;
            try {
              final multipart = await createProductPhotoMultipart(localPhotoPath);
              if (multipart == null) continue;
              final uploadResp = await _dioClient.dio.post<Map<String, dynamic>>(
                '/products/upload-photo',
                data: FormData.fromMap({
                  'product_code': prodCode,
                  'photo': multipart,
                }),
              );
              final uploadedData =
                  uploadResp.data?['data'] as Map<String, dynamic>?;
              final serverUrl = uploadedData?['image_url'] as String?;
              if (serverUrl != null && serverUrl.isNotEmpty) {
                await db.update(
                  'products',
                  {
                    'image_url': serverUrl,
                    'updated_at': DateTime.now().toIso8601String(),
                  },
                  where: 'id = ?',
                  whereArgs: [prod['id']],
                );
              }
            } catch (_) {
              // Keep offline photo intact if a single photo upload fails.
            }
          }
        }

        return SyncRunResult(
          syncedCount: synced,
          deduplicatedCount: deduped,
          failedCount: failed,
          message:
              'Sinkronisasi server selesai: $synced data baru terkirim, $deduped duplikat dicegah ($failed gagal).',
        );
      } on DioException catch (e) {
        final errMsg = e.response?.data is Map
            ? (e.response?.data['message'] as String?)
            : null;
        await db.transaction((txn) async {
          for (final row in pendingRows) {
            await txn.update(
              'sync_queue',
              {
                'status': 'failed',
                'retry_count': ((row['retry_count'] as int?) ?? 0) + 1,
                'last_error': errMsg ?? 'Server tidak terjangkau saat sinkronisasi.',
              },
              where: 'id = ?',
              whereArgs: [row['id']],
            );
          }
        });
        return SyncRunResult(
          syncedCount: 0,
          deduplicatedCount: 0,
          failedCount: pendingRows.length,
          message: errMsg ??
              'Server belum merespons. ${pendingRows.length} data tetap aman di antrean.',
        );
      }
    }

    var synced = 0;
    var deduped = 0;
    await db.transaction((txn) async {
      for (final row in pendingRows) {
        final wasDedup = await _sendIdempotentItem(txn, row, nowIso);
        if (wasDedup) {
          deduped++;
        } else {
          synced++;
        }
      }
    });

    return SyncRunResult(
      syncedCount: synced,
      deduplicatedCount: deduped,
      failedCount: 0,
      message:
          'Sinkronisasi selesai: $synced data baru terkirim, $deduped duplikat dicegah oleh kode unik transaksi.',
    );
  }

  @override
  Future<SyncRunResult> simulateDuplicateRetry(int syncQueueId) async {
    final session = await _dbService.getLocalSession();
    if (!session.isOnlineSimulated) {
      return const SyncRunResult(
        syncedCount: 0,
        deduplicatedCount: 0,
        failedCount: 1,
        message:
            'Aktifkan simulasi Online terlebih dahulu untuk menguji kirim ulang aman anti-ganda.',
      );
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();
    final rows = await db.query(
      'sync_queue',
      where: 'id = ?',
      whereArgs: [syncQueueId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const FinanceValidationException('Item antrean tidak ditemukan.');
    }

    final hasServerToken = session.authToken != null &&
        session.authToken!.isNotEmpty &&
        !session.authToken!.startsWith('local-token-');

    if (hasServerToken) {
      final hydrated = await SyncPayloadHydrator.hydrate(db, rows.first);
      if (hydrated != null) {
        try {
          final resp = await _dioClient.dio.post<Map<String, dynamic>>(
            '/sync/push',
            data: {
              'operations': [hydrated],
            },
          );
          final resList =
              ((resp.data?['data'] as Map?)?['results'] as List?) ?? const [];
          final firstRes = resList.isNotEmpty && resList.first is Map
              ? resList.first as Map
              : const {};
          final isReplay = firstRes['idempotent_replay'] == true;
          final isSynced = firstRes['status'] == 'synced';

          await db.update(
            'sync_queue',
            {
              'retry_count': ((rows.first['retry_count'] as int?) ?? 0) + 1,
              'status': isSynced ? 'synced' : 'failed',
              'synced_at': isSynced ? nowIso : rows.first['synced_at'],
              'last_error': isSynced ? null : firstRes['message'] as String?,
            },
            where: 'id = ?',
            whereArgs: [syncQueueId],
          );

          return SyncRunResult(
            syncedCount: (!isReplay && isSynced) ? 1 : 0,
            deduplicatedCount: isReplay ? 1 : 0,
            failedCount: isSynced ? 0 : 1,
            message: isReplay
                ? 'Uji kirim ulang server berhasil: Laravel mengenali kode unik transaksi yang sama (0 transaksi ganda).'
                : (firstRes['message'] as String? ?? 'Data dikirim ulang ke server.'),
          );
        } on DioException catch (e) {
          throw FinanceValidationException(
            'Gagal menguji kirim ulang ke server: ${e.message}',
          );
        }
      }
    }

    late bool wasDedup;
    await db.transaction((txn) async {
      final row = rows.first;
      await txn.update(
        'sync_queue',
        {'retry_count': ((row['retry_count'] as int?) ?? 0) + 1},
        where: 'id = ?',
        whereArgs: [syncQueueId],
      );
      wasDedup = await _sendIdempotentItem(txn, row, nowIso);
    });

    return SyncRunResult(
      syncedCount: wasDedup ? 0 : 1,
      deduplicatedCount: wasDedup ? 1 : 0,
      failedCount: 0,
      message: wasDedup
          ? 'Uji kirim ulang berhasil: server mengenali kode unik transaksi yang sama (0 transaksi ganda).'
          : 'Item pertama kali dikirim dan dicatat di penerima server.',
    );
  }

  @override
  Future<HandoverStatusInfo> getHandoverStatus() async {
    final session = await _dbService.getLocalSession();
    final db = await _dbService.database;
    final openTripRows = await db.query(
      'trips',
      where: "status IN ('prep', 'active')",
      orderBy: 'id DESC',
      limit: 1,
    );
    final pendingRow = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM sync_queue WHERE status IN ('pending', 'syncing')",
    );
    final failedRow = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM sync_queue WHERE status = 'failed'",
    );

    return HandoverStatusInfo(
      deviceId: session.deviceId,
      isPrimaryWriter: session.isPrimaryWriter,
      isBos: session.isBos,
      isOnline: session.isOnlineSimulated,
      openTripCode: openTripRows.isNotEmpty
          ? openTripRows.first['trip_code'] as String
          : null,
      openTripStatus: openTripRows.isNotEmpty
          ? openTripRows.first['status'] as String
          : null,
      openTripPrimaryDeviceId: openTripRows.isNotEmpty
          ? openTripRows.first['primary_device_id'] as String?
          : null,
      pendingSyncCount: (pendingRow.first['cnt'] as int?) ?? 0,
      failedSyncCount: (failedRow.first['cnt'] as int?) ?? 0,
    );
  }

  @override
  Future<void> handoverPrimaryDevice({
    required bool makeThisDevicePrimary,
    required String reason,
  }) async {
    final session = await _assertBos();
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const FinanceValidationException(
        'Alasan serah terima HP Utama wajib diisi.',
      );
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await txn.update(
        'local_session',
        {'is_primary_writer': makeThisDevicePrimary ? 1 : 0},
        where: 'id = 1',
      );

      final openTrips = await txn.query(
        'trips',
        columns: ['id', 'primary_device_id'],
        where: "status IN ('prep', 'active')",
        orderBy: 'id DESC',
        limit: 1,
      );
      final openTripId =
          openTrips.isNotEmpty ? openTrips.first['id'] as int : 0;
      final prevDevice = openTrips.isNotEmpty
          ? openTrips.first['primary_device_id'] as String?
          : null;

      if (openTrips.isNotEmpty) {
        await txn.update(
          'trips',
          {
            'primary_device_id': makeThisDevicePrimary
                ? session.deviceId
                : 'perangkat-pengganti',
            'updated_at': nowIso,
          },
          where: 'id = ?',
          whereArgs: [openTripId],
        );
      }

      await txn.insert('audit_logs', {
        'actor_id': session.userId ?? 1,
        'action': 'primary_device_handover',
        'target_type': 'trip',
        'target_id': openTripId,
        'reason': trimmedReason,
        'before_json': jsonEncode({
          'is_primary_writer': session.isPrimaryWriter,
          'trip_primary_device_id': prevDevice,
        }),
        'after_json': jsonEncode({
          'is_primary_writer': makeThisDevicePrimary,
          'device_id': session.deviceId,
        }),
        'device_id': session.deviceId,
        'created_at': nowIso,
      });
    });
  }

  @override
  Future<BackupExportResult> exportBackupJson() async {
    final session = await _assertBos();
    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    final tablesData = <String, List<Map<String, Object?>>>{};
    final tableCounts = <String, int>{};
    var totalRows = 0;

    for (final tableName in _orderedTables) {
      final rows = await db.query(tableName);
      tablesData[tableName] = rows;
      tableCounts[tableName] = rows.length;
      totalRows += rows.length;
    }

    final bundle = <String, Object?>{
      'app': 'madi_jaya_ops',
      'schema_version': LocalSchema.version,
      'exported_at': nowIso,
      'device_id': session.deviceId,
      'table_counts': tableCounts,
      'tables': tablesData,
    };

    return BackupExportResult(
      jsonString: const JsonEncoder.withIndent('  ').convert(bundle),
      schemaVersion: LocalSchema.version,
      exportedAt: nowIso,
      tableCounts: tableCounts,
      totalRows: totalRows,
    );
  }

  @override
  Future<RestoreResult> restoreBackupJson(String rawJson) async {
    await _assertBosPrimaryWriter();
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const FinanceValidationException(
        'Tempel isi JSON cadangan terlebih dahulu sebelum memulihkan.',
      );
    }

    final Object? parsed;
    try {
      parsed = jsonDecode(trimmed);
    } catch (_) {
      throw const FinanceValidationException(
        'Format JSON cadangan rusak atau tidak valid. Data saat ini tidak diubah.',
      );
    }

    if (parsed is! Map<String, dynamic>) {
      throw const FinanceValidationException(
        'Struktur akar JSON cadangan harus berupa objek.',
      );
    }
    if (parsed['app'] != 'madi_jaya_ops') {
      throw const FinanceValidationException(
        'File JSON ini bukan cadangan resmi CV Madi Jaya (madi_jaya_ops).',
      );
    }
    final schemaVersion = parsed['schema_version'];
    if (schemaVersion is! int || schemaVersion < 1 || schemaVersion > LocalSchema.version) {
      throw const FinanceValidationException(
        'Versi skema cadangan tidak didukung oleh aplikasi versi ini.',
      );
    }

    final tablesObj = parsed['tables'];
    if (tablesObj is! Map<String, dynamic>) {
      throw const FinanceValidationException(
        'Bagian "tables" tidak ditemukan atau rusak dalam JSON cadangan.',
      );
    }

    // Strict pre-write validation before mutating SQLite.
    for (final req in _requiredBackupTables) {
      if (!tablesObj.containsKey(req) || tablesObj[req] is! List<dynamic>) {
        throw FinanceValidationException(
          'Tabel wajib "$req" hilang atau rusak dalam cadangan. Pemulihan dibatalkan agar data aman.',
        );
      }
    }

    final validatedRows = <String, List<Map<String, Object?>>>{};
    final skippedTables = <String>[];
    final warnings = <String>[
      'Sesi login dan ID perangkat aktif dipertahankan agar perangkat tidak terkunci keluar.',
    ];

    for (final tableName in _orderedTables) {
      final rawList = tablesObj[tableName];
      if (rawList == null) {
        skippedTables.add(tableName);
        continue;
      }
      if (rawList is! List<dynamic>) {
        throw FinanceValidationException(
          'Struktur baris tabel "$tableName" tidak valid. Pemulihan dibatalkan.',
        );
      }
      final listMaps = <Map<String, Object?>>[];
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) {
          throw FinanceValidationException(
            'Ditemukan baris rusak pada tabel "$tableName". Pemulihan dibatalkan.',
          );
        }
        final rowMap = Map<String, Object?>.from(item);
        if (tableName == 'vehicles' &&
            (schemaVersion < 4 ||
                rowMap['vehicle_type'] == null ||
                (rowMap['vehicle_type'] as String).trim().isEmpty)) {
          rowMap['vehicle_type'] = 'Box';
        }
        if (tableName == 'trips' &&
            (schemaVersion < 5 ||
                rowMap['client_uuid'] == null ||
                (rowMap['client_uuid'] as String).trim().isEmpty)) {
          rowMap['client_uuid'] = const Uuid().v4();
        }
        listMaps.add(rowMap);
      }
      validatedRows[tableName] = listMaps;
    }

    if ((validatedRows['users'] ?? const []).isEmpty) {
      throw const FinanceValidationException(
        'Cadangan tidak memiliki data pengguna (users). Pemulihan dibatalkan.',
      );
    }

    final db = await _dbService.database;
    final restoredCounts = <String, int>{};
    var totalRestored = 0;

    await db.transaction((txn) async {
      // Clear child-first so foreign keys remain clean.
      for (final tableName in _orderedTables.reversed) {
        await txn.delete(tableName);
      }

      // Insert parent-first.
      for (final tableName in _orderedTables) {
        final rows = validatedRows[tableName];
        if (rows == null) continue;
        for (final row in rows) {
          await txn.insert(
            tableName,
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        restoredCounts[tableName] = rows.length;
        totalRestored += rows.length;
      }
    });

    final fkErrors = await db.rawQuery('PRAGMA foreign_key_check');
    if (fkErrors.isNotEmpty) {
      warnings.add(
        'Terdeteksi ${fkErrors.length} catatan relasi yang perlu diperiksa ulang.',
      );
    }

    return RestoreResult(
      restoredTables: restoredCounts,
      skippedTables: skippedTables,
      warnings: warnings,
      totalRowsRestored: totalRestored,
    );
  }
}

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return LocalFinanceRepository(
    ref.watch(databaseServiceProvider),
    ref.watch(dioClientProvider),
  );
});
