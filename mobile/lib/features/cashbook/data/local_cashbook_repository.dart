import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../domain/cashbook_entities.dart';
import '../domain/cashbook_repository.dart';

class LocalCashbookRepository implements CashbookRepository {
  LocalCashbookRepository(this._dbService);

  final DatabaseService _dbService;

  @override
  Future<TripCashSummary> getTripCashSummary(int tripId) async {
    final db = await _dbService.database;
    final tripRows = await db.query(
      'trips',
      columns: ['id', 'trip_code', 'opening_cash'],
      where: 'id = ?',
      whereArgs: [tripId],
      limit: 1,
    );
    if (tripRows.isEmpty) {
      throw const CashbookValidationException('Perjalanan tidak ditemukan.');
    }
    final tripRow = tripRows.first;

    final tBaruRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE trip_id = ? AND method = 'cash' AND payment_scope = 'new_invoice' AND validation_status = 'confirmed'
      ''',
      [tripId],
    );
    final tLamaRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE trip_id = ? AND method = 'cash' AND payment_scope = 'old_receivable' AND validation_status = 'confirmed'
      ''',
      [tripId],
    );
    final transferRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM payments
      WHERE trip_id = ? AND method = 'bank_transfer'
      ''',
      [tripId],
    );
    final invNonCashRow = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(bs_deduction_total), 0) AS bs_total,
             COALESCE(SUM(deposit_used), 0) AS dep_total
      FROM invoices
      WHERE trip_id = ?
      ''',
      [tripId],
    );

    final expenseRows = await db.query(
      'trip_expenses',
      where: 'trip_id = ?',
      whereArgs: [tripId],
      orderBy: 'id DESC',
    );
    final expenses = expenseRows.map(TripExpenseRecord.fromMap).toList();
    final totalExpenses = expenses.fold(0, (s, e) => s + e.amount);

    return TripCashSummary(
      tripId: tripId,
      tripCode: tripRow['trip_code'] as String,
      openingCash: (tripRow['opening_cash'] as int?) ?? 0,
      cashNewInvoices: (tBaruRow.first['total'] as int?) ?? 0,
      cashOldReceivables: (tLamaRow.first['total'] as int?) ?? 0,
      totalExpenses: totalExpenses,
      pendingTransferTotal: (transferRow.first['total'] as int?) ?? 0,
      bsDeductionTotal: (invNonCashRow.first['bs_total'] as int?) ?? 0,
      depositUsedTotal: (invNonCashRow.first['dep_total'] as int?) ?? 0,
      expenses: expenses,
    );
  }

  @override
  Future<void> addExpense({
    required int tripId,
    required String category,
    required String description,
    required int amount,
  }) async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated) {
      throw const CashbookValidationException(
        'Silakan masuk aplikasi terlebih dahulu.',
      );
    }
    if (!session.isPrimaryWriter) {
      throw const CashbookValidationException(
        'Perangkat ini dalam Mode Lihat. Biaya jalan hanya dapat dicatat dari HP Utama.',
      );
    }
    if (category.trim().isEmpty) {
      throw const CashbookValidationException('Kategori biaya wajib dipilih.');
    }
    if (amount <= 0) {
      throw const CashbookValidationException(
        'Nominal biaya jalan harus lebih dari Rp0.',
      );
    }

    final db = await _dbService.database;
    final tripRows = await db.query(
      'trips',
      columns: ['status'],
      where: 'id = ?',
      whereArgs: [tripId],
      limit: 1,
    );
    if (tripRows.isEmpty || tripRows.first['status'] == 'closed') {
      throw const CashbookValidationException(
        'Perjalanan sudah ditutup dan terkunci.',
      );
    }
    if (!session.isBos && tripRows.first['status'] != 'active') {
      throw const CashbookValidationException(
        'Kru hanya dapat mencatat biaya saat perjalanan berstatus Aktif.',
      );
    }

    final cleanDesc = description.trim().isEmpty
        ? category.trim()
        : description.trim();
    final clientUuid = const Uuid().v4();
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final expenseId = await txn.insert('trip_expenses', {
        'client_uuid': clientUuid,
        'trip_id': tripId,
        'category': category.trim(),
        'description': cleanDesc,
        'amount': amount,
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
      });

      await SyncQueueWriter.enqueue(
        txn,
        clientUuid: clientUuid,
        entityType: 'trip_expense',
        entityId: expenseId,
        httpMethod: 'POST',
        endpoint: '/api/v1/trips/$tripId/expenses',
        payload: {
          'client_uuid': clientUuid,
          'trip_id': tripId,
          'category': category.trim(),
          'description': cleanDesc,
          'amount': amount,
        },
        createdAt: nowIso,
      );
    });
  }
}

final cashbookRepositoryProvider = Provider<CashbookRepository>((ref) {
  return LocalCashbookRepository(ref.watch(databaseServiceProvider));
});
