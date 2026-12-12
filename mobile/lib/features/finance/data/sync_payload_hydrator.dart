import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// Hydrates lightweight local `sync_queue` entries into complete relational payloads
/// with parent `client_uuid` references and master codes for `/api/v1/sync/push`.
abstract final class SyncPayloadHydrator {
  static Future<Map<String, dynamic>?> hydrate(
    Database db,
    Map<String, Object?> queueRow,
  ) async {
    final clientUuid = queueRow['client_uuid'] as String;
    final entityType = queueRow['entity_type'] as String;
    final entityId = queueRow['entity_id'] as int;
    final rawPayload = queueRow['payload_json'] as String?;
    final basePayload = rawPayload != null && rawPayload.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(rawPayload) as Map)
        : <String, dynamic>{};

    Future<String?> tripUuid(int? tripId) async {
      if (tripId == null) return null;
      final r = await db.query(
        'trips',
        columns: ['client_uuid'],
        where: 'id = ?',
        whereArgs: [tripId],
        limit: 1,
      );
      return r.isEmpty ? null : r.first['client_uuid'] as String?;
    }

    switch (entityType) {
      case 'master_warehouse':
        final rows = await db.query(
          'warehouses',
          where: 'id = ?',
          whereArgs: [entityId],
          limit: 1,
        );
        if (rows.isEmpty) return null;
        final w = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'warehouses',
          'operation': 'upsert',
          'payload': {
            'code': w['code'],
            'name': w['name'],
            'address': w['address'],
            'phone': w['phone'],
            'is_active': (w['is_active'] as int? ?? 1) == 1,
          },
        };

      case 'master_product':
        final rows = await db.rawQuery(
          '''
          SELECT p.*, w.code AS warehouse_code
          FROM products p
          LEFT JOIN warehouses w ON w.id = p.warehouse_id
          WHERE p.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (rows.isEmpty) return null;
        final p = rows.first;
        final hasLocalPhoto =
            (p['image_local_path'] as String?)?.trim().isNotEmpty ?? false;
        final hasRemoteUrl =
            (p['image_url'] as String?)?.trim().isNotEmpty ?? false;
        return {
          'client_uuid': clientUuid,
          'target_table': 'products',
          'operation': 'upsert',
          'payload': {
            'code': p['code'],
            'warehouse_id': p['warehouse_id'],
            'warehouse_code': p['warehouse_code'],
            'name': p['name'],
            'description': p['description'],
            'pak_per_bal': p['pak_per_bal'],
            'pak_per_dus': p['pak_per_dus'],
            'default_modal_pak': p['default_modal_pak'],
            'default_sell_price_pak': p['default_sell_price_pak'],
            if (!hasLocalPhoto && !hasRemoteUrl) 'image_path': null,
            'is_active': (p['is_active'] as int? ?? 1) == 1,
          },
        };

      case 'master_bs_category':
        final rows = await db.rawQuery(
          '''
          SELECT c.*, w.code AS default_warehouse_code
          FROM bs_categories c
          LEFT JOIN warehouses w ON w.id = c.default_warehouse_id
          WHERE c.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (rows.isEmpty) return null;
        final c = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'bs_categories',
          'operation': 'upsert',
          'payload': {
            'code': c['code'],
            'name': c['name'],
            'default_warehouse_id': c['default_warehouse_id'],
            'default_warehouse_code': c['default_warehouse_code'],
            'deduction_value': c['deduction_value'],
            'is_active': (c['is_active'] as int? ?? 1) == 1,
          },
        };

