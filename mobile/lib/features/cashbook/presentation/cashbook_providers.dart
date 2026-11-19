import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../trips/presentation/trip_providers.dart';
import '../data/local_cashbook_repository.dart';
import '../domain/cashbook_entities.dart';

final tripCashSummaryProvider = FutureProvider<TripCashSummary?>((ref) async {
  final trip = ref.watch(currentTripProvider).value;
  if (trip == null) return null;
  return ref.read(cashbookRepositoryProvider).getTripCashSummary(trip.id);
});
