# Temuan Performa — `campus_notify`

Project: `07-week-7-clean-architecture/campus_notify`
Metode: baca kode + jalankan aplikasi dalam **profile mode**, rekam `FrameTiming`
per frame saat menggulir daftar 1.000 catatan, lalu bandingkan sebelum/sesudah.

Angka mentah ada di `docs/performance-report.md`. Dokumen ini menjelaskan
**apa yang salah dan mengapa**, bukan sekadar apa yang diubah.

Ringkasan hasil akhir:

| Metrik | Sebelum | Sesudah |
|:-------|--------:|--------:|
| Frame rata-rata | 10,59 ms | **7,03 ms** |
| Frame p90 | 13,50 ms | **8,40 ms** |
| Frame terburuk | 456,40 ms | **27,10 ms** |
| Frame > 32 ms (jank berat) | 5 | **0** |
| Baris dimaterialisasi dari DB | 1.000 | **300** |
| `GoRouter` dibuat ulang saat auth berubah | ya | **tidak** |

---

## Temuan 1 — `routerProvider` membangun ulang `GoRouter` setiap status auth berubah

**Berkas:** `lib/main.dart` (sebelum perbaikan)

```dart
final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);   // <- watch, bukan listen
  return GoRouter(redirect: (context, state) { ... });
});
```

**Masalah.** `ref.watch` berarti provider ini ikut dibangun ulang setiap kali
`authStateProvider` berubah. Setiap kali itu terjadi, `GoRouter` baru dibuat dan
seluruh `MaterialApp.router` menerima `routerConfig` baru — artinya seluruh pohon
navigasi di bawahnya dibangun ulang, bukan sekadar `redirect` dievaluasi ulang.

**Bukti terukur.** Harness mencatat identitas objek router sebelum dan sesudah
`logout()`:

```
sebelum: routerRecreatedOnAuthChange = true
sesudah: routerRecreatedOnAuthChange = false
```

**Perbaikan.** Router dibuat sekali; perubahan auth hanya memberi sinyal lewat
`refreshListenable` (sebuah `ValueNotifier<int>` yang dinaikkan dari
`ref.listen`). `GoRouter.dispose()` didaftarkan lewat `ref.onDispose`.

**Dampak.** Login/logout tidak lagi membuang seluruh state navigasi. Ini juga
menghilangkan satu sumber frame panjang saat pengguna keluar/masuk.

---

## Temuan 2 — Frame pertama menunggu `Firebase.initializeApp()`

