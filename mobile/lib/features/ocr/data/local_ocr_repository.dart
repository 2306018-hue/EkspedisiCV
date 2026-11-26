import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/database_service.dart';
import '../../../core/database/sync_queue_writer.dart';
import '../../../core/network/dio_client.dart';
import 'ocr_multipart_helper.dart';
import '../../master_data/data/local_master_repository.dart';
import '../../master_data/domain/master_repository.dart';
import '../../warehouse_purchase/data/local_purchase_repository.dart';
import '../../warehouse_purchase/domain/purchase_entities.dart';
import '../../warehouse_purchase/domain/purchase_repository.dart';
import '../domain/ocr_entities.dart';
import '../domain/ocr_matching_service.dart';
import '../domain/ocr_repository.dart';

class LocalOcrRepository implements OcrRepository {
  LocalOcrRepository(
    this._dbService,
    this._purchaseRepository,
    this._masterRepository,
    this._dioClient,
  );

  final DatabaseService _dbService;
  final PurchaseRepository _purchaseRepository;
  final MasterRepository _masterRepository;
  final DioClient _dioClient;

  Future<LocalSessionRecord> _assertBosPrimaryWriter() async {
    final session = await _dbService.getLocalSession();
    if (!session.isAuthenticated || !session.isBos) {
      throw const OcrValidationException(
        'Akses ditolak. Fitur OCR & Kamus Alias khusus untuk Bos.',
      );
    }
    if (!session.isPrimaryWriter) {
      throw const OcrValidationException(
        'Perangkat ini dalam Mode Lihat. Perubahan hanya dapat dilakukan dari HP Utama.',
      );
    }
    return session;
  }

  @override
  Future<List<ProductAliasEntity>> getAliases({int? warehouseId}) async {
    final session = await _dbService.getLocalSession();
    if (!session.isBos) return const [];

    final db = await _dbService.database;
    final whereClause = warehouseId != null ? 'WHERE pa.warehouse_id = ?' : '';
    final args = warehouseId != null ? [warehouseId] : <Object?>[];

    final rows = await db.rawQuery(
      '''
      SELECT pa.*, w.name AS warehouse_name, p.code AS product_code, p.name AS product_name
      FROM product_aliases pa
      INNER JOIN warehouses w ON w.id = pa.warehouse_id
      INNER JOIN products p ON p.id = pa.product_id
      $whereClause
      ORDER BY w.name ASC, pa.normalized_alias ASC
      ''',
      args,
    );

    return rows.map(ProductAliasEntity.fromMap).toList();
  }

  @override
  Future<Map<String, int>> getAliasMapForWarehouse(int warehouseId) async {
    final db = await _dbService.database;
    final rows = await db.query(
      'product_aliases',
      columns: ['normalized_alias', 'product_id'],
      where: 'warehouse_id = ?',
      whereArgs: [warehouseId],
    );
    return {
      for (final r in rows)
        r['normalized_alias'] as String: r['product_id'] as int,
    };
  }

