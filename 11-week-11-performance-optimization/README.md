# Minggu 11 — Optimasi Performa Aplikasi

Praktikum ini **tidak membuat project baru**. Project `campus_notify` dari
Minggu 7 diukur dalam **profile mode**, tujuh masalah performa diperbaiki, lalu
diukur ulang dengan skenario yang sama persis.

| Data | Keterangan |
|:-----|:-----------|
| Nama | Marta Prama Daniswara |
| NIM | 244107020205 |
| Kelas | TI-3D |
| Project | `07-week-7-clean-architecture/campus_notify` |
| Beban uji | 1.000 catatan, 5 putaran gulir penuh |
| Mode ukur | `flutter build web --profile` (Chrome headless 1280×800) |

---

## Ringkasan Hasil

| Metrik | Sebelum | Sesudah | Perubahan |
|:-------|--------:|--------:|:----------|
| Frame rata-rata | 10,59 ms | **7,03 ms** | **−33,6 %** |
| Frame p90 | 13,50 ms | **8,40 ms** | **−37,8 %** |
| Frame terburuk | 456,40 ms | **27,10 ms** | **−94,1 %** |
| Frame > 32 ms (jank berat) | 5 | **0** | −100 % |
| Baris dimaterialisasi dari DB | 1.000 | **300** | −70 % |
| `GoRouter` dibuat ulang saat auth berubah | ya | **tidak** | — |

Tujuh optimasi, semuanya dari daftar teknik codelab:

1. Stabilkan `GoRouter` (`ref.listen` + `refreshListenable`, bukan `ref.watch`)
2. Keluarkan `Firebase.initializeApp()` dari jalur startup
3. Persempit `ref.watch` dengan `select` + pecah widget `HomePage`
4. Pagination `LIMIT`/`OFFSET` + index `updatedAt`
5. `ListView.builder` dengan `itemExtent` + `ValueKey` + `addAutomaticKeepAlives: false`
6. Lepas `RefreshIndicator`, spinner footer hanya saat memuat
7. Batalkan subscription FCM di `dispose()`

Plus satu perbaikan kebenaran data yang menjadi prasyarat pagination:
`NoteModel.fromMap` membaca `updated_at` padahal kolomnya `updatedAt`.

### Hasil di layar dan frame chart

<table>
  <tr>
    <td align="center">
      <img src="screenshots/before-frame-chart.png" width="420"><br>
      <b>Sebelum</b><br>
      642 frame • p90 13,5 ms • max <b>456 ms</b> • 5 frame merah
    </td>
    <td align="center">
      <img src="screenshots/after-frame-chart.png" width="420"><br>
      <b>Sesudah</b><br>
      785 frame • p90 8,4 ms • max <b>27 ms</b> • 0 frame merah
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="screenshots/before-profile.png" width="420"><br>
      <b>Layar sebelum</b><br>
      1.000 baris dimuat sekaligus
    </td>
    <td align="center">
      <img src="screenshots/after-profile.png" width="420"><br>
      <b>Layar sesudah</b><br>
      300 baris, dimuat per halaman sambil menggulir
    </td>
  </tr>
</table>

Kedua screenshot menampilkan layar **Catatan Kampus** dengan data yang sama
(1.000 catatan, judul/isi identik). Posisi gulirnya berbeda — baseline
tertangkap di tengah gulir (`Catatan kampus 322`…`333`), sesudah tertangkap di
awal daftar (`14`…`23`) — karena tangkapan layar otomatis berlomba dengan
skenario gulir. Karena isi datanya identik, perbedaan angka frame tidak bisa
dijelaskan oleh perbedaan isi layar. Screenshot diambil dari aplikasi yang
benar-benar berjalan, bukan mockup.

Laporan lengkap: [`docs/performance-report.md`](docs/performance-report.md) ·
Temuan per masalah: [`docs/performance-findings.md`](docs/performance-findings.md) ·
Keluaran mesin: [`docs/verifikasi.md`](docs/verifikasi.md)

---

## Cara Mengukur

Harness ada di `07-week-7-clean-architecture/campus_notify/tool/perf/` dan
**tidak** ikut ke aplikasi produksi. Yang diganti hanya sumber data: 1.000
catatan palsu dan token login palsu, sehingga angka tidak bergantung pada
Firebase atau SQLite.

```bash
cd 07-week-7-clean-architecture/campus_notify

flutter build web --profile -t tool/perf/perf_main.dart \
  --dart-define=PERF_LABEL=after --dart-define=PERF_NOTES=1000

NODE_PATH=<path-ke-node_modules> node tool/perf/run_web.mjs after 8094
NODE_PATH=<path-ke-node_modules> node tool/perf/render_chart.mjs build/perf/after.json
```

