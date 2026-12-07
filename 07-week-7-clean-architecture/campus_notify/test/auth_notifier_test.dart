import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  group('AuthNotifier', () {
    ProviderContainer buildContainer({
      FakeTokenStore? tokenStore,
      FakeAuthRepository? repository,
    }) {
      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(tokenStore ?? FakeTokenStore()),
          authRepositoryProvider.overrideWithValue(
            repository ?? FakeAuthRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('tanpa token tersimpan, status awal adalah belum login', () async {
      final container = buildContainer();

      expect(await container.read(authStateProvider.future), isFalse);
    });

    test('token tersimpan membuat status awal sudah login', () async {
      final container = buildContainer(
        tokenStore: FakeTokenStore()..access = 'token-lama',
      );

      expect(await container.read(authStateProvider.future), isTrue);
    });

    test(
      'login berhasil menyimpan token dan mengubah status menjadi login',
      () async {
        // Arrange
        final store = FakeTokenStore();
        final container = buildContainer(tokenStore: store);
        await container.read(authStateProvider.future);

        // Act
        await container
            .read(authStateProvider.notifier)
            .login('user@campus.ac.id', 'password123');

        // Assert
        expect(container.read(authStateProvider).value, isTrue);
        expect(store.access, 'access-for-user@campus.ac.id');
        expect(store.refresh, 'refresh-for-user@campus.ac.id');
        expect(store.saveCount, 1);
      },
    );

    test(
      'login gagal menyimpan error yang ramah dan tidak menyimpan token',
      () async {
        final store = FakeTokenStore();
        final container = buildContainer(
          tokenStore: store,
          repository: FakeAuthRepository(
            failure: const LocalFailure('Email atau kata sandi salah'),
          ),
        );
        await container.read(authStateProvider.future);

        await container
            .read(authStateProvider.notifier)
            .login('user@campus.ac.id', 'password123');

        final state = container.read(authStateProvider);
        expect(state.hasError, isTrue);
        expect(state.error, isA<LocalFailure>());
        expect(
          (state.error! as Failure).message,
          'Email atau kata sandi salah',
        );
        expect(store.saveCount, 0);
        expect(store.access, isNull);
      },
    );

    test('logout menghapus token dan kembali ke status belum login', () async {
      final store = FakeTokenStore()..access = 'token-lama';
      final container = buildContainer(tokenStore: store);
      expect(await container.read(authStateProvider.future), isTrue);

      await container.read(authStateProvider.notifier).logout();

      expect(store.clearCount, 1);
      expect(await container.read(authStateProvider.future), isFalse);
    });
  });
}
