/// Data dan repository palsu untuk harness profiling.
///
/// Harness ini **tidak** dipakai aplikasi produksi. Tujuannya hanya memberi
/// layar daftar catatan isi yang cukup banyak (default 1.000 baris) tanpa
/// menyentuh SQLite, sehingga baseline dan hasil optimasi diukur pada beban
/// yang sama persis.
library;

import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/data/token_store.dart';
import 'package:campus_notify/features/notes/domain/entities/note.dart';
import 'package:campus_notify/features/notes/domain/repositories/note_repository.dart';

List<Note> buildPerfNotes(int count) {
  final base = DateTime(2026, 10, 31, 12);
  return List<Note>.generate(count, (index) {
    return Note(
      id: index + 1,
      title: 'Catatan kampus ${index + 1}',
      body: 'Isi catatan ${index + 1}: ringkasan materi, tugas, dan jadwal.',
      updatedAt: base.subtract(Duration(minutes: index)),
      dirty: index % 7 == 0,
    );
  }, growable: false);
}

/// Repository palsu yang mencatat berapa baris yang benar-benar dimaterialisasi.
class PerfNoteRepository implements NoteRepository {
  PerfNoteRepository({required this.notes});

  final List<Note> notes;

  int fetchCalls = 0;
  int rowsReturned = 0;

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes({
    int limit = 50,
    int offset = 0,
  }) async {
    fetchCalls += 1;
    // Meniru `LIMIT/OFFSET`: hanya baris yang diminta yang dimaterialisasi.
    final page = notes.skip(offset).take(limit).toList(growable: false);
    rowsReturned += page.length;
    return (notes: page, failure: null);
  }

  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async {
    throw UnimplementedError('Harness profiling tidak menulis catatan');
  }
}

/// Token store palsu supaya router langsung menganggap pengguna sudah login.
class PerfTokenStore extends TokenStore {
  PerfTokenStore({this.access = 'perf-access-token'});

  String? access;

  @override
  Future<String?> readAccess() async => access;

  @override
  Future<String?> readRefresh() async => 'perf-refresh-token';

  @override
  Future<void> save({required String access, required String refresh}) async {
    this.access = access;
  }

  @override
  Future<void> clear() async {
    access = null;
  }
}
