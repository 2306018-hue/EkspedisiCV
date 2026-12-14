import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:uuid/uuid.dart';

import 'local_schema.dart';
import 'seed_service.dart';

class LocalSessionRecord {
  const LocalSessionRecord({
    this.userId,
    this.userName,
    required this.role,
    this.authToken,
    required this.deviceId,
    required this.isPrimaryWriter,
    this.isOnlineSimulated = true,
    this.activeTripId,
    this.lastBootstrapAt,
  });

  final int? userId;
  final String? userName;
  final String role;
  final String? authToken;
  final String deviceId;
  final bool isPrimaryWriter;
  final bool isOnlineSimulated;
  final int? activeTripId;
  final String? lastBootstrapAt;

  bool get isBos => role == 'bos';
  bool get isAuthenticated => authToken != null && authToken!.isNotEmpty;

  factory LocalSessionRecord.fromMap(Map<String, Object?> map) {
    return LocalSessionRecord(
      userId: map['user_id'] as int?,
      userName: map['user_name'] as String?,
      role: (map['role'] as String?) ?? 'kru',
      authToken: map['auth_token'] as String?,
      deviceId: (map['device_id'] as String?) ?? 'device-unknown',
      isPrimaryWriter: ((map['is_primary_writer'] as int?) ?? 1) == 1,
      isOnlineSimulated: ((map['is_online_simulated'] as int?) ?? 1) == 1,
      activeTripId: map['active_trip_id'] as int?,
      lastBootstrapAt: map['last_bootstrap_at'] as String?,
    );
  }
}

class DatabaseHealth {
  const DatabaseHealth({
    required this.isWebMode,
    required this.tableCount,
    required this.pendingSyncCount,
    required this.failedSyncCount,
  });

  final bool isWebMode;
  final int tableCount;
  final int pendingSyncCount;
  final int failedSyncCount;
}

