import 'package:campus_notify/core/failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/note_repository_impl.dart';
import '../../domain/entities/note.dart';
import '../../domain/repositories/note_repository.dart';
import '../../domain/usecases/get_notes.dart';

// Data layer: database opener disuntikkan (mudah diganti fake saat test)
final noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return NoteRepositoryImpl(openDb: openNotesDb);
});

// Domain layer: use case menerima abstraksi, bukan implementasi
final getNotesProvider = Provider<GetNotes>((ref) {
  return GetNotes(ref.watch(noteRepositoryProvider));
});

/// Satu halaman daftar catatan beserta status pemuatan berikutnya.
class NotesPageState {
  const NotesPageState({
    required this.items,
    required this.hasMore,
    this.isLoadingMore = false,
  });

  final List<Note> items;
  final bool hasMore;
  final bool isLoadingMore;

  NotesPageState copyWith({
    List<Note>? items,
    bool? hasMore,
    bool? isLoadingMore,
  }) {
    return NotesPageState(
      items: items ?? this.items,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

/// Memuat catatan per halaman (infinite scroll).
///
/// `retry: null` penting: error database lokal tidak akan pulih sendiri, jadi
/// Riverpod tidak boleh mengulang dengan backoff eksponensial.
final notesProvider = AsyncNotifierProvider<NotesNotifier, NotesPageState>(
  NotesNotifier.new,
  retry: (_, _) => null,
);

class NotesNotifier extends AsyncNotifier<NotesPageState> {
  static const pageSize = 50;

  @override
  Future<NotesPageState> build() => _loadFirstPage();

  Future<NotesPageState> _loadFirstPage() async {
    final result = await ref.watch(getNotesProvider).call(limit: pageSize);
    if (result.failure != null) {
      throw Failure.fromObject(result.failure!);
    }
    return NotesPageState(
      items: result.notes,
      hasMore: result.notes.length == pageSize,
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.isLoadingMore) return;

    state = AsyncData(current.copyWith(isLoadingMore: true));
    final result = await ref
        .read(getNotesProvider)
        .call(limit: pageSize, offset: current.items.length);

    if (result.failure != null) {
      state = AsyncData(current.copyWith(isLoadingMore: false));
      return;
    }

    state = AsyncData(
      NotesPageState(
        items: [...current.items, ...result.notes],
        hasMore: result.notes.length == pageSize,
      ),
    );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_loadFirstPage);
  }
}
