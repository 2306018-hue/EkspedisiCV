import 'trip_entities.dart';

abstract interface class TripRepository {
  Future<TripEntity?> getCurrentTrip();

  /// Returns {vehicleId: totalPakRemaining} from the latest closed trip.
  Future<Map<int, int>> getPreviousCarryOverByVehicle();

  /// Creates a new trip in 'prep' phase and seeds carry_over normal stock once
  /// from the latest closed trip (strictly separated from BS).
  Future<TripEntity> createTrip({
    required List<int> orderedVehicleIds,
    required int openingCash,
  });

  Future<void> updateVehiclePriorities({
    required int tripId,
    required List<int> orderedVehicleIds,
  });

  Future<void> updatePrepTripVehicles({
    required int tripId,
    required List<int> orderedVehicleIds,
  });

  Future<void> activateTrip(int tripId);
}