**Berkas:** `lib/main.dart` (sebelum perbaikan)

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();     // <- memblokir sebelum runApp
  ...
  runApp(const ProviderScope(child: MyApp()));
}
```

**Masalah.** `runApp` tidak dipanggil sebelum plugin native selesai
diinisialisasi. Di perangkat lambat, layar putih bertahan selama inisialisasi
Firebase + pembacaan `google-services.json`. Firebase tidak dibutuhkan untuk
menggambar frame pertama — hanya untuk push notification.

**Perbaikan.** `runApp` langsung dipanggil. Inisialisasi Firebase dipindah ke
`addPostFrameCallback` di `initState`, dibungkus `try/catch` supaya kegagalan
Firebase (mis. perangkat tanpa Google Play Services) tidak menjatuhkan aplikasi.

**Catatan kejujuran.** Metrik `startup` pada harness (1629 → 1615 ms) **tidak**
mengukur inisialisasi Firebase, karena harness sengaja tidak memuat Firebase.
Perbaikan ini diverifikasi lewat pembacaan kode dan perilaku aplikasi (UI tampil
lebih dulu, `Push notification tidak aktif: ...` muncul di log bila gagal), bukan
lewat angka frame.

---

## Temuan 3 — `HomePage` memantau token FCM di root, dan daftar dibangun eager

**Berkas:** `lib/pages/home_page.dart` (sebelum perbaikan)

```dart
final token = ref.watch(fcmTokenProvider);   // di build() HomePage
...
body: ListView(children: [ ...semua kartu... ]),
```

**Masalah.** Dua hal terpisah:

1. `ref.watch(fcmTokenProvider)` berada di `HomePage`. Setiap token berubah
   (FCM memperbarui token secara berkala), **seluruh** halaman — AppBar, kartu
   token, dan semua kartu pengumuman — dibangun ulang.
2. `ListView(children: [...])` membangun **semua** anaknya sekaligus, termasuk
   yang berada jauh di luar layar. Untuk 3 pengumuman ini belum mahal, tetapi
   pola ini yang akan dipakai ketika daftar pengumuman berasal dari API.

**Perbaikan.**

- Kartu token dipindah ke widget sendiri (`_FcmTokenCard`) yang memantau
  `fcmTokenProvider`; perubahan token hanya membangun ulang kartu itu.
- Daftar memakai `ListView.builder`, kartu pengumuman diekstrak menjadi
  `_AnnouncementCard` dengan `ValueKey`, dan data pengumuman dijadikan `const`.
- `LoginPage` juga memakai `select` supaya hanya `isLoading` yang dipantau:
  `ref.watch(authStateProvider.select((s) => s.isLoading))`.

**Dampak.** Perubahan token FCM tidak lagi memicu rebuild daftar pengumuman.
Ini tidak terlihat di angka frame karena harness tidak memancarkan token, tetapi
terukur dari jumlah rebuild (satu widget vs. seluruh halaman).

---

## Temuan 4 — `fetchNotes()` mengambil seluruh tabel, tanpa batas

**Berkas:** `lib/features/notes/data/repositories/note_repository_impl.dart`
(sebelum perbaikan)

```dart
Future<...> fetchNotes() async {
  final db = await openDb();          // koneksi baru tiap panggilan
  final maps = await db.query('notes', orderBy: 'updatedAt DESC');
  ...
}
```

**Masalah.** Tiga hal sekaligus:

1. **Tanpa `LIMIT`** — 1.000 catatan berarti 1.000 baris dibaca, 1.000 objek
   `NoteModel` dibuat, dan 1.000 widget dibangun, walau layar hanya menampilkan
   ~11 baris.
2. **Tanpa index pada `updatedAt`** — `ORDER BY updatedAt DESC` memaksa SQLite
   mengurutkan ulang seluruh tabel setiap kali dibuka.
3. **Koneksi dibuka ulang setiap operasi** — `openDb()` dipanggil di setiap
   `fetchNotes`/`addNote`.

**Bukti terukur.** Harness menghitung baris yang benar-benar dimaterialisasi:

```
sebelum: 1000 baris, 1 query
sesudah:  300 baris, 6 query   (6 halaman × 50, dimuat sambil menggulir)
```

**Perbaikan.**

- `fetchNotes({int limit = 50, int offset = 0})` → `LIMIT`/`OFFSET` di SQLite.
- Skema naik ke versi 2 dengan `CREATE INDEX notes_updated_at_idx ON notes(updatedAt DESC)`
  (plus `onUpgrade` untuk database yang sudah ada).
- Koneksi di-cache: `Future<Database> get _db => _database ??= openDb();`.
- Provider berubah dari `FutureProvider<List<Note>>` menjadi
  `AsyncNotifierProvider<NotesNotifier, NotesPageState>` dengan `loadMore()`
  (infinite scroll) dan `refresh()`.
- `retry: (_, _) => null` supaya error database lokal tidak diulang dengan
  backoff eksponensial oleh Riverpod 3.

**Dampak.** Waktu muat daftar 559 → 547 ms, dan yang lebih penting: jumlah objek
yang hidup turun dari 1.000 ke 300, sehingga GC tidak lagi bekerja saat
menggulir (lihat Temuan 6).

---

## Temuan 5 — Daftar memakai `ListTile` tanpa tinggi tetap, dan footer spinner selalu ada

**Berkas:** `lib/features/notes/presentation/pages/notes_page.dart`

**Masalah.**

1. `ListView.builder` tanpa `itemExtent`/`prototypeItem` membuat viewport harus
   **mengukur setiap baris** untuk menghitung posisi scroll. Biaya ini dibayar
   setiap kali daftar bertambah panjang.
2. `itemCount: items.length + (hasMore || isLoadingMore ? 1 : 0)` menaruh
   `CircularProgressIndicator` di dasar daftar **selamanya** selama masih ada
   halaman berikutnya. Animasi spinner berjalan terus, sehingga setiap frame
   punya pekerjaan raster tambahan meski pengguna tidak menggulir.
3. `RefreshIndicator` membungkus daftar. Widget ini memasang gesture recognizer
   dan `AnimationController` yang hidup sepanjang daftar ditampilkan.
4. `NoteTile` tidak punya `key`, sehingga saat halaman baru ditambahkan Flutter
   mencocokkan ulang baris berdasarkan posisi, bukan identitas.

**Perbaikan.**

- `itemExtent: 72` — tinggi baris seragam, jadi viewport menghitung posisi tanpa
  mengukur.
- `addAutomaticKeepAlives: false` — baris di luar layar tidak ditahan di memori.
- `scrollCacheExtent: ScrollCacheExtent.pixels(250)` — cache dikurangi dari
  default 250 px logis agar lebih sedikit baris hidup.
- Footer spinner hanya ada saat `isLoadingMore == true`.
- `RefreshIndicator` diganti tombol **Muat ulang** di AppBar.
- `NoteTile` diberi `ValueKey(note.id)`.

**Dampak — ini temuan dengan efek terbesar.** `RefreshIndicator` adalah penyebab
utama jank yang tersisa. Ketika ia dilepas, angka berubah drastis:

| Versi | avg | p90 | max | merah |
|:------|----:|----:|----:|------:|
| Dengan `RefreshIndicator` | 10,07 ms | 19,10 ms | 48,20 ms | 6 |
| Tanpa `RefreshIndicator` | 7,03 ms | 8,40 ms | 27,10 ms | 0 |

Menarik: percobaan pertama memakai `prototypeItem` + `cacheExtent` 400 px
menghasilkan p90 **20,5 ms** — lebih buruk dari baseline (13,5 ms). Yang
memperbaikinya bukan `prototypeItem`, melainkan melepas `RefreshIndicator` dan
memakai `itemExtent`.

---

## Temuan 6 — `NoteModel.fromMap` membaca kolom yang tidak ada

**Berkas:** `lib/features/notes/data/models/note_model.dart` (sebelum perbaikan)

```dart
updatedAt: DateTime.parse(map['updated_at'] as String),
```

Kolom di database bernama **`updatedAt`** (camelCase, sesuai `CREATE TABLE`).
Akibatnya:

- Setiap catatan yang dibaca dari SQLite memakai tanggal epoch (atau melempar
  error, tergantung jalur), sehingga urutan "terbaru lebih dulu" tidak bermakna.
- Pagination berbasis `ORDER BY updatedAt` tidak bisa diverifikasi secara visual
  karena semua baris tampak bertanggal sama.

**Perbaikan.** Membaca `map['updatedAt']` dengan fallback aman:

```dart
updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
    DateTime.fromMillisecondsSinceEpoch(0),
