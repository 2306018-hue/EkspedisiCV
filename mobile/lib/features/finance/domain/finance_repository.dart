import 'finance_entities.dart';

abstract interface class FinanceRepository {
  Future<List<BankTransferItem>> getBankTransfers({required String statusFilter});

  Future<void> approveBankTransfer({
    required int paymentId,
    String? collisionResolution, // 'store_deposit' | 'cash_refund'
    String? collisionReason,
  });

  Future<void> rejectBankTransfer({
    required int paymentId,
    required String reason,
  });

  Future<TripReconciliationReport> getTripReconciliation(int tripId);

  Future<void> closeTrip({
    required int tripId,
    required int crewCommission,
    String? reconciliationNote,
  });

  Future<List<ClosedTripSummaryItem>> getClosedTrips();

  Future<List<SyncQueueEntry>> getSyncQueue();
  Future<SyncRunResult> processSyncQueue();
  Future<SyncRunResult> simulateDuplicateRetry(int syncQueueId);

  Future<HandoverStatusInfo> getHandoverStatus();
  Future<void> handoverPrimaryDevice({
    required bool makeThisDevicePrimary,
    required String reason,
  });

  Future<BackupExportResult> exportBackupJson();
  Future<RestoreResult> restoreBackupJson(String rawJson);
}