Skenario yang dijalankan harness, identik untuk baseline dan sesudah:

1. Tunggu UI siap (1,5 s).
2. `router.go('/notes')` — buka layar daftar catatan.
3. Tunggu query pertama selesai dan daftar punya dimensi scroll.
4. Sampling frame → gulir atas ke bawah **5 kali** (40 langkah, ~16 ms/langkah).
5. Hentikan sampling, ukur heap, 5× `push`/`pop` detail pengumuman.
6. `logout()` → bandingkan identitas objek `GoRouter` sebelum/sesudah.

Keluaran: `build/perf/<label>.json`, `build/perf/<label>-notes-web.png`,
`build/perf/<label>-frame-chart.png`.

### Kenapa web profile, bukan Android?

Mesin ini tidak punya Android SDK maupun emulator (`flutter doctor`:
*Unable to locate Android SDK*), dan build Windows native gagal karena komponen
**ATL** tidak terpasang di VS BuildTools 2019 (`atlstr.h` tidak ditemukan) serta
Firebase C++ SDK 13.12 tidak kompatibel dengan MSVC 2019. Web profile adalah
mode profile Flutter yang benar-benar tersedia di sini: `dart2js -O3`, tanpa
assertion.

Keterbatasan ini ditulis eksplisit di `docs/performance-report.md` §6. Yang bisa
dipindahkan ke Android adalah **arah dan besaran relatif** — pagination
mengurangi jumlah objek, `itemExtent` mengurangi kerja layout, `RefreshIndicator`
menambah kerja per frame; semuanya properti framework, bukan properti platform.

---

## Tujuh Temuan dan Perbaikannya

### 1. `routerProvider` membangun ulang `GoRouter` setiap auth berubah

```dart
// SEBELUM — lib/main.dart
final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);   // watch, bukan listen
  return GoRouter(...);
});
```

`ref.watch` membuat `GoRouter` baru setiap status auth berubah, sehingga
`MaterialApp.router` menerima `routerConfig` baru dan seluruh pohon navigasi
dibangun ulang. Yang dibutuhkan hanya evaluasi ulang `redirect`.

```dart
// SESUDAH — lib/router.dart
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);
  ref.listen<AsyncValue<bool>>(authStateProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) { /* ref.read(authStateProvider) */ },
    routes: [ ... ],
  );
  ref.onDispose(router.dispose);
  return router;
});
```

Terverifikasi oleh harness: `routerRecreatedOnAuthChange` `true` → **`false`**.

### 2. Frame pertama menunggu `Firebase.initializeApp()`

```dart
// SEBELUM
await Firebase.initializeApp();   // memblokir sebelum runApp
runApp(const ProviderScope(child: MyApp()));
```

Firebase hanya dibutuhkan untuk push notification, bukan untuk menggambar UI.
Sekarang `runApp` langsung dipanggil dan inisialisasi dipindah ke
`addPostFrameCallback` dengan `try/catch`, sehingga kegagalan Firebase tidak
menjatuhkan aplikasi.

### 3. `HomePage` memantau token FCM di root + daftar dibangun eager

```dart
// SEBELUM
final token = ref.watch(fcmTokenProvider);   // di build() HomePage
body: ListView(children: [ ...semua kartu... ]),
```

Setiap token FCM berubah, seluruh halaman (AppBar + semua kartu) dibangun ulang.
Sekarang pemantauan ada di `_FcmTokenCard` saja, kartu pengumuman diekstrak jadi
`_AnnouncementCard` dengan `ValueKey`, data dijadikan `const`, dan daftar memakai
`ListView.builder`. `LoginPage` juga memakai `select((s) => s.isLoading)`.

### 4. `fetchNotes()` mengambil seluruh tabel, tanpa batas

```dart
// SEBELUM
final db = await openDb();                        // koneksi baru tiap panggilan
final maps = await db.query('notes', orderBy: 'updatedAt DESC');
```

1.000 catatan = 1.000 baris dibaca, 1.000 objek dibuat, 1.000 widget dibangun —
padahal layar hanya menampilkan ~11 baris. Selain itu tidak ada index pada
`updatedAt`, dan koneksi dibuka ulang setiap operasi.

