import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../core/failure.dart';
import '../../domain/entities/note.dart';
import '../../domain/repositories/note_repository.dart';
import '../models/note_model.dart';

const _databaseName = 'notes.db';
const _databaseVersion = 2;

Future<Database> openNotesDb() async {
  final dbPath = await getDatabasesPath();
  final path = join(dbPath, _databaseName);

  return openDatabase(
    path,
    version: _databaseVersion,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE notes (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          body TEXT NOT NULL,
          updatedAt TEXT NOT NULL,
          dirty INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await _createIndexes(db);
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await _createIndexes(db);
      }
    },
  );
}

/// Index untuk urutan daftar. Tanpa index, `ORDER BY updatedAt DESC` membaca
/// dan mengurutkan seluruh tabel setiap halaman dimuat.
Future<void> _createIndexes(Database db) async {
  await db.execute(
    'CREATE INDEX IF NOT EXISTS notes_updated_at_idx '
    'ON notes(updatedAt DESC)',
  );
}

class NoteRepositoryImpl implements NoteRepository {
  NoteRepositoryImpl({required this.openDb});

  final Future<Database> Function() openDb;

  // Koneksi dibuka sekali lalu dipakai ulang. Sebelumnya setiap operasi
  // memanggil `openDb()` dan membuka koneksi baru.
  Future<Database>? _database;
  Future<Database> get _db => _database ??= openDb();

  @override
  Future<({Failure? failure, List<Note> notes})> fetchNotes({
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final db = await _db;
      final maps = await db.query(
        'notes',
        orderBy: 'updatedAt DESC',
        limit: limit,
        offset: offset,
      );
      final notes = maps.map((map) => NoteModel.fromMap(map)).toList();
      return (failure: null, notes: notes);
    } catch (error) {
      return (failure: Failure.fromObject(error), notes: <Note>[]);
    }
  }

  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async {
    try {
      final db = await _db;
      final now = DateTime.now();
      final id = await db.insert('notes', {
        'title': title,
        'body': body,
        'updatedAt': now.toIso8601String(),
        'dirty': 0,
      });

      final newNote = Note(id: id, title: title, body: body, updatedAt: now);

      return (note: newNote, failure: null);
    } catch (error) {
      return (note: null, failure: Failure.fromObject(error));
    }
  }
}