      case 'master_vehicle':
        final rows = await db.query(
          'vehicles',
          where: 'id = ?',
          whereArgs: [entityId],
          limit: 1,
        );
        if (rows.isEmpty) return null;
        final v = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'vehicles',
          'operation': 'upsert',
          'payload': {
            'code': v['code'],
            'name': v['name'],
            'plate_number': v['plate_number'],
            'vehicle_type': v['vehicle_type'] ?? 'Box',
            'is_active': (v['is_active'] as int? ?? 1) == 1,
          },
        };

      case 'store':
      case 'store_update':
        final rows = await db.query(
          'stores',
          where: 'id = ?',
          whereArgs: [entityId],
          limit: 1,
        );
        if (rows.isEmpty) return null;
        final s = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'stores',
          'operation': entityType == 'store' ? 'create' : 'update',
          'payload': {
            'client_uuid': s['client_uuid'],
            'code': s['code'],
            'qr_token': s['qr_token'],
            'name': s['name'],
            'owner_name': s['owner_name'],
            'phone': s['phone'],
            'address': s['address'],
            'is_active': (s['is_active'] as int? ?? 1) == 1,
          },
        };

      case 'store_special_price':
        final rows = await db.rawQuery(
          '''
          SELECT spp.*, s.client_uuid AS store_client_uuid, p.code AS product_code
          FROM store_product_prices spp
          INNER JOIN stores s ON s.id = spp.store_id
          INNER JOIN products p ON p.id = spp.product_id
          WHERE spp.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (rows.isEmpty) return null;
        final r = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'store_product_prices',
          'operation': 'upsert',
          'payload': {
            'store_id': r['store_id'],
            'store_client_uuid': r['store_client_uuid'],
            'product_id': r['product_id'],
            'product_code': r['product_code'],
            'sell_price_pak': r['sell_price_pak'],
          },
        };

      case 'store_special_price_delete':
        final storeId = basePayload['store_id'] as int?;
        final productId = basePayload['product_id'] as int?;
        String? storeUuid;
        String? productCode;
        if (storeId != null) {
          final sr = await db.query('stores', columns: ['client_uuid'], where: 'id = ?', whereArgs: [storeId], limit: 1);
          if (sr.isNotEmpty) storeUuid = sr.first['client_uuid'] as String?;
        }
        if (productId != null) {
          final pr = await db.query('products', columns: ['code'], where: 'id = ?', whereArgs: [productId], limit: 1);
          if (pr.isNotEmpty) productCode = pr.first['code'] as String?;
        }
        return {
          'client_uuid': clientUuid,
          'target_table': 'store_product_prices',
          'operation': 'delete',
          'payload': {
            ...basePayload,
            'action': 'delete',
            if (storeUuid != null) 'store_client_uuid': storeUuid,
            if (productCode != null) 'product_code': productCode,
          },
        };

      case 'trip_create':
        final rows = await db.query('trips', where: 'id = ?', whereArgs: [entityId], limit: 1);
        if (rows.isEmpty) return null;
        final t = rows.first;
        final tVehicles = await db.rawQuery(
          '''
          SELECT tv.vehicle_id, tv.deduction_priority, v.code AS vehicle_code
          FROM trip_vehicles tv
          INNER JOIN vehicles v ON v.id = tv.vehicle_id
          WHERE tv.trip_id = ?
          ORDER BY tv.deduction_priority ASC
          ''',
          [entityId],
        );
        return {
          'client_uuid': clientUuid,
          'target_table': 'trips',
          'operation': 'create',
          'payload': {
            'client_uuid': t['client_uuid'],
            'trip_code': t['trip_code'],
            'opening_cash': t['opening_cash'],
            'primary_device_id': t['primary_device_id'],
            'vehicles': tVehicles
                .map((v) => {
                      'vehicle_id': v['vehicle_id'],
                      'vehicle_code': v['vehicle_code'],
                      'deduction_priority': v['deduction_priority'],
                    })
                .toList(),
          },
        };

      case 'trip_priorities':
      case 'trip_prep_vehicles':
        final rows = await db.query('trips', where: 'id = ?', whereArgs: [entityId], limit: 1);
        if (rows.isEmpty) return null;
        final t = rows.first;
        final tVehicles = await db.rawQuery(
          '''
          SELECT tv.vehicle_id, tv.deduction_priority, v.code AS vehicle_code
          FROM trip_vehicles tv
          INNER JOIN vehicles v ON v.id = tv.vehicle_id
          WHERE tv.trip_id = ?
          ORDER BY tv.deduction_priority ASC
          ''',
          [entityId],
        );
        return {
          'client_uuid': clientUuid,
          'target_table': 'trips',
          'operation': 'priorities',
          'payload': {
            'trip_id': entityId,
            'trip_client_uuid': t['client_uuid'],
            'priorities': tVehicles
                .map((v) => {
                      'vehicle_id': v['vehicle_id'],
                      'vehicle_code': v['vehicle_code'],
                      'deduction_priority': v['deduction_priority'],
                    })
                .toList(),
          },
        };

      case 'trip_activate':
        final rows = await db.query('trips', where: 'id = ?', whereArgs: [entityId], limit: 1);
        if (rows.isEmpty) return null;
        final t = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'trips',
          'operation': 'activate',
          'payload': {
            'trip_id': entityId,
            'trip_client_uuid': t['client_uuid'],
            'primary_device_id': t['primary_device_id'],
          },
        };

      case 'warehouse_purchase':
        final pRows = await db.rawQuery(
          '''
          SELECT wp.*, w.code AS warehouse_code
          FROM warehouse_purchases wp
          INNER JOIN warehouses w ON w.id = wp.warehouse_id
          WHERE wp.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (pRows.isEmpty) return null;
        final p = pRows.first;
        final items = await db.rawQuery(
          '''
          SELECT i.*, pr.code AS product_code, v.code AS vehicle_code
          FROM warehouse_purchase_items i
          INNER JOIN products pr ON pr.id = i.product_id
          INNER JOIN vehicles v ON v.id = i.vehicle_id
          WHERE i.purchase_id = ?
          ''',
          [entityId],
        );
        return {
          'client_uuid': clientUuid,
          'target_table': 'warehouse_purchases',
          'operation': 'create',
          'payload': {
            'client_uuid': p['client_uuid'],
            'trip_id': p['trip_id'],
            'trip_client_uuid': await tripUuid(p['trip_id'] as int?),
            'warehouse_id': p['warehouse_id'],
            'warehouse_code': p['warehouse_code'],
            'invoice_no': p['invoice_no'],
            'source_type': p['source_type'],
            'paid_amount': p['paid_amount'],
            'bs_origin_total': p['bs_origin_total'],
            'bs_credit_actual': p['bs_credit_actual'],
            'purchased_at': p['purchased_at'],
            'obligation_override_reason':
                basePayload['obligation_override_reason'] ?? 'Dikonfirmasi di lapangan',
            'items': items
                .map((it) => {
                      'product_id': it['product_id'],
                      'product_code': it['product_code'],
                      'vehicle_id': it['vehicle_id'],
                      'vehicle_code': it['vehicle_code'],
                      'qty_bal': it['qty_bal'],
                      'qty_pak_remainder': it['qty_pak_remainder'],
                      'qty_pak_total': it['qty_pak_total'],
                      'unit_cost_pak': it['unit_cost_pak'],
                    })
                .toList(),
          },
        };

      case 'stock_transfer':
        final rows = await db.rawQuery(
          '''
          SELECT st.*, p.code AS product_code, fv.code AS from_vehicle_code, tv.code AS to_vehicle_code
          FROM stock_transfers st
          INNER JOIN products p ON p.id = st.product_id
          INNER JOIN vehicles fv ON fv.id = st.from_vehicle_id
          INNER JOIN vehicles tv ON tv.id = st.to_vehicle_id
          WHERE st.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (rows.isEmpty) return null;
        final r = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'stock_transfers',
          'operation': 'create',
          'payload': {
            'client_uuid': r['client_uuid'],
            'trip_id': r['trip_id'],
            'trip_client_uuid': await tripUuid(r['trip_id'] as int?),
            'from_vehicle_id': r['from_vehicle_id'],
            'from_vehicle_code': r['from_vehicle_code'],
            'to_vehicle_id': r['to_vehicle_id'],
            'to_vehicle_code': r['to_vehicle_code'],
            'product_id': r['product_id'],
            'product_code': r['product_code'],
            'qty_pak': r['qty_pak'],
            'notes': r['notes'],
          },
        };

      case 'transit_damage':
        final rows = await db.rawQuery(
          '''
          SELECT sm.*, p.code AS product_code, v.code AS vehicle_code
          FROM stock_mutations sm
          INNER JOIN products p ON p.id = sm.product_id
          INNER JOIN vehicles v ON v.id = sm.vehicle_id
          WHERE sm.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (rows.isEmpty) return null;
        final r = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'stock_mutations',
          'operation': 'create',
          'payload': {
            'client_uuid': r['client_uuid'],
            'trip_id': r['trip_id'],
            'trip_client_uuid': await tripUuid(r['trip_id'] as int?),
            'vehicle_id': r['vehicle_id'],
            'vehicle_code': r['vehicle_code'],
            'product_id': r['product_id'],
            'product_code': r['product_code'],
            'qty_pak': r['qty_pak'],
            'reason': r['reason'],
          },
        };

      case 'invoice':
        final invRows = await db.rawQuery(
          '''
          SELECT inv.*, s.client_uuid AS store_client_uuid, sv.client_uuid AS visit_client_uuid,
                 sv.entry_method, sv.manual_code_reason, sv.arrears_override_reason, sv.started_at
          FROM invoices inv
          INNER JOIN stores s ON s.id = inv.store_id
          INNER JOIN store_visits sv ON sv.id = inv.visit_id
          WHERE inv.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (invRows.isEmpty) return null;
        final inv = invRows.first;
        final items = await db.rawQuery(
          '''
          SELECT ii.*, p.code AS product_code
          FROM invoice_items ii
          INNER JOIN products p ON p.id = ii.product_id
          WHERE ii.invoice_id = ?
          ''',
          [entityId],
        );
        final bsRows = await db.query(
          'bs_returns',
          where: 'invoice_id = ?',
          whereArgs: [entityId],
          limit: 1,
        );
        var bsItems = <Map<String, Object?>>[];
        if (bsRows.isNotEmpty) {
          bsItems = await db.rawQuery(
            '''
            SELECT bi.*, c.code AS bs_category_code, p.code AS product_code, w.code AS warehouse_code
            FROM bs_return_items bi
            INNER JOIN bs_categories c ON c.id = bi.bs_category_id
            LEFT JOIN products p ON p.id = bi.product_id
            LEFT JOIN warehouses w ON w.id = bi.warehouse_id
            WHERE bi.bs_return_id = ?
            ''',
            [bsRows.first['id']],
          );
        }
        final payRows = await db.query(
          'payments',
          where: "invoice_id = ? AND payment_scope = 'new_invoice'",
          whereArgs: [entityId],
          limit: 1,
        );
        final payMethod = payRows.isNotEmpty
            ? (payRows.first['method'] as String)
            : 'unpaid';

        return {
          'client_uuid': clientUuid,
          'target_table': 'invoices',
          'operation': 'create',
          'payload': {
            'client_uuid': inv['client_uuid'],
            'trip_id': inv['trip_id'],
            'trip_client_uuid': await tripUuid(inv['trip_id'] as int?),
            'store_id': inv['store_id'],
            'store_client_uuid': inv['store_client_uuid'],
            'visit_client_uuid': inv['visit_client_uuid'],
            'entry_method': inv['entry_method'],
            'manual_code_reason': inv['manual_code_reason'],
            'arrears_override_reason': inv['arrears_override_reason'],
            'started_at': inv['started_at'],
            'invoice_no': inv['invoice_no'],
            'deposit_used': inv['deposit_used'],
            'payment_method': payMethod,
            'cash_received': inv['cash_received'],
            'paid_amount': inv['paid_amount'],
            'due_date': inv['due_date'],
            if (payRows.isNotEmpty)
              'payment_client_uuid': payRows.first['client_uuid'],
            if (bsRows.isNotEmpty)
              'bs_client_uuid': bsRows.first['client_uuid'],
            'items': items
                .map((it) => {
                      'product_id': it['product_id'],
                      'product_code': it['product_code'],
                      'qty_bal': it['qty_bal'],
                      'qty_pak_remainder': it['qty_pak_remainder'],
                      'qty_pak_total': it['qty_pak_total'],
                      'sell_price_pak': it['sell_price_pak'],
                    })
                .toList(),
            'bs_items': bsItems
                .map((bi) => {
                      'bs_category_id': bi['bs_category_id'],
                      'bs_category_code': bi['bs_category_code'],
                      'product_id': bi['product_id'],
                      'product_code': bi['product_code'],
                      'warehouse_id': bi['warehouse_id'],
                      'warehouse_code': bi['warehouse_code'],
                      'qty_pak': bi['qty_pak'],
                      'unit_value': bi['unit_value'],
                      'notes': bi['notes'],
                    })
                .toList(),
          },
        };

      case 'invoice_revision':
        final invRows = await db.query('invoices', where: 'id = ?', whereArgs: [entityId], limit: 1);
        if (invRows.isEmpty) return null;
        final items = await db.rawQuery(
          '''
          SELECT ii.*, p.code AS product_code
          FROM invoice_items ii
          INNER JOIN products p ON p.id = ii.product_id
          WHERE ii.invoice_id = ?
          ''',
          [entityId],
        );
        return {
          'client_uuid': clientUuid,
          'target_table': 'invoices',
          'operation': 'revise',
          'payload': {
            'invoice_id': entityId,
            'invoice_client_uuid': invRows.first['client_uuid'],
            'reason': basePayload['reason'] ?? 'Revisi nota lapangan',
            'items': items
                .map((it) => {
                      'product_id': it['product_id'],
                      'product_code': it['product_code'],
                      'qty_bal': it['qty_bal'],
                      'qty_pak_remainder': it['qty_pak_remainder'],
                      'qty_pak_total': it['qty_pak_total'],
                      'sell_price_pak': it['sell_price_pak'],
                    })
                .toList(),
          },
        };

      case 'bs_return':
        final brRows = await db.rawQuery(
          '''
          SELECT br.*, s.client_uuid AS store_client_uuid, sv.client_uuid AS visit_client_uuid,
                 sv.entry_method, sv.manual_code_reason, sv.started_at
          FROM bs_returns br
          INNER JOIN stores s ON s.id = br.store_id
          INNER JOIN store_visits sv ON sv.id = br.visit_id
          WHERE br.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (brRows.isEmpty) return null;
        final br = brRows.first;
        final items = await db.rawQuery(
          '''
          SELECT bi.*, c.code AS bs_category_code, p.code AS product_code, w.code AS warehouse_code
          FROM bs_return_items bi
          INNER JOIN bs_categories c ON c.id = bi.bs_category_id
          LEFT JOIN products p ON p.id = bi.product_id
          LEFT JOIN warehouses w ON w.id = bi.warehouse_id
          WHERE bi.bs_return_id = ?
          ''',
          [entityId],
        );
        return {
          'client_uuid': clientUuid,
          'target_table': 'bs_returns',
          'operation': 'create',
          'payload': {
            'client_uuid': br['client_uuid'],
            'trip_id': br['trip_id'],
            'trip_client_uuid': await tripUuid(br['trip_id'] as int?),
            'store_id': br['store_id'],
            'store_client_uuid': br['store_client_uuid'],
            'visit_client_uuid': br['visit_client_uuid'],
            'entry_method': br['entry_method'],
            'manual_code_reason': br['manual_code_reason'],
            'started_at': br['started_at'],
            'items': items
                .map((bi) => {
                      'bs_category_id': bi['bs_category_id'],
                      'bs_category_code': bi['bs_category_code'],
                      'product_id': bi['product_id'],
                      'product_code': bi['product_code'],
                      'warehouse_id': bi['warehouse_id'],
                      'warehouse_code': bi['warehouse_code'],
                      'qty_pak': bi['qty_pak'],
                      'unit_value': bi['unit_value'],
                      'notes': bi['notes'],
                    })
                .toList(),
          },
        };

      case 'receivable_payment':
        final rows = await db.rawQuery(
          '''
          SELECT p.*, inv.client_uuid AS invoice_client_uuid
          FROM payments p
          LEFT JOIN invoices inv ON inv.id = p.invoice_id
          WHERE p.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (rows.isEmpty) return null;
        final p = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'payments',
          'operation': 'create',
          'payload': {
            'client_uuid': p['client_uuid'],
            'trip_id': p['trip_id'],
            'trip_client_uuid': await tripUuid(p['trip_id'] as int?),
            'invoice_id': p['invoice_id'],
            'invoice_client_uuid': p['invoice_client_uuid'],
            'method': p['method'],
            'amount': p['amount'],
            'cash_received': p['cash_received'],
          },
        };

      case 'bank_transfer_approve':
      case 'bank_transfer_reject':
        final rows = await db.query('payments', where: 'id = ?', whereArgs: [entityId], limit: 1);
        if (rows.isEmpty) return null;
        return {
          'client_uuid': clientUuid,
          'target_table': 'payments',
          'operation': 'validate',
          'payload': {
            ...basePayload,
            'payment_id': entityId,
            'payment_client_uuid': rows.first['client_uuid'],
            'decision': entityType == 'bank_transfer_approve' ? 'approve' : 'reject',
          },
        };

      case 'trip_expense':
        final rows = await db.query('trip_expenses', where: 'id = ?', whereArgs: [entityId], limit: 1);
        if (rows.isEmpty) return null;
        final e = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'trip_expenses',
          'operation': 'create',
          'payload': {
            'client_uuid': e['client_uuid'],
            'trip_id': e['trip_id'],
            'trip_client_uuid': await tripUuid(e['trip_id'] as int?),
            'category': e['category'],
            'description': e['description'],
            'amount': e['amount'],
            'created_at': e['created_at'],
          },
        };

      case 'trip_close':
        final rows = await db.query('trip_closings', where: 'id = ?', whereArgs: [entityId], limit: 1);
        if (rows.isEmpty) return null;
        final c = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'trip_closings',
          'operation': 'create',
          'payload': {
            'client_uuid': c['client_uuid'],
            'trip_id': c['trip_id'],
            'trip_client_uuid': await tripUuid(c['trip_id'] as int?),
            'crew_commission': c['crew_commission'],
            'reconciliation_note': c['reconciliation_note'],
          },
        };

      case 'product_alias':
        final rows = await db.rawQuery(
          '''
          SELECT pa.*, w.code AS warehouse_code, p.code AS product_code
          FROM product_aliases pa
          INNER JOIN warehouses w ON w.id = pa.warehouse_id
          INNER JOIN products p ON p.id = pa.product_id
          WHERE pa.id = ?
          LIMIT 1
          ''',
          [entityId],
        );
        if (rows.isEmpty) return null;
        final a = rows.first;
        return {
          'client_uuid': clientUuid,
          'target_table': 'product_aliases',
          'operation': 'create',
          'payload': {
            'warehouse_id': a['warehouse_id'],
            'warehouse_code': a['warehouse_code'],
            'product_id': a['product_id'],
            'product_code': a['product_code'],
            'raw_alias': a['raw_alias'],
          },
        };

      default:
        return {
          'client_uuid': clientUuid,
          'target_table': entityType,
          'operation': 'create',
          'payload': basePayload,
        };
    }
  }
}
