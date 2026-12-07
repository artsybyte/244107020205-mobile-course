/// Model laporan profiling: angka mentah + ringkasan yang dipakai chart.
library;

import 'dart:convert';
import 'dart:io';

class FrameSample {
  const FrameSample({
    required this.index,
    required this.buildMs,
    required this.rasterMs,
    required this.totalMs,
  });

  final int index;
  final double buildMs;
  final double rasterMs;
  final double totalMs;

  Map<String, Object?> toJson() => {
    'index': index,
    'buildMs': _round(buildMs),
    'rasterMs': _round(rasterMs),
    'totalMs': _round(totalMs),
  };
}

class FrameStats {
  const FrameStats({
    required this.frames,
    required this.avgTotalMs,
    required this.p90TotalMs,
    required this.maxTotalMs,
    required this.avgBuildMs,
    required this.avgRasterMs,
    required this.yellowFrames,
    required this.redFrames,
  });

  final int frames;
  final double avgTotalMs;
  final double p90TotalMs;
  final double maxTotalMs;
  final double avgBuildMs;
  final double avgRasterMs;
  final int yellowFrames;
  final int redFrames;

  Map<String, Object?> toJson() => {
    'frames': frames,
    'avgTotalMs': _round(avgTotalMs),
    'p90TotalMs': _round(p90TotalMs),
    'maxTotalMs': _round(maxTotalMs),
    'avgBuildMs': _round(avgBuildMs),
    'avgRasterMs': _round(avgRasterMs),
    'yellowFrames': yellowFrames,
    'redFrames': redFrames,
  };

  static FrameStats from(List<FrameSample> samples) {
    if (samples.isEmpty) {
      return const FrameStats(
        frames: 0,
        avgTotalMs: 0,
        p90TotalMs: 0,
        maxTotalMs: 0,
        avgBuildMs: 0,
        avgRasterMs: 0,
        yellowFrames: 0,
        redFrames: 0,
      );
    }
    final totals = samples.map((s) => s.totalMs).toList()..sort();
    final avg = totals.reduce((a, b) => a + b) / totals.length;
    final p90Index = ((totals.length - 1) * 0.9).round();
    return FrameStats(
      frames: samples.length,
      avgTotalMs: avg,
      p90TotalMs: totals[p90Index],
      maxTotalMs: totals.last,
      avgBuildMs:
          samples.map((s) => s.buildMs).reduce((a, b) => a + b) /
          samples.length,
      avgRasterMs:
          samples.map((s) => s.rasterMs).reduce((a, b) => a + b) /
          samples.length,
      yellowFrames: samples
          .where((s) => s.totalMs > 16.67 && s.totalMs <= 32)
          .length,
      redFrames: samples.where((s) => s.totalMs > 32).length,
    );
  }
}

class MemorySample {
  const MemorySample({
    required this.rssBeforeBytes,
    required this.rssAfterNavigationBytes,
    required this.navigationCycles,
  });

  final int rssBeforeBytes;
  final int rssAfterNavigationBytes;
  final int navigationCycles;

  int get deltaBytes => rssAfterNavigationBytes - rssBeforeBytes;

  Map<String, Object?> toJson() => {
    'rssBeforeBytes': rssBeforeBytes,
    'rssAfterNavigationBytes': rssAfterNavigationBytes,
    'deltaBytes': deltaBytes,
    'navigationCycles': navigationCycles,
  };
}

class PerfReport {
  PerfReport({
    required this.label,
    required this.timestamp,
    required this.platform,
    required this.notesInRepository,
    required this.startupMs,
    required this.notesLoadMs,
    required this.rowsFetched,
    required this.fetchCalls,
    required this.scroll,
    required this.memory,
    required this.routerRecreatedOnAuthChange,
    required this.frames,
    required this.durationMs,
  });

  final String label;
  final DateTime timestamp;
  final String platform;
  final int notesInRepository;
  final double startupMs;
  final double notesLoadMs;
  final int rowsFetched;
  final int fetchCalls;
  final FrameStats scroll;
  final MemorySample memory;
  final bool routerRecreatedOnAuthChange;
  final List<FrameSample> frames;
  final double durationMs;

  Map<String, Object?> toJson() => {
    'label': label,
    'timestamp': timestamp.toIso8601String(),
    'platform': platform,
    'notesInRepository': notesInRepository,
    'startupMs': _round(startupMs),
    'notesLoadMs': _round(notesLoadMs),
    'rowsFetched': rowsFetched,
    'fetchCalls': fetchCalls,
    'scroll': scroll.toJson(),
    'memory': memory.toJson(),
    'routerRecreatedOnAuthChange': routerRecreatedOnAuthChange,
    'durationMs': _round(durationMs),
    'frames': frames.map((frame) => frame.toJson()).toList(),
  };

  Future<File> writeJson(String path) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(toJson()),
    );
    return file;
  }
}

double _round(double value) => (value * 1000).round() / 1000;
