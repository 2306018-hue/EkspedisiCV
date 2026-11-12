import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../trips/presentation/trip_providers.dart';
import '../data/local_stock_repository.dart';
import '../domain/stock_entities.dart';

final fleetStockProvider = FutureProvider<List<ProductFleetStock>>((ref) async {
  final trip = ref.watch(currentTripProvider).value;
  if (trip == null) return const [];
  return ref.read(stockRepositoryProvider).getFleetStock(trip.id);
});

final tripTransfersProvider = FutureProvider<List<StockTransferRecord>>((
  ref,
) async {
  final trip = ref.watch(currentTripProvider).value;
  if (trip == null) return const [];
  return ref.read(stockRepositoryProvider).getTransfers(trip.id);
});
