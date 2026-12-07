import 'package:campus_notify/core/failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/note.dart';
import '../providers/notes_providers.dart';

class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    // Muat halaman berikutnya sebelum pengguna mencapai dasar.
    if (position.pixels >= position.maxScrollExtent - 600) {
      ref.read(notesProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Catatan Kampus'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
            onPressed: ref.read(notesProvider.notifier).refresh,
          ),
        ],
      ),
      body: state.when(
        loading: () => const Center(
          key: Key('notes-loading'),
          child: CircularProgressIndicator(),
        ),
        error: (error, _) => ListView(
          key: const Key('notes-error'),
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.6,
              child: ErrorView(
                // `Failure` tidak punya `toString()` yang ramah, jadi tampilkan
                // `message`-nya langsung. Sebelumnya layar menampilkan
                // "Instance of 'LocalFailure'".
                message: error is Failure
                    ? error.message
                    : Failure.fromObject(error).message,
                onRetry: ref.read(notesProvider.notifier).refresh,
              ),
            ),
          ],
        ),
        data: (page) => page.items.isEmpty
            ? const Center(
                key: Key('notes-empty'),
                child: Text('Belum ada catatan.'),
              )
            : NotesList(
                key: const Key('notes-list'),
                controller: _scroll,
                items: page.items,
                isLoadingMore: page.isLoadingMore,
              ),
      ),
    );
  }
}

/// Daftar catatan yang hanya membangun baris terlihat.
class NotesList extends StatelessWidget {
  const NotesList({
    super.key,
    required this.controller,
    required this.items,
    required this.isLoadingMore,
  });

  final ScrollController controller;
  final List<Note> items;
  final bool isLoadingMore;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: controller,
      // Tinggi baris seragam, jadi `itemExtent` memberi tahu viewport tinggi
      // setiap item tanpa perlu mengukur satu per satu (`prototypeItem`).
      itemExtent: 72,
      addAutomaticKeepAlives: false,
      scrollCacheExtent: const ScrollCacheExtent.pixels(250),
      // Footer hanya ada saat benar-benar memuat. Spinner yang selalu tampil
      // membuat animasi berjalan terus dan menambah biaya tiap frame.
      itemCount: items.length + (isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= items.length) {
          return const Padding(
            key: Key('notes-more-indicator'),
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final note = items[index];
        return NoteTile(key: ValueKey(note.id), note: note);
      },
    );
  }
}

/// Satu baris catatan.
class NoteTile extends StatelessWidget {
  const NoteTile({super.key, required this.note});

  final Note note;

  @override
  Widget build(BuildContext context) {
    return ListTile(title: Text(note.title), subtitle: Text(note.body));
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(
            key: const Key('notes-retry'),
            onPressed: onRetry,
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}
