import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shell/app_session_provider.dart';
import '../../trips/presentation/trip_providers.dart';
import '../data/local_finance_repository.dart';
import '../domain/finance_entities.dart';

class TransferStatusFilterNotifier extends Notifier<String> {
  @override
  String build() => 'Menunggu';
  void select(String value) => state = value;
}

final transferStatusFilterProvider =
    NotifierProvider<TransferStatusFilterNotifier, String>(
      TransferStatusFilterNotifier.new,
    );

final bankTransfersProvider = FutureProvider<List<BankTransferItem>>((
  ref,
) async {
  final session = ref.watch(appSessionProvider).value;
  if (session == null || !session.isBos) return const [];
  final filter = ref.watch(transferStatusFilterProvider);
  return ref.read(financeRepositoryProvider).getBankTransfers(
    statusFilter: filter,
  );
});

final currentTripReconciliationProvider =
    FutureProvider<TripReconciliationReport?>((ref) async {
  final session = ref.watch(appSessionProvider).value;
  if (session == null || !session.isBos) return null;
  final trip = ref.watch(currentTripProvider).value;
  if (trip == null) return null;
  return ref.read(financeRepositoryProvider).getTripReconciliation(trip.id);
});

final tripReconciliationByIdProvider =
    FutureProvider.family<TripReconciliationReport, int>((ref, tripId) {
  return ref.read(financeRepositoryProvider).getTripReconciliation(tripId);
});

final closedTripsProvider = FutureProvider<List<ClosedTripSummaryItem>>((ref) {
  final session = ref.watch(appSessionProvider).value;
  if (session == null || !session.isBos) return Future.value(const []);
  return ref.read(financeRepositoryProvider).getClosedTrips();
});

final syncQueueProvider = FutureProvider<List<SyncQueueEntry>>((ref) {
  return ref.read(financeRepositoryProvider).getSyncQueue();
});

final handoverStatusProvider = FutureProvider<HandoverStatusInfo>((ref) {
  ref.watch(appSessionProvider);
  ref.watch(currentTripProvider);
  return ref.read(financeRepositoryProvider).getHandoverStatus();
});
