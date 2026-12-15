import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/login_screen.dart';
import '../../features/cashbook/presentation/cashbook_screen.dart';
import '../../features/catalog/presentation/catalog_screen.dart';
import '../../features/finance/presentation/backup_restore_screen.dart';
import '../../features/finance/presentation/sync_device_screen.dart';
import '../../features/finance/presentation/trip_closing_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/master_data/presentation/bs_categories_screen.dart';
import '../../features/master_data/presentation/master_hub_screen.dart';
import '../../features/master_data/presentation/products_screen.dart';
import '../../features/master_data/presentation/vehicles_screen.dart';
import '../../features/master_data/presentation/warehouses_screen.dart';
import '../../features/more/presentation/more_screen.dart';
import '../../features/ocr/presentation/ocr_alias_manager_screen.dart';
import '../../features/ocr/presentation/ocr_purchase_screen.dart';
import '../../features/pos/presentation/pos_receipt_screen.dart';
import '../../features/pos/presentation/pos_wizard_screen.dart';
import '../../features/shell/app_session_provider.dart';
import '../../features/shell/app_shell.dart';
import '../../features/stock/presentation/stock_screen.dart';
import '../../features/stores/presentation/store_detail_screen.dart';
import '../../features/transactions/presentation/transactions_screen.dart';
import '../../features/trips/presentation/create_trip_screen.dart';
import '../../features/warehouse_purchase/presentation/warehouse_purchase_screen.dart';

abstract final class AppRoutes {
  static const String login = '/login';
  static const String home = '/beranda';
  static const String stock = '/stok';
  static const String catalog = '/katalog';
  static const String transactions = '/transaksi';
  static const String more = '/lainnya';

  // Bos-only Master Data routes
  static const String masterData = '/master-data';
  static const String masterWarehouses = '/master-data/warehouses';
  static const String masterProducts = '/master-data/products';
  static const String masterBsCategories = '/master-data/bs-categories';
  static const String masterVehicles = '/master-data/vehicles';
  static const String createTrip = '/trip-prep/create';
  static const String warehousePurchase = '/warehouse-purchase';
  static const String ocrPurchase = '/ocr-purchase';
  static const String ocrAliases = '/ocr-aliases';
  static const String posVisit = '/pos/visit';
  static const String cashbook = '/cashbook';
  static const String tripClosing = '/trip-closing';
  static const String syncDevice = '/sync-device';
  static const String backupRestore = '/backup-restore';

  /// Routes reserved exclusively for Bos role (enforced in redirect guard).
  static const Set<String> bosOnlyPrefixes = {
    '/master-data',
    '/trip-prep',
    '/warehouse-purchase',
    '/ocr-purchase',
    '/ocr-aliases',
    '/bank-validation',
    '/trip-closing',
    '/backup-restore',
  };

  /// Routes requiring an active trip (enforced in redirect guard).
  static const Set<String> activeTripPrefixes = {
    '/pos',
    '/stock-transfer',
  };
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen(appSessionProvider, (_, _) => refreshNotifier.notify());
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final shellState = ref.read(appSessionProvider).value;
      if (shellState == null) return null;

      final location = state.matchedLocation;

      if (!shellState.isAuthenticated) {
        return location == AppRoutes.login ? null : AppRoutes.login;
      }

      if (location == AppRoutes.login) {
        return AppRoutes.home;
      }

      final isBosRoute = AppRoutes.bosOnlyPrefixes.any(location.startsWith);
      if (isBosRoute && !shellState.isBos) {
        return AppRoutes.home;
      }

      final requiresActiveTrip =
          AppRoutes.activeTripPrefixes.any(location.startsWith);
      if (requiresActiveTrip && !shellState.hasActiveTrip) {
        return AppRoutes.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.masterData,
        builder: (context, state) => const MasterHubScreen(),
      ),
      GoRoute(
        path: AppRoutes.masterWarehouses,
        builder: (context, state) => const WarehousesScreen(),
      ),
      GoRoute(
        path: AppRoutes.masterProducts,
        builder: (context, state) => const ProductsScreen(),
      ),
      GoRoute(
        path: AppRoutes.masterBsCategories,
        builder: (context, state) => const BsCategoriesScreen(),
      ),
      GoRoute(
        path: AppRoutes.masterVehicles,
        builder: (context, state) => const VehiclesScreen(),
      ),
      GoRoute(
        path: AppRoutes.createTrip,
        builder: (context, state) => const CreateTripScreen(),
      ),
      GoRoute(
        path: AppRoutes.warehousePurchase,
        builder: (context, state) => const WarehousePurchaseScreen(),
      ),
      GoRoute(
        path: AppRoutes.ocrPurchase,
        builder: (context, state) => const OcrPurchaseScreen(),
      ),
      GoRoute(
        path: AppRoutes.ocrAliases,
        builder: (context, state) => const OcrAliasManagerScreen(),
      ),
      GoRoute(
        path: AppRoutes.posVisit,
        builder: (context, state) {
          final storeId = int.tryParse(
            state.uri.queryParameters['storeId'] ?? '',
          );
          return PosWizardScreen(initialStoreId: storeId);
        },
      ),
      GoRoute(
        path: '/pos/receipt/:id',
        builder: (context, state) {
          final invoiceId =
              int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return PosReceiptScreen(invoiceId: invoiceId);
        },
      ),
      GoRoute(
        path: AppRoutes.cashbook,
        builder: (context, state) => const CashbookScreen(),
      ),
      GoRoute(
        path: AppRoutes.tripClosing,
        builder: (context, state) => const TripClosingScreen(),
      ),
      GoRoute(
        path: AppRoutes.syncDevice,
        builder: (context, state) => const SyncDeviceScreen(),
      ),
      GoRoute(
        path: AppRoutes.backupRestore,
        builder: (context, state) => const BackupRestoreScreen(),
      ),
      GoRoute(
        path: '/stores/:id',
        builder: (context, state) {
          final storeId = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
          return StoreDetailScreen(storeId: storeId);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.stock,
                builder: (context, state) => const StockScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.catalog,
                builder: (context, state) => const CatalogScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.transactions,
                builder: (context, state) => const TransactionsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.more,
                builder: (context, state) => const MoreScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
