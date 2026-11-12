import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shell/app_session_provider.dart';
import '../data/local_trip_repository.dart';
import '../domain/trip_entities.dart';

class CurrentTripNotifier extends AsyncNotifier<TripEntity?> {
  @override
  Future<TripEntity?> build() async {
    ref.watch(appSessionProvider);
    return ref.read(tripRepositoryProvider).getCurrentTrip();
  }

  Future<TripEntity> createTrip({
    required List<int> orderedVehicleIds,
    required int openingCash,
  }) async {
    final created = await ref.read(tripRepositoryProvider).createTrip(
          orderedVehicleIds: orderedVehicleIds,
          openingCash: openingCash,
        );
    await ref.read(appSessionProvider.notifier).refresh();
    ref.invalidateSelf();
    return created;
  }

  Future<void> updateVehiclePriorities({
    required int tripId,
    required List<int> orderedVehicleIds,
  }) async {
    await ref.read(tripRepositoryProvider).updateVehiclePriorities(
          tripId: tripId,
          orderedVehicleIds: orderedVehicleIds,
        );
    ref.invalidateSelf();
  }

  Future<void> updatePrepTripVehicles({
    required int tripId,
    required List<int> orderedVehicleIds,
  }) async {
    await ref.read(tripRepositoryProvider).updatePrepTripVehicles(
          tripId: tripId,
          orderedVehicleIds: orderedVehicleIds,
        );
    await ref.read(appSessionProvider.notifier).refresh();
    ref.invalidateSelf();
  }

  Future<void> activateTrip(int tripId) async {
    await ref.read(tripRepositoryProvider).activateTrip(tripId);
    await ref.read(appSessionProvider.notifier).refresh();
    ref.invalidateSelf();
  }
}

final currentTripProvider =
    AsyncNotifierProvider<CurrentTripNotifier, TripEntity?>(
  CurrentTripNotifier.new,
);

final previousCarryOverByVehicleProvider = FutureProvider<Map<int, int>>((ref) {
  ref.watch(currentTripProvider);
  return ref.read(tripRepositoryProvider).getPreviousCarryOverByVehicle();
});
