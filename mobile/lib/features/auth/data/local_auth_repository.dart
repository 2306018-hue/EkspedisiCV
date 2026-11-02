import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_service.dart';
import '../../../core/network/dio_client.dart';
import '../domain/auth_models.dart';

class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository(this._dbService, this._dioClient);

  final DatabaseService _dbService;
  final DioClient _dioClient;

  /// Demo fallback credentials used only when offline/server unreachable in local preview.
  static const Map<String, ({int id, String name, String role, String pass})>
      _demoCredentials = {
    'bos': (id: 1, name: 'H. Madi (Bos)', role: 'bos', pass: 'bos123'),
    'kru': (id: 2, name: 'Deden Saputra (Kru)', role: 'kru', pass: 'kru123'),
  };

  @override
  Future<AuthUser> login({
    required String username,
    required String password,
  }) async {
    final cleanUser = username.trim().toLowerCase();
    final cleanPass = password.trim();

    if (cleanUser.isEmpty || cleanPass.isEmpty) {
      throw const AuthException('Nama pengguna dan kata sandi wajib diisi.');
    }

    final session = await _dbService.getLocalSession();

    // Try Sanctum online authentication first when simulated/network online
    if (session.isOnlineSimulated) {
      try {
        final response = await _dioClient.dio.post<Map<String, dynamic>>(
          '/auth/login',
          data: {
            'username': cleanUser,
            'password': cleanPass,
            'device_id': session.deviceId,
          },
          options: Options(
            sendTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 5),
          ),
        );

        final payload = response.data?['data'] as Map<String, dynamic>?;
        final token = payload?['token'] as String?;
        final userJson = payload?['user'] as Map<String, dynamic>?;

        if (token != null && token.isNotEmpty && userJson != null) {
          final authUser = AuthUser(
            id: (userJson['id'] as num).toInt(),
            name: (userJson['name'] as String?) ?? cleanUser,
            username: (userJson['username'] as String?) ?? cleanUser,
            role: (userJson['role'] as String?) ?? 'kru',
          );

          await _dbService.saveAuthSession(
            userId: authUser.id,
            userName: authUser.name,
            role: authUser.role,
            authToken: token,
          );

          // Bootstrap master & stores silently on login
          try {
            final boot = await _dioClient.dio.get<Map<String, dynamic>>(
              '/master/bootstrap',
              options: Options(receiveTimeout: const Duration(seconds: 8)),
            );
            final bootData = boot.data?['data'] as Map<String, dynamic>?;
            if (bootData != null) {
              await _dbService.applyBootstrapData(bootData);
            }
          } catch (_) {
            // Keep logged in even if optional bootstrap fetch fails
          }

          return authUser;
        }
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status != null && status >= 400 && status < 500) {
          final serverMsg = e.response?.data is Map
              ? (e.response?.data['message'] as String?)
              : null;
          throw AuthException(
            serverMsg ?? 'Nama pengguna atau kata sandi salah.',
          );
        }
        // Connection refused / timeout -> fall through to offline/demo check below.
      }
    }

    // Offline / local demo fallback
    final demo = _demoCredentials[cleanUser];
    if (demo == null || demo.pass != cleanPass) {
      throw const AuthException(
        'Server tidak terjangkau atau nama pengguna / kata sandi salah.',
      );
    }

    final db = await _dbService.database;
    final existing = await db.query(
      'users',
      where: 'username = ? AND is_active = 1',
      whereArgs: [cleanUser],
      limit: 1,
    );

    final AuthUser authUser;
    if (existing.isNotEmpty) {
      final row = existing.first;
      authUser = AuthUser(
        id: row['id'] as int,
        name: row['name'] as String,
        username: row['username'] as String,
        role: row['role'] as String,
      );
    } else {
      authUser = AuthUser(
        id: demo.id,
        name: demo.name,
        username: cleanUser,
        role: demo.role,
      );
    }

    await _dbService.saveAuthSession(
      userId: authUser.id,
      userName: authUser.name,
      role: authUser.role,
      authToken: 'local-token-${authUser.role}-${authUser.id}',
    );

    return authUser;
  }

  @override
  Future<void> logout() async {
    final session = await _dbService.getLocalSession();
    final token = session.authToken;
    if (token != null && token.isNotEmpty && !token.startsWith('local-token-')) {
      try {
        await _dioClient.dio.post('/auth/logout');
      } catch (_) {
        // Offline logout still clears local session cleanly
      }
    }
    await _dbService.clearAuthSession();
  }
}

final authRepositoryProvider = Provider<LocalAuthRepository>((ref) {
  return LocalAuthRepository(
    ref.watch(databaseServiceProvider),
    ref.watch(dioClientProvider),
  );
});
