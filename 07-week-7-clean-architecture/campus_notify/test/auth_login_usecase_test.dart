import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/features/auth/domain/usecases/login_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  group('LoginUseCase', () {
    test('menolak email kosong tanpa memanggil repository', () async {
      // Arrange
      final repository = FakeAuthRepository();
      final useCase = LoginUseCase(repository);

      // Act
      final result = await useCase.call(email: '   ', password: 'password123');

      // Assert
      expect(result.session, isNull);
      expect(result.failure, isA<LocalFailure>());
      expect(repository.loginCalls, isEmpty);
    });

    test('menolak email tanpa tanda @ (kasus tepi)', () async {
      final repository = FakeAuthRepository();
      final useCase = LoginUseCase(repository);

      final result = await useCase.call(
        email: 'user.campus.ac.id',
        password: 'password123',
      );

      expect(result.session, isNull);
      expect(result.failure?.message, contains('@'));
      expect(repository.loginCalls, isEmpty);
    });

    test('menolak kata sandi 5 karakter, menerima 6 karakter', () async {
      final repository = FakeAuthRepository();
      final useCase = LoginUseCase(repository);

      final tooShort = await useCase.call(
        email: 'user@campus.ac.id',
        password: '12345',
      );
      final atLimit = await useCase.call(
        email: 'user@campus.ac.id',
        password: '123456',
      );

      expect(tooShort.session, isNull);
      expect(tooShort.failure?.message, 'Kata sandi minimal 6 karakter');
      expect(atLimit.failure, isNull);
      expect(atLimit.session?.access, contains('user@campus.ac.id'));
      expect(repository.loginCalls, hasLength(1));
    });

    test(
      'memangkas spasi di awal dan akhir email sebelum diteruskan',
      () async {
        final repository = FakeAuthRepository();
        final useCase = LoginUseCase(repository);

        await useCase.call(
          email: '  user@campus.ac.id  ',
          password: 'password123',
        );

        expect(repository.loginCalls.single.email, 'user@campus.ac.id');
      },
    );

    test('meneruskan kegagalan repository apa adanya', () async {
      const failure = LocalFailure('Email atau kata sandi salah');
      final useCase = LoginUseCase(FakeAuthRepository(failure: failure));

      final result = await useCase.call(
        email: 'user@campus.ac.id',
        password: 'password123',
      );

      expect(result.session, isNull);
      expect(result.failure, same(failure));
    });
  });
}
