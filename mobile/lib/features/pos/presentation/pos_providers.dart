import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../trips/presentation/trip_providers.dart';
import '../data/local_pos_repository.dart';
import '../domain/pos_entities.dart';

class PosWizardState {
  const PosWizardState({
    this.step = 1,
    this.store,
    this.entryMethod = 'qr_scan',
    this.manualCodeReason = '',
    this.arrearsOverrideEnabled = false,
    this.arrearsOverrideReason = '',
    this.startedAt = '',
    this.visitMode = 'new_sale',
    this.cartLines = const {},
    this.bsLines = const [],
    this.useDeposit = false,
    this.paymentMethod = 'cash',
    this.cashReceived = 0,
    this.dueDate,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final int step;
  final StoreConditionSummary? store;
  final String entryMethod;
  final String manualCodeReason;
  final bool arrearsOverrideEnabled;
  final String arrearsOverrideReason;
  final String startedAt;
  final String visitMode; // 'new_sale' | 'bs_return_only'
  final Map<int, PosCartLine> cartLines;
  final List<PosBsReturnLine> bsLines;
  final bool useDeposit;
  final String paymentMethod; // 'cash' | 'bank_transfer' | 'credit'
  final int cashReceived;
  final String? dueDate;
  final bool isSubmitting;
  final String? errorMessage;

  int get totalCartItems => cartLines.length;
  int get totalCartPak =>
      cartLines.values.fold(0, (s, l) => s + l.qtyPakTotal);
  int get grossTotal => cartLines.values.fold(0, (s, l) => s + l.subtotal);
  int get totalBsValue => bsLines.fold(0, (s, l) => s + l.subtotalValue);

  int get bsDeductedToInvoice =>
      visitMode == 'bs_return_only' ? 0 : math.min(totalBsValue, grossTotal);

  int get excessToDeposit => visitMode == 'bs_return_only'
      ? totalBsValue
      : math.max(0, totalBsValue - grossTotal);

  int get afterBs => math.max(0, grossTotal - bsDeductedToInvoice);

  int get depositUsed {
    if (!useDeposit || store == null) return 0;
    return math.min(store!.depositBalance, afterBs);
  }

  int get netPayable => math.max(0, afterBs - depositUsed);

  int get changeAmount =>
      paymentMethod == 'cash' && cashReceived > netPayable
          ? cashReceived - netPayable
          : 0;

  int get remainingDebt {
    if (netPayable == 0) return 0;
    if (paymentMethod == 'cash') {
      return cashReceived < netPayable ? netPayable - cashReceived : 0;
    }
    if (paymentMethod == 'credit') return netPayable;
    return 0;
  }

  bool get needsDueDate =>
      netPayable > 0 &&
      (paymentMethod == 'credit' ||
          (paymentMethod == 'cash' &&
              cashReceived > 0 &&
              cashReceived < netPayable));

  PosWizardState copyWith({
    int? step,
    StoreConditionSummary? store,
    String? entryMethod,
    String? manualCodeReason,
    bool? arrearsOverrideEnabled,
    String? arrearsOverrideReason,
    String? startedAt,
    String? visitMode,
    Map<int, PosCartLine>? cartLines,
    List<PosBsReturnLine>? bsLines,
    bool? useDeposit,
    String? paymentMethod,
    int? cashReceived,
    String? dueDate,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PosWizardState(
      step: step ?? this.step,
      store: store ?? this.store,
      entryMethod: entryMethod ?? this.entryMethod,
      manualCodeReason: manualCodeReason ?? this.manualCodeReason,
      arrearsOverrideEnabled:
          arrearsOverrideEnabled ?? this.arrearsOverrideEnabled,
      arrearsOverrideReason:
          arrearsOverrideReason ?? this.arrearsOverrideReason,
      startedAt: startedAt ?? this.startedAt,
      visitMode: visitMode ?? this.visitMode,
      cartLines: cartLines ?? this.cartLines,
      bsLines: bsLines ?? this.bsLines,
      useDeposit: useDeposit ?? this.useDeposit,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      cashReceived: cashReceived ?? this.cashReceived,
      dueDate: dueDate ?? this.dueDate,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class PosWizardNotifier extends Notifier<PosWizardState> {
  @override
  PosWizardState build() => const PosWizardState();

  static String defaultDueDateIso(int daysFromNow) {
    final dt = DateTime.now().add(Duration(days: daysFromNow));
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  void reset() {
    state = PosWizardState(
      startedAt: DateTime.now().toIso8601String(),
      dueDate: defaultDueDateIso(7),
    );
  }

  void selectStore(
    StoreConditionSummary store, {
    required String entryMethod,
    String manualCodeReason = '',
  }) {
    final isSameStore = state.store?.storeId == store.storeId;
    final startedAt = (!isSameStore || state.startedAt.isEmpty)
        ? DateTime.now().toIso8601String()
        : state.startedAt;

    state = PosWizardState(
      step: 1,
      store: store,
      entryMethod: entryMethod,
      manualCodeReason: manualCodeReason,
      startedAt: startedAt,
      dueDate: defaultDueDateIso(7),
    );
  }

  void setManualCodeReason(String reason) {
    state = state.copyWith(manualCodeReason: reason, clearError: true);
  }

  void setArrearsOverride({required bool enabled, String? reason}) {
    state = state.copyWith(
      arrearsOverrideEnabled: enabled,
      arrearsOverrideReason: reason ?? state.arrearsOverrideReason,
      clearError: true,
    );
  }

  void startNewSale() {
    state = state.copyWith(step: 2, visitMode: 'new_sale', clearError: true);
  }

  void startBsReturnOnly() {
    state = state.copyWith(
      step: 3,
      visitMode: 'bs_return_only',
      cartLines: const {},
      clearError: true,
    );
  }

  void goToStep(int step) {
    state = state.copyWith(step: step, clearError: true);
  }

  void setCartItemQty(
    PosCatalogItem item, {
    required int qtyBal,
    required int qtyPakRemainder,
  }) {
    final nextMap = Map<int, PosCartLine>.from(state.cartLines);
    final total = (qtyBal * item.pakPerBal) + qtyPakRemainder;
    if (qtyBal < 0 || qtyPakRemainder < 0) {
      state = state.copyWith(
        errorMessage: 'Jumlah pesanan tidak boleh negatif.',
      );
      return;
    }
    if (total > item.totalAvailablePak) {
      state = state.copyWith(
        errorMessage:
            'Jumlah ${item.productName} ($total Pak) melebihi sisa stok konvoi (${item.totalAvailablePak} Pak).',
      );
      return;
    }
    if (total <= 0) {
      nextMap.remove(item.productId);
    } else {
      nextMap[item.productId] = PosCartLine(
        productId: item.productId,
        productCode: item.productCode,
        productName: item.productName,
        pakPerBal: item.pakPerBal,
        sellPricePak: item.effectiveSellPricePak,
        hasSpecialPrice: item.hasSpecialPrice,
        qtyBal: qtyBal,
        qtyPakRemainder: qtyPakRemainder,
        maxAvailablePak: item.totalAvailablePak,
      );
    }
    state = state.copyWith(cartLines: nextMap, clearError: true);
  }

  void addBsLine(PosBsReturnLine line) {
    final next = List<PosBsReturnLine>.from(state.bsLines)..add(line);
    state = state.copyWith(bsLines: next, clearError: true);
  }

  void removeBsLine(int index) {
    final next = List<PosBsReturnLine>.from(state.bsLines)..removeAt(index);
    state = state.copyWith(bsLines: next, clearError: true);
  }

  void clearBsLinesAndNext() {
    state = state.copyWith(bsLines: const [], step: 4, clearError: true);
  }

  void setUseDeposit(bool value) {
    state = state.copyWith(useDeposit: value, clearError: true);
  }

  void setPaymentMethod(String method) {
    state = state.copyWith(
      paymentMethod: method,
      cashReceived: method == 'cash' ? state.netPayable : 0,
      clearError: true,
    );
  }

  void setCashReceived(int amount) {
    state = state.copyWith(cashReceived: amount, clearError: true);
  }

  void setDueDate(String dueDate) {
    state = state.copyWith(dueDate: dueDate, clearError: true);
  }

  Future<PosCheckoutResult?> submitSale(int tripId) async {
    final store = state.store;
    if (store == null) return null;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final result = await ref.read(posRepositoryProvider).submitCheckout(
            PosCheckoutInput(
              tripId: tripId,
              storeId: store.storeId,
              visitMode: 'new_sale',
              entryMethod: state.entryMethod,
              manualCodeReason: state.entryMethod == 'manual_code'
                  ? state.manualCodeReason
                  : null,
              arrearsOverrideReason: state.arrearsOverrideEnabled
                  ? state.arrearsOverrideReason
                  : null,
              startedAt: state.startedAt,
              cartLines: state.cartLines.values.toList(),
              bsLines: state.bsLines,
              useDeposit: state.useDeposit,
              paymentMethod: state.paymentMethod,
              cashReceived: state.cashReceived,
              dueDate: state.needsDueDate ? state.dueDate : null,
            ),
          );
      state = state.copyWith(isSubmitting: false);
      return result;
    } on PosValidationException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return null;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Gagal menyimpan nota: $e',
      );
      return null;
    }
  }

  Future<int?> submitStandaloneBs(int tripId) async {
    final store = state.store;
    if (store == null) return null;

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final id = await ref.read(posRepositoryProvider).submitStandaloneBsReturn(
            tripId: tripId,
            storeId: store.storeId,
            entryMethod: state.entryMethod,
            manualCodeReason: state.entryMethod == 'manual_code'
                ? state.manualCodeReason
                : null,
            startedAt: state.startedAt,
            bsLines: state.bsLines,
          );
      state = state.copyWith(isSubmitting: false);
      return id;
    } on PosValidationException catch (e) {
      state = state.copyWith(isSubmitting: false, errorMessage: e.message);
      return null;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Gagal menyimpan retur BS: $e',
      );
      return null;
    }
  }
}

final posWizardProvider = NotifierProvider<PosWizardNotifier, PosWizardState>(
  PosWizardNotifier.new,
);

final storeCatalogProvider =
    FutureProvider.family<List<PosCatalogItem>, ({int tripId, int storeId})>((
  ref,
  args,
) {
  return ref
      .read(posRepositoryProvider)
      .getStoreCatalog(tripId: args.tripId, storeId: args.storeId);
});

final invoiceReceiptProvider =
    FutureProvider.family<InvoiceReceiptData?, int>((ref, invoiceId) {
  return ref.read(posRepositoryProvider).getInvoiceReceipt(invoiceId);
});

final invoiceRevisionsProvider =
    FutureProvider.family<List<InvoiceRevisionLogEntry>, int>((ref, invoiceId) {
  return ref.read(posRepositoryProvider).getInvoiceRevisions(invoiceId);
});

final tripInvoicesProvider = FutureProvider<List<TripInvoiceListItem>>((
  ref,
) async {
  final trip = ref.watch(currentTripProvider).value;
  if (trip == null) return const [];
  return ref.read(posRepositoryProvider).getTripInvoices(trip.id);
});

final tripPosMetricsProvider = FutureProvider<TripPosMetrics>((ref) async {
  final trip = ref.watch(currentTripProvider).value;
  if (trip == null) {
    return const TripPosMetrics(
      visitedStoreCount: 0,
      cashFromNewInvoices: 0,
      cashFromOldReceivables: 0,
      totalExpenses: 0,
      pendingTransferCount: 0,
      overdueStoreCount: 0,
      estimatedProfit: 0,
    );
  }
  return ref.read(posRepositoryProvider).getTripMetrics(trip.id);
});

final allReceivablesProvider = FutureProvider<List<TripReceivableItem>>((ref) {
  return ref.read(posRepositoryProvider).getAllReceivables();
});

final tripBsGroupedProvider =
    FutureProvider<List<TripBsGroupedItem>>((ref) async {
  final trip = ref.watch(currentTripProvider).value;
  if (trip == null) return const [];
  return ref.read(posRepositoryProvider).getTripBsGrouped(trip.id);
});
