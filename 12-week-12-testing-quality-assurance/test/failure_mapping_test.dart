import 'package:campus_notify/core/failure.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Failure.fromObject', () {
    test('mengembalikan Failure yang sudah bertipe apa adanya', () {
      const failure = LocalFailure('Email tidak valid');

      expect(Failure.fromObject(failure), same(failure));
      expect(Failure.fromObject(failure).message, 'Email tidak valid');
    });

    test('mempertahankan pesan validasi email', () {
      final failure = Failure.fromObject(Exception('Email tidak valid'));

      expect(failure.message, 'Email tidak valid');
    });

    test('mengganti detail token menjadi pesan sesi berakhir', () {
      final failure = Failure.fromObject(
        Exception('refresh token kedaluwarsa'),
      );

      expect(
        failure.message,
        'Sesi Anda telah berakhir. Silakan login kembali.',
      );
    });

    test('mengganti detail database menjadi pesan data lokal', () {
      final failure = Failure.fromObject(
        Exception(
          'DatabaseException(table notes has no column named foo) '
          'sql \'SELECT * FROM notes\' args [] during open, sqflite',
        ),
      );

      expect(
        failure.message,
        'Data lokal tidak bisa dibuka. Silakan coba lagi.',
      );
      expect(failure.message, isNot(contains('DatabaseException')));
    });

    test('mengenali timeout dan kegagalan jaringan', () {
      expect(
        Failure.fromObject(Exception('connection timeout')).message,
        'Koneksi waktu habis. Silakan coba lagi.',
      );
      expect(
        Failure.fromObject(Exception('dio connection error')).message,
        'Koneksi gagal. Periksa jaringan Anda dan coba lagi.',
      );
    });

    test(
      'string kosong atau hanya spasi memakai pesan cadangan (kasus tepi)',
      () {
        expect(
          Failure.fromObject(Exception('   ')).message,
          'Terjadi kesalahan. Silakan coba lagi.',
        );
      },
    );

    test('error tak dikenal memakai fallback yang bisa dikustomisasi', () {
      final failure = Failure.fromObject(
        StateError('sesuatu yang aneh'),
        fallback: 'Gagal memuat data.',
      );

      expect(failure.message, 'Gagal memuat data.');
      expect(failure, isA<LocalFailure>());
    });
  });
}
