import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/features/notes/domain/entities/note.dart';

abstract class NoteRepository {
  /// Mengambil satu halaman catatan, terbaru lebih dulu.
  ///
  /// [limit] dan [offset] membatasi jumlah baris yang dibaca dari SQLite.
  Future<({List<Note> notes, Failure? failure})> fetchNotes({
    int limit = 50,
    int offset = 0,
  });

  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  });
}
