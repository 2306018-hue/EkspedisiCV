import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_service.dart';

/// Central API client configured for /api/v1 with Sanctum auth,
/// Single Primary Writer X-Device-Id, and Idempotency-Key headers.
class DioClient {
  DioClient({
    required DatabaseService databaseService,
    String baseUrl = const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8000/api/v1',
    ),
  }) : dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: const Duration(seconds: 12),
           receiveTimeout: const Duration(seconds: 20),
           headers: const {
             'Accept': 'application/json',
             'Content-Type': 'application/json',
           },
         ),
       ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final session = await databaseService.getLocalSession();
          options.headers['X-Device-Id'] = session.deviceId;
          if (session.authToken != null && session.authToken!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer ${session.authToken}';
          }
          handler.next(options);
        },
      ),
    );
  }

  final Dio dio;
}

final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient(databaseService: ref.watch(databaseServiceProvider));
});
