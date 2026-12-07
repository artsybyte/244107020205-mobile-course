import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/features/notes/domain/usecases/get_notes.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  group('GetNotes', () {
    test('meneruskan daftar catatan dari repository', () async {
      // Arrange
      final repository = FakeNoteRepository(
        items: buildNotes(3, prefix: 'Tugas'),
      );
      final useCase = GetNotes(repository);

      // Act
      final result = await useCase.call();

      // Assert
      expect(result.failure, isNull);
      expect(result.notes, hasLength(3));
      expect(result.notes.first.title, 'Tugas 1');
    });

    test('meneruskan limit dan offset ke repository', () async {
      final repository = FakeNoteRepository(items: buildNotes(120));
      final useCase = GetNotes(repository);

      final result = await useCase.call(limit: 50, offset: 100);

      expect(repository.lastCall, (limit: 50, offset: 100));
      expect(result.notes, hasLength(20));
      expect(result.notes.first.title, 'Catatan 101');
    });

    test(
      'offset melewati jumlah data menghasilkan daftar kosong (kasus tepi)',
      () async {
        final repository = FakeNoteRepository(items: buildNotes(5));
        final useCase = GetNotes(repository);

        final result = await useCase.call(limit: 50, offset: 5);

        expect(result.failure, isNull);
        expect(result.notes, isEmpty);
      },
    );

    test('meneruskan kegagalan tanpa melempar exception', () async {
      const failure = LocalFailure('Data lokal tidak bisa dibuka.');
      final useCase = GetNotes(FakeNoteRepository(failure: failure));

      final result = await useCase.call();

      expect(result.notes, isEmpty);
      expect(result.failure, same(failure));
    });
  });
}