  @override
  Future<void> upsertAlias({
    required int warehouseId,
    required String rawAlias,
    required int productId,
  }) async {
    await _assertBosPrimaryWriter();
    if (warehouseId <= 0) {
      throw const OcrValidationException('Gudang pemasok wajib dipilih.');
    }
    if (productId <= 0) {
      throw const OcrValidationException('Produk target wajib dipilih.');
    }
    final normalized = OcrMatchingService.normalize(rawAlias);
    if (normalized.isEmpty) {
      throw const OcrValidationException('Teks alias tidak boleh kosong.');
    }

    final db = await _dbService.database;
    await db.insert(
      'product_aliases',
      {
        'warehouse_id': warehouseId,
        'raw_alias': rawAlias.trim(),
        'normalized_alias': normalized,
        'product_id': productId,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteAlias(int id) async {
    await _assertBosPrimaryWriter();
    final db = await _dbService.database;
    await db.delete('product_aliases', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<List<OcrDraftEntity>> getDrafts(int tripId) async {
    final session = await _dbService.getLocalSession();
    if (!session.isBos) return const [];

    final db = await _dbService.database;
    final rows = await db.rawQuery(
      '''
      SELECT d.*, w.name AS warehouse_name
      FROM ocr_drafts d
      INNER JOIN warehouses w ON w.id = d.warehouse_id
      WHERE d.trip_id = ? AND d.status = 'draft'
      ORDER BY d.id DESC
      ''',
      [tripId],
    );

    return rows.map((r) {
      return OcrDraftEntity(
        id: r['id'] as int,
        clientUuid: r['client_uuid'] as String,
        tripId: r['trip_id'] as int,
        warehouseId: r['warehouse_id'] as int,
        warehouseName: r['warehouse_name'] as String,
        invoiceNo: r['invoice_no'] as String?,
        photoPath: r['photo_path'] as String?,
        rawOcrText: r['raw_ocr_text'] as String,
        itemsJson: r['items_json'] as String,
        status: r['status'] as String,
        updatedAt: r['updated_at'] as String,
      );
    }).toList();
  }

  @override
  Future<int> saveDraft({
    int? draftId,
    required int tripId,
    required int warehouseId,
    String? invoiceNo,
    String? photoPath,
    required String rawOcrText,
    required List<OcrVerificationLine> lines,
  }) async {
    final session = await _assertBosPrimaryWriter();
    if (warehouseId <= 0) {
      throw const OcrValidationException('Pilih gudang pemasok sebelum menyimpan draf.');
    }

    final db = await _dbService.database;
    final nowIso = DateTime.now().toIso8601String();
    final encoded = jsonEncode(lines.map((e) => e.toJson()).toList());

    if (draftId == null) {
      return db.insert('ocr_drafts', {
        'client_uuid': const Uuid().v4(),
        'trip_id': tripId,
        'warehouse_id': warehouseId,
        'invoice_no': invoiceNo?.trim().isEmpty == true
            ? null
            : invoiceNo?.trim(),
        'photo_path': photoPath,
        'raw_ocr_text': rawOcrText,
        'items_json': encoded,
        'status': 'draft',
        'created_by': session.userId ?? 1,
        'created_at': nowIso,
        'updated_at': nowIso,
      });
    } else {
      await db.update(
        'ocr_drafts',
        {
          'warehouse_id': warehouseId,
          'invoice_no': invoiceNo?.trim().isEmpty == true
              ? null
              : invoiceNo?.trim(),
          'photo_path': photoPath,
          'raw_ocr_text': rawOcrText,
          'items_json': encoded,
          'updated_at': nowIso,
        },
        where: 'id = ?',
        whereArgs: [draftId],
      );
      return draftId;
    }
  }

  @override
  Future<void> deleteDraft(int draftId) async {
    await _assertBosPrimaryWriter();
    final db = await _dbService.database;
    await db.delete('ocr_drafts', where: 'id = ?', whereArgs: [draftId]);
  }

  @override
  Future<int> finalizeOcrPurchase({
    int? draftId,
    required int tripId,
    required int warehouseId,
    String? invoiceNo,
    String? photoPath,
    required String paymentStatus,
    required int paidAmount,
    required bool acknowledgeArrearsOverride,
    required List<OcrVerificationLine> lines,
  }) async {
    final session = await _assertBosPrimaryWriter();

    // TC-25: Finalizing OCR purchase requires online connectivity to archive receipt photo.
    if (!session.isOnlineSimulated) {
      throw const OcrValidationException(
        'Sedang Offline — finalisasi OCR memerlukan internet untuk mengarsipkan foto nota. Simpan sebagai Draf OCR atau gunakan Input Manual.',
      );
    }
    if (photoPath == null || photoPath.trim().isEmpty) {
      throw const OcrValidationException(
        'Foto nota gudang wajib tersedia sebelum finalisasi OCR.',
      );
    }
    if (warehouseId <= 0) {
      throw const OcrValidationException('Gudang pemasok wajib dipilih.');
    }
    if (lines.isEmpty) {
      throw const OcrValidationException(
        'Tambahkan atau verifikasi minimal 1 baris barang.',
      );
    }

    final products = await _masterRepository.getProducts(includeModal: true);
    final productMap = {for (final p in products) if (p.id != null) p.id!: p};

    final db = await _dbService.database;
    final vehicleRows = await db.query('vehicles');
    final vehicleNameMap = {
      for (final v in vehicleRows) v['id'] as int: v['name'] as String,
    };

    final purchaseLines = <PurchaseLineInput>[];
    for (final line in lines) {
      if (line.matchedProductId == null) {
        throw OcrValidationException(
          'Baris "${line.rawNameText}" belum dipetakan ke produk. Pilih produk atau hapus baris jika bukan barang.',
        );
      }
      final product = productMap[line.matchedProductId];
      if (product == null) {
        throw const OcrValidationException('Produk hasil pemetaan tidak ditemukan.');
      }
      if (line.vehicleId == null || line.vehicleId! <= 0) {
        throw OcrValidationException(
          'Pilih mobil tujuan untuk ${product.name}.',
        );
      }
      if (line.qty <= 0) {
        throw OcrValidationException(
          'Jumlah ${product.name} harus lebih dari 0.',
        );
      }
      if (line.unit == 'Dus' && (product.pakPerDus == null || product.pakPerDus! <= 0)) {
        throw OcrValidationException(
          '${product.name} tidak memiliki rasio Dus di Data Master. Gunakan Bal atau Pak.',
        );
      }
      if (line.unitCostPak < 0) {
        throw OcrValidationException(
          'Harga beli ${product.name} tidak boleh negatif.',
        );
      }

      purchaseLines.add(
        PurchaseLineInput(
          productId: product.id!,
          productName: product.name,
          productCode: product.code,
          vehicleId: line.vehicleId!,
          vehicleName: vehicleNameMap[line.vehicleId!] ?? 'Mobil',
          pakPerBal: product.pakPerBal,
          pakPerDus: product.pakPerDus,
          qtyBal: line.unit == 'Bal' ? line.qty : 0,
          qtyDus: line.unit == 'Dus' ? line.qty : 0,
          qtyPakRemainder: line.unit == 'Pak' ? line.qty : 0,
          unitCostPak: line.unitCostPak,
        ),
      );
    }

    final purchaseInput = WarehousePurchaseInput(
      tripId: tripId,
      warehouseId: warehouseId,
      invoiceNo: invoiceNo,
      sourceType: 'ocr',
      paymentStatus: paymentStatus,
      paidAmount: paidAmount,
      acknowledgeArrearsOverride: acknowledgeArrearsOverride,
      hasBsRedemption: false,
      bsOriginTotal: 0,
      bsCreditActual: 0,
      items: purchaseLines,
    );

    final purchaseRepo = _purchaseRepository;
    if (purchaseRepo is! LocalPurchaseRepository) {
      throw const OcrValidationException(
        'Repositori pembelian lokal tidak tersedia untuk transaksi atomik.',
      );
    }

    final nowIso = DateTime.now().toIso8601String();
    var archivedPhotoPath = photoPath.trim();

    // TC-25: When connected with a Sanctum backend token, upload the receipt photo
    // to Laravel before finalizing stock. Fail safely if online archiving fails.
    final hasServerToken = session.authToken != null &&
        session.authToken!.isNotEmpty &&
        !session.authToken!.startsWith('local-token-');

    if (hasServerToken) {
      try {
        final multipart = await createOcrPhotoMultipart(archivedPhotoPath);
        final formData = FormData.fromMap({'photo': multipart});
        final uploadResp = await _dioClient.dio.post<Map<String, dynamic>>(
          '/ocr/upload-photo',
          data: formData,
        );
        final uploadedData = uploadResp.data?['data'] as Map<String, dynamic>?;
        final serverPath = uploadedData?['photo_path'] as String?;
        if (serverPath == null || serverPath.isEmpty) {
          throw const OcrValidationException(
            'Server tidak mengembalikan alamat arsip foto nota OCR.',
          );
        }
        archivedPhotoPath = serverPath;
      } on DioException catch (e) {
        final msg = e.response?.data is Map
            ? (e.response?.data['message'] as String?)
            : null;
        throw OcrValidationException(
          msg ??
              'Gagal mengarsipkan foto nota ke server. Simpan sebagai Draf OCR terlebih dahulu.',
        );
      }
    }

    try {
      final purchaseId = await db.transaction((txn) async {
        final purchaseId = await purchaseRepo.createManualPurchaseInTxn(
          txn,
          session,
          purchaseInput,
        );

        // TC-06: Learn per-warehouse aliases atomically & enqueue alias sync.
        for (final line in lines) {
          final product = productMap[line.matchedProductId];
          if (product == null || line.normalizedName.isEmpty) continue;
          final normalizedProduct = OcrMatchingService.normalize(product.name);
          final isDifferentName = line.normalizedName != normalizedProduct;
          if (isDifferentName && (line.wasCorrected || !line.matchedByAlias)) {
            final aliasId = await txn.insert(
              'product_aliases',
              {
                'warehouse_id': warehouseId,
                'raw_alias': line.rawNameText,
                'normalized_alias': line.normalizedName,
                'product_id': product.id!,
                'created_at': nowIso,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            await SyncQueueWriter.enqueueNew(
              txn,
              entityType: 'product_alias',
              entityId: aliasId,
              httpMethod: 'POST',
              endpoint: '/api/v1/warehouses/$warehouseId/aliases',
              payload: {
                'warehouse_id': warehouseId,
                'raw_alias': line.rawNameText,
                'normalized_alias': line.normalizedName,
                'product_id': product.id!,
              },
            );
          }
        }

        // Log per-line OCR verification telemetry for CER & IMA evaluation traceability.
        await txn.insert('audit_logs', {
          'actor_id': session.userId ?? 1,
          'action': 'ocr_verification',
          'target_type': 'warehouse_purchase',
          'target_id': purchaseId,
          'reason': 'Verifikasi nota OCR gudang',
          'before_json': jsonEncode({
            'warehouse_id': warehouseId,
            'lines': lines
                .map((l) => {
                      'raw_text': l.rawText,
                      'normalized_name': l.normalizedName,
                      'suggested_product_id': l.suggestedProductId,
                      'similarity_score': l.similarityScore,
                      'matched_by_alias': l.matchedByAlias,
                      'band': l.band.name,
                    })
                .toList(),
          }),
          'after_json': jsonEncode({
            'purchase_id': purchaseId,
            'lines': lines
                .map((l) => {
                      'matched_product_id': l.matchedProductId,
                      'was_corrected': l.wasCorrected,
                      'qty': l.qty,
                      'unit': l.unit,
                      'unit_cost_pak': l.unitCostPak,
                      'vehicle_id': l.vehicleId,
                    })
                .toList(),
          }),
          'device_id': session.deviceId,
          'created_at': nowIso,
        });

        if (draftId != null) {
          await txn.update(
            'ocr_drafts',
            {
              'status': 'finalized',
              'photo_path': archivedPhotoPath,
              'updated_at': nowIso,
            },
            where: 'id = ?',
            whereArgs: [draftId],
          );
        }

        return purchaseId;
      });

      if (hasServerToken) {
        try {
          final pRow = (await db.query(
            'warehouse_purchases',
            where: 'id = ?',
            whereArgs: [purchaseId],
            limit: 1,
          ))
              .first;
          final tRow = (await db.query(
            'trips',
            columns: ['client_uuid'],
            where: 'id = ?',
            whereArgs: [tripId],
            limit: 1,
          ))
              .first;
          final wRow = (await db.query(
            'warehouses',
            columns: ['code'],
            where: 'id = ?',
            whereArgs: [warehouseId],
            limit: 1,
          ))
              .first;
          final pItems = await db.rawQuery(
            '''
            SELECT i.*, p.code AS product_code, v.code AS vehicle_code
            FROM warehouse_purchase_items i
            INNER JOIN products p ON p.id = i.product_id
            INNER JOIN vehicles v ON v.id = i.vehicle_id
            WHERE i.purchase_id = ?
            ''',
            [purchaseId],
          );

          await _dioClient.dio.post(
            '/ocr/finalize',
            data: {
              'client_uuid': pRow['client_uuid'],
              'trip_id': tripId,
              'trip_client_uuid': tRow['client_uuid'],
              'warehouse_id': warehouseId,
              'warehouse_code': wRow['code'],
              'invoice_no': pRow['invoice_no'],
              'photo_path': archivedPhotoPath,
              'paid_amount': paidAmount,
              'obligation_override_reason':
                  acknowledgeArrearsOverride ? 'Konfirmasi lanjut oleh Bos' : null,
              'items': pItems
                  .map(
                    (it) => {
                      'product_id': it['product_id'],
                      'product_code': it['product_code'],
                      'vehicle_id': it['vehicle_id'],
                      'vehicle_code': it['vehicle_code'],
                      'qty_bal': it['qty_bal'],
                      'qty_pak_remainder': it['qty_pak_remainder'],
                      'qty_pak_total': it['qty_pak_total'],
                      'unit_cost_pak': it['unit_cost_pak'],
                    },
                  )
                  .toList(),
              'verification_lines': lines
                  .map(
                    (l) => {
                      'raw_text': l.rawNameText,
                      'product_id': l.matchedProductId,
                      'suggested_product_id': l.suggestedProductId,
                      'score': l.similarityScore,
                      'was_corrected': l.wasCorrected,
                    },
                  )
                  .toList(),
            },
          );

          await db.update(
            'sync_queue',
            {'status': 'synced', 'synced_at': nowIso},
            where: 'client_uuid = ?',
            whereArgs: [pRow['client_uuid']],
          );
        } catch (_) {
          // Local stock & purchase are saved safely and remain queued for sync retry.
        }
      }

      return purchaseId;
    } on PurchaseValidationException catch (e) {
      throw OcrValidationException(e.message);
    }
  }
}

final ocrRepositoryProvider = Provider<OcrRepository>((ref) {
  return LocalOcrRepository(
    ref.watch(databaseServiceProvider),
    ref.watch(purchaseRepositoryProvider),
    ref.watch(masterRepositoryProvider),
    ref.watch(dioClientProvider),
  );
});
