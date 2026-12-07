/// Menulis laporan profiling ke disk (desktop) atau tidak melakukan apa pun
/// di web, karena JSON dikirim lewat console dan dibaca skrip Playwright.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'perf_chart.dart';
import 'perf_report.dart';

String get platformName => Platform.operatingSystem;

Future<void> captureBoundary(GlobalKey key, String path) async {
  final renderObject = key.currentContext?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) return;
  final image = await renderObject.toImage(pixelRatio: 1.5);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (bytes == null) return;
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes.buffer.asUint8List());
}

Future<void> persistReport(PerfReport report, String label) async {
  await report.writeJson('build/perf/$label.json');
  await writeFrameChartPng(report, path: 'build/perf/$label-frame-chart.png');
}
