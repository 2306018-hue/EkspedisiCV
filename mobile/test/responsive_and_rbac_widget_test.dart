import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madi_jaya_ops/core/database/database_service.dart';
import 'package:madi_jaya_ops/core/design_system/design_system.dart';
import 'package:madi_jaya_ops/features/catalog/presentation/catalog_screen.dart';
import 'package:madi_jaya_ops/features/master_data/domain/master_entities.dart';
import 'package:madi_jaya_ops/features/master_data/presentation/master_providers.dart';
import 'package:madi_jaya_ops/features/pos/domain/pos_entities.dart';
import 'package:madi_jaya_ops/features/pos/presentation/pos_providers.dart';
import 'package:madi_jaya_ops/features/shell/app_session_provider.dart';
import 'package:madi_jaya_ops/features/stock/domain/stock_entities.dart';
import 'package:madi_jaya_ops/features/stock/presentation/stock_providers.dart';
import 'package:madi_jaya_ops/features/stock/presentation/stock_screen.dart';
import 'package:madi_jaya_ops/features/trips/domain/trip_entities.dart';
import 'package:madi_jaya_ops/features/trips/presentation/trip_providers.dart';
import 'package:madi_jaya_ops/main.dart';

class _TestAppSessionNotifier extends AppSessionNotifier {
  _TestAppSessionNotifier(this._state);
  final AppShellState _state;

  @override
  Future<AppShellState> build() async => _state;
}

class _TestCurrentTripNotifier extends CurrentTripNotifier {
  _TestCurrentTripNotifier(this._trip);
  final TripEntity? _trip;

  @override
  Future<TripEntity?> build() async => _trip;
}

class _TestProductsNotifier extends ProductsNotifier {
  _TestProductsNotifier(this._products);
  final List<ProductEntity> _products;

  @override
  Future<List<ProductEntity>> build() async => _products;
}

class _TestWarehousesNotifier extends WarehousesNotifier {
  _TestWarehousesNotifier(this._warehouses);
  final List<WarehouseEntity> _warehouses;

  @override
  Future<List<WarehouseEntity>> build() async => _warehouses;
}

AppShellState _buildShellState({required String role}) {
  return AppShellState(
    session: LocalSessionRecord(
      userId: role == 'bos' ? 1 : 2,
      userName: role == 'bos' ? 'H. Madi (Bos)' : 'Asep (Kru)',
      role: role,
      authToken: 'test-token',
      deviceId: 'test-device',
      isPrimaryWriter: true,
    ),
    health: const DatabaseHealth(
      isWebMode: false,
      tableCount: 28,
      pendingSyncCount: 0,
      failedSyncCount: 0,
    ),
  );
}

List<WarehouseEntity> _sampleWarehouses() => const [
  WarehouseEntity(id: 1, code: 'GDG-01', name: 'Gudang Bandung'),
];

List<ProductEntity> _sampleProducts({required bool includeModal}) => [
  ProductEntity(
    id: 1,
    warehouseId: 1,
    warehouseName: 'Gudang Bandung',
    code: 'PRD-01',
    name: 'Basreng Pedas 100g',
    description: 'Basreng renyah bumbu pedas daun jeruk kemasan 100g.',
    pakPerBal: 20,
    defaultModalPak: includeModal ? 3500 : null,
    defaultSellPricePak: 4500,
  ),
  ProductEntity(
    id: 2,
    warehouseId: 1,
    warehouseName: 'Gudang Bandung',
    code: 'PRD-02',
    name: 'Kerupuk Seblak Kering',
    description: 'Seblak kering gurih kencur siap saji isi 20 pak.',
    pakPerBal: 20,
    defaultModalPak: includeModal ? 4000 : null,
    defaultSellPricePak: 5000,
  ),
];

TripEntity _activeTrip() => const TripEntity(
  id: 1,
  tripCode: 'TRP-TEST-01',
  status: 'active',
  openingCash: 0,
  vehicles: [
    TripVehicleEntity(
      vehicleId: 1,
      vehicleCode: 'MBL-01',
      vehicleName: 'Pick-up L300',
      plateNumber: 'Z 8001 DY',
      vehicleType: 'Pick-up L300',
      deductionPriority: 1,
    ),
  ],
  carryOverPakTotal: 0,
  purchaseCount: 1,
  purchaseCostTotal: null,
  normalStockPakTotal: 20,
);

List<ProductFleetStock> _sampleFleetStock({required bool includeCost}) => [
  ProductFleetStock(
    productId: 1,
    productCode: 'PRD-01',
    productName: 'Basreng Pedas 100g',
    warehouseName: 'Gudang Bandung',
    description: 'Basreng renyah bumbu pedas daun jeruk kemasan 100g.',
    pakPerBal: 20,
    defaultSellPricePak: 4500,
    vehicleStocks: [
      VehicleStockBalance(
        vehicleId: 1,
        vehicleCode: 'MBL-01',
        vehicleName: 'Pick-up L300',
        deductionPriority: 1,
        qtyPak: 20,
        movingAvgCostPak: includeCost ? 3500 : null,
      ),
    ],
  ),
];

