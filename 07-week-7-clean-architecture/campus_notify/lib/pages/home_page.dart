import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../core/redact.dart';
import '../providers/auth_provider.dart';
import '../providers/fcm_provider.dart';
import '../routes.dart';

/// Pengumuman statis. Didaftar sebagai `const` supaya tidak dibuat ulang pada
/// setiap rebuild halaman.
const List<({String id, String title, String date})> _announcements = [
  (id: '1', title: 'Jadwal Ujian Akhir Semester', date: '2026-10-10'),
  (id: '2', title: 'Pengumuman Beasiswa Kampus', date: '2026-10-15'),
  (id: '3', title: 'Workshop Flutter & Firebase', date: '2026-10-20'),
];

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda Kampus'),
        actions: [
          IconButton(
            key: const Key('home-notes-button'),
            icon: const Icon(Icons.sticky_note_2_outlined),
            tooltip: 'Catatan',
            onPressed: () => context.go(AppRoutes.notes),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Keluar',
            onPressed: ref.read(authStateProvider.notifier).logout,
          ),
        ],
      ),
      // `ListView.builder` hanya membangun baris yang terlihat, berbeda dari
      // `ListView(children: ...)` yang membangun semuanya sekaligus.
      // Kartu token hanya ada pada build debug: token FCM tidak boleh tampil
      // di layar build yang dibagikan ke pengguna.
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _announcements.length + (kDebugMode ? 2 : 1),
        itemBuilder: (context, index) {
          if (kDebugMode && index == 0) return const _FcmTokenCard();
          final headerIndex = kDebugMode ? 1 : 0;
          if (index == headerIndex) {
            return Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 8),
              child: Text(
                'Pengumuman Terkini',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            );
          }
          final item = _announcements[index - headerIndex - 1];
          return _AnnouncementCard(
            key: ValueKey(item.id),
            id: item.id,
            title: item.title,
            date: item.date,
          );
        },
      ),
    );
  }
}

/// Kartu token FCM memantau provider sendiri, sehingga perubahan token tidak
/// lagi membangun ulang seluruh halaman dan daftar pengumuman.
class _FcmTokenCard extends ConsumerWidget {
  const _FcmTokenCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final token = ref.watch(fcmTokenProvider);
    final truncatedToken = redactSecret(token);

    return Card(
      color: Colors.deepPurple.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.deepPurple.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.bug_report, color: Colors.deepPurple),
                SizedBox(width: 8),
                Text(
                  'Debug Status Token FCM',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.deepPurple,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Token: $truncatedToken',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Catatan: Token ditampilkan terpotong (12 karakter pertama + ...) sesuai ketentuan laporan.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({
    super.key,
    required this.id,
    required this.title,
    required this.date,
  });

  final String id;
  final String title;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(Icons.campaign, color: Colors.deepPurple),
        title: Text(title),
        subtitle: Text('Tanggal: ${formatDisplayDate(date)}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go(AppRoutes.announcementDetail(id)),
      ),
    );
  }
}
