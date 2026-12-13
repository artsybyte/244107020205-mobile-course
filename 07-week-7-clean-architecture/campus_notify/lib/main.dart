import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/redact.dart';
import 'messaging/push_service.dart';
import 'providers/fcm_provider.dart';
import 'router.dart';

/// Kirim satu error non-fatal saat start, hanya bila build dibuat dengan
/// `--dart-define=SEND_TEST_CRASH=true`. Tidak ada tombol debug di UI rilis.
const bool _sendTestCrash = bool.fromEnvironment('SEND_TEST_CRASH');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Frame pertama tidak lagi menunggu Firebase: inisialisasi native berjalan
  // setelah UI tampil, sehingga waktu startup tidak bertambah oleh plugin.
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  PushService? _pushService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrap();
    });
  }

  Future<void> _bootstrap() async {
    try {
      await Firebase.initializeApp();

      // Error yang lolos dari framework dan dari async zone diteruskan ke
      // Crashlytics. Dipasang setelah init supaya tidak menembak instance
      // yang belum siap.
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };

      // Event non-sensitif: hanya nama layar, tanpa isi catatan/pengguna.
      await FirebaseAnalytics.instance.logEvent(
        name: 'beta_build_opened',
        parameters: {'screen_name': 'home'},
      );

      if (_sendTestCrash) {
        FirebaseCrashlytics.instance.recordError(
          StateError('uji non-fatal minggu 14'),
          StackTrace.current,
          reason: 'verifikasi dashboard Crashlytics',
        );
      }

      registerBackgroundHandler();
      final pushService = PushService();
      _pushService = pushService;

      await pushService.initialize(
        onToken: (token) async {
          // Token FCM adalah pengenal perangkat: cukup bentuk tersamarkan, dan
          // hanya pada build debug. Release tidak menulis apa pun ke logcat.
          if (kDebugMode) {
            debugPrint('FCM token diterima: ${redactSecret(token)}');
          }
          if (!mounted) return;
          ref.read(fcmTokenProvider.notifier).setToken(token);

          try {
            await ref
                .read(apiClientProvider)
                .post(
                  '/devices',
                  data: {'fcm_token': token, 'platform': 'android'},
                );
          } catch (e) {
            // Hanya jenis error. `DioException.toString()` memuat URL, header,
            // dan payload permintaan yang bisa berisi token.
            if (kDebugMode) {
              debugPrint('Gagal mengirim token ke backend: ${e.runtimeType}');
            }
          }
        },
        onNavigate: (route) {
          if (!mounted) return;
          ref.read(routerProvider).go(route);
        },
      );
    } catch (error) {
      // Firebase opsional untuk demo: kegagalan inisialisasi tidak boleh
      // menjatuhkan aplikasi, cukup dicatat pada build debug.
      if (kDebugMode) {
        debugPrint('Push notification tidak aktif: ${error.runtimeType}');
      }
    }
  }

  @override
  void dispose() {
    _pushService?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Campus Notify',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
