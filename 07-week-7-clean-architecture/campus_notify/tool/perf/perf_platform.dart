/// Abstraksi platform untuk harness profiling.
///
/// - Desktop/IO memakai `FrameTiming` dari engine (build + raster).
/// - Web memakai `requestAnimationFrame` untuk mengukur jarak antar frame yang
///   benar-benar dikirim browser.
library;

export 'perf_platform_io.dart'
    if (dart.library.js_interop) 'perf_platform_web.dart';
