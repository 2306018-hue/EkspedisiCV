import 'cashbook_entities.dart';

abstract interface class CashbookRepository {
  Future<TripCashSummary> getTripCashSummary(int tripId);
  Future<void> addExpense({
    required int tripId,
    required String category,
    required String description,
    required int amount,
  });
}
