import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shell/app_session_provider.dart';
import '../data/local_auth_repository.dart';
import '../domain/auth_models.dart';

class LoginState {
  const LoginState({
    this.isSubmitting = false,
    this.errorMessage,
  });

  final bool isSubmitting;
  final String? errorMessage;
}

class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  Future<bool> login({
    required String username,
    required String password,
  }) async {
    state = const LoginState(isSubmitting: true);
    try {
      await ref.read(authRepositoryProvider).login(
            username: username,
            password: password,
          );
      await ref.read(appSessionProvider.notifier).refresh();
      state = const LoginState(isSubmitting: false);
      return true;
    } on AuthException catch (e) {
      state = LoginState(isSubmitting: false, errorMessage: e.message);
      return false;
    } catch (e) {
      state = LoginState(
        isSubmitting: false,
        errorMessage: 'Gagal masuk aplikasi: $e',
      );
      return false;
    }
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    await ref.read(appSessionProvider.notifier).refresh();
  }
}

final loginControllerProvider =
    NotifierProvider<LoginController, LoginState>(LoginController.new);
