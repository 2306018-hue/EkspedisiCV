class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
  });

  final int id;
  final String name;
  final String username;
  final String role;

  bool get isBos => role == 'bos';
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
}

abstract interface class AuthRepository {
  Future<AuthUser> login({
    required String username,
    required String password,
  });

  Future<void> logout();
}
