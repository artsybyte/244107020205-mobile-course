import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:campus_notify/pages/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  group('LoginPage', () {
    late FakeTokenStore tokenStore;
    late FakeAuthRepository repository;

    Widget buildApp() {
      return ProviderScope(
        overrides: [
          tokenStoreProvider.overrideWithValue(tokenStore),
          authRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: LoginPage()),
      );
    }

    setUp(() {
      tokenStore = FakeTokenStore();
      repository = FakeAuthRepository();
    });

    testWidgets('menampilkan form login saat halaman dibuka', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.text('Login - Campus Notify'), findsOneWidget);
      expect(find.byKey(const Key('login-email-field')), findsOneWidget);
      expect(find.byKey(const Key('login-password-field')), findsOneWidget);
      expect(find.byKey(const Key('login-submit-button')), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);
    });

    testWidgets('menampilkan pesan saat email tidak valid', (tester) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        'bukan-email',
      );
      await tester.tap(find.byKey(const Key('login-submit-button')));
      await tester.pump();

      expect(find.text('Email tidak valid'), findsOneWidget);
      expect(repository.loginCalls, isEmpty);
    });

    testWidgets('menampilkan pesan saat kata sandi terlalu pendek', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        '12345',
      );
      await tester.tap(find.byKey(const Key('login-submit-button')));
      await tester.pump();

      expect(find.text('Kata sandi minimal 6 karakter'), findsOneWidget);
      expect(repository.loginCalls, isEmpty);
    });

    testWidgets('login dengan data valid menyimpan token dan menjadi login', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login-submit-button')));
      await tester.pumpAndSettle();

      expect(repository.loginCalls, hasLength(1));
      expect(repository.loginCalls.single.email, 'user@campus.ac.id');
      expect(tokenStore.access, isNotNull);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('login gagal menampilkan SnackBar, bukan diam saja', (
      tester,
    ) async {
      repository = FakeAuthRepository(
        failure: const LocalFailure('Email atau kata sandi salah'),
      );
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('login-submit-button')));
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Email atau kata sandi salah'), findsOneWidget);
      expect(tokenStore.access, isNull);
    });
  });
}
