import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'messaging/push_service.dart';
import 'providers/fcm_provider.dart';
import 'router.dart';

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
      registerBackgroundHandler();
      final pushService = PushService();
      _pushService = pushService;

      await pushService.initialize(
        onToken: (token) async {
          debugPrint('FCM Token: $token');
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
            debugPrint('Gagal mengirim token ke backend: $e');
          }
        },
        onNavigate: (route) {
          if (!mounted) return;
          ref.read(routerProvider).go(route);
        },
      );
    } catch (error) {
      // Firebase opsional untuk demo: kegagalan inisialisasi tidak boleh
      // menjatuhkan aplikasi, cukup dicatat.
      debugPrint('Push notification tidak aktif: $error');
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