```dart
// SESUDAH — skema v2
CREATE INDEX IF NOT EXISTS notes_updated_at_idx ON notes(updatedAt DESC);

// query
db.query('notes', orderBy: 'updatedAt DESC', limit: limit, offset: offset);

// koneksi dipakai ulang
Future<Database> get _db => _database ??= openDb();
```

Provider berubah dari `FutureProvider<List<Note>>` menjadi
`AsyncNotifierProvider<NotesNotifier, NotesPageState>` dengan `loadMore()` dan
`refresh()`, plus `retry: (_, _) => null` supaya error database lokal tidak
diulang dengan backoff eksponensial oleh Riverpod 3.

Hasil: **1.000 → 300 baris**, 1 → 6 query.

### 5. Daftar tanpa tinggi tetap, spinner footer selalu hidup

```dart
// SESUDAH — lib/features/notes/presentation/pages/notes_page.dart
ListView.builder(
  controller: controller,
  itemExtent: 72,                                   // viewport tidak perlu mengukur
  addAutomaticKeepAlives: false,                    // baris luar layar dilepas
  scrollCacheExtent: const ScrollCacheExtent.pixels(250),
  itemCount: items.length + (isLoadingMore ? 1 : 0),
  itemBuilder: (context, index) => NoteTile(
    key: ValueKey(items[index].id),                 // cocokkan per identitas
    note: items[index],
  ),
)
```

Footer spinner sebelumnya ada selama `hasMore`, sehingga animasinya berjalan
terus dan menambah pekerjaan raster meski pengguna diam.

### 6. `RefreshIndicator` — biaya yang hanya terlihat dari angka

Ini temuan yang paling tidak terduga, dan **tidak** ditemukan dengan membaca
kode. `RefreshIndicator` memasang gesture recognizer dan `AnimationController`
yang hidup sepanjang daftar ditampilkan; biayanya muncul di setiap frame gulir.

| Varian | avg | p90 | max | merah |
|:-------|----:|----:|----:|------:|
| Dengan `RefreshIndicator` | 10,07 ms | 19,10 ms | 48,20 ms | 6 |
| Tanpa `RefreshIndicator` | **7,03 ms** | **8,40 ms** | **27,10 ms** | **0** |

Fungsi muat ulang tetap ada, dipindah ke tombol **Muat ulang** di AppBar.

### 7. Subscription FCM tidak pernah dibatalkan

```dart
// SEBELUM — hasil listen dibuang
_fcm.onTokenRefresh.listen((newToken) { onToken(newToken); });
FirebaseMessaging.onMessage.listen((message) { ... });
FirebaseMessaging.onMessageOpenedApp.listen((message) { ... });
```

Callback menahan `State` dan `ref` selamanya, dan setiap inisialisasi ulang
menambah listener baru di atas yang lama. Sekarang ketiganya disimpan sebagai
field, dibatalkan di `dispose()`, dan `PushService.dispose()` dipanggil dari
`_MyAppState.dispose()`.

### Bonus: `NoteModel.fromMap` membaca kolom yang tidak ada

```dart
// SEBELUM
updatedAt: DateTime.parse(map['updated_at'] as String),   // kolomnya 'updatedAt'
```

Semua catatan bertanggal epoch, sehingga pagination tidak bisa diverifikasi
(halaman 1 dan 2 tampak berisi baris yang sama). Diperbaiki sebelum pengukuran
akhir.

---

## Percobaan Terkontrol

Karena CPU flame chart DevTools tidak tersedia di mesin ini, penyebab perubahan
dipastikan dengan menjalankan varian berbeda pada beban yang sama.

| Varian | avg | p90 | max | merah | Kesimpulan |
|:-------|----:|----:|----:|------:|:-----------|
| Baseline | 10,59 | 13,50 | 456,4 | 5 | — |
| pagination 50, `prototypeItem`, cache 400, `RefreshIndicator` | 9,76 | 20,50 | 59,3 | 5 | p90 **naik** |
| pagination 100, `itemExtent` | 15,00 | 33,60 | 66,3 | 61 | halaman besar = append berat |
| pagination 50, `itemExtent`, **tanpa** `RefreshIndicator` | **7,03** | **8,40** | **27,1** | **0** | final |

Tiga pelajaran:

1. `RefreshIndicator` adalah biaya terbesar yang tersisa.
2. Halaman lebih besar tidak selalu lebih baik: 100 baris/halaman mengurangi
   frekuensi append tetapi membuat tiap append lebih mahal.
3. `prototypeItem` bukan pengganti `itemExtent`; nilai pasti lebih murah
   daripada contoh yang harus diukur.

---

## Bukti Mesin Hijau

