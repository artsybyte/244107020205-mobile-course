/// Menggambar frame chart dari data `FrameTiming` yang direkam harness.
///
/// Ini bukan tangkapan layar DevTools. Chart dibuat dari angka yang sama yang
/// dipakai DevTools (build + raster per frame), sehingga bisa dilampirkan
/// sebagai bukti tanpa bergantung pada otomasi UI DevTools.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'perf_report.dart';

Future<void> writeFrameChartPng(
  PerfReport report, {
  required String path,
  double width = 1280,
  double height = 720,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));

  canvas.drawRect(
    Rect.fromLTWH(0, 0, width, height),
    Paint()..color = const Color(0xFF101418),
  );

  const padding = 48.0;
  const headerHeight = 120.0;
  final chart = Rect.fromLTRB(
    padding,
    headerHeight,
    width - padding,
    height - 64,
  );

  final frames = report.frames;
  final maxMs = frames.isEmpty
      ? 16.67
      : frames
            .map((frame) => frame.totalMs)
            .reduce((a, b) => a > b ? a : b)
            .clamp(16.67, 200.0)
            .toDouble();
  final scale = chart.height / (maxMs * 1.08);

  double yFor(double ms) => chart.bottom - ms * scale;

  // Grid horizontal tiap 16,67 ms.
  final gridPaint = Paint()
    ..color = const Color(0xFF263038)
    ..strokeWidth = 1;
  for (var ms = 16.67; ms <= maxMs; ms += 16.67) {
    final y = yFor(ms);
    canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
  }

  // Bar per frame.
  final barPaint = Paint();
  final slot = frames.isEmpty ? chart.width : chart.width / frames.length;
  final barWidth = slot > 3 ? slot - 1 : 1.0;
  for (var i = 0; i < frames.length; i++) {
    final frame = frames[i];
    barPaint.color = frame.totalMs > 32
        ? const Color(0xFFE5484D)
        : frame.totalMs > 16.67
        ? const Color(0xFFF5A623)
        : const Color(0xFF46A758);
    final left = chart.left + i * slot;
    final top = yFor(frame.totalMs);
    canvas.drawRect(
      Rect.fromLTRB(left, top, left + barWidth, chart.bottom),
      barPaint,
    );
  }

  // Garis ambang 60 FPS dan 30 FPS.
  void threshold(double ms, Color color, String label) {
    final y = yFor(ms);
    canvas.drawLine(
      Offset(chart.left, y),
      Offset(chart.right, y),
      Paint()
        ..color = color
        ..strokeWidth = 2,
    );
    _drawText(
      canvas,
      label,
      Offset(chart.left + 6, y - 22),
      color: color,
      fontSize: 16,
    );
  }

  threshold(16.67, const Color(0xFF46A758), '16,67 ms (60 FPS)');
  if (maxMs > 33.3) {
    threshold(33.3, const Color(0xFFE5484D), '33,3 ms (30 FPS)');
  }

  // Judul dan ringkasan.
  final stats = report.scroll;
  _drawText(
    canvas,
    'Frame chart — ${report.label}',
    const Offset(padding, 32),
    color: Colors.white,
    fontSize: 28,
    bold: true,
  );
  _drawText(
    canvas,
    '${frames.length} frame • rata-rata ${stats.avgTotalMs.toStringAsFixed(2)} ms '
    '• p90 ${stats.p90TotalMs.toStringAsFixed(2)} ms '
    '• max ${stats.maxTotalMs.toStringAsFixed(2)} ms '
    '• kuning ${stats.yellowFrames} • merah ${stats.redFrames}',
    const Offset(padding, 72),
    color: const Color(0xFFB6C2CC),
    fontSize: 16,
  );
  _drawText(
    canvas,
    '${report.notesInRepository} catatan di repository • '
    '${report.rowsFetched} baris dimuat • '
    'startup ${report.startupMs.toStringAsFixed(0)} ms • '
    'muat daftar ${report.notesLoadMs.toStringAsFixed(0)} ms',
    Offset(padding, height - 40),
    color: const Color(0xFF8A98A3),
    fontSize: 14,
  );

  final image = await recorder.endRecording().toImage(
    width.round(),
    height.round(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  if (bytes == null) {
    throw StateError('Gagal meng-encode chart ke PNG');
  }
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes.buffer.asUint8List());
}

void _drawText(
  Canvas canvas,
  String text,
  Offset offset, {
  required Color color,
  required double fontSize,
  bool bold = false,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: fontSize,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 2,
  )..layout(maxWidth: 1180);
  painter.paint(canvas, offset);
}