void main() {
  testWidgets(
    'HP (390x844) & Tablet (1024x768) menampilkan 5 tab seragam & Tab Katalog dapat diakses meski belum ada trip',
    (tester) async {
      final shellState = _buildShellState(role: 'bos');
      final products = _sampleProducts(includeModal: true);
      final warehouses = _sampleWarehouses();

      // 1. Phone layout (390x844)
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSessionProvider.overrideWith(
              () => _TestAppSessionNotifier(shellState),
            ),
            currentTripProvider.overrideWith(
              () => _TestCurrentTripNotifier(null),
            ),
            productsProvider.overrideWith(
              () => _TestProductsNotifier(products),
            ),
            warehousesProvider.overrideWith(
              () => _TestWarehousesNotifier(warehouses),
            ),
            fleetStockProvider.overrideWith((ref) async => const []),
            tripPosMetricsProvider.overrideWith(
              (ref) async => const TripPosMetrics(
                visitedStoreCount: 0,
                cashFromNewInvoices: 0,
                cashFromOldReceivables: 0,
                totalExpenses: 0,
                pendingTransferCount: 0,
                overdueStoreCount: 0,
                estimatedProfit: 0,
              ),
            ),
          ],
          child: const MadiJayaOpsApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Stok'), findsOneWidget);
      expect(find.text('Katalog'), findsOneWidget);
      expect(find.text('Transaksi'), findsOneWidget);
      expect(find.text('Lainnya'), findsOneWidget);
      expect(find.text('Scan QR'), findsOneWidget);

      // Tap Katalog tab even when currentTrip == null
      await tester.tap(find.text('Katalog'));
      await tester.pumpAndSettle();

      expect(find.byType(CatalogScreen), findsOneWidget);
      expect(find.text('Basreng Pedas 100g'), findsOneWidget);
      expect(find.text('Tidak Dibawa'), findsWidgets);
      expect(find.text('Produk'), findsOneWidget); // Bos-only add button

      // 2. Tablet layout (1024x768)
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.text('Scan'), findsOneWidget);
      expect(find.byType(CatalogScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Isolasi RBAC Kru di Tab Katalog & Tab Stok: modal/HPP dan tombol + Produk tersembunyi, Mode Penawaran bebas modal',
    (tester) async {
      final kruState = _buildShellState(role: 'kru');
      final trip = _activeTrip();
      final products = _sampleProducts(includeModal: false);
      final warehouses = _sampleWarehouses();
      final fleetStock = _sampleFleetStock(includeCost: false);

      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSessionProvider.overrideWith(
              () => _TestAppSessionNotifier(kruState),
            ),
            currentTripProvider.overrideWith(
              () => _TestCurrentTripNotifier(trip),
            ),
            productsProvider.overrideWith(
              () => _TestProductsNotifier(products),
            ),
            warehousesProvider.overrideWith(
              () => _TestWarehousesNotifier(warehouses),
            ),
            fleetStockProvider.overrideWith((ref) async => fleetStock),
            tripTransfersProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: DefaultTabController(
              length: 2,
              child: Builder(
                builder: (context) => Scaffold(
                  body: Column(
                    children: const [
                      Expanded(child: CatalogScreen()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Kru does NOT see "+ Produk" button or any Modal/HPP string
      expect(find.text('Produk'), findsNothing);
      expect(find.textContaining('Modal'), findsNothing);
      expect(find.textContaining('HPP'), findsNothing);
      expect(find.text('Dibawa: 20 Pak'), findsOneWidget);

      // Open Mode Penawaran Toko from Catalog card
      await tester.tap(find.text('Basreng Pedas 100g'));
      await tester.pumpAndSettle();

      expect(find.text('Mode Penawaran Toko'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text(
            'Basreng renyah bumbu pedas daun jeruk kemasan 100g.',
          ),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Modal'), findsNothing);
      expect(find.textContaining('HPP'), findsNothing);

      await tester.tap(find.text('Tutup Pratinjau'));
      await tester.pumpAndSettle();

      // Verify compact StockScreen renders cleanly & Detail Sheet hides HPP for Kru
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSessionProvider.overrideWith(
              () => _TestAppSessionNotifier(kruState),
            ),
            currentTripProvider.overrideWith(
              () => _TestCurrentTripNotifier(trip),
            ),
            productsProvider.overrideWith(
              () => _TestProductsNotifier(products),
            ),
            warehousesProvider.overrideWith(
              () => _TestWarehousesNotifier(warehouses),
            ),
            fleetStockProvider.overrideWith((ref) async => fleetStock),
            tripTransfersProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: StockScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Detail'), findsOneWidget);
      await tester.tap(find.text('Basreng Pedas 100g'));
      await tester.pumpAndSettle();

      expect(find.text('Deskripsi Produk'), findsOneWidget);
      expect(find.text('Mode Penawaran'), findsOneWidget);
      expect(find.textContaining('HPP'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
