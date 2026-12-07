/// Web: laporan dikirim lewat console (`PERF_JSON:`) dan ditulis oleh skrip
/// Playwright, jadi tidak ada akses file di sini.
library;

import 'package:flutter/material.dart';

import 'perf_report.dart';

String get platformName => 'web';

Future<void> captureBoundary(GlobalKey key, String path) async {}

Future<void> persistReport(PerfReport report, String label) async {}
