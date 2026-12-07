/// Implementasi sampling untuk web (profile build di Chrome).
library;

import 'dart:js_interop';

import 'perf_report.dart';

export 'perf_persist_web.dart';

@JS('window')
external _Window get _window;

extension type _Window._(JSObject _) implements JSObject {
  external _Performance get performance;
  external int requestAnimationFrame(JSFunction callback);
}

extension type _Performance._(JSObject _) implements JSObject {
  external double now();
  external _MemoryInfo? get memory;
}

extension type _MemoryInfo._(JSObject _) implements JSObject {
  external int get usedJSHeapSize;
  external int get totalJSHeapSize;
}

/// Mengukur jarak antar frame memakai `requestAnimationFrame`.
class FrameSampler {
  FrameSampler._();

  final List<FrameSample> samples = <FrameSample>[];
  double? _last;
  bool _running = false;

  static FrameSampler start() {
    final sampler = FrameSampler._().._running = true;
    sampler._last = _window.performance.now();
    sampler._tick();
    return sampler;
  }

  void _tick() {
    if (!_running) return;
    _window.requestAnimationFrame(
      ((double _) {
        final now = _window.performance.now();
        final last = _last;
        if (last != null) {
          samples.add(
            FrameSample(
              index: samples.length,
              buildMs: 0,
              rasterMs: 0,
              totalMs: now - last,
            ),
          );
        }
        _last = now;
        _tick();
      }).toJS,
    );
  }

  List<FrameSample> stop() {
    _running = false;
    return samples;
  }
}

int currentMemoryBytes() => _window.performance.memory?.usedJSHeapSize ?? 0;

Future<void> exitApp() async {}
