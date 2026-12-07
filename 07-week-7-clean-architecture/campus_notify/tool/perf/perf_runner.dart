/// Menjalankan skenario profiling yang sama untuk baseline dan sesudah
/// optimasi, lalu mengirim laporan JSON (dan menulis chart di desktop).
library;

import 'dart:convert';

import 'package:campus_notify/providers/auth_provider.dart';
import 'package:campus_notify/router.dart';
import 'package:campus_notify/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'perf_data.dart';
import 'perf_platform.dart';
import 'perf_report.dart';

class PerfRunner {
  PerfRunner({
    required this.container,
    required this.boundaryKey,
    required this.repository,
    required this.label,
    required this.startedAt,
  });

  final ProviderContainer container;
  final GlobalKey boundaryKey;
  final PerfNoteRepository repository;
  final String label;
  final DateTime startedAt;

  Future<void> run() async {
    final runWatch = Stopwatch()..start();
    await _settle(const Duration(milliseconds: 1500));
    final startupMs =
        DateTime.now().difference(startedAt).inMicroseconds / 1000;

    final router = container.read(routerProvider);
    final loadWatch = Stopwatch()..start();
    router.go(AppRoutes.notes);
    final loaded = await _waitUntil(
      () => repository.fetchCalls > 0,
      timeout: const Duration(seconds: 10),
    );
    await _waitForScrollable();
    await _settle(const Duration(milliseconds: 500));
    loadWatch.stop();

    final notesLoadMs = loadWatch.elapsedMicroseconds / 1000;
    await captureBoundary(boundaryKey, 'build/perf/$label-notes.png');
    debugPrint('PERF_LIST_READY');

    final sampler = FrameSampler.start();
    debugPrint('PERF_SCROLL_START');
    await _scrollScenario();
    await _settle(const Duration(milliseconds: 300));
    final samples = sampler.stop();

    final memoryBefore = currentMemoryBytes();
    const navigationCycles = 5;
    for (var i = 0; i < navigationCycles; i++) {
      router.push(AppRoutes.announcementDetail('${i + 1}'));
      await _settle(const Duration(milliseconds: 300));
      router.pop();
      await _settle(const Duration(milliseconds: 300));
    }
    final memoryAfter = currentMemoryBytes();

    // Router yang stabil tidak boleh dibuat ulang ketika status auth berubah.
    final routerBeforeAuthChange = container.read(routerProvider);
    await container.read(authStateProvider.notifier).logout();
    await _settle(const Duration(milliseconds: 600));
    final routerAfterAuthChange = container.read(routerProvider);
    final recreated = !identical(routerBeforeAuthChange, routerAfterAuthChange);

    runWatch.stop();
    final report = PerfReport(
      label: label,
      timestamp: DateTime.now(),
      platform: platformName,
      notesInRepository: repository.notes.length,
      startupMs: startupMs,
      notesLoadMs: notesLoadMs,
      rowsFetched: repository.rowsReturned,
      fetchCalls: repository.fetchCalls,
      scroll: FrameStats.from(samples),
      memory: MemorySample(
        rssBeforeBytes: memoryBefore,
        rssAfterNavigationBytes: memoryAfter,
        navigationCycles: navigationCycles,
      ),
      routerRecreatedOnAuthChange: recreated,
      frames: samples,
      durationMs: runWatch.elapsedMicroseconds / 1000,
    );

    await persistReport(report, label);
    // Baris berawalan PERF_JSON dibaca skrip Playwright pada build web.
    debugPrint('PERF_JSON:${jsonEncode(report.toJson())}');
    _printSummary(report, loaded);
    await _settle(const Duration(milliseconds: 500));
    await exitApp();
  }

  Future<void> _scrollScenario() async {
    final scrollable = _findScrollable();
    if (scrollable == null) return;
    final position = scrollable.position;

    for (var pass = 0; pass < 5; pass++) {
      position.jumpTo(0);
      await _settle(const Duration(milliseconds: 150));

      final max = position.maxScrollExtent;
      if (max <= 0) return;
      const steps = 40;
      for (var step = 0; step < steps; step++) {
        position.jumpTo(
          (position.pixels + max / steps).clamp(0.0, position.maxScrollExtent),
        );
        await _settle(const Duration(milliseconds: 16));
      }
      await _settle(const Duration(milliseconds: 200));
    }
  }

  Future<bool> _waitForScrollable() {
    return _waitUntil(
      () => _findScrollable() != null,
      timeout: const Duration(seconds: 10),
    );
  }

  ScrollableState? _findScrollable() {
    ScrollableState? result;
    void visit(Element element) {
      if (result != null) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        final state = element.state as ScrollableState;
        try {
          if (state.position.hasContentDimensions &&
              state.position.maxScrollExtent > 0) {
            result = state;
            return;
          }
        } catch (_) {
          // Posisi belum terpasang; lanjut menelusuri elemen lain.
        }
      }
      element.visitChildren(visit);
    }

    final root = WidgetsBinding.instance.rootElement;
    if (root != null) visit(root);
    return result;
  }

  Future<bool> _waitUntil(
    bool Function() condition, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final watch = Stopwatch()..start();
    while (!condition()) {
      if (watch.elapsed > timeout) return false;
      await _settle(const Duration(milliseconds: 16));
    }
    return true;
  }

  Future<void> _settle(Duration duration) => Future<void>.delayed(duration);

  void _printSummary(PerfReport report, bool listLoaded) {
    final stats = report.scroll;
    debugPrint('=== PERF $label ===');
    debugPrint('list loaded        : $listLoaded');
    debugPrint(
      'startup            : ${report.startupMs.toStringAsFixed(1)} ms',
    );
    debugPrint(
      'notes load         : ${report.notesLoadMs.toStringAsFixed(1)} ms '
      '(${report.rowsFetched} baris, ${report.fetchCalls} query)',
    );
    debugPrint(
      'frames             : ${stats.frames} '
      '(kuning ${stats.yellowFrames}, merah ${stats.redFrames})',
    );
    debugPrint(
      'frame avg/p90/max  : ${stats.avgTotalMs.toStringAsFixed(2)} / '
      '${stats.p90TotalMs.toStringAsFixed(2)} / '
      '${stats.maxTotalMs.toStringAsFixed(2)} ms',
    );
    debugPrint(
      'build/raster avg   : ${stats.avgBuildMs.toStringAsFixed(2)} / '
      '${stats.avgRasterMs.toStringAsFixed(2)} ms',
    );
    debugPrint(
      'memory before/after: ${_mb(report.memory.rssBeforeBytes)} -> '
      '${_mb(report.memory.rssAfterNavigationBytes)} MB '
      '(delta ${_mb(report.memory.deltaBytes)} MB)',
    );
    debugPrint('router recreated   : ${report.routerRecreatedOnAuthChange}');
  }

  String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);
}
