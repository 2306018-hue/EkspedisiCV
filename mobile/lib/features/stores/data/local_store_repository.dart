import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../domain/store_entities.dart';
import '../domain/store_repository.dart';

class LocalStoreRepository implements StoreRepository {
  LocalStoreRepository(this._dbService);

  final DatabaseService _dbService;

  Future<void> _assertPrimaryWriter() async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated) {
      throw const StoreValidationException('Silakan masuk aplikasi terlebih dahulu.');
    }
    if (!session.isPrimaryWriter) {
      throw const StoreValidationException(
        'Perangkat ini dalam Mode Lihat. Perubahan data hanya dapat dilakukan dari HP Utama.',
      );
    }
  }

  Future<void> _assertBosPrimaryWriter() async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated || !session.isBos) {
      throw const StoreValidationException(
        'Akses ditolak. Hanya Bos yang dapat mengatur harga khusus toko.',
      );
    }
    if (!session.isPrimaryWriter) {
      throw const StoreValidationException(
        'Perangkat ini dalam Mode Lihat. Perubahan harga khusus hanya dapat dilakukan dari HP Utama.',
      );
    }
  }

  @override
  Future<List<StoreEntity>> getStores() async {
    final db = await _dbService.database;
    final rows = await db.rawQuery('''
      SELECT s.*,
        COALESCE((
          SELECT SUM(CASE WHEN i.net_payable > i.paid_amount THEN i.net_payable - i.paid_amount ELSE 0 END)
          FROM invoices i
          WHERE i.store_id = s.id AND i.payment_status IN ('unpaid', 'partial')
        ), 0) AS outstanding_debt
      FROM stores s
      ORDER BY s.is_active DESC, s.name ASC
    ''');
    return rows.map(StoreEntity.fromMap).toList();
  }

  @override
  Future<StoreEntity?> getStoreById(int id) async {
    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT s.*,
        COALESCE((
          SELECT SUM(CASE WHEN i.net_payable > i.paid_amount THEN i.net_payable - i.paid_amount ELSE 0 END)
          FROM invoices i
          WHERE i.store_id = s.id AND i.payment_status IN ('unpaid', 'partial')
        ), 0) AS outstanding_debt
      FROM stores s
      WHERE s.id = ?
      LIMIT 1
      ''',
      [id],
    );
    if (rows.isEmpty) return null;
    return StoreEntity.fromMap(rows.first);
  }

  @override
  Future<int> saveStore(StoreEntity store) async {
    await _assertPrimaryWriter();
    final name = store.name.trim();
    if (name.isEmpty) {
      throw const StoreValidationException('Nama toko wajib diisi.');
    }

    final db = await _dbService.database;
    var code = store.code.trim().toUpperCase();
    if (code.isEmpty) {
      final maxRow = await db.rawQuery('SELECT COALESCE(MAX(id), 0) AS max_id FROM stores');
      final nextNum = ((maxRow.first['max_id'] as int?) ?? 0) + 1;
      code = 'TOKO-${nextNum.toString().padLeft(3, '0')}';
    }

    final dupWhere = store.id == null
        ? 'UPPER(TRIM(code)) = ?'
        : 'UPPER(TRIM(code)) = ? AND id != ?';
    final dupArgs = store.id == null ? [code] : [code, store.id];
    final dupRows = await db.query(
      'stores',
      columns: ['id'],
      where: dupWhere,
      whereArgs: dupArgs,
      limit: 1,
    );
    if (dupRows.isNotEmpty) {
      throw const StoreValidationException('Kode toko sudah digunakan toko lain.');
    }

    final now = DateTime.now().toIso8601String();
    final qrToken = store.qrToken.trim().isEmpty
        ? 'MJ-$code-${const Uuid().v4().substring(0, 6).toUpperCase()}'
        : store.qrToken.trim();
    final clientUuid =
        store.clientUuid.trim().isEmpty ? const Uuid().v4() : store.clientUuid;

    final payload = {
      'code': code,
      'name': name,
      'owner_name': store.ownerName?.trim().isEmpty == true
          ? null
          : store.ownerName?.trim(),
      'phone': store.phone?.trim().isEmpty == true ? null : store.phone?.trim(),
      'address': store.address?.trim().isEmpty == true
          ? null
          : store.address?.trim(),
      'is_active': store.isActive ? 1 : 0,
      'updated_at': now,
    };

    if (store.id == null) {
      return db.transaction((txn) async {
        final storeId = await txn.insert('stores', {
          ...payload,
          'client_uuid': clientUuid,
          'qr_token': qrToken,
          'deposit_balance': 0,
        });
        await SyncQueueWriter.enqueue(
          txn,
          clientUuid: clientUuid,
          entityType: 'store',
          entityId: storeId,
          httpMethod: 'POST',
          endpoint: '/api/v1/stores',
          payload: {
            'client_uuid': clientUuid,
            'code': code,
            'name': store.name.trim(),
            'qr_token': qrToken,
          },
          createdAt: now,
        );
        return storeId;
      });
    } else {
      await db.transaction((txn) async {
        await txn.update(
          'stores',
          payload,
          where: 'id = ?',
          whereArgs: [store.id],
        );
        await SyncQueueWriter.enqueueNew(
          txn,
          entityType: 'store_update',
          entityId: store.id!,
          httpMethod: 'PUT',
          endpoint: '/api/v1/stores/${store.id}',
          payload: {
            'store_id': store.id,
            ...payload,
          },
        );
      });
      return store.id!;
    }
  }

  @override
  Future<List<StoreSpecialPriceEntity>> getStoreSpecialPrices(int storeId) async {
    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT sp.id, sp.store_id, sp.product_id, sp.sell_price_pak AS special_sell_price_pak,
             p.code AS product_code, p.name AS product_name,
             p.pak_per_bal, p.default_sell_price_pak
      FROM store_product_prices sp
      INNER JOIN products p ON p.id = sp.product_id
      WHERE sp.store_id = ?
      ORDER BY p.name ASC
      ''',
      [storeId],
    );
    return rows.map(StoreSpecialPriceEntity.fromMap).toList();
  }

  @override
  Future<void> saveStoreSpecialPrice({
    required int storeId,
    required int productId,
    required int sellPricePak,
  }) async {
    await _assertBosPrimaryWriter();
    if (productId <= 0) {
      throw const StoreValidationException('Produk wajib dipilih.');
    }
    if (sellPricePak <= 0) {
      throw const StoreValidationException(
        'Harga khusus per Pak harus lebih dari Rp0.',
      );
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      final priceId = await txn.insert(
        'store_product_prices',
        {
          'store_id': storeId,
          'product_id': productId,
          'sell_price_pak': sellPricePak,
          'updated_at': nowIso,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'store_special_price',
        entityId: priceId,
        httpMethod: 'PUT',
        endpoint: '/api/v1/stores/$storeId/special-prices',
        payload: {
          'store_id': storeId,
          'product_id': productId,
          'sell_price_pak': sellPricePak,
        },
      );
    });
  }

  @override
  Future<void> deleteStoreSpecialPrice(int id) async {
    await _assertBosPrimaryWriter();
    final db = await _dbService.database;
    await db.transaction((txn) async {
      await txn.delete(
        'store_product_prices',
        where: 'id = ?',
        whereArgs: [id],
      );
      await SyncQueueWriter.enqueueNew(
        txn,
        entityType: 'store_special_price_delete',
        entityId: id,
        httpMethod: 'DELETE',
        endpoint: '/api/v1/store-special-prices/$id',
        payload: {'special_price_id': id},
      );
    });
  }

  @override
  Future<StoreHistoryBundle> getStoreHistory(int storeId) async {
    final db = await _dbService.database;
    final invoiceRows = await db.query(
      'invoices',
      where: 'store_id = ?',
      whereArgs: [storeId],
      orderBy: 'created_at DESC',
    );
    final invoices = invoiceRows.map(StoreInvoiceSummary.fromMap).toList();
    final receivables = invoices
        .where((i) => i.paymentStatus != 'paid' && i.remainingDebt > 0)
        .toList();

    final depositRows = await db.query(
      'store_deposit_mutations',
      where: 'store_id = ?',
      whereArgs: [storeId],
      orderBy: 'created_at DESC',
    );
    final depositEvents = depositRows.map(StoreDepositEvent.fromMap).toList();

    final bsRows = await db.query(
      'bs_returns',
      where: 'store_id = ?',
      whereArgs: [storeId],
      orderBy: 'created_at DESC',
    );
    final bsReturns = bsRows.map(StoreBsSummary.fromMap).toList();

    return StoreHistoryBundle(
      invoices: invoices,
      receivables: receivables,
      depositEvents: depositEvents,
      bsReturns: bsReturns,
    );
  }
}

final storeRepositoryProvider = Provider<StoreRepository>((ref) {
  return LocalStoreRepository(ref.watch(databaseServiceProvider));
});
