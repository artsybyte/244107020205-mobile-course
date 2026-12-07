import 'package:campus_notify/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Alur utama aplikasi: login, lalu membuka daftar catatan dari Beranda.
///
/// Jalankan di perangkat/emulator yang aktif:
///   `flutter test integration_test/app_test.dart -d <device_id>`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pengguna login lalu membuka daftar catatan', (tester) async {
    app.main();
    await tester.pumpAndSettle();

    // Perangkat yang sudah punya token tersimpan langsung masuk Beranda.
    if (find.byKey(const Key('login-email-field')).evaluate().isNotEmpty) {
      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        'user@campus.ac.id',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'password123',
      );
      await tester.tap(find.byKey(const Key('login-submit-button')));
      await tester.pumpAndSettle();
    }

    expect(find.text('Beranda Kampus'), findsOneWidget);
    expect(find.byKey(const Key('home-notes-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-notes-button')));
    await tester.pumpAndSettle();

    expect(find.text('Catatan Kampus'), findsOneWidget);
  });
}
