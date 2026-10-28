import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_service.dart';

class OpenTripBadge {
  const OpenTripBadge({
    required this.id,
    required this.tripCode,
    required this.status,
    required this.vehicleCount,
  });

  final int id;
  final String tripCode;
  final String status; // 'prep' | 'active'
  final int vehicleCount;
}

class AppShellState {
  const AppShellState({
    required this.session,
    required this.health,
    this.openTrip,
  });

  final LocalSessionRecord session;
  final DatabaseHealth health;
  final OpenTripBadge? openTrip;

  bool get isAuthenticated => session.isAuthenticated;
  bool get isBos => session.isBos;
  bool get isPrimaryWriter => session.isPrimaryWriter;
  bool get isOnline => session.isOnlineSimulated;
  bool get hasActiveTrip => openTrip?.status == 'active';
  bool get hasPrepTrip => openTrip?.status == 'prep';
  String get tripPhase => openTrip?.status ?? 'none';
}

class AppSessionNotifier extends AsyncNotifier<AppShellState> {
  @override
  Future<AppShellState> build() async {
    final dbService = ref.read(databaseServiceProvider);
    final session = await dbService.getLocalSession();
    final health = await dbService.getHealth();
    final db = await dbService.database;

    OpenTripBadge? openTrip;
    final tripRows = await db.rawQuery('''
      SELECT t.id, t.trip_code, t.status, COUNT(tv.id) AS vehicle_count
      FROM trips t
      LEFT JOIN trip_vehicles tv ON tv.trip_id = t.id
      WHERE t.status IN ('prep', 'active')
      GROUP BY t.id
      ORDER BY t.id DESC
      LIMIT 1
    ''');
    if (tripRows.isNotEmpty) {
      final r = tripRows.first;
      openTrip = OpenTripBadge(
        id: r['id'] as int,
        tripCode: r['trip_code'] as String,
        status: r['status'] as String,
        vehicleCount: (r['vehicle_count'] as int?) ?? 0,
      );
    }

    return AppShellState(
      session: session,
      health: health,
      openTrip: openTrip,
    );
  }

  Future<void> setPreviewPrimaryWriter(bool isPrimary) async {
    final db = ref.read(databaseServiceProvider);
    await db.updatePreviewPrimaryWriter(isPrimary);
    ref.invalidateSelf();
  }

  Future<void> setPreviewOnlineStatus(bool isOnline) async {
    final db = ref.read(databaseServiceProvider);
    await db.updatePreviewOnlineStatus(isOnline);
    ref.invalidateSelf();
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
  }
}

final appSessionProvider =
    AsyncNotifierProvider<AppSessionNotifier, AppShellState>(
  AppSessionNotifier.new,
);

class NavHiddenNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setHidden(bool hidden) => state = hidden;
  void toggle() => state = !state;
}

final navHiddenProvider = NotifierProvider<NavHiddenNotifier, bool>(
  NavHiddenNotifier.new,
);