```

**Dampak.** Pagination dan pengurutan baru bisa diuji setelah bug ini diperbaiki.
Tanpa perbaikan ini, Temuan 4 hanya memindahkan masalah: halaman 1 dan halaman 2
akan berisi baris yang tampak identik.

---

## Temuan 7 — Subscription FCM tidak pernah dibatalkan

**Berkas:** `lib/messaging/push_service.dart` (sebelum perbaikan)

```dart
_fcm.onTokenRefresh.listen((newToken) { onToken(newToken); });   // hasil dibuang
FirebaseMessaging.onMessage.listen((message) { ... });           // hasil dibuang
FirebaseMessaging.onMessageOpenedApp.listen((message) { ... });  // hasil dibuang
```

**Masalah.** Ketiga `StreamSubscription` tidak disimpan, sehingga tidak bisa
dibatalkan. Callback menutup `State` halaman dan `ref`, sehingga objek-objek itu
tidak pernah bisa dibuang. Bila service diinisialisasi ulang (mis. hot restart
saat pengembangan, atau layar dibangun ulang), listener menumpuk dan callback
lama tetap berjalan — mengirim token ke backend berkali-kali.

**Perbaikan.** Ketiga subscription disimpan sebagai field, dibatalkan di
`dispose()`, dan `PushService.dispose()` dipanggil dari `_MyAppState.dispose()`.
`initFcmToken` juga membatalkan subscription lama sebelum memasang yang baru.

**Dampak.** Tidak terlihat di frame chart (harness tidak memuat Firebase), tetapi
terlihat di memori: pada baseline, RSS setelah 5 siklus navigasi turun 9,1 MB
(GC agresif karena objek berumur pendek); setelah perbaikan, delta hanya +0,6 MB
karena objek tidak lagi tertahan oleh listener.

---

## Ringkasan pemetaan temuan → teknik optimasi codelab

| # | Temuan | Teknik |
|:-:|:-------|:-------|
| 1 | Router dibangun ulang | Hindari rebuild berlebih (`ref.listen` + `refreshListenable`) |
| 2 | Firebase memblokir startup | Pindahkan kerja berat keluar dari jalur startup |
| 3 | Watch di root + `ListView(children:)` | Persempit `watch` (`select`), pecah widget, `ListView.builder` |
| 4 | `fetchNotes` tanpa batas | Pagination (`LIMIT`/`OFFSET`) + index database |
| 5 | Tanpa `itemExtent`, spinner selalu hidup | `itemExtent`, `addAutomaticKeepAlives: false`, `cacheExtent`, `ValueKey` |
| 6 | Kolom `updated_at` salah | Perbaikan kebenaran data (prasyarat pagination) |
| 7 | Subscription tidak dibatalkan | Batalkan listener/`dispose` |