```bash
flutter analyze
# Analyzing campus_notify...
# No issues found! (ran in 3.9s)

dart format --output=none --set-exit-if-changed <23 berkas yang diubah>
# Formatted 23 files (0 changed) in 0.05 seconds.
# exit code 0

flutter test
# 00:00 +14: All tests passed!

flutter build web --profile -t tool/perf/perf_main.dart ...
# √ Built build\web
```

> Catatan jujur: `dart format --set-exit-if-changed lib test` untuk **seluruh**
> project masih gagal pada **9 berkas lama** dari Minggu 7 yang tidak disentuh
> minggu ini. Berkas itu sengaja tidak saya reformat agar diff minggu 11 hanya
> berisi perubahan performa. Rincian di
> [`docs/verifikasi.md`](docs/verifikasi.md) §2.

Baseline sebelum optimasi juga sudah hijau (`analyze` bersih, 14 test lulus).
Artinya **tidak satu pun** masalah performa di atas terdeteksi analyzer atau
test — semuanya hanya terlihat saat aplikasi dijalankan dalam profile mode
dengan data yang cukup banyak.

---

## Struktur Folder

```
11-week-11-performance-optimization/
├── README.md                        # dokumen ini
├── lib/                             # salinan berkas yang diubah (sumber di week 7)
│   ├── README.md                    # tabel pemetaan salinan → sumber kanonik
│   ├── main.dart                    # startup tidak lagi memblokir Firebase
│   ├── router.dart                  # BARU: GoRouter stabil + refreshListenable
│   ├── routes.dart                  # + AppRoutes.notes
│   ├── pages/
│   │   ├── home_page.dart           # _FcmTokenCard, _AnnouncementCard, ListView.builder
│   │   └── login_page.dart          # select(isLoading)
│   ├── messaging/
│   │   └── push_service.dart        # subscription disimpan + dispose()
│   └── features/notes/
│       ├── data/
│       │   ├── models/note_model.dart                       # updatedAt fix
│       │   └── repositories/note_repository_impl.dart        # LIMIT/OFFSET, index, cache
│       ├── domain/
│       │   ├── repositories/note_repository.dart
│       │   └── usecases/get_notes.dart
│       └── presentation/
│           ├── pages/notes_page.dart                        # itemExtent, ValueKey
│           └── providers/notes_providers.dart                # AsyncNotifier + loadMore
├── docs/
│   ├── performance-findings.md      # 7 temuan + alasan
│   ├── performance-report.md        # metrik, frame chart, percobaan terkontrol
│   ├── verifikasi.md                # keluaran analyze/format/test/build
│   └── data/
│       ├── baseline.json            # 642 frame mentah, sebelum
│       └── after.json               # 785 frame mentah, sesudah
└── screenshots/
    ├── before-profile.png
    ├── after-profile.png
    ├── before-frame-chart.png
    └── after-frame-chart.png
```

> **Catatan soal `lib/`:** isi folder ini adalah **salinan** dari berkas yang
> benar-benar dipakai aplikasi. Sumber kanonik tetap di
> `07-week-7-clean-architecture/campus_notify/`. Tabel pemetaan lengkap ada di
> [`lib/README.md`](lib/README.md).

Harness profiling tidak disalin ke sini karena bukan bagian aplikasi; letaknya di
`07-week-7-clean-architecture/campus_notify/tool/perf/`.

---

## Penyimpangan dari Codelab (dan alasannya)

| Codelab | Implementasi | Alasan |
|:--------|:-------------|:-------|
| Profiling di Android/DevTools | Web profile + frame chart dari `FrameTiming` | Tidak ada Android SDK/emulator; build Windows native gagal karena komponen ATL & Firebase C++ SDK. Web profile tetap mode profile Flutter yang sah |
| DevTools CPU flame chart | Frame chart per frame (build+raster atau jarak `rAF`) | Flame chart butuh device yang bisa di-attach. Yang bisa dilampirkan adalah angka per frame, bukan call stack — keterbatasan ditulis di laporan §2 & §6 |
| `RefreshIndicator` untuk pull-to-refresh | Tombol **Muat ulang** di AppBar | Terukur: `RefreshIndicator` menaikkan p90 dari 8,4 → 19,1 ms dan menambah 6 frame merah |
| `prototypeItem` untuk tinggi baris | `itemExtent: 72` | Tinggi baris seragam; nilai pasti menghapus langkah pengukuran contoh |
| Halaman 100 baris | 50 baris/halaman | Diukur: 100/halaman menghasilkan p90 33,6 ms dan 61 frame merah |
| `FutureProvider` untuk daftar | `AsyncNotifierProvider` + `loadMore()` | Pagination butuh state yang bisa ditambah; `retry: null` mencegah backoff pada error DB lokal |

