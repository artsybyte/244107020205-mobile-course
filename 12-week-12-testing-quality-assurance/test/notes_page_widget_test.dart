import 'dart:async';

import 'package:campus_notify/core/failure.dart';
import 'package:campus_notify/features/notes/domain/entities/note.dart';
import 'package:campus_notify/features/notes/presentation/pages/notes_page.dart';
import 'package:campus_notify/features/notes/presentation/providers/notes_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  group('NotesPage', () {
    Widget buildApp(FakeNoteRepository repository) {
      return ProviderScope(
        overrides: [noteRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: NotesPage()),
      );
    }

    testWidgets('menampilkan indikator loading saat data belum siap', (
      tester,
    ) async {
      final pending = Completer<({List<Note> notes, Failure? failure})>();
      final repository = FakeNoteRepository(handler: (_, _) => pending.future);

      await tester.pumpWidget(buildApp(repository));
      await tester.pump();

      expect(find.byKey(const Key('notes-loading')), findsOneWidget);
      expect(find.byKey(const Key('notes-list')), findsNothing);
    });

    testWidgets('menampilkan pesan error dan tombol Coba Lagi', (tester) async {
      final repository = FakeNoteRepository(
        failure: const LocalFailure('Data lokal tidak bisa dibuka.'),
      );

      await tester.pumpWidget(buildApp(repository));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('notes-error')), findsOneWidget);
      expect(find.text('Data lokal tidak bisa dibuka.'), findsOneWidget);
      expect(find.byKey(const Key('notes-retry')), findsOneWidget);
    });

    testWidgets('menampilkan keadaan kosong saat belum ada catatan', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp(FakeNoteRepository()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('notes-empty')), findsOneWidget);
      expect(find.text('Belum ada catatan.'), findsOneWidget);
    });

    testWidgets('menampilkan judul setiap catatan pada daftar', (tester) async {
      await tester.pumpWidget(
        buildApp(FakeNoteRepository(items: buildNotes(3))),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('notes-list')), findsOneWidget);
      expect(find.text('Catatan 1'), findsOneWidget);
      expect(find.text('Catatan 2'), findsOneWidget);
      expect(find.text('Catatan 3'), findsOneWidget);
    });

    testWidgets('Coba Lagi memuat ulang dan menampilkan data setelah gagal', (
      tester,
    ) async {
      final repository = FakeNoteRepository(
        items: buildNotes(2),
        failFirstFetch: true,
      );

      await tester.pumpWidget(buildApp(repository));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notes-error')), findsOneWidget);

      await tester.tap(find.byKey(const Key('notes-retry')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('notes-error')), findsNothing);
      expect(find.byKey(const Key('notes-list')), findsOneWidget);
      expect(find.text('Catatan 1'), findsOneWidget);
      expect(repository.fetchCount, 2);
    });
  });

  group('NotesList', () {
    testWidgets('menampilkan indikator footer hanya saat memuat halaman lagi', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotesList(
              controller: ScrollController(),
              items: buildNotes(3),
              isLoadingMore: true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('notes-more-indicator')), findsOneWidget);
      expect(find.byType(NoteTile), findsNWidgets(3));
    });
  });
}
