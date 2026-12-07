import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/data/token_store.dart';
import 'package:campus_notify/features/auth/domain/entities/auth_session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';
import 'package:campus_notify/features/notes/domain/entities/note.dart';
import 'package:campus_notify/features/notes/domain/repositories/note_repository.dart';

/// Satu panggilan `fetchNotes` yang tercatat, supaya test bisa memeriksa
/// `limit`/`offset` yang benar-benar diminta, bukan hanya hasil akhirnya.
typedef FetchCall = ({int limit, int offset});

/// Fake repository catatan.
///
/// Perilaku dikendalikan dari test:
/// - [items] dipotong mengikuti `limit`/`offset` seperti query SQLite;
/// - [failure] membuat setiap panggilan mengembalikan kegagalan;
/// - [failFirstFetch] membuat panggilan pertama gagal lalu berikutnya sukses
///   (dipakai untuk skenario "Coba Lagi");
/// - [handler] menimpa keduanya bila test butuh urutan yang lebih rumit.
class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository({
    List<Note> items = const <Note>[],
    this.failure,
    this.failFirstFetch = false,
    this.handler,
  }) : items = List<Note>.unmodifiable(items);

  final List<Note> items;
  Failure? failure;
  bool failFirstFetch;
  final Future<({List<Note> notes, Failure? failure})> Function(
    int limit,
    int offset,
  )?
  handler;

  final List<FetchCall> calls = <FetchCall>[];

  int get fetchCount => calls.length;

  FetchCall get lastCall => calls.last;

  @override
  Future<({List<Note> notes, Failure? failure})> fetchNotes({
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add((limit: limit, offset: offset));

    final custom = handler;
    if (custom != null) return custom(limit, offset);

    final currentFailure = failure;
    if (currentFailure != null) {
      return (notes: const <Note>[], failure: currentFailure);
    }

    if (failFirstFetch) {
      failFirstFetch = false;
      return (
        notes: const <Note>[],
        failure: const LocalFailure('db locked (simulasi)'),
      );
    }

    final page = items.skip(offset).take(limit).toList(growable: false);
    return (notes: page, failure: null);
  }

  @override
  Future<({Note? note, Failure? failure})> addNote({
    required String title,
    String body = '',
  }) async {
    return (
      note: Note(title: title, body: body, updatedAt: DateTime(2026, 12, 7)),
      failure: null,
    );
  }
}

/// Fake repository autentikasi: sukses atau gagal, tanpa jeda jaringan.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.session, this.failure, this.throwOnLogin = false});

  final AuthSession? session;
  final Failure? failure;
  final bool throwOnLogin;

  final List<({String email, String password})> loginCalls =
      <({String email, String password})>[];

  @override
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    loginCalls.add((email: email, password: password));
    if (throwOnLogin) {
      throw StateError('repository meledak (simulasi)');
    }
    if (failure != null) return (session: null, failure: failure);
    return (
      session:
          session ??
          AuthSession(
            access: 'access-for-$email',
            refresh: 'refresh-for-$email',
          ),
      failure: null,
    );
  }

  @override
  Future<({String? token, Failure? failure})> refresh(
    String refreshToken,
  ) async {
    if (failure != null) return (token: null, failure: failure);
    return (token: 'renewed-token', failure: null);
  }
}

/// Penyimpanan token in-memory, menggantikan `flutter_secure_storage` yang
/// butuh platform channel dan tidak tersedia di unit/widget test.
class FakeTokenStore extends TokenStore {
  String? access;
  String? refresh;

  int saveCount = 0;
  int clearCount = 0;

  @override
  Future<void> save({required String access, required String refresh}) async {
    this.access = access;
    this.refresh = refresh;
    saveCount++;
  }

  @override
  Future<String?> readAccess() async => access;

  @override
  Future<String?> readRefresh() async => refresh;

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
    clearCount++;
  }
}

/// Membuat [count] catatan dengan judul berurutan, dipakai untuk menguji
/// aturan pagination (`hasMore`).
List<Note> buildNotes(int count, {String prefix = 'Catatan'}) {
  return List<Note>.generate(
    count,
    (index) => Note(
      id: index + 1,
      title: '$prefix ${index + 1}',
      body: 'Isi $prefix ${index + 1}',
      updatedAt: DateTime(2026, 12, 7).subtract(Duration(minutes: index)),
    ),
  );
}
