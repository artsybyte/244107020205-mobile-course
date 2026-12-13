import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/features/auth/domain/entities/auth_session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl();

  @override
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    try {
      final trimmedEmail = email.trim();
      if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
        return (
          session: null,
          failure: const LocalFailure('Email atau kata sandi tidak valid'),
        );
      }

      if (password.length < 6) {
        return (
          session: null,
          failure: const LocalFailure('Email atau kata sandi tidak valid'),
        );
      }

      await Future.delayed(const Duration(milliseconds: 500));

      // Token mock dibuat opak: tidak memuat email atau identitas lain, karena
      // nilai ini tersimpan di perangkat dan bisa terbaca lewat backup/log.
      // ponytail: mock saja — ganti dengan token JWT asli dari backend nanti.
      final seed = trimmedEmail.hashCode.toRadixString(16);

      return (
        session: AuthSession(
          access: 'mock-access-$seed',
          refresh: 'mock-refresh-$seed',
        ),
        failure: null,
      );
    } catch (error) {
      return (session: null, failure: Failure.fromObject(error));
    }
  }

  @override
  Future<({String? token, Failure? failure})> refresh(
    String refreshToken,
  ) async {
    try {
      final token = refreshToken.trim();
      if (token.isEmpty) {
        return (
          token: null,
          failure: const LocalFailure('Refresh token hilang'),
        );
      }

      await Future.delayed(const Duration(milliseconds: 300));

      return (
        token: 'mock-access-renewed-${DateTime.now().millisecondsSinceEpoch}',
        failure: null,
      );
    } catch (error) {
      return (token: null, failure: Failure.fromObject(error));
    }
  }
}
