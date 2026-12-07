/// Entrypoint harness profiling (bukan aplikasi produksi).
///
/// Jalankan dengan:
///   flutter run -d windows --profile -t tool/perf/perf_main.dart \
///     --dart-define=PERF_LABEL=baseline --dart-define=PERF_NOTES=1000
///
/// Harness memakai widget, router, provider, dan halaman yang sama dengan
/// aplikasi. Yang diganti hanya sumber data: 1.000 catatan palsu dan token
/// login palsu, supaya pengukuran tidak bergantung pada Firebase/SQLite.
library;

import 'package:campus_notify/features/notes/presentation/providers/notes_providers.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:campus_notify/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'perf_data.dart';
import 'perf_runner.dart';

Future<void> main() async {
  final startedAt = DateTime.now();
  WidgetsFlutterBinding.ensureInitialized();

  final label = const String.fromEnvironment('PERF_LABEL', defaultValue: 'run');
  final notesCount = const int.fromEnvironment(
    'PERF_NOTES',
    defaultValue: 1000,
  );

  final repository = PerfNoteRepository(notes: buildPerfNotes(notesCount));
  final container = ProviderContainer(
    overrides: [
      noteRepositoryProvider.overrideWithValue(repository),
      tokenStoreProvider.overrideWithValue(PerfTokenStore()),
    ],
  );

  final boundaryKey = GlobalKey();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: _PerfRoot(boundaryKey: boundaryKey),
    ),
  );

  final runner = PerfRunner(
    container: container,
    boundaryKey: boundaryKey,
    repository: repository,
    label: label,
    startedAt: startedAt,
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => runner.run());
}

class _PerfRoot extends StatelessWidget {
  const _PerfRoot({required this.boundaryKey});

  final GlobalKey boundaryKey;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: boundaryKey,
      child: Consumer(
        builder: (context, ref, _) {
          final router = ref.watch(routerProvider);
          return MaterialApp.router(
            title: 'Campus Notify (perf)',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
              useMaterial3: true,
            ),
            routerConfig: router,
          );
        },
      ),
    );
  }
}
