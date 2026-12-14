import 'package:sqflite/sqflite.dart';

/// Seeds realistic initial CV Madi Jaya data once when tables are empty.
/// Safe on both Android (sqflite) and Chrome web preview (sqflite_common_ffi_web).
abstract final class SeedService {
  static Future<void> ensureSeeded(Database db) async {
    final now = DateTime.now().toIso8601String();

    final userCountResult = await db.rawQuery('SELECT COUNT(*) AS cnt FROM users');
    final userCount = (userCountResult.first['cnt'] as int?) ?? 0;

    if (userCount == 0) {
      await db.transaction((txn) async {
        // 1. Demo Users (Bos & Kru)
        await txn.insert('users', {
          'id': 1,
          'name': 'H. Madi (Bos)',
          'username': 'bos',
          'role': 'bos',
          'is_active': 1,
          'updated_at': now,
        });
        await txn.insert('users', {
          'id': 2,
          'name': 'Deden Saputra (Kru)',
          'username': 'kru',
          'role': 'kru',
          'is_active': 1,
          'updated_at': now,
        });

        // 2. Supplier Warehouses
        final warehouseCountResult =
            await txn.rawQuery('SELECT COUNT(*) AS cnt FROM warehouses');
        if (((warehouseCountResult.first['cnt'] as int?) ?? 0) == 0) {
          await txn.insert('warehouses', {
            'id': 1,
            'code': 'GDG-01',
            'name': 'Gudang Snack Makmur',
            'address': 'Jl. Raya Leles No. 18, Garut',
            'phone': '0812-2100-1101',
            'payable_balance': 0,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('warehouses', {
            'id': 2,
            'code': 'GDG-02',
            'name': 'Pabrik Keripik Jaya',
            'address': 'Kp. Cipancar, Leles, Garut',
            'phone': '0812-2100-2202',
            'payable_balance': 0,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('warehouses', {
            'id': 3,
            'code': 'GDG-03',
            'name': 'Distributor Biskuit Nusantara',
            'address': 'Jl. Soekarno Hatta No. 412, Bandung',
            'phone': '0813-2200-3303',
            'payable_balance': 0,
            'is_active': 1,
            'updated_at': now,
          });
        }

        // 3. Snack Products (base unit = Pak, with pak_per_bal conversion)
        final productCountResult =
            await txn.rawQuery('SELECT COUNT(*) AS cnt FROM products');
        if (((productCountResult.first['cnt'] as int?) ?? 0) == 0) {
          await txn.insert('products', {
            'id': 1,
            'warehouse_id': 2,
            'code': 'PRD-01',
            'name': 'Basreng Pedas Daun Jeruk 100g',
            'description':
                'Basreng ikan renyah bumbu pedas gurih aroma daun jeruk segar, kemasan 100g, isi 20 pak per bal.',
            'pak_per_bal': 20,
            'pak_per_dus': null,
            'default_modal_pak': 3500,
            'default_sell_price_pak': 4500,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('products', {
            'id': 2,
            'warehouse_id': 2,
            'code': 'PRD-02',
            'name': 'Makaroni Bantet Keju 100g',
            'description':
                'Makaroni bantet tekstur renyah bertabur bumbu keju gurih, kemasan 100g, isi 20 pak per bal.',
            'pak_per_bal': 20,
            'pak_per_dus': null,
            'default_modal_pak': 3200,
            'default_sell_price_pak': 4000,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('products', {
            'id': 3,
            'warehouse_id': 1,
            'code': 'PRD-03',
            'name': 'Keripik Kaca Original 80g',
            'description':
                'Keripik kaca tipis renyah rasa original gurih alami, kemasan 80g, isi 25 pak per bal.',
            'pak_per_bal': 25,
            'pak_per_dus': null,
            'default_modal_pak': 2800,
            'default_sell_price_pak': 3500,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('products', {
            'id': 4,
            'warehouse_id': 3,
            'code': 'PRD-04',
            'name': 'Wafer Cokelat Mini',
            'description':
                'Wafer lapis krim cokelat manis renyah ukuran mini, isi 12 pak per bal (24 pak per dus).',
            'pak_per_bal': 12,
            'pak_per_dus': 24,
            'default_modal_pak': 7500,
            'default_sell_price_pak': 9000,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('products', {
            'id': 5,
            'warehouse_id': 1,
            'code': 'PRD-05',
            'name': 'Kacang Atom Gurih',
            'description':
                'Kacang tanah balut tepung renyah cita rasa bawang gurih, isi 20 pak per bal.',
            'pak_per_bal': 20,
            'pak_per_dus': null,
            'default_modal_pak': 3000,
            'default_sell_price_pak': 3800,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('products', {
            'id': 6,
            'warehouse_id': 3,
            'code': 'PRD-06',
            'name': 'Biskuit Kelapa Renyah',
            'description':
                'Biskuit panggang gurih wangi kelapa alami tekstur renyah, isi 10 pak per bal (20 pak per dus).',
            'pak_per_bal': 10,
            'pak_per_dus': 20,
            'default_modal_pak': 8000,
            'default_sell_price_pak': 9500,
            'is_active': 1,
            'updated_at': now,
          });
        }

        // 4. BS Categories (based on pack content / isi per pak)
        final bsCountResult =
            await txn.rawQuery('SELECT COUNT(*) AS cnt FROM bs_categories');
        if (((bsCountResult.first['cnt'] as int?) ?? 0) == 0) {
          await txn.insert('bs_categories', {
            'id': 1,
            'code': 'BS-ISI-1',
            'name': 'BS Isi 1',
            'default_warehouse_id': 1,
            'deduction_value': 2000,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('bs_categories', {
            'id': 2,
            'code': 'BS-ISI-6',
            'name': 'BS Isi 6',
            'default_warehouse_id': 2,
            'deduction_value': 2500,
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('bs_categories', {
            'id': 3,
            'code': 'BS-ISI-10',
            'name': 'BS Isi 10',
            'default_warehouse_id': 3,
            'deduction_value': 3000,
            'is_active': 1,
            'updated_at': now,
          });
        }

        // 5. Fleet Vehicles
        final vehicleCountResult =
            await txn.rawQuery('SELECT COUNT(*) AS cnt FROM vehicles');
        if (((vehicleCountResult.first['cnt'] as int?) ?? 0) == 0) {
          await txn.insert('vehicles', {
            'id': 1,
            'code': 'MBL-01',
            'name': 'Mobil 1 (Gran Max Box)',
            'plate_number': 'Z 8121 DA',
            'vehicle_type': 'Blind Van / Box',
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('vehicles', {
            'id': 2,
            'code': 'MBL-02',
            'name': 'Mobil 2 (L300 Bak Tertutup)',
            'plate_number': 'Z 8245 DB',
            'vehicle_type': 'Pick-up L300',
            'is_active': 1,
            'updated_at': now,
          });
          await txn.insert('vehicles', {
            'id': 3,
            'code': 'MBL-03',
            'name': 'Mobil 3 (Carry Box)',
            'plate_number': 'Z 8390 DC',
            'vehicle_type': 'Carry Box',
            'is_active': 1,
            'updated_at': now,
          });
        }
      });
    }

    // Upgrade legacy damage-based default BS categories to pack-isi BS categories.
    await db.transaction((txn) async {
      await txn.update(
        'bs_categories',
        {
          'code': 'BS-ISI-1',
          'name': 'BS Isi 1',
          'deduction_value': 2000,
          'updated_at': now,
        },
        where: 'code = ?',
        whereArgs: ['BS-BOCOR'],
      );
      await txn.update(
        'bs_categories',
        {
          'code': 'BS-ISI-6',
          'name': 'BS Isi 6',
          'deduction_value': 2500,
          'updated_at': now,
        },
        where: 'code = ?',
        whereArgs: ['BS-REMUK'],
      );
      await txn.update(
        'bs_categories',
        {
          'code': 'BS-ISI-10',
          'name': 'BS Isi 10',
          'deduction_value': 3000,
          'updated_at': now,
        },
        where: 'code = ?',
        whereArgs: ['BS-EXP'],
      );
    });

    // Backfill default product food descriptions cleanly on upgraded local DBs.
    const defaultDescriptions = <String, String>{
      'PRD-01':
          'Basreng ikan renyah bumbu pedas gurih aroma daun jeruk segar, kemasan 100g, isi 20 pak per bal.',
      'PRD-02':
          'Makaroni bantet tekstur renyah bertabur bumbu keju gurih, kemasan 100g, isi 20 pak per bal.',
      'PRD-03':
          'Keripik kaca tipis renyah rasa original gurih alami, kemasan 80g, isi 25 pak per bal.',
      'PRD-04':
          'Wafer lapis krim cokelat manis renyah ukuran mini, isi 12 pak per bal (24 pak per dus).',
      'PRD-05':
          'Kacang tanah balut tepung renyah cita rasa bawang gurih, isi 20 pak per bal.',
      'PRD-06':
          'Biskuit panggang gurih wangi kelapa alami tekstur renyah, isi 10 pak per bal (20 pak per dus).',
    };
    for (final entry in defaultDescriptions.entries) {
      await db.rawUpdate(
        "UPDATE products SET description = ? WHERE code = ? AND (description IS NULL OR TRIM(description) = '')",
        [entry.value, entry.key],
      );
    }

    // 6. Seed Stores & Sample Special Prices independently so existing Module 1A DBs get them too.
    final storeCountResult = await db.rawQuery('SELECT COUNT(*) AS cnt FROM stores');
    final storeCount = (storeCountResult.first['cnt'] as int?) ?? 0;
    if (storeCount == 0) {
      await db.transaction((txn) async {
        await txn.insert('stores', {
          'id': 1,
          'client_uuid': 'seed-store-001',
          'code': 'TOKO-001',
          'qr_token': 'MJ-TOKO-001-BAROKAH',
          'name': 'Toko Barokah Leles',
          'owner_name': 'H. Asep',
          'phone': '0813-2011-4401',
          'address': 'Jl. Raya Leles No. 45, Garut',
          'deposit_balance': 25000,
          'is_active': 1,
          'updated_at': now,
        });
        await txn.insert('stores', {
          'id': 2,
          'client_uuid': 'seed-store-002',
          'code': 'TOKO-002',
          'qr_token': 'MJ-TOKO-002-ENOK',
          'name': 'Warung Hj. Enok',
          'owner_name': 'Hj. Enok',
          'phone': '0812-2099-1122',
          'address': 'Pasar Baru Leles Blok B No. 7',
          'deposit_balance': 0,
          'is_active': 1,
          'updated_at': now,
        });
        await txn.insert('stores', {
          'id': 3,
          'client_uuid': 'seed-store-003',
          'code': 'TOKO-003',
          'qr_token': 'MJ-TOKO-003-MANDIRI',
          'name': 'Minimarket Mandiri Kadungora',
          'owner_name': 'Kang Budi',
          'phone': '0852-2288-9001',
          'address': 'Jl. Kadungora Km. 3, Garut',
          'deposit_balance': 50000,
          'is_active': 1,
          'updated_at': now,
        });
        await txn.insert('stores', {
          'id': 4,
          'client_uuid': 'seed-store-004',
          'code': 'TOKO-004',
          'qr_token': 'MJ-TOKO-004-REZEKI',
          'name': 'Toko Sumber Rezeki',
          'owner_name': 'Ibu Yati',
          'phone': '0878-2311-5504',
          'address': 'Kp. Salamnunggal, Leles, Garut',
          'deposit_balance': 0,
          'is_active': 1,
          'updated_at': now,
        });
        await txn.insert('stores', {
          'id': 5,
          'client_uuid': 'seed-store-005',
          'code': 'TOKO-005',
          'qr_token': 'MJ-TOKO-005-GROSIRJAYA',
          'name': 'Grosir Jaya Garut',
          'owner_name': 'Pak Hendra',
          'phone': '0811-2244-7788',
          'address': 'Jl. Ahmad Yani No. 112, Garut Kota',
          'deposit_balance': 0,
          'is_active': 1,
          'updated_at': now,
        });

        // Sample special prices for Toko 3 & Toko 5 (if products exist)
        final prd1 = await txn.query('products', where: 'id = 1', limit: 1);
        if (prd1.isNotEmpty) {
          await txn.insert('store_product_prices', {
            'store_id': 3,
            'product_id': 1,
            'sell_price_pak': 4200,
            'updated_at': now,
          });
        }
        final prd4 = await txn.query('products', where: 'id = 4', limit: 1);
        if (prd4.isNotEmpty) {
          await txn.insert('store_product_prices', {
            'store_id': 5,
            'product_id': 4,
            'sell_price_pak': 8500,
            'updated_at': now,
          });
        }
      });
    }

    // 7. Seed Per-Warehouse Product Aliases independently for Module 4.
    final aliasCountResult =
        await db.rawQuery('SELECT COUNT(*) AS cnt FROM product_aliases');
    final aliasCount = (aliasCountResult.first['cnt'] as int?) ?? 0;
    if (aliasCount == 0) {
      await db.transaction((txn) async {
        Future<void> insertIfProductExists(
          int warehouseId,
          int productId,
          String rawAlias,
        ) async {
          final p = await txn.query(
            'products',
            columns: ['id'],
            where: 'id = ?',
            whereArgs: [productId],
            limit: 1,
          );
          if (p.isEmpty) return;
          await txn.insert('product_aliases', {
            'warehouse_id': warehouseId,
            'raw_alias': rawAlias,
            'normalized_alias': rawAlias.toLowerCase().trim(),
            'product_id': productId,
            'created_at': now,
          });
        }

        await insertIfProductExists(2, 1, 'BSRG PDS 100G');
        await insertIfProductExists(2, 2, 'MKRNI BNTT KJU');
        await insertIfProductExists(1, 3, 'KRP KCA ORI');
        await insertIfProductExists(1, 5, 'KCG ATM GRH');
        await insertIfProductExists(3, 4, 'WFR CKLT MINI');
      });
    }
  }
}