/// Offline-first SQLite wrapper supporting native Android (sqflite)
/// and Chrome web preview (sqflite_common_ffi_web).
class DatabaseService {
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final db = await _open();
    await SeedService.ensureSeeded(db);
    _db = db;
    return _db!;
  }

  Future<Database> _open() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
      return databaseFactory.openDatabase(
        'madi_jaya_ops.db',
        options: OpenDatabaseOptions(
          version: LocalSchema.version,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        ),
      );
    }

    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'madi_jaya_ops.db');
    return openDatabase(
      dbPath,
      version: LocalSchema.version,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS product_aliases (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          server_id INTEGER UNIQUE,
          warehouse_id INTEGER NOT NULL REFERENCES warehouses(id),
          raw_alias TEXT NOT NULL,
          normalized_alias TEXT NOT NULL,
          product_id INTEGER NOT NULL REFERENCES products(id),
          created_at TEXT NOT NULL,
          UNIQUE(warehouse_id, normalized_alias)
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS ocr_drafts (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          client_uuid TEXT NOT NULL UNIQUE,
          trip_id INTEGER NOT NULL REFERENCES trips(id),
          warehouse_id INTEGER NOT NULL REFERENCES warehouses(id),
          invoice_no TEXT,
          photo_path TEXT,
          raw_ocr_text TEXT NOT NULL,
          items_json TEXT NOT NULL,
          status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN ('draft', 'finalized')),
          created_by INTEGER NOT NULL,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_product_aliases_lookup ON product_aliases(warehouse_id, normalized_alias)',
      );
      final cols = await db.rawQuery('PRAGMA table_info(local_session)');
      final hasOnlineCol =
          cols.any((c) => c['name'] == 'is_online_simulated');
      if (!hasOnlineCol) {
        await db.execute(
          'ALTER TABLE local_session ADD COLUMN is_online_simulated INTEGER NOT NULL DEFAULT 1',
        );
      }
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS trip_closings (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          client_uuid TEXT NOT NULL UNIQUE,
          trip_id INTEGER NOT NULL UNIQUE REFERENCES trips(id),
          opening_cash INTEGER NOT NULL DEFAULT 0,
          cash_new_invoices INTEGER NOT NULL DEFAULT 0,
          cash_old_receivables INTEGER NOT NULL DEFAULT 0,
          total_expenses INTEGER NOT NULL DEFAULT 0,
          kas_wajib_setor INTEGER NOT NULL DEFAULT 0,
          gross_revenue INTEGER NOT NULL DEFAULT 0,
          total_hpp INTEGER NOT NULL DEFAULT 0,
          gross_profit INTEGER NOT NULL DEFAULT 0,
          bs_variance_total INTEGER NOT NULL DEFAULT 0,
          crew_commission INTEGER NOT NULL DEFAULT 0,
          net_profit INTEGER NOT NULL DEFAULT 0,
          reconciliation_note TEXT,
          bs_recap_json TEXT NOT NULL,
          closed_by INTEGER NOT NULL,
          closed_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS sync_server_receipts (
          client_uuid TEXT PRIMARY KEY,
          entity_type TEXT NOT NULL,
          entity_id INTEGER NOT NULL,
          received_count INTEGER NOT NULL DEFAULT 1,
          first_received_at TEXT NOT NULL,
          last_received_at TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 4) {
      final vCols = await db.rawQuery('PRAGMA table_info(vehicles)');
      final hasVehicleType = vCols.any((c) => c['name'] == 'vehicle_type');
      if (!hasVehicleType) {
        await db.execute(
          "ALTER TABLE vehicles ADD COLUMN vehicle_type TEXT NOT NULL DEFAULT 'Box'",
        );
      }
    }
    if (oldVersion < 5) {
      final tCols = await db.rawQuery('PRAGMA table_info(trips)');
      final hasTripUuid = tCols.any((c) => c['name'] == 'client_uuid');
      if (!hasTripUuid) {
        await db.execute('ALTER TABLE trips ADD COLUMN client_uuid TEXT');
      }
      final existingTrips = await db.query(
        'trips',
        columns: ['id', 'client_uuid'],
      );
      for (final row in existingTrips) {
        final existing = row['client_uuid'] as String?;
        if (existing == null || existing.trim().isEmpty) {
          await db.update(
            'trips',
            {'client_uuid': const Uuid().v4()},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_trips_client_uuid ON trips(client_uuid)',
      );
    }
    if (oldVersion < 6) {
      final pCols = await db.rawQuery('PRAGMA table_info(products)');
      final hasLocalPath = pCols.any((c) => c['name'] == 'image_local_path');
      final hasImageUrl = pCols.any((c) => c['name'] == 'image_url');
      if (!hasLocalPath) {
        await db.execute(
          'ALTER TABLE products ADD COLUMN image_local_path TEXT',
        );
      }
      if (!hasImageUrl) {
        await db.execute('ALTER TABLE products ADD COLUMN image_url TEXT');
      }
    }
    if (oldVersion < 7) {
      final pCols = await db.rawQuery('PRAGMA table_info(products)');
      final hasDescription = pCols.any((c) => c['name'] == 'description');
      if (!hasDescription) {
        await db.execute('ALTER TABLE products ADD COLUMN description TEXT');
      }
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    for (final sql in LocalSchema.createTableStatements) {
      await db.execute(sql);
    }
    for (final indexSql in LocalSchema.createIndexStatements) {
      await db.execute(indexSql);
    }

    await db.insert('local_session', {
      'id': 1,
      'role': 'kru',
      'device_id': const Uuid().v4(),
      'is_primary_writer': 1,
    });
  }

  Future<LocalSessionRecord> getLocalSession() async {
    final db = await database;
    final rows = await db.query('local_session', where: 'id = 1', limit: 1);
    if (rows.isEmpty) {
      final deviceId = const Uuid().v4();
      await db.insert('local_session', {
        'id': 1,
        'role': 'kru',
        'device_id': deviceId,
        'is_primary_writer': 1,
      });
      return LocalSessionRecord(
        role: 'kru',
        deviceId: deviceId,
        isPrimaryWriter: true,
      );
    }
    return LocalSessionRecord.fromMap(rows.first);
  }

  Future<void> saveAuthSession({
    required int userId,
    required String userName,
    required String role,
    required String authToken,
  }) async {
    final db = await database;
    await db.update(
      'local_session',
      {
        'user_id': userId,
        'user_name': userName,
        'role': role,
        'auth_token': authToken,
      },
      where: 'id = 1',
    );
  }

  Future<void> clearAuthSession() async {
    final db = await database;
    await db.update(
      'local_session',
      {
        'user_id': null,
        'user_name': null,
        'auth_token': null,
      },
      where: 'id = 1',
    );
  }

  /// Syncs authoritative server master & store data from `/master/bootstrap`
  /// without disturbing unsynced local operational queues.
  Future<void> applyBootstrapData(Map<String, dynamic> data) async {
    final db = await database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      final warehouses = (data['warehouses'] as List?) ?? const [];
      for (final raw in warehouses.whereType<Map>()) {
        final m = Map<String, Object?>.from(raw);
        final code = m['code'] as String?;
        if (code == null || code.isEmpty) continue;
        final existing = await txn.query('warehouses', where: 'code = ?', whereArgs: [code], limit: 1);
        final values = <String, Object?>{
          'server_id': m['id'],
          'code': code,
          'name': m['name'] ?? code,
          'address': m['address'],
          'phone': m['phone'],
          'payable_balance': (m['payable_balance'] as num?)?.toInt() ?? 0,
          'is_active': (m['is_active'] == true || m['is_active'] == 1) ? 1 : 0,
          'updated_at': (m['updated_at'] as String?) ?? nowIso,
        };
        if (existing.isEmpty) {
          await txn.insert('warehouses', values);
        } else {
          await txn.update('warehouses', values, where: 'id = ?', whereArgs: [existing.first['id']]);
        }
      }

      final products = (data['products'] as List?) ?? const [];
      for (final raw in products.whereType<Map>()) {
        final m = Map<String, Object?>.from(raw);
        final code = m['code'] as String?;
        if (code == null || code.isEmpty) continue;
        final existing = await txn.query('products', where: 'code = ?', whereArgs: [code], limit: 1);
        final values = <String, Object?>{
          'server_id': m['id'],
          'warehouse_id': (m['warehouse_id'] as num?)?.toInt(),
          'code': code,
          'name': m['name'] ?? code,
          'description': m['description'],
          'pak_per_bal': (m['pak_per_bal'] as num?)?.toInt() ?? 1,
          'pak_per_dus': (m['pak_per_dus'] as num?)?.toInt(),
          'default_sell_price_pak': (m['default_sell_price_pak'] as num?)?.toInt() ?? 0,
          'image_url': m['image_url'],
          'is_active': (m['is_active'] == true || m['is_active'] == 1) ? 1 : 0,
          'updated_at': (m['updated_at'] as String?) ?? nowIso,
        };
        if (m.containsKey('default_modal_pak') && m['default_modal_pak'] != null) {
          values['default_modal_pak'] = (m['default_modal_pak'] as num).toInt();
        }
        if (existing.isEmpty) {
          await txn.insert('products', values);
        } else {
          await txn.update('products', values, where: 'id = ?', whereArgs: [existing.first['id']]);
        }
      }

      final categories = (data['bs_categories'] as List?) ?? const [];
      for (final raw in categories.whereType<Map>()) {
        final m = Map<String, Object?>.from(raw);
        final code = m['code'] as String?;
        if (code == null || code.isEmpty) continue;
        final existing = await txn.query('bs_categories', where: 'code = ?', whereArgs: [code], limit: 1);
        final values = <String, Object?>{
          'server_id': m['id'],
          'code': code,
          'name': m['name'] ?? code,
          'default_warehouse_id': (m['default_warehouse_id'] as num?)?.toInt(),
          'deduction_value': (m['deduction_value'] as num?)?.toInt() ?? 0,
          'is_active': (m['is_active'] == true || m['is_active'] == 1) ? 1 : 0,
          'updated_at': (m['updated_at'] as String?) ?? nowIso,
        };
        if (existing.isEmpty) {
          await txn.insert('bs_categories', values);
        } else {
          await txn.update('bs_categories', values, where: 'id = ?', whereArgs: [existing.first['id']]);
        }
      }

      final vehicles = (data['vehicles'] as List?) ?? const [];
      for (final raw in vehicles.whereType<Map>()) {
        final m = Map<String, Object?>.from(raw);
        final code = m['code'] as String?;
        if (code == null || code.isEmpty) continue;
        final existing = await txn.query('vehicles', where: 'code = ?', whereArgs: [code], limit: 1);
        final values = <String, Object?>{
          'server_id': m['id'],
          'code': code,
          'name': m['name'] ?? code,
          'plate_number': m['plate_number'],
          'vehicle_type': (m['vehicle_type'] as String?) ?? 'Box',
          'is_active': (m['is_active'] == true || m['is_active'] == 1) ? 1 : 0,
          'updated_at': (m['updated_at'] as String?) ?? nowIso,
        };
        if (existing.isEmpty) {
          await txn.insert('vehicles', values);
        } else {
          await txn.update('vehicles', values, where: 'id = ?', whereArgs: [existing.first['id']]);
        }
      }

      final stores = (data['stores'] as List?) ?? const [];
      for (final raw in stores.whereType<Map>()) {
        final m = Map<String, Object?>.from(raw);
        final uuid = m['client_uuid'] as String?;
        final code = m['code'] as String?;
        if (code == null || code.isEmpty) continue;
        final existing = await txn.query(
          'stores',
          where: uuid != null ? 'client_uuid = ? OR code = ?' : 'code = ?',
          whereArgs: uuid != null ? [uuid, code] : [code],
          limit: 1,
        );
        final values = <String, Object?>{
          'server_id': m['id'],
          'client_uuid': uuid ?? const Uuid().v4(),
          'code': code,
          'qr_token': m['qr_token'] ?? 'MJ-$code',
          'name': m['name'] ?? code,
          'owner_name': m['owner_name'],
          'phone': m['phone'],
          'address': m['address'],
          'deposit_balance': (m['deposit_balance'] as num?)?.toInt() ?? 0,
          'is_active': (m['is_active'] == true || m['is_active'] == 1) ? 1 : 0,
          'updated_at': (m['updated_at'] as String?) ?? nowIso,
        };
        if (existing.isEmpty) {
          await txn.insert('stores', values);
        } else {
          await txn.update('stores', values, where: 'id = ?', whereArgs: [existing.first['id']]);
        }
      }

      final aliases = (data['product_aliases'] as List?) ?? const [];
      for (final raw in aliases.whereType<Map>()) {
        final m = Map<String, Object?>.from(raw);
        final warehouseId = (m['warehouse_id'] as num?)?.toInt();
        final productId = (m['product_id'] as num?)?.toInt();
        final norm = m['normalized_alias'] as String?;
        if (warehouseId == null || productId == null || norm == null) continue;
        await txn.insert(
          'product_aliases',
          {
            'server_id': m['id'],
            'warehouse_id': warehouseId,
            'raw_alias': m['raw_alias'] ?? norm,
            'normalized_alias': norm,
            'product_id': productId,
            'created_at': (m['created_at'] as String?) ?? nowIso,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await txn.update(
        'local_session',
        {'last_bootstrap_at': nowIso},
        where: 'id = 1',
      );
    });
  }

  Future<void> updatePreviewPrimaryWriter(bool isPrimary) async {
    final db = await database;
    await db.update(
      'local_session',
      {'is_primary_writer': isPrimary ? 1 : 0},
      where: 'id = 1',
    );
  }

  Future<void> updatePreviewOnlineStatus(bool isOnline) async {
    final db = await database;
    await db.update(
      'local_session',
      {'is_online_simulated': isOnline ? 1 : 0},
      where: 'id = 1',
    );
  }

  Future<DatabaseHealth> getHealth() async {
    final db = await database;
    final tables = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    );
    final pending = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM sync_queue WHERE status IN ('pending', 'syncing')",
    );
    final failed = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM sync_queue WHERE status = 'failed'",
    );

    return DatabaseHealth(
      isWebMode: kIsWeb,
      tableCount: (tables.first['cnt'] as int?) ?? 0,
      pendingSyncCount: (pending.first['cnt'] as int?) ?? 0,
      failedSyncCount: (failed.first['cnt'] as int?) ?? 0,
    );
  }
}

final databaseServiceProvider = Provider<DatabaseService>((ref) {
  return DatabaseService();
});
