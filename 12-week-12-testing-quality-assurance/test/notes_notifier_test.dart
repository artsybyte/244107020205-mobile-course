import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/features/notes/domain/entities/note.dart';
import 'package:campus_notify/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  group('NotesNotifier', () {
    ProviderContainer buildContainer(FakeNoteRepository repository) {
      final container = ProviderContainer(
        overrides: [noteRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('halaman pertama penuh menandai hasMore = true', () async {
      // Arrange
      final repository = FakeNoteRepository(items: buildNotes(50));
      final container = buildContainer(repository);

      // Act
      final state = await container.read(notesProvider.future);

      // Assert
      expect(state.items, hasLength(50));
      expect(state.hasMore, isTrue);
      expect(repository.lastCall, (limit: NotesNotifier.pageSize, offset: 0));
    });

    test(
      'halaman terakhir tidak penuh menandai hasMore = false (kasus tepi)',
      () async {
        final repository = FakeNoteRepository(items: buildNotes(7));
        final container = buildContainer(repository);

        final state = await container.read(notesProvider.future);

        expect(state.items, hasLength(7));
        expect(state.hasMore, isFalse);
      },
    );

    test('loadMore menambah item dan meminta offset berikutnya', () async {
      final repository = FakeNoteRepository(items: buildNotes(120));
      final container = buildContainer(repository);

      await container.read(notesProvider.future);
      await container.read(notesProvider.notifier).loadMore();

      final state = container.read(notesProvider).value!;
      expect(state.items, hasLength(100));
      expect(state.items.last.title, 'Catatan 100');
      expect(state.hasMore, isTrue);
      expect(repository.lastCall, (limit: NotesNotifier.pageSize, offset: 50));
    });

    test(
      'loadMore diabaikan saat sudah tidak ada halaman berikutnya',
      () async {
        final repository = FakeNoteRepository(items: buildNotes(10));
        final container = buildContainer(repository);

        await container.read(notesProvider.future);
        await container.read(notesProvider.notifier).loadMore();

        expect(repository.fetchCount, 1);
        expect(container.read(notesProvider).value!.items, hasLength(10));
      },
    );

    test(
      'loadMore yang gagal mempertahankan data dan menghentikan spinner',
      () async {
        final repository = FakeNoteRepository(
          items: buildNotes(80),
          handler: (limit, offset) async {
            if (offset == 0) {
              return (
                notes: buildNotes(80).take(limit).toList(),
                failure: null,
              );
            }
            return (
              notes: const <Note>[],
              failure: const LocalFailure('db locked (simulasi)'),
            );
          },
        );
        final container = buildContainer(repository);

        await container.read(notesProvider.future);
        await container.read(notesProvider.notifier).loadMore();

        final state = container.read(notesProvider).value!;
        expect(state.items, hasLength(50));
        expect(state.isLoadingMore, isFalse);
        expect(state.hasMore, isTrue);
      },
    );

    test(
      'kegagalan halaman pertama menjadi AsyncError, bukan daftar kosong',
      () async {
        final repository = FakeNoteRepository(
          failure: const LocalFailure('Data lokal tidak bisa dibuka.'),
        );
        final container = buildContainer(repository);

        await expectLater(
          container.read(notesProvider.future),
          throwsA(isA<LocalFailure>()),
        );

        final asyncState = container.read(notesProvider);
        expect(asyncState.hasError, isTrue);
        expect(asyncState.value, isNull);
      },
    );

    test('refresh memuat ulang mulai dari offset 0', () async {
      final repository = FakeNoteRepository(items: buildNotes(120));
      final container = buildContainer(repository);

      await container.read(notesProvider.future);
      await container.read(notesProvider.notifier).loadMore();
      await container.read(notesProvider.notifier).refresh();

      final state = container.read(notesProvider).value!;
      expect(state.items, hasLength(50));
      expect(repository.lastCall, (limit: NotesNotifier.pageSize, offset: 0));
    });
  });
}
