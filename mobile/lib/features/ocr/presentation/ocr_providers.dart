import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../trips/presentation/trip_providers.dart';
import '../data/local_ocr_repository.dart';
import '../domain/ocr_entities.dart';

final warehouseAliasesProvider =
    FutureProvider.family<List<ProductAliasEntity>, int?>((ref, warehouseId) {
  return ref.read(ocrRepositoryProvider).getAliases(warehouseId: warehouseId);
});

final tripOcrDraftsProvider = FutureProvider<List<OcrDraftEntity>>((ref) async {
  final trip = ref.watch(currentTripProvider).value;
  if (trip == null) return const [];
  return ref.read(ocrRepositoryProvider).getDrafts(trip.id);
});
