import 'package:campus_notify/core/redact.dart';
import 'package:campus_notify/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';

/// Uji regresi untuk hardening Minggu 15: nilai sensitif tidak boleh keluar
/// utuh ke log maupun ke penyimpanan.
void main() {
  group('redactSecret', () {
    test('menyisakan awalan dan panjang, bukan nilai utuh', () {
      const token = 'fC3b0FkfS2Oa0TTvIy_Qs3:APA91bGdAz2FeffVNs';
      final redacted = redactSecret(token);

      expect(redacted, isNot(contains(token)));
      expect(redacted, contains('fC3b0FkfS2Oa'));
      expect(redacted, contains('${token.length} karakter'));
    });

    test('nilai sependek atau lebih pendek dari batas disamarkan total', () {
      expect(redactSecret('abc'), '***');
      expect(redactSecret('abcdefghijkl'), '************');
    });

    test('null dan string kosong tidak menghasilkan nilai palsu', () {
      expect(redactSecret(null), 'belum tersedia');
      expect(redactSecret(''), 'belum tersedia');
    });
  });

  group('token mock', () {
    test('tidak memuat email pengguna', () async {
      final result = await const AuthRepositoryImpl().login(
        email: 'user@campus.ac.id',
        password: 'password123',
      );

      final session = result.session!;
      expect(session.access, isNot(contains('@')));
      expect(session.access, isNot(contains('user')));
      expect(session.access, isNot(contains('campus')));
      expect(session.refresh, isNot(contains('@')));
    });
  });
}
