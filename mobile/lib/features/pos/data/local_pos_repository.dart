import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../../../core/utils/cost_math.dart';
import '../../stock/domain/stock_entities.dart';
import '../domain/pos_entities.dart';
import '../domain/pos_repository.dart';

class LocalPosRepository implements PosRepository {
  LocalPosRepository(this._dbService);

  final DatabaseService _dbService;

  Future<int> _lookupVehicleHppOrDefault(
    Transaction txn, {
    required int tripId,
    required int productId,
    required int vehicleId,
  }) async {
    final hppRows = await txn.query(
      'stock_mutations',
      columns: ['unit_cost_pak'],
      where:
          "trip_id = ? AND product_id = ? AND vehicle_id = ? AND direction = 'in' AND unit_cost_pak IS NOT NULL",
      whereArgs: [tripId, productId, vehicleId],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (hppRows.isNotEmpty) {
      final val = hppRows.first['unit_cost_pak'] as int?;
      if (val != null && val > 0) return val;
    }
    final prodRows = await txn.query(
      'products',
      columns: ['default_modal_pak'],
      where: 'id = ?',
      whereArgs: [productId],
      limit: 1,
    );
    if (prodRows.isNotEmpty) {
      return (prodRows.first['default_modal_pak'] as int?) ?? 0;
    }
    return 0;
  }

  Future<LocalSessionRecord> _assertActivePrimaryWriter() async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated) {
      throw const PosValidationException('Silakan masuk aplikasi terlebih dahulu.');
    }
    if (!session.isPrimaryWriter) {
      throw const PosValidationException(
        'Perangkat ini dalam Mode Lihat. Transaksi toko hanya dapat dicatat dari HP Utama.',
      );
    }
    return session;
  }

  Future<StoreConditionSummary?> _buildStoreCondition(
    Database db,
    Map<String, Object?> storeRow,
  ) async {
    final storeId = storeRow['id'] as int;
    final today = DateTime.now();
    final todayIso =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

    final unpaidRows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt,
             COALESCE(SUM(CASE WHEN net_payable > paid_amount THEN net_payable - paid_amount ELSE 0 END), 0) AS debt
      FROM invoices
      WHERE store_id = ? AND payment_status IN ('unpaid', 'partial')
      ''',
      [storeId],
    );

    final overdueRows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt,
             COALESCE(SUM(CASE WHEN net_payable > paid_amount THEN net_payable - paid_amount ELSE 0 END), 0) AS debt
      FROM invoices
      WHERE store_id = ?
        AND payment_status IN ('unpaid', 'partial')
        AND net_payable > paid_amount
        AND due_date IS NOT NULL
        AND due_date <= ?
      ''',
      [storeId, todayIso],
    );

    final lastRows = await db.query(
      'invoices',
      columns: ['invoice_no', 'net_payable', 'created_at'],
      where: 'store_id = ?',
      whereArgs: [storeId],
      orderBy: 'id DESC',
      limit: 1,
    );

    return StoreConditionSummary(
      storeId: storeId,
      storeCode: storeRow['code'] as String,
      qrToken: (storeRow['qr_token'] as String?) ?? '',
      storeName: storeRow['name'] as String,
      ownerName: storeRow['owner_name'] as String?,
      address: storeRow['address'] as String?,
      depositBalance: (storeRow['deposit_balance'] as int?) ?? 0,
      outstandingDebt: (unpaidRows.first['debt'] as int?) ?? 0,
      unpaidInvoiceCount: (unpaidRows.first['cnt'] as int?) ?? 0,
      overdueDebt: (overdueRows.first['debt'] as int?) ?? 0,
      overdueInvoiceCount: (overdueRows.first['cnt'] as int?) ?? 0,
      lastInvoiceNo:
          lastRows.isNotEmpty ? lastRows.first['invoice_no'] as String? : null,
      lastInvoiceAmount:
          lastRows.isNotEmpty ? lastRows.first['net_payable'] as int? : null,
      lastInvoiceDate:
          lastRows.isNotEmpty ? lastRows.first['created_at'] as String? : null,
    );
  }

  @override
  Future<StoreConditionSummary?> getStoreConditionByQr(String qrToken) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'stores',
      where: 'qr_token = ? AND is_active = 1',
      whereArgs: [qrToken.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _buildStoreCondition(db, rows.first);
  }

  @override
  Future<StoreConditionSummary?> getStoreConditionById(int storeId) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'stores',
      where: 'id = ?',
      whereArgs: [storeId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _buildStoreCondition(db, rows.first);
  }

  @override
  Future<List<PosCatalogItem>> getStoreCatalog({
    required int tripId,
    required int storeId,
  }) async {
    final db = await _dbService.database;

    final tvRows = await db.rawQuery(
      '''
      SELECT tv.vehicle_id, v.code AS vehicle_code
      FROM trip_vehicles tv
      INNER JOIN vehicles v ON v.id = tv.vehicle_id
      WHERE tv.trip_id = ?
      ORDER BY tv.deduction_priority ASC
      ''',
      [tripId],
    );
    if (tvRows.isEmpty) return const [];

    final specialRows = await db.query(
      'store_product_prices',
      columns: ['product_id', 'sell_price_pak'],
      where: 'store_id = ?',
      whereArgs: [storeId],
    );
    final specialMap = {
      for (final r in specialRows)
        r['product_id'] as int: r['sell_price_pak'] as int,
    };

    final stockRows = await db.rawQuery(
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
    final productIds = <int>{};
    for (final r in stockRows) {
      final pid = r['product_id'] as int;
      final vid = r['vehicle_id'] as int;
      final saldo = (r['saldo'] as int?) ?? 0;
      saldoMap[(pid, vid)] = saldo;
      if (saldo > 0) productIds.add(pid);
    }

    if (productIds.isEmpty) return const [];

    final placeholders = List.filled(productIds.length, '?').join(',');
    final productRows = await db.rawQuery(
      '''
      SELECT id, code, name, pak_per_bal, default_sell_price_pak, image_local_path, image_url
      FROM products
      WHERE id IN ($placeholders) AND is_active = 1
      ORDER BY name ASC
      ''',
      productIds.toList(),
    );

    final items = <PosCatalogItem>[];
    for (final p in productRows) {
      final pid = p['id'] as int;
      final pakPerBal = p['pak_per_bal'] as int;
      final stdPrice = p['default_sell_price_pak'] as int;
      final special = specialMap[pid];

      var total = 0;
      final parts = <String>[];
      for (final tv in tvRows) {
        final vid = tv['vehicle_id'] as int;
        final vCode = tv['vehicle_code'] as String;
        final qty = saldoMap[(pid, vid)] ?? 0;
        if (qty > 0) {
          total += qty;
          parts.add('$vCode: ${formatPakWithBal(qty, pakPerBal)}');
        }
      }
      if (total <= 0) continue;

      items.add(
        PosCatalogItem(
          productId: pid,
          productCode: p['code'] as String,
          productName: p['name'] as String,
          pakPerBal: pakPerBal,
          standardSellPricePak: stdPrice,
          effectiveSellPricePak: special ?? stdPrice,
          hasSpecialPrice: special != null,
          totalAvailablePak: total,
          vehicleBreakdownLabel: parts.join(' • '),
          imageLocalPath: p['image_local_path'] as String?,
          imageUrl: p['image_url'] as String?,
        ),
      );
    }
    return items;
  }

  @override
  Future<PosCheckoutResult> submitCheckout(PosCheckoutInput input) async {
    final session = await _assertActivePrimaryWriter();

    if (input.entryMethod == 'manual_code' &&
        (input.manualCodeReason == null ||
            input.manualCodeReason!.trim().isEmpty)) {
      throw const PosValidationException(
        'Alasan input kode toko manual wajib diisi.',
      );
    }
    if (input.cartLines.isEmpty) {
      throw const PosValidationException(
        'Keranjang belanja masih kosong.',
      );
    }
    for (final line in input.cartLines) {
      if (line.qtyBal < 0 || line.qtyPakRemainder < 0 || line.qtyPakTotal <= 0) {
        throw PosValidationException(
          'Jumlah pesanan ${line.productName} harus lebih dari 0 Pak.',
        );
      }
    }

    var grossTotal = 0;
    for (final line in input.cartLines) {
      grossTotal += line.subtotal;
    }

    var totalBsValue = 0;
    for (final bs in input.bsLines) {
      if (bs.qtyPak <= 0 || bs.unitValue <= 0) {
        throw const PosValidationException(
          'Jumlah dan nilai potongan BS harus lebih dari 0.',
        );
      }
      totalBsValue += bs.subtotalValue;
    }

    final bsDeducted = math.min(totalBsValue, grossTotal);
    final excessToDeposit = math.max(0, totalBsValue - grossTotal);
    final afterBs = grossTotal - bsDeducted;

    final db = await _dbService.database;
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final datePart =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    return db.transaction((txn) async {
      final tripRows = await txn.query(
        'trips',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [input.tripId],
        limit: 1,
      );
      if (tripRows.isEmpty || tripRows.first['status'] != 'active') {
        throw const PosValidationException(
          'Perjalanan harus berstatus Aktif untuk menerbitkan nota.',
        );
      }

      final storeRows = await txn.query(
        'stores',
        where: 'id = ?',
        whereArgs: [input.storeId],
        limit: 1,
      );
      if (storeRows.isEmpty) {
        throw const PosValidationException('Toko tidak ditemukan.');
      }
      final currentDeposit =
          (storeRows.first['deposit_balance'] as int?) ?? 0;

      // TC-11: Arrears gate check inside transaction (overdue unpaid arrears).
      final todayIso =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final overdueRows = await txn.rawQuery(
        '''
        SELECT COUNT(*) AS cnt,
               COALESCE(SUM(CASE WHEN net_payable > paid_amount THEN net_payable - paid_amount ELSE 0 END), 0) AS debt
        FROM invoices
        WHERE store_id = ?
          AND payment_status IN ('unpaid', 'partial')
          AND net_payable > paid_amount
          AND due_date IS NOT NULL
          AND due_date <= ?
        ''',
        [input.storeId, todayIso],
      );
      final overdueDebt = (overdueRows.first['debt'] as int?) ?? 0;
      if (overdueDebt > 0) {
        if (!session.isBos ||
            input.arrearsOverrideReason == null ||
            input.arrearsOverrideReason!.trim().isEmpty) {
          throw const PosValidationException(
            'Toko masih memiliki tunggakan jatuh tempo. Belanja baru diblokir kecuali Bos mengisi alasan pengecualian.',
          );
        }
      }

      final depositUsed = input.useDeposit
          ? math.min(currentDeposit, afterBs)
          : 0;
      final netPayable = afterBs - depositUsed;

      final int paidAmount;
      final int cashReceived;
      final int changeAmount;
      final String paymentStatus;

      if (netPayable == 0) {
        paidAmount = 0;
        cashReceived = 0;
        changeAmount = 0;
        paymentStatus = 'paid';
      } else if (input.paymentMethod == 'cash') {
        if (input.cashReceived <= 0) {
          throw const PosValidationException(
            'Masukkan nominal uang tunai diterima (atau pilih Piutang Penuh).',
          );
        }
        if (input.cashReceived >= netPayable) {
          paidAmount = netPayable;
          cashReceived = input.cashReceived;
          changeAmount = input.cashReceived - netPayable;
          paymentStatus = 'paid';
        } else {
          if (input.dueDate == null || input.dueDate!.trim().isEmpty) {
            throw const PosValidationException(
              'Pembayaran sebagian menyisakan piutang — pilih tanggal jatuh tempo.',
            );
          }
          paidAmount = input.cashReceived;
          cashReceived = input.cashReceived;
          changeAmount = 0;
          paymentStatus = 'partial';
        }
      } else if (input.paymentMethod == 'bank_transfer') {
        paidAmount = 0;
        cashReceived = 0;
        changeAmount = 0;
        paymentStatus = 'unpaid';
      } else if (input.paymentMethod == 'credit') {
        if (input.dueDate == null || input.dueDate!.trim().isEmpty) {
          throw const PosValidationException(
            'Penjualan piutang penuh wajib memilih tanggal jatuh tempo.',
          );
        }
        paidAmount = 0;
        cashReceived = 0;
        changeAmount = 0;
        paymentStatus = 'unpaid';
      } else {
        throw const PosValidationException('Metode pembayaran tidak valid.');
      }

      // 1. Insert Store Visit with monotonic started_at & ended_at.
      final visitId = await txn.insert('store_visits', {
        'client_uuid': const Uuid().v4(),
        'trip_id': input.tripId,
        'store_id': input.storeId,
        'visit_mode': input.visitMode,
        'entry_method': input.entryMethod,
        'manual_code_reason': input.manualCodeReason?.trim(),
        'arrears_override_reason': input.arrearsOverrideReason?.trim(),
        'started_at': input.startedAt,
        'ended_at': nowIso,
        'created_by': session.userId ?? 1,
      });

      if (overdueDebt > 0 &&
          input.arrearsOverrideReason != null &&
          input.arrearsOverrideReason!.trim().isNotEmpty) {
        await txn.insert('audit_logs', {
          'actor_id': session.userId ?? 1,
          'action': 'arrears_override',
          'target_type': 'store_visit',
          'target_id': visitId,
          'reason': input.arrearsOverrideReason!.trim(),
          'before_json': jsonEncode({
            'store_id': input.storeId,
            'overdue_debt': overdueDebt,
          }),
          'after_json': jsonEncode({'visit_id': visitId}),
          'device_id': session.deviceId,
          'created_at': nowIso,
        });
      }

      // 2. Insert Invoice.
      final invCountRow = await txn.rawQuery('SELECT COUNT(*) AS cnt FROM invoices');
      final seq = ((invCountRow.first['cnt'] as int?) ?? 0) + 1;
      final invoiceNo = 'INV-$datePart-${seq.toString().padLeft(4, '0')}';

      final invoiceId = await txn.insert('invoices', {
        'client_uuid': const Uuid().v4(),
        'trip_id': input.tripId,
        'store_id': input.storeId,
        'visit_id': visitId,
        'invoice_no': invoiceNo,
        'gross_total': grossTotal,
        'bs_deduction_total': bsDeducted,
        'deposit_used': depositUsed,
        'net_payable': netPayable,
        'paid_amount': paidAmount,
        'cash_received': cashReceived,
        'change_amount': changeAmount,
        'payment_status': paymentStatus,
        'due_date': (paymentStatus == 'partial' || input.paymentMethod == 'credit')
            ? input.dueDate
            : null,
        'is_revised': 0,
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
      });

      // 3. Sequential vehicle stock deduction (TC-09) + invoice_items + allocations.
      final tvRows = await txn.query(
        'trip_vehicles',
        columns: ['vehicle_id'],
        where: 'trip_id = ?',
        whereArgs: [input.tripId],
        orderBy: 'deduction_priority ASC',
      );

      for (final line in input.cartLines) {
        final itemId = await txn.insert('invoice_items', {
          'invoice_id': invoiceId,
          'product_id': line.productId,
          'qty_bal': line.qtyBal,
          'qty_pak_remainder': line.qtyPakRemainder,
          'qty_pak_total': line.qtyPakTotal,
          'sell_price_pak': line.sellPricePak,
          'subtotal': line.subtotal,
        });

        var remainingNeed = line.qtyPakTotal;
        for (final tv in tvRows) {
          if (remainingNeed <= 0) break;
          final vehicleId = tv['vehicle_id'] as int;

          final balRows = await txn.rawQuery(
            '''
            SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS saldo
            FROM stock_mutations
            WHERE trip_id = ? AND product_id = ? AND vehicle_id = ?
            ''',
            [input.tripId, line.productId, vehicleId],
          );
          final avail = (balRows.first['saldo'] as int?) ?? 0;
          if (avail <= 0) continue;

          final take = math.min(remainingNeed, avail);
          final unitCost = await _lookupVehicleHppOrDefault(
            txn,
            tripId: input.tripId,
            productId: line.productId,
            vehicleId: vehicleId,
          );

          await txn.insert('invoice_item_allocations', {
            'invoice_item_id': itemId,
            'vehicle_id': vehicleId,
            'qty_pak': take,
            'unit_cost_pak': unitCost,
          });

          await txn.insert('stock_mutations', {
            'client_uuid': const Uuid().v4(),
            'trip_id': input.tripId,
            'product_id': line.productId,
            'vehicle_id': vehicleId,
            'direction': 'out',
            'type': 'sale_out',
            'qty_pak': take,
            'unit_cost_pak': unitCost,
            'reference_type': 'invoice',
            'reference_id': invoiceId,
            'reason': 'Penjualan nota $invoiceNo',
            'created_by': session.userId ?? 1,
            'created_at': nowIso,
          });

          remainingNeed -= take;
        }

        if (remainingNeed > 0) {
          throw PosValidationException(
            'Stok ${line.productName} tidak mencukupi (kurang $remainingNeed Pak).',
          );
        }
      }

      // 4. Separate BS returns & Store Deposit mutations (TC-16).
      int? bsReturnId;
      if (input.bsLines.isNotEmpty) {
        bsReturnId = await txn.insert('bs_returns', {
          'client_uuid': const Uuid().v4(),
          'trip_id': input.tripId,
          'store_id': input.storeId,
          'visit_id': visitId,
          'invoice_id': invoiceId,
          'total_bs_value': totalBsValue,
          'deducted_to_invoice': bsDeducted,
          'excess_to_deposit': excessToDeposit,
          'created_by': session.userId ?? 1,
          'created_at': nowIso,
        });

        for (final bs in input.bsLines) {
          await txn.insert('bs_return_items', {
            'bs_return_id': bsReturnId,
            'bs_category_id': bs.bsCategoryId,
            'product_id': bs.productId,
            'warehouse_id': bs.warehouseId,
            'qty_pak': bs.qtyPak,
            'unit_value': bs.unitValue,
            'subtotal_value': bs.subtotalValue,
            'notes': bs.notes,
          });
        }

        if (excessToDeposit > 0) {
          await txn.insert('store_deposit_mutations', {
            'client_uuid': const Uuid().v4(),
            'store_id': input.storeId,
            'trip_id': input.tripId,
            'direction': 'credit',
            'amount': excessToDeposit,
            'reference_type': 'bs_return',
            'reference_id': bsReturnId,
            'created_at': nowIso,
          });
        }
      }

      if (depositUsed > 0) {
        await txn.insert('store_deposit_mutations', {
          'client_uuid': const Uuid().v4(),
          'store_id': input.storeId,
          'trip_id': input.tripId,
          'direction': 'debit',
          'amount': depositUsed,
          'reference_type': 'invoice',
          'reference_id': invoiceId,
          'created_at': nowIso,
        });
      }

      final newDepositBalance = currentDeposit - depositUsed + excessToDeposit;
      if (newDepositBalance != currentDeposit) {
        await txn.update(
          'stores',
          {
            'deposit_balance': newDepositBalance,
            'updated_at': nowIso,
          },
          where: 'id = ?',
          whereArgs: [input.storeId],
        );
      }

      // 5. Record Payment (cash net after change or pending bank transfer).
      if (netPayable > 0 &&
          (input.paymentMethod == 'cash' ||
              input.paymentMethod == 'bank_transfer')) {
        await txn.insert('payments', {
          'client_uuid': const Uuid().v4(),
          'trip_id': input.tripId,
          'store_id': input.storeId,
          'visit_id': visitId,
          'invoice_id': invoiceId,
          'method': input.paymentMethod,
          'payment_scope': 'new_invoice',
          'amount': input.paymentMethod == 'cash' ? paidAmount : netPayable,
          'cash_received': cashReceived,
          'change_amount': changeAmount,
          'validation_status':
              input.paymentMethod == 'cash' ? 'confirmed' : 'pending',
          'created_by': session.userId ?? 1,
          'created_at': nowIso,
        });
      }

      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'invoice',
        entityId: invoiceId,
        httpMethod: 'POST',
        endpoint: '/api/v1/trips/${input.tripId}/invoices',
        payload: {
          'invoice_id': invoiceId,
          'invoice_no': invoiceNo,
          'store_id': input.storeId,
          'net_payable': netPayable,
          'paid_amount': paidAmount,
          'payment_method': input.paymentMethod,
        },
      );

      return PosCheckoutResult(invoiceId: invoiceId, bsReturnId: bsReturnId);
    });
  }

  @override
  Future<int> submitStandaloneBsReturn({
    required int tripId,
    required int storeId,
    required String entryMethod,
    String? manualCodeReason,
    required String startedAt,
    required List<PosBsReturnLine> bsLines,
  }) async {
    final session = await _assertActivePrimaryWriter();
    if (bsLines.isEmpty) {
      throw const PosValidationException('Tambahkan minimal 1 item retur BS.');
    }
    if (entryMethod == 'manual_code' &&
        (manualCodeReason == null || manualCodeReason.trim().isEmpty)) {
      throw const PosValidationException(
        'Alasan input kode toko manual wajib diisi.',
      );
    }

    var totalBsValue = 0;
    for (final bs in bsLines) {
      if (bs.qtyPak <= 0 || bs.unitValue <= 0) {
        throw const PosValidationException(
          'Jumlah dan nilai potongan BS harus lebih dari 0.',
        );
      }
      totalBsValue += bs.subtotalValue;
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    return db.transaction((txn) async {
      final tripRows = await txn.query(
        'trips',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (tripRows.isEmpty || tripRows.first['status'] != 'active') {
        throw const PosValidationException(
          'Perjalanan harus berstatus Aktif untuk mencatat retur BS.',
        );
      }

      final visitId = await txn.insert('store_visits', {
        'client_uuid': const Uuid().v4(),
        'trip_id': tripId,
        'store_id': storeId,
        'visit_mode': 'bs_return_only',
        'entry_method': entryMethod,
        'manual_code_reason': manualCodeReason?.trim(),
        'started_at': startedAt,
        'ended_at': nowIso,
        'created_by': session.userId ?? 1,
      });

      final bsReturnId = await txn.insert('bs_returns', {
        'client_uuid': const Uuid().v4(),
        'trip_id': tripId,
        'store_id': storeId,
        'visit_id': visitId,
        'invoice_id': null,
        'total_bs_value': totalBsValue,
        'deducted_to_invoice': 0,
        'excess_to_deposit': totalBsValue,
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
      });

      for (final bs in bsLines) {
        await txn.insert('bs_return_items', {
          'bs_return_id': bsReturnId,
          'bs_category_id': bs.bsCategoryId,
          'product_id': bs.productId,
          'warehouse_id': bs.warehouseId,
          'qty_pak': bs.qtyPak,
          'unit_value': bs.unitValue,
          'subtotal_value': bs.subtotalValue,
          'notes': bs.notes,
        });
      }

      await txn.insert('store_deposit_mutations', {
        'client_uuid': const Uuid().v4(),
        'store_id': storeId,
        'trip_id': tripId,
        'direction': 'credit',
        'amount': totalBsValue,
        'reference_type': 'bs_return',
        'reference_id': bsReturnId,
        'created_at': nowIso,
      });

      await txn.rawUpdate(
        '''
        UPDATE stores
        SET deposit_balance = deposit_balance + ?, updated_at = ?
        WHERE id = ?
        ''',
        [totalBsValue, nowIso, storeId],
      );

      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'bs_return',
        entityId: bsReturnId,
        httpMethod: 'POST',
        endpoint: '/api/v1/trips/$tripId/bs-returns',
        payload: {
          'bs_return_id': bsReturnId,
          'store_id': storeId,
          'total_bs_value': totalBsValue,
        },
      );

      return bsReturnId;
    });
  }

  @override
  Future<void> submitOldReceivablePayment({
    required int tripId,
    required int storeId,
    required int invoiceId,
    required String entryMethod,
    String? manualCodeReason,
    required String startedAt,
    required String method,
    required int cashReceived,
  }) async {
    final session = await _assertActivePrimaryWriter();
    if (cashReceived <= 0) {
      throw const PosValidationException('Nominal pembayaran harus lebih dari Rp0.');
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final invRows = await txn.query(
        'invoices',
        where: 'id = ? AND store_id = ?',
        whereArgs: [invoiceId, storeId],
        limit: 1,
      );
      if (invRows.isEmpty) {
        throw const PosValidationException('Nota piutang tidak ditemukan.');
      }
      final inv = invRows.first;
      final netPayable = inv['net_payable'] as int;
      final prevPaid = (inv['paid_amount'] as int?) ?? 0;
      final remaining = netPayable - prevPaid;
      if (remaining <= 0) {
        throw const PosValidationException('Nota ini sudah lunas.');
      }

      final effectiveTripId = tripId > 0 ? tripId : (inv['trip_id'] as int);
      final targetTripRows = await txn.query(
        'trips',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [effectiveTripId],
        limit: 1,
      );
      final isPostCloseSettlement =
          targetTripRows.isNotEmpty && targetTripRows.first['status'] == 'closed';
      if (isPostCloseSettlement && !session.isBos) {
        throw const PosValidationException(
          'Belum ada perjalanan aktif. Pelunasan pasca-penutupan trip hanya dapat dicatat oleh Bos.',
        );
      }

      final visitId = await txn.insert('store_visits', {
        'client_uuid': const Uuid().v4(),
        'trip_id': effectiveTripId,
        'store_id': storeId,
        'visit_mode': 'pay_receivable',
        'entry_method': entryMethod,
        'manual_code_reason': manualCodeReason?.trim(),
        'started_at': startedAt,
        'ended_at': nowIso,
        'created_by': session.userId ?? 1,
      });

      final paymentUuid = const Uuid().v4();
      final int paymentId;
      final int applied;
      if (method == 'cash') {
        applied = math.min(cashReceived, remaining);
        final change = cashReceived > remaining ? cashReceived - remaining : 0;
        final newPaid = prevPaid + applied;
        final newStatus = newPaid >= netPayable ? 'paid' : 'partial';

        paymentId = await txn.insert('payments', {
          'client_uuid': paymentUuid,
          'trip_id': effectiveTripId,
          'store_id': storeId,
          'visit_id': visitId,
          'invoice_id': invoiceId,
          'method': 'cash',
          'payment_scope': 'old_receivable',
          'amount': applied,
          'cash_received': cashReceived,
          'change_amount': change,
          'validation_status': 'confirmed',
          'created_by': session.userId ?? 1,
          'created_at': nowIso,
        });

        await txn.update(
          'invoices',
          {'paid_amount': newPaid, 'payment_status': newStatus},
          where: 'id = ?',
          whereArgs: [invoiceId],
        );
      } else {
        applied = math.min(cashReceived, remaining);
        paymentId = await txn.insert('payments', {
          'client_uuid': paymentUuid,
          'trip_id': effectiveTripId,
          'store_id': storeId,
          'visit_id': visitId,
          'invoice_id': invoiceId,
          'method': 'bank_transfer',
          'payment_scope': 'old_receivable',
          'amount': applied,
          'cash_received': 0,
          'change_amount': 0,
          'validation_status': 'pending',
          'created_by': session.userId ?? 1,
          'created_at': nowIso,
        });
      }

      if (isPostCloseSettlement) {
        await txn.insert('audit_logs', {
          'actor_id': session.userId ?? 1,
          'action': 'post_close_receivable_payment',
          'target_type': 'payment',
          'target_id': paymentId,
          'reason':
              'Pelunasan pasca-penutupan nota ${inv['invoice_no']} ($method: $applied) tanpa mengubah Kas Wajib Setor trip terkunci.',
          'before_json': jsonEncode({'paid_amount': prevPaid}),
          'after_json': jsonEncode({
            'payment_id': paymentId,
            'amount': applied,
            'method': method,
          }),
          'device_id': session.deviceId,
          'created_at': nowIso,
        });
      }

      await SyncQueueWriter.enqueue(
        txn,
        clientUuid: paymentUuid,
        entityType: 'receivable_payment',
        entityId: paymentId,
        httpMethod: 'POST',
        endpoint: '/api/v1/payments/receivable',
        payload: {
          'client_uuid': paymentUuid,
          'trip_id': effectiveTripId,
          'invoice_id': invoiceId,
          'method': method,
          'amount': applied,
          'post_close': isPostCloseSettlement,
        },
        createdAt: nowIso,
      );
    });
  }

  @override
  Future<InvoiceReceiptData?> getInvoiceReceipt(int invoiceId) async {
    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT i.*, s.name AS store_name, s.code AS store_code, s.address AS store_address,
             COALESCE(u.name, 'Kasir') AS cashier_name,
             COALESCE((
               SELECT v.code
               FROM invoice_item_allocations a
               INNER JOIN invoice_items ii ON ii.id = a.invoice_item_id
               INNER JOIN vehicles v ON v.id = a.vehicle_id
               WHERE ii.invoice_id = i.id
               ORDER BY a.id ASC
               LIMIT 1
             ), '') AS vehicle_code,
             COALESCE(p.method, 'credit') AS payment_method
      FROM invoices i
      INNER JOIN stores s ON s.id = i.store_id
      LEFT JOIN users u ON u.id = i.created_by
      LEFT JOIN payments p ON p.invoice_id = i.id AND p.payment_scope = 'new_invoice'
      WHERE i.id = ?
      LIMIT 1
      ''',
      [invoiceId],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;

    final itemRows = await db.rawQuery(
      '''
      SELECT ii.*, pr.code AS product_code, pr.name AS product_name, pr.pak_per_bal
      FROM invoice_items ii
      INNER JOIN products pr ON pr.id = ii.product_id
      WHERE ii.invoice_id = ?
      ORDER BY ii.id ASC
      ''',
      [invoiceId],
    );

    final bsReturnRows = await db.query(
      'bs_returns',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      limit: 1,
    );
    var excessToDeposit = 0;
    var bsItems = <ReceiptBsLine>[];
    if (bsReturnRows.isNotEmpty) {
      final bsId = bsReturnRows.first['id'] as int;
      excessToDeposit = (bsReturnRows.first['excess_to_deposit'] as int?) ?? 0;
      final bsItemRows = await db.rawQuery(
        '''
        SELECT bri.*, bc.name AS category_name, pr.name AS product_name
        FROM bs_return_items bri
        INNER JOIN bs_categories bc ON bc.id = bri.bs_category_id
        LEFT JOIN products pr ON pr.id = bri.product_id
        WHERE bri.bs_return_id = ?
        ''',
        [bsId],
      );
      bsItems = bsItemRows.map((br) {
        return ReceiptBsLine(
          categoryName: br['category_name'] as String,
          productName: br['product_name'] as String?,
          qtyPak: br['qty_pak'] as int,
          unitValue: br['unit_value'] as int,
          subtotalValue: br['subtotal_value'] as int,
        );
      }).toList();
    }

    final refundRows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(CASE WHEN amount < 0 THEN -amount ELSE 0 END), 0) AS refund_total
      FROM payments
      WHERE invoice_id = ? AND payment_scope = 'new_invoice' AND method = 'cash'
      ''',
      [invoiceId],
    );
    final revisionCashRefund =
        (refundRows.first['refund_total'] as int?) ?? 0;

    return InvoiceReceiptData(
      invoiceId: r['id'] as int,
      tripId: r['trip_id'] as int,
      storeId: r['store_id'] as int,
      invoiceNo: r['invoice_no'] as String,
      storeName: r['store_name'] as String,
      storeCode: r['store_code'] as String,
      storeAddress: r['store_address'] as String?,
      cashierName: (r['cashier_name'] as String?) ?? 'Kasir',
      vehicleCode: (r['vehicle_code'] as String?) ?? '',
      createdAt: r['created_at'] as String,
      printedAt: r['printed_at'] as String?,
      grossTotal: r['gross_total'] as int,
      bsDeductionTotal: (r['bs_deduction_total'] as int?) ?? 0,
      excessToDeposit: excessToDeposit,
      depositUsed: (r['deposit_used'] as int?) ?? 0,
      netPayable: r['net_payable'] as int,
      paidAmount: (r['paid_amount'] as int?) ?? 0,
      cashReceived: (r['cash_received'] as int?) ?? 0,
      changeAmount: (r['change_amount'] as int?) ?? 0,
      paymentStatus: r['payment_status'] as String,
      paymentMethod: r['payment_method'] as String,
      dueDate: r['due_date'] as String?,
      isRevised: ((r['is_revised'] as int?) ?? 0) == 1,
      revisionCashRefund: revisionCashRefund,
      items: itemRows.map((ir) {
        return ReceiptItemLine(
          invoiceItemId: ir['id'] as int,
          productId: ir['product_id'] as int,
          productCode: ir['product_code'] as String,
          productName: ir['product_name'] as String,
          qtyBal: (ir['qty_bal'] as int?) ?? 0,
          qtyPakRemainder: (ir['qty_pak_remainder'] as int?) ?? 0,
          qtyPakTotal: ir['qty_pak_total'] as int,
          pakPerBal: (ir['pak_per_bal'] as int?) ?? 1,
          sellPricePak: ir['sell_price_pak'] as int,
          subtotal: ir['subtotal'] as int,
        );
      }).toList(),
      bsItems: bsItems,
    );
  }

  @override
  Future<void> markInvoicePrinted(int invoiceId) async {
    final db = await _dbService.database;
    await db.update(
      'invoices',
      {'printed_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [invoiceId],
    );
  }

  @override
  Future<void> reviseInvoice({
    required int invoiceId,
    required String reason,
    required List<InvoiceRevisionItemInput> updatedItems,
  }) async {
    final session = await _assertActivePrimaryWriter();
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const PosValidationException('Alasan revisi nota wajib diisi.');
    }
    if (updatedItems.isEmpty) {
      throw const PosValidationException('Nota harus memiliki minimal 1 item.');
    }

    var newGrossTotal = 0;
    var totalNewPak = 0;
    for (final u in updatedItems) {
      if (u.newQtyBal < 0 || u.newQtyPakRemainder < 0) {
        throw PosValidationException(
          'Jumlah ${u.productName} tidak boleh negatif.',
        );
      }
      totalNewPak += u.newQtyPakTotal;
      newGrossTotal += u.newSubtotal;
    }
    if (totalNewPak <= 0) {
      throw const PosValidationException(
        'Total kuantitas nota setelah revisi harus lebih dari 0 Pak.',
      );
    }

    final db = await _dbService.database;
    final now = DateTime.now();
    final nowIso = now.toIso8601String();

    await db.transaction((txn) async {
      final invRows = await txn.query(
        'invoices',
        where: 'id = ?',
        whereArgs: [invoiceId],
        limit: 1,
      );
      if (invRows.isEmpty) {
        throw const PosValidationException('Nota tidak ditemukan.');
      }
      final inv = invRows.first;
      final tripId = inv['trip_id'] as int;
      final storeId = inv['store_id'] as int;
      final invoiceNo = inv['invoice_no'] as String;
      final oldGrossTotal = inv['gross_total'] as int;
      final oldBsDeduction = (inv['bs_deduction_total'] as int?) ?? 0;
      final oldDepositUsed = (inv['deposit_used'] as int?) ?? 0;
      final oldNetPayable = inv['net_payable'] as int;
      final oldPaidAmount = (inv['paid_amount'] as int?) ?? 0;

      final tripRows = await txn.query(
        'trips',
        columns: ['status'],
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      if (tripRows.isEmpty || tripRows.first['status'] != 'active') {
        throw const PosValidationException(
          'Revisi nota hanya diizinkan saat perjalanan berstatus Aktif.',
        );
      }

      // Kru cannot revise if invoice already has subsequent receivable payments or validated transfers.
      if (!session.isBos) {
        final followUpPayments = await txn.query(
          'payments',
          columns: ['id'],
          where:
              "invoice_id = ? AND (payment_scope = 'old_receivable' OR validation_status = 'confirmed' AND method = 'bank_transfer')",
          whereArgs: [invoiceId],
          limit: 1,
        );
        if (followUpPayments.isNotEmpty) {
          throw const PosValidationException(
            'Nota sudah memiliki pembayaran/validasi lanjutan dan hanya dapat diaudit oleh Bos.',
          );
        }
      }

      // Check BS return attached to invoice and protect consumed Store Deposit (TC-14).
      final bsRows = await txn.query(
        'bs_returns',
        where: 'invoice_id = ?',
        whereArgs: [invoiceId],
        limit: 1,
      );
      final totalBsValue =
          bsRows.isNotEmpty ? (bsRows.first['total_bs_value'] as int) : 0;
      final oldExcessToDeposit = bsRows.isNotEmpty
          ? ((bsRows.first['excess_to_deposit'] as int?) ?? 0)
          : 0;

      final newBsDeducted = math.min(totalBsValue, newGrossTotal);
      final newExcessToDeposit = math.max(0, totalBsValue - newGrossTotal);
      final newAfterBs = newGrossTotal - newBsDeducted;

      if (newAfterBs < oldDepositUsed) {
        throw PosValidationException(
          'Revisi ditolak: nilai tagihan setelah BS (${formatRupiahValue(newAfterBs)}) lebih kecil dari deposit toko yang sudah terpakai (${formatRupiahValue(oldDepositUsed)}).',
        );
      }

      final storeRows = await txn.query(
        'stores',
        columns: ['deposit_balance'],
        where: 'id = ?',
        whereArgs: [storeId],
        limit: 1,
      );
      final currentStoreDeposit =
          (storeRows.first['deposit_balance'] as int?) ?? 0;
      final depositDelta = newExcessToDeposit - oldExcessToDeposit;
      final newStoreDeposit = currentStoreDeposit + depositDelta;
      if (newStoreDeposit < 0) {
        throw const PosValidationException(
          'Revisi ditolak: deposit toko dari retur BS ini sudah terpakai pada transaksi lain.',
        );
      }

      final newNetPayable = newAfterBs - oldDepositUsed;

      // Capture before snapshot for audit_logs.
      final oldItemsRows = await txn.query(
        'invoice_items',
        where: 'invoice_id = ?',
        whereArgs: [invoiceId],
      );
      final beforeSnapshot = {
        'gross_total': oldGrossTotal,
        'bs_deduction_total': oldBsDeduction,
        'deposit_used': oldDepositUsed,
        'net_payable': oldNetPayable,
        'paid_amount': oldPaidAmount,
        'items': oldItemsRows
            .map((r) => {
                  'product_id': r['product_id'],
                  'qty_pak_total': r['qty_pak_total'],
                  'subtotal': r['subtotal'],
                })
            .toList(),
      };

      // Adjust stock mutations against original vehicle allocations.
      final tvRows = await txn.query(
        'trip_vehicles',
        columns: ['vehicle_id'],
        where: 'trip_id = ?',
        whereArgs: [tripId],
        orderBy: 'deduction_priority ASC',
      );

      for (final u in updatedItems) {
        final itemRows = await txn.query(
          'invoice_items',
          where: 'id = ? AND invoice_id = ?',
          whereArgs: [u.invoiceItemId, invoiceId],
          limit: 1,
        );
        if (itemRows.isEmpty) continue;
        final oldQty = itemRows.first['qty_pak_total'] as int;
        final newQty = u.newQtyPakTotal;

        if (newQty < oldQty) {
          var toReturn = oldQty - newQty;
          final allocs = await txn.query(
            'invoice_item_allocations',
            where: 'invoice_item_id = ?',
            whereArgs: [u.invoiceItemId],
            orderBy: 'id DESC',
          );
          for (final alloc in allocs) {
            if (toReturn <= 0) break;
            final allocId = alloc['id'] as int;
            final vehicleId = alloc['vehicle_id'] as int;
            final allocQty = alloc['qty_pak'] as int;
            final unitCost = (alloc['unit_cost_pak'] as int?) ?? 0;
            if (allocQty <= 0) continue;

            final returnHere = math.min(toReturn, allocQty);
            final curBalRows = await txn.rawQuery(
              '''
              SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS saldo
              FROM stock_mutations
              WHERE trip_id = ? AND product_id = ? AND vehicle_id = ?
              ''',
              [tripId, u.productId, vehicleId],
            );
            final curBal = (curBalRows.first['saldo'] as int?) ?? 0;
            final curHpp = await _lookupVehicleHppOrDefault(
              txn,
              tripId: tripId,
              productId: u.productId,
              vehicleId: vehicleId,
            );
            final reweightedHpp = computeMovingAverageCost(
              oldQty: curBal,
              oldHpp: curHpp,
              addQty: returnHere,
              addCost: unitCost,
            );

            await txn.insert('stock_mutations', {
              'client_uuid': const Uuid().v4(),
              'trip_id': tripId,
              'product_id': u.productId,
              'vehicle_id': vehicleId,
              'direction': 'in',
              'type': 'revision_in',
              'qty_pak': returnHere,
              'unit_cost_pak': reweightedHpp,
              'reference_type': 'invoice_revision',
              'reference_id': invoiceId,
              'reason': 'Revisi nota $invoiceNo: $trimmedReason',
              'created_by': session.userId ?? 1,
              'created_at': nowIso,
            });

            if (returnHere == allocQty) {
              await txn.delete(
                'invoice_item_allocations',
                where: 'id = ?',
                whereArgs: [allocId],
              );
            } else {
              await txn.update(
                'invoice_item_allocations',
                {'qty_pak': allocQty - returnHere},
                where: 'id = ?',
                whereArgs: [allocId],
              );
            }
            toReturn -= returnHere;
          }
        } else if (newQty > oldQty) {
          var extraNeed = newQty - oldQty;
          for (final tv in tvRows) {
            if (extraNeed <= 0) break;
            final vehicleId = tv['vehicle_id'] as int;
            final balRows = await txn.rawQuery(
              '''
              SELECT COALESCE(SUM(CASE WHEN direction = 'in' THEN qty_pak ELSE -qty_pak END), 0) AS saldo
              FROM stock_mutations
              WHERE trip_id = ? AND product_id = ? AND vehicle_id = ?
              ''',
              [tripId, u.productId, vehicleId],
            );
            final avail = (balRows.first['saldo'] as int?) ?? 0;
            if (avail <= 0) continue;

            final take = math.min(extraNeed, avail);
            final unitCost = await _lookupVehicleHppOrDefault(
              txn,
              tripId: tripId,
              productId: u.productId,
              vehicleId: vehicleId,
            );

            await txn.insert('invoice_item_allocations', {
              'invoice_item_id': u.invoiceItemId,
              'vehicle_id': vehicleId,
              'qty_pak': take,
              'unit_cost_pak': unitCost,
            });

            await txn.insert('stock_mutations', {
              'client_uuid': const Uuid().v4(),
              'trip_id': tripId,
              'product_id': u.productId,
              'vehicle_id': vehicleId,
              'direction': 'out',
              'type': 'revision_out',
              'qty_pak': take,
              'unit_cost_pak': unitCost,
              'reference_type': 'invoice_revision',
              'reference_id': invoiceId,
              'reason': 'Revisi nota $invoiceNo: $trimmedReason',
              'created_by': session.userId ?? 1,
              'created_at': nowIso,
            });
            extraNeed -= take;
          }
          if (extraNeed > 0) {
            throw PosValidationException(
              'Stok tambahan ${u.productName} tidak mencukupi (kurang $extraNeed Pak).',
            );
          }
        }

        await txn.update(
          'invoice_items',
          {
            'qty_bal': u.newQtyBal,
            'qty_pak_remainder': u.newQtyPakRemainder,
            'qty_pak_total': newQty,
            'subtotal': u.newSubtotal,
          },
          where: 'id = ?',
          whereArgs: [u.invoiceItemId],
        );
      }

      if (bsRows.isNotEmpty && depositDelta != 0) {
        final bsId = bsRows.first['id'] as int;
        await txn.update(
          'bs_returns',
          {
            'deducted_to_invoice': newBsDeducted,
            'excess_to_deposit': newExcessToDeposit,
          },
          where: 'id = ?',
          whereArgs: [bsId],
        );
        await txn.insert('store_deposit_mutations', {
          'client_uuid': const Uuid().v4(),
          'store_id': storeId,
          'trip_id': tripId,
          'direction': depositDelta > 0 ? 'credit' : 'debit',
          'amount': depositDelta.abs(),
          'reference_type': 'invoice_revision',
          'reference_id': invoiceId,
          'created_at': nowIso,
        });
        await txn.update(
          'stores',
          {'deposit_balance': newStoreDeposit, 'updated_at': nowIso},
          where: 'id = ?',
          whereArgs: [storeId],
        );
      }

      // Sync pending bank transfer payment amount if revised before validation.
      final pendingTransfers = await txn.query(
        'payments',
        where:
            "invoice_id = ? AND payment_scope = 'new_invoice' AND method = 'bank_transfer' AND validation_status = 'pending'",
        whereArgs: [invoiceId],
      );
      for (final pt in pendingTransfers) {
        final ptId = pt['id'] as int;
        if (newNetPayable > 0) {
          await txn.update(
            'payments',
            {'amount': newNetPayable},
            where: 'id = ?',
            whereArgs: [ptId],
          );
        } else {
          await txn.delete('payments', where: 'id = ?', whereArgs: [ptId]);
        }
      }

      // Recalculate paid_amount & refund/deposit adjustment if overpaid after revision.
      int newPaidAmount = oldPaidAmount;
      int transferExcessToDeposit = 0;
      if (oldPaidAmount > newNetPayable) {
        final excessPaid = oldPaidAmount - newNetPayable;
        newPaidAmount = newNetPayable;

        final confirmedCashRow = await txn.rawQuery(
          '''
          SELECT COALESCE(SUM(amount), 0) AS total
          FROM payments
          WHERE invoice_id = ? AND method = 'cash' AND validation_status = 'confirmed'
          ''',
          [invoiceId],
        );
        final confirmedCashNet =
            math.max(0, (confirmedCashRow.first['total'] as int?) ?? 0);
        final cashRefund = math.min(excessPaid, confirmedCashNet);
        transferExcessToDeposit = excessPaid - cashRefund;

        if (cashRefund > 0) {
          await txn.insert('payments', {
            'client_uuid': const Uuid().v4(),
            'trip_id': tripId,
            'store_id': storeId,
            'visit_id': inv['visit_id'],
            'invoice_id': invoiceId,
            'method': 'cash',
            'payment_scope': 'new_invoice',
            'amount': -cashRefund,
            'cash_received': 0,
            'change_amount': cashRefund,
            'validation_status': 'confirmed',
            'created_by': session.userId ?? 1,
            'created_at': nowIso,
          });
        }

        if (transferExcessToDeposit > 0) {
          await txn.insert('store_deposit_mutations', {
            'client_uuid': const Uuid().v4(),
            'store_id': storeId,
            'trip_id': tripId,
            'direction': 'credit',
            'amount': transferExcessToDeposit,
            'reference_type': 'revision_transfer_excess',
            'reference_id': invoiceId,
            'created_at': nowIso,
          });
          await txn.rawUpdate(
            '''
            UPDATE stores
            SET deposit_balance = deposit_balance + ?, updated_at = ?
            WHERE id = ?
            ''',
            [transferExcessToDeposit, nowIso, storeId],
          );
        }
      }

      final String newPaymentStatus;
      if (newNetPayable == 0 || newPaidAmount >= newNetPayable) {
        newPaymentStatus = 'paid';
      } else if (newPaidAmount > 0) {
        newPaymentStatus = 'partial';
      } else {
        newPaymentStatus = 'unpaid';
      }

      String? newDueDate = inv['due_date'] as String?;
      if (newPaymentStatus != 'paid' &&
          (newDueDate == null || newDueDate.isEmpty)) {
        final dt = now.add(const Duration(days: 7));
        newDueDate =
            '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      }

      await txn.update(
        'invoices',
        {
          'gross_total': newGrossTotal,
          'bs_deduction_total': newBsDeducted,
          'net_payable': newNetPayable,
          'paid_amount': newPaidAmount,
          'payment_status': newPaymentStatus,
          'due_date': newPaymentStatus == 'paid' ? null : newDueDate,
          'is_revised': 1,
        },
        where: 'id = ?',
        whereArgs: [invoiceId],
      );

      final afterSnapshot = {
        'gross_total': newGrossTotal,
        'bs_deduction_total': newBsDeducted,
        'deposit_used': oldDepositUsed,
        'net_payable': newNetPayable,
        'paid_amount': newPaidAmount,
        if (transferExcessToDeposit > 0)
          'transfer_excess_to_deposit': transferExcessToDeposit,
        'items': updatedItems
            .map((u) => {
                  'product_id': u.productId,
                  'qty_pak_total': u.newQtyPakTotal,
                  'subtotal': u.newSubtotal,
                })
            .toList(),
      };

      await txn.insert('audit_logs', {
        'actor_id': session.userId ?? 1,
        'action': 'invoice_revision',
        'target_type': 'invoice',
        'target_id': invoiceId,
        'reason': trimmedReason,
        'before_json': jsonEncode(beforeSnapshot),
        'after_json': jsonEncode(afterSnapshot),
        'device_id': session.deviceId,
        'created_at': nowIso,
      });

      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'invoice_revision',
        entityId: invoiceId,
        httpMethod: 'PUT',
        endpoint: '/api/v1/invoices/$invoiceId/revise',
        payload: {
          'invoice_id': invoiceId,
          'reason': trimmedReason,
          'after': afterSnapshot,
        },
      );
    });
  }

  @override
  Future<List<InvoiceRevisionLogEntry>> getInvoiceRevisions(
    int invoiceId,
  ) async {
    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT a.id, a.reason, a.before_json, a.after_json, a.created_at,
             COALESCE(u.name, 'Pengguna') AS actor_name
      FROM audit_logs a
      LEFT JOIN users u ON u.id = a.actor_id
      WHERE a.action = 'invoice_revision'
        AND a.target_type = 'invoice'
        AND a.target_id = ?
      ORDER BY a.id DESC
      ''',
      [invoiceId],
    );

    return rows.map((r) {
      final beforeMap =
          jsonDecode((r['before_json'] as String?) ?? '{}') as Map<String, dynamic>;
      final afterMap =
          jsonDecode((r['after_json'] as String?) ?? '{}') as Map<String, dynamic>;

      return InvoiceRevisionLogEntry(
        id: r['id'] as int,
        actorName: r['actor_name'] as String,
        reason: r['reason'] as String,
        beforeGross: (beforeMap['gross_total'] as int?) ?? 0,
        beforeNet: (beforeMap['net_payable'] as int?) ?? 0,
        afterGross: (afterMap['gross_total'] as int?) ?? 0,
        afterNet: (afterMap['net_payable'] as int?) ?? 0,
        createdAt: r['created_at'] as String,
      );
    }).toList();
  }

  static String formatRupiahValue(int amount) => 'Rp$amount';

  @override
  Future<List<TripInvoiceListItem>> getTripInvoices(int tripId) async {
    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT i.id, i.invoice_no, s.name AS store_name, i.net_payable, i.paid_amount,
             i.payment_status, i.is_revised, i.printed_at, i.created_at,
             COALESCE(p.method, 'credit') AS payment_method
      FROM invoices i
      INNER JOIN stores s ON s.id = i.store_id
      LEFT JOIN payments p ON p.invoice_id = i.id AND p.payment_scope = 'new_invoice'
      WHERE i.trip_id = ?
      ORDER BY i.id DESC
      ''',
      [tripId],
    );
    return rows.map((r) {
      return TripInvoiceListItem(
        id: r['id'] as int,
        invoiceNo: r['invoice_no'] as String,
        storeName: r['store_name'] as String,
        netPayable: r['net_payable'] as int,
        paidAmount: (r['paid_amount'] as int?) ?? 0,
        paymentStatus: r['payment_status'] as String,
        paymentMethod: r['payment_method'] as String,
        isRevised: ((r['is_revised'] as int?) ?? 0) == 1,
        printedAt: r['printed_at'] as String?,
        createdAt: r['created_at'] as String,
      );
    }).toList();
  }

  @override
  Future<List<TripReceivableItem>> getAllReceivables() async {
    final db = await _dbService.database;
    final rows = await db.rawQuery('''
      SELECT i.id AS invoice_id, i.invoice_no, i.store_id, i.net_payable,
             i.paid_amount, i.due_date, s.code AS store_code, s.name AS store_name
      FROM invoices i
      INNER JOIN stores s ON s.id = i.store_id
      WHERE i.payment_status IN ('unpaid', 'partial')
        AND i.net_payable > i.paid_amount
      ORDER BY CASE WHEN i.due_date IS NULL THEN 1 ELSE 0 END,
               i.due_date ASC,
               i.id ASC
    ''');

    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    return rows.map((r) {
      final dueStr = r['due_date'] as String?;
      final parsedDue = dueStr != null ? DateTime.tryParse(dueStr) : null;
      final daysLeft = parsedDue != null
          ? DateTime(parsedDue.year, parsedDue.month, parsedDue.day)
              .difference(todayDate)
              .inDays
          : 999;

      final netPayable = r['net_payable'] as int;
      final paid = (r['paid_amount'] as int?) ?? 0;

      return TripReceivableItem(
        invoiceId: r['invoice_id'] as int,
        invoiceNo: r['invoice_no'] as String,
        storeId: r['store_id'] as int,
        storeCode: r['store_code'] as String,
        storeName: r['store_name'] as String,
        netPayable: netPayable,
        paidAmount: paid,
        remainingDebt: netPayable - paid,
        dueDate: dueStr,
        daysUntilDue: daysLeft,
      );
    }).toList();
  }

  @override
  Future<List<TripBsGroupedItem>> getTripBsGrouped(int tripId) async {
    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(w.name, 'Gudang Belum Ditentukan') AS warehouse_name,
             bc.name AS category_name,
             SUM(bri.qty_pak) AS total_qty_pak,
             SUM(bri.subtotal_value) AS total_value,
             COUNT(DISTINCT br.id) AS return_count
      FROM bs_return_items bri
      INNER JOIN bs_returns br ON br.id = bri.bs_return_id
      INNER JOIN bs_categories bc ON bc.id = bri.bs_category_id
      LEFT JOIN warehouses w ON w.id = COALESCE(bri.warehouse_id, bc.default_warehouse_id)
      WHERE br.trip_id = ?
      GROUP BY COALESCE(w.name, 'Gudang Belum Ditentukan'), bc.name
      ORDER BY warehouse_name ASC, category_name ASC
      ''',
      [tripId],
    );

    return rows.map((r) {
      return TripBsGroupedItem(
        warehouseName: r['warehouse_name'] as String,
        categoryName: r['category_name'] as String,
        totalQtyPak: (r['total_qty_pak'] as int?) ?? 0,
        totalValue: (r['total_value'] as int?) ?? 0,
        returnCount: (r['return_count'] as int?) ?? 0,
      );
    }).toList();
  }

  @override
  Future<TripPosMetrics> getTripMetrics(int tripId) async {
    final db = await _dbService.database;
    final visitedRow = await db.rawQuery(
      'SELECT COUNT(DISTINCT store_id) AS cnt FROM store_visits WHERE trip_id = ?',
      [tripId],
    );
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
    final expenseRow = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) AS total FROM trip_expenses WHERE trip_id = ?',
      [tripId],
    );
    final transferRow = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt
      FROM payments
      WHERE trip_id = ? AND method = 'bank_transfer' AND validation_status = 'pending'
      ''',
      [tripId],
    );

    final today = DateTime.now();
    final todayIso =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final overdueRow = await db.rawQuery(
      '''
      SELECT COUNT(DISTINCT store_id) AS cnt
      FROM invoices
      WHERE payment_status IN ('unpaid', 'partial')
        AND net_payable > paid_amount
        AND due_date IS NOT NULL
        AND due_date <= ?
      ''',
      [todayIso],
    );

    final session = await _dbService.getLocalSession();
    var estimatedProfit = 0;
    if (session.isBos) {
      final revRow = await db.rawQuery(
        'SELECT COALESCE(SUM(gross_total), 0) AS total FROM invoices WHERE trip_id = ?',
        [tripId],
      );
      final hppRow = await db.rawQuery(
        '''
        SELECT COALESCE(SUM(iia.qty_pak * COALESCE(iia.unit_cost_pak, p.default_modal_pak, 0)), 0) AS total_hpp
        FROM invoice_item_allocations iia
        INNER JOIN invoice_items ii ON ii.id = iia.invoice_item_id
        INNER JOIN invoices i ON i.id = ii.invoice_id
        INNER JOIN products p ON p.id = ii.product_id
        WHERE i.trip_id = ?
        ''',
        [tripId],
      );
      final bsVarRow = await db.rawQuery(
        'SELECT COALESCE(SUM(bs_variance), 0) AS total_var FROM warehouse_purchases WHERE trip_id = ?',
        [tripId],
      );
      final rev = (revRow.first['total'] as int?) ?? 0;
      final hpp = (hppRow.first['total_hpp'] as int?) ?? 0;
      final bsVar = (bsVarRow.first['total_var'] as int?) ?? 0;
      final exp = (expenseRow.first['total'] as int?) ?? 0;
      estimatedProfit = rev - hpp + bsVar - exp;
    }

    return TripPosMetrics(
      visitedStoreCount: (visitedRow.first['cnt'] as int?) ?? 0,
      cashFromNewInvoices: (newCashRow.first['total'] as int?) ?? 0,
      cashFromOldReceivables: (oldCashRow.first['total'] as int?) ?? 0,
      totalExpenses: (expenseRow.first['total'] as int?) ?? 0,
      pendingTransferCount: (transferRow.first['cnt'] as int?) ?? 0,
      overdueStoreCount: (overdueRow.first['cnt'] as int?) ?? 0,
      estimatedProfit: estimatedProfit,
    );
  }
}

final posRepositoryProvider = Provider<PosRepository>((ref) {
  return LocalPosRepository(ref.watch(databaseServiceProvider));
});
