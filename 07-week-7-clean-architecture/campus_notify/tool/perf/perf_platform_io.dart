/// Implementasi sampling untuk desktop (Windows/macOS/Linux).
library;

import 'dart:io';

import 'package:flutter/scheduler.dart';

import 'perf_report.dart';

export 'perf_persist_io.dart';

/// Menyimpan sampel frame dari `SchedulerBinding.addTimingsCallback`.
class FrameSampler {
  FrameSampler._();

  final List<FrameSample> samples = <FrameSample>[];

  void _onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      samples.add(
        FrameSample(
          index: samples.length,
          buildMs: timing.buildDuration.inMicroseconds / 1000,
          rasterMs: timing.rasterDuration.inMicroseconds / 1000,
          totalMs: timing.totalSpan.inMicroseconds / 1000,
        ),
      );
    }
  }

  static FrameSampler start() {
    final sampler = FrameSampler._();
    SchedulerBinding.instance.addTimingsCallback(sampler._onTimings);
    return sampler;
  }

  List<FrameSample> stop() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    return samples;
  }
}

int currentMemoryBytes() => ProcessInfo.currentRss;

Future<void> exitApp() async => exit(0);
