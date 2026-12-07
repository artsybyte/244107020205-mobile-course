import 'package:campus_notify/features/notes/data/models/note_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NoteModel', () {
    test('membaca baris SQLite apa adanya', () {
      // Arrange
      final map = <String, Object?>{
        'id': 7,
        'title': 'Laporan Minggu 12',
        'body': 'Tulis pengujian',
        'updatedAt': '2026-12-07T08:30:00.000',
        'dirty': 0,
      };

      // Act
      final model = NoteModel.fromMap(map);

      // Assert
      expect(model.id, 7);
      expect(model.title, 'Laporan Minggu 12');
      expect(model.body, 'Tulis pengujian');
      expect(model.updatedAt, DateTime(2026, 12, 7, 8, 30));
      expect(model.dirty, isFalse);
    });

    test('memakai nilai aman untuk kolom yang hilang (kasus tepi)', () {
      final model = NoteModel.fromMap(const <String, Object?>{});

      expect(model.id, isNull);
      expect(model.title, '');
      expect(model.body, '');
      expect(model.updatedAt, DateTime.fromMillisecondsSinceEpoch(0));
      expect(model.dirty, isFalse);
    });

    test('membaca kolom updatedAt, bukan updated_at (regresi Minggu 11)', () {
      final model = NoteModel.fromMap(const <String, Object?>{
        'id': 1,
        'title': 'Cek tanggal',
        'body': '',
        'updatedAt': '2026-10-10T00:00:00.000',
      });

      expect(model.updatedAt.year, 2026);
      expect(model.updatedAt.month, 10);
    });

    test('menandai dirty ketika kolom bernilai 1', () {
      final model = NoteModel.fromMap(const <String, Object?>{
        'title': 'Belum sinkron',
        'dirty': 1,
      });

      expect(model.dirty, isTrue);
    });

    test('toMap menulis ulang nilai yang dibaca fromMap', () {
      final model = NoteModel(
        id: 3,
        title: 'Bulat',
        body: 'Isi',
        updatedAt: DateTime(2026, 12, 7),
        dirty: true,
      );

      final map = model.toMap();

      expect(map['id'], 3);
      expect(map['title'], 'Bulat');
      expect(map['body'], 'Isi');
      expect(map['updatedAt'], DateTime(2026, 12, 7).toIso8601String());
      expect(map['dirty'], 1);
    });
  });
}
