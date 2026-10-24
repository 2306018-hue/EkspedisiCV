import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Shared helper to enqueue idempotent business mutations into `sync_queue`.
abstract final class SyncQueueWriter {
  static Future<void> enqueue(
    DatabaseExecutor txn, {
    required String clientUuid,
    required String entityType,
    required int entityId,
    required String httpMethod,
    required String endpoint,
    required Map<String, Object?> payload,
    String? createdAt,
  }) async {
    await txn.insert(
      'sync_queue',
      {
        'client_uuid': clientUuid,
        'entity_type': entityType,
        'entity_id': entityId,
        'http_method': httpMethod,
        'endpoint': endpoint,
        'payload_json': jsonEncode(payload),
        'status': 'pending',
        'retry_count': 0,
        'created_at': createdAt ?? DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  static Future<void> enqueueNew(
    DatabaseExecutor txn, {
    required String entityType,
    required int entityId,
    required String httpMethod,
    required String endpoint,
    required Map<String, Object?> payload,
  }) {
    return enqueue(
      txn,
      clientUuid: const Uuid().v4(),
      entityType: entityType,
      entityId: entityId,
      httpMethod: httpMethod,
      endpoint: endpoint,
      payload: payload,
    );
  }
}