---

## Refleksi

### 1) Optimasi mana yang paling berdampak, dan bagaimana saya tahu

Pagination (Temuan 4) dan pelepasan `RefreshIndicator` (Temuan 6) memberi
dampak terbesar, tetapi saya mengetahuinya dengan cara yang berbeda.

Pagination bisa diprediksi dari membaca kode: 1.000 baris untuk 11 baris layar
jelas pemborosan. `RefreshIndicator` **tidak** bisa diprediksi dari membaca kode
— ia terlihat seperti widget yang tidak berbahaya. Yang menemukannya adalah
percobaan: setelah semua optimasi lain terpasang, p90 masih 19–20 ms, lebih buruk
dari baseline 13,5 ms. Saya sempat menyimpulkan pagination justru merugikan.
Baru setelah `RefreshIndicator` dilepas, p90 jatuh ke 8,4 ms.

Pelajaran: **optimasi yang "jelas benar" secara teori bisa tertutup oleh biaya
lain yang tidak terlihat.** Tanpa mengukur varian satu per satu, saya akan
melaporkan hasil yang lebih buruk dari baseline sambil mengklaim sudah optimasi.

### 2) Bagaimana saya memastikan angka bukan kebetulan

Tiga hal. Pertama, skenario dijalankan oleh harness yang sama, dengan beban
sama, di mesin yang sama — bukan klik manual. Kedua, angka yang saya laporkan
bukan satu run: varian 100 baris/halaman dan varian dengan `RefreshIndicator`
adalah run terpisah yang saya bandingkan. Ketiga, `rowsFetched` dan `fetchCalls`
dihitung oleh repository palsu, jadi klaim "300 baris, 6 query" bukan perkiraan
dari kode — itu angka yang dicatat saat berjalan.

Yang **tidak** bisa saya pastikan: bahwa angka absolut ini berlaku di Android.
Karena itu laporan menyebutkan batasannya, bukan mengklaim lebih.

### 3) Keterbatasan lingkungan dan apa yang saya lakukan

Tanpa Android SDK, emulator, dan dengan build Windows yang gagal karena
komponen ATL serta Firebase C++ SDK, pilihan realistisnya adalah web profile.
Saya sempat mencoba dua jalur lain lebih dulu — memasang CMake 3.31 dan menurunkan
syarat versi pada Firebase SDK yang sudah diekstrak — dan keduanya berhenti di
komponen native yang tidak bisa dipasang tanpa hak admin.

Yang saya jaga: jangan mengubah project repo hanya agar bisa di-build di mesin
ini. Percobaan build dilakukan di salinan terpisah, dan setelah gagal, salinan
itu dihapus. Project kanonik tetap bersih.

### 4) Hal yang paling mengejutkan

Bug `NoteModel.fromMap` membaca `updated_at` padahal kolomnya `updatedAt`. Bug
ini sudah ada sejak Minggu 7 dan **lolos analyzer, lolos 14 test, dan tidak
terlihat di UI** karena tanggal tidak pernah ditampilkan di daftar. Ia baru
penting ketika saya menambahkan `ORDER BY updatedAt` + `OFFSET`: tanpa
perbaikan itu, halaman 1 dan 2 akan berisi baris yang sama dan pagination saya
akan tampak "berhasil" padahal rusak.

Ini mengubah cara saya membaca temuan: masalah kebenaran data bukan sekadar bug
fungsional, kadang ia adalah **prasyarat** bagi optimasi. Kalau saya mengukur
lebih dulu sebelum memperbaikinya, angka "300 baris" akan terlihat bagus sambil
menyembunyikan daftar yang salah isi.

### 5) Yang masih belum optimal

Masih ada 4 frame kuning, semuanya tepat saat `loadMore()` menambahkan 50 baris.
Penyebabnya: `NotesPageState` diganti dengan `List` baru
(`[...current.items, ...result.notes]`), sehingga seluruh `NotesList` dibangun
ulang. Perbaikan yang lebih tepat adalah `SliverList` dengan
`ValueListenable` per halaman, atau menyimpan halaman sebagai `List<List<Note>>`
supaya hanya halaman baru yang dibangun. Saya tidak mengerjakannya karena
perubahan strukturnya lebih besar daripada lingkup praktikum, dan saya lebih
memilih melaporkannya jujur daripada menutupinya dengan angka rata-rata.
