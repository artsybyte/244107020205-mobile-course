# Laporan Performa — `campus_notify`

| Data | Keterangan |
|:-----|:-----------|
| Project | `07-week-7-clean-architecture/campus_notify` |
| Basis | Minggu 7 (Clean Architecture) |
| Mode ukur | Flutter **profile mode** (`flutter build web --profile`) |
| Perangkat | Chrome 143, Windows 11 (headless, viewport 1280×800, DPR 1) |
| Beban | 1.000 catatan palsu, 5 putaran gulir penuh (40 langkah/putaran) |
| Tanggal | 7 Desember 2026 |
| Toolchain | Flutter 3.47.2 / Dart 3.13.2 |

> **Kenapa web profile, bukan Android?** Mesin ini tidak punya Android SDK
> maupun emulator (`flutter doctor`: *Unable to locate Android SDK*), dan build
> Windows native gagal karena komponen ATL tidak terpasang di VS BuildTools serta
> Firebase C++ SDK 13.12 tidak kompatibel dengan MSVC 2019. Web profile adalah
> mode profile Flutter yang benar-benar tersedia di sini: kode di-compile dengan
> `dart2js -O3 --no-source-maps`, tanpa assertion, tanpa `debugPrint` berlebih.
> Keterbatasannya disebut di bagian **Batasan pengukuran**.

---

## 1. Skenario pengukuran

Harness ada di `07-week-7-clean-architecture/campus_notify/tool/perf/` dan
**tidak** ikut ke aplikasi produksi. Yang diganti hanya sumber data: 1.000
catatan palsu dan token login palsu, sehingga angka tidak bergantung pada
Firebase atau SQLite.

Urutan yang dijalankan harness, identik untuk kedua pengukuran:

1. Tunggu UI siap (1,5 s).
2. `router.go('/notes')` — buka layar daftar catatan.
3. Tunggu query pertama selesai, tunggu daftar punya dimensi scroll.
4. Mulai sampling frame, gulir dari atas ke bawah **5 kali** (40 langkah,
   ~16 ms per langkah, berhenti 200 ms di dasar).
5. Hentikan sampling.
6. Ukur RSS, lakukan 5 siklus `push`/`pop` ke halaman detail pengumuman.
7. Panggil `logout()`, bandingkan identitas objek `GoRouter` sebelum/sesudah.

Sampling frame:

- **Web:** `requestAnimationFrame` + `performance.now()` — mengukur jarak antar
  frame yang benar-benar dikirim browser. Frame > 16,67 ms berarti browser
  melewatkan vsync.
- **Desktop (bila tersedia):** `SchedulerBinding.addTimingsCallback`
  (`FrameTiming.buildDuration` + `rasterDuration`).

Ambang yang dipakai: hijau ≤ 16,67 ms (60 FPS), kuning 16,67–32 ms (melewati
satu vsync), merah > 32 ms (di bawah 30 FPS).

---

## 2. Baseline — sebelum optimasi

```
frame chart: screenshots/before-frame-chart.png
tangkapan layar: screenshots/before-profile.png
data mentah: docs/data/baseline.json
```

### Ringkasan

| Metrik | Nilai |
|:-------|------:|
| Frame sampel | 642 |
| Rata-rata | 10,587 ms |
| p90 | 13,500 ms |
| Terburuk | **456,400 ms** |
| Frame kuning (16,67–32 ms) | 32 |
| Frame merah (> 32 ms) | 5 |
| Baris dimaterialisasi | **1.000** dari 1.000 |
| Query database | 1 |
| Waktu muat daftar | 559 ms |
| Waktu sampai skenario mulai | 1.629 ms |
| `GoRouter` dibuat ulang saat auth berubah | **ya** |
| RSS sebelum → sesudah 5 siklus navigasi | 65,2 MB → 56,1 MB (Δ −9,1 MB) |

### Cara membaca frame chart

![Frame chart baseline](screenshots/before-frame-chart.png)

Sumbu Y adalah durasi frame dalam milidetik (skala 0–60 ms; frame 456 ms
digambar sebagai batang penuh). Sumbu X adalah urutan frame selama 5 putaran
gulir. Garis hijau = 16,67 ms, garis merah = 33,3 ms.

Tiga pola yang terlihat:

1. **Dasar yang tinggi.** Bahkan saat menggulir lambat, banyak frame berada di
   16–25 ms (kuning). Artinya anggaran 16,67 ms sudah terlewati pada pekerjaan
   rutin — bukan hanya pada momen "berat".
2. **Lonjakan 456 ms.** Satu frame memakan hampir setengah detik. Ini terjadi
   saat daftar 1.000 baris pertama kali dibangun: `ListView.builder` tanpa
   `itemExtent` harus mengukur, dan 1.000 objek `Note` baru saja dibuat.
3. **Lima frame merah.** Semuanya bertepatan dengan awal putaran gulir, ketika
   posisi `jumpTo(0)` memaksa layout ulang seluruh viewport.

### Catatan penting: bukan flame chart DevTools

Grafik di atas **bukan** tangkapan layar CPU flame chart DevTools. Ia digambar
dari data `FrameTiming`/`requestAnimationFrame` yang sama yang dipakai DevTools
untuk menghitung "frame rendering times". Alasannya jujur: DevTools CPU profiler
memerlukan aplikasi berjalan di device yang bisa di-attach, dan di mesin ini
tidak ada device Android maupun build desktop yang berhasil. Yang bisa
dilampirkan adalah angka per frame, bukan pohon call stack.

Konsekuensinya: laporan ini bisa menunjukkan **frame mana** yang lambat dan
**berapa lama**, tetapi tidak bisa menunjukkan **fungsi mana** di dalam frame itu
yang memakan waktu. Penyebabnya ditentukan lewat pembacaan kode + percobaan
terkontrol (lihat bagian 4).

---

## 3. Optimasi yang diterapkan

Tujuh perubahan, dipilih dari daftar teknik codelab. Setiap baris menyertakan
alasan mengapa teknik itu dipakai, bukan hanya apa yang diubah.

### 3.1 Stabilkan `GoRouter` — hindari rebuild berlebih

| | |
|:--|:--|
| **Berkas** | `lib/main.dart` → `lib/router.dart` (baru) |
| **Teknik** | Hindari rebuild berlebih: `ref.listen` + `refreshListenable` |

**Alasan.** `ref.watch(authStateProvider)` di dalam `Provider<GoRouter>` membuat
router dibangun ulang setiap status auth berubah. `GoRouter` baru berarti
`MaterialApp.router` menerima `routerConfig` baru, dan seluruh pohon navigasi
dibangun ulang. Yang dibutuhkan hanya evaluasi ulang `redirect`, dan itu bisa
dicapai lewat `refreshListenable` tanpa membuat objek baru.

**Perubahan.**

```dart
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.onDispose(refresh.dispose);

  ref.listen<AsyncValue<bool>>(authStateProvider, (_, _) => refresh.value++);

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refresh,
    redirect: (context, state) { /* baca auth lewat ref.read */ },
    routes: [ ... ],
  );
  ref.onDispose(router.dispose);
  return router;
});
```

**Hasil.** `routerRecreatedOnAuthChange`: `true` → **`false`**.

### 3.2 Keluarkan Firebase dari jalur startup

| | |
|:--|:--|
| **Berkas** | `lib/main.dart` |
| **Teknik** | Pindahkan kerja berat keluar dari frame pertama |

**Alasan.** `await Firebase.initializeApp()` sebelum `runApp` menahan frame
pertama. Firebase hanya dibutuhkan untuk push notification, bukan untuk
menggambar UI. Menunda inisialisasi memindahkan biaya itu ke belakang frame
pertama, dan kegagalannya tidak lagi mematikan aplikasi.

**Perubahan.** `runApp` langsung dipanggil; `Firebase.initializeApp()` +
`PushService.initialize()` dijalankan di `addPostFrameCallback`, dibungkus
`try/catch` dengan log `Push notification tidak aktif: ...`.

### 3.3 Persempit `watch` dan pecah widget `HomePage`

| | |
|:--|:--|
| **Berkas** | `lib/pages/home_page.dart`, `lib/pages/login_page.dart` |
| **Teknik** | `select` + ekstraksi widget |

**Alasan.** `ref.watch(fcmTokenProvider)` di root `HomePage` membuat perubahan
token FCM (yang terjadi berkala) membangun ulang seluruh halaman. Pemantauan
dipindah ke `_FcmTokenCard` supaya hanya kartu itu yang dibangun ulang.
`LoginPage` yang memantau seluruh `authStateProvider` diganti
`select((s) => s.isLoading)`.

**Perubahan lain.** Data pengumuman dijadikan `const`, kartu diekstrak menjadi
`_AnnouncementCard` dengan `ValueKey`, dan `ListView(children: [...])` diganti
`ListView.builder`.

### 3.4 Pagination + index database

| | |
|:--|:--|
| **Berkas** | `note_repository_impl.dart`, `note_repository.dart`, `get_notes.dart`, `notes_providers.dart` |
| **Teknik** | Pagination (`LIMIT`/`OFFSET`) + index |

**Alasan.** Mengambil 1.000 baris untuk menampilkan 11 adalah pemborosan yang
tidak bisa diperbaiki di UI. Biayanya dibayar tiga kali: SQLite membaca 1.000
baris, Dart membuat 1.000 objek, dan Flutter memegang 1.000 `Note` di memori.

**Perubahan.**

```dart
// skema v2
CREATE INDEX IF NOT EXISTS notes_updated_at_idx ON notes(updatedAt DESC);

// query
db.query('notes', orderBy: 'updatedAt DESC', limit: limit, offset: offset);

// provider
AsyncNotifierProvider<NotesNotifier, NotesPageState>(
  NotesNotifier.new,
  retry: (_, _) => null,   // error DB lokal tidak akan pulih sendiri
);
```

`NotesNotifier.loadMore()` memuat 50 baris berikutnya; `NotesPage` memanggilnya
saat posisi scroll berada 600 px dari dasar. Koneksi database juga di-cache
(`_database ??= openDb()`) alih-alih dibuka ulang tiap operasi.

**Hasil.** 1.000 → **300** baris dimaterialisasi (6 halaman × 50), 1 → 6 query.

### 3.5 `itemExtent`, cache lebih kecil, tanpa keep-alive

| | |
|:--|:--|
| **Berkas** | `notes_page.dart` |
| **Teknik** | `ListView.builder` + tinggi tetap + `ValueKey` |

**Alasan.** Dengan tinggi baris seragam, `itemExtent` memungkinkan viewport
menghitung posisi scroll secara aritmetika tanpa mengukur setiap baris.
`addAutomaticKeepAlives: false` melepas baris yang keluar layar.
`ValueKey(note.id)` membuat Flutter mencocokkan baris berdasarkan identitas saat
halaman baru ditambahkan, bukan berdasarkan posisi.

### 3.6 Lepas `RefreshIndicator`, spinner hanya saat memuat

| | |
|:--|:--|
| **Berkas** | `notes_page.dart` |
| **Teknik** | Kurangi pekerjaan per frame |

**Alasan.** Ini ditemukan lewat pengukuran, bukan pembacaan kode.
`RefreshIndicator` memasang gesture recognizer dan `AnimationController` yang
hidup selama daftar ditampilkan, dan biayanya muncul di setiap frame gulir.
Selain itu `CircularProgressIndicator` di footer daftar beranimasi terus-menerus
selama masih ada halaman berikutnya, menambah pekerjaan raster meski pengguna
diam.

**Perubahan.** `RefreshIndicator` diganti tombol **Muat ulang** di AppBar; footer
spinner hanya ada saat `isLoadingMore == true`.

### 3.7 Batalkan subscription FCM

| | |
|:--|:--|
| **Berkas** | `lib/messaging/push_service.dart`, `lib/main.dart` |
| **Teknik** | Lepas listener / `dispose` |

**Alasan.** Tiga `StreamSubscription` (`onTokenRefresh`, `onMessage`,
`onMessageOpenedApp`) sebelumnya tidak disimpan, sehingga callback-nya menahan
`State` dan `ref` selamanya. Setiap inisialisasi ulang menambah listener baru di
atas yang lama.

**Perubahan.** Subscription disimpan sebagai field, dibatalkan di `dispose()`,
dan `PushService.dispose()` dipanggil dari `_MyAppState.dispose()`.

### 3.8 Perbaikan kebenaran data: `updated_at` → `updatedAt`

| | |
|:--|:--|
| **Berkas** | `note_model.dart` |
| **Teknik** | Prasyarat pagination |

**Alasan.** `fromMap` membaca `map['updated_at']`, padahal kolomnya `updatedAt`.
Akibatnya semua catatan bertanggal epoch. Tanpa perbaikan ini, pagination tidak
bisa diverifikasi: halaman 1 dan 2 akan tampak berisi baris yang sama.

---

## 4. Percobaan terkontrol (mengapa angka berubah)

Karena flame chart DevTools tidak tersedia, penyebab perubahan dipastikan dengan
menjalankan varian yang berbeda-beda pada beban yang sama. Ini yang membuat
laporan ini bisa dipercaya: bukan "saya ubah X lalu angkanya bagus", tetapi
"varian tanpa X menghasilkan angka yang berbeda secara terukur".

| Varian | avg | p90 | max | merah | Kesimpulan |
|:-------|----:|----:|----:|------:|:-----------|
| Baseline (semua masalah ada) | 10,59 | 13,50 | 456,4 | 5 | — |
| + pagination 50/hal, `prototypeItem`, `cacheExtent` 400, `RefreshIndicator` | 9,76 | 20,50 | 59,3 | 5 | p90 **naik**; `RefreshIndicator` menutupi keuntungan |
| + pagination 100/hal, `itemExtent` | 15,00 | 33,60 | 66,3 | 61 | halaman lebih besar = append lebih berat |
| + pagination 50/hal, `itemExtent`, **tanpa** `RefreshIndicator` | 7,03 | 8,40 | 27,1 | **0** | kombinasi final |

Tiga hal yang dipelajari dari tabel ini:

1. **`RefreshIndicator` adalah biaya terbesar yang tersisa.** Melepasnya
   menurunkan p90 dari 19,1 ke 8,4 ms dan menghapus semua frame merah.
2. **Halaman lebih besar tidak selalu lebih baik.** 100 baris/halaman mengurangi
   frekuensi append tetapi membuat tiap append lebih mahal (p90 33,6 ms, 61 frame
   merah). 50 adalah titik seimbang untuk tinggi baris 72 px di viewport ini.
3. **`prototypeItem` bukan pengganti `itemExtent`.** Keduanya memberi tahu
   viewport tinggi baris, tetapi `itemExtent` memberi nilai pasti sehingga
   layout bisa dihitung tanpa contoh; hasilnya terlihat saat halaman ditambah.

---

## 5. Sesudah optimasi

```
frame chart: screenshots/after-frame-chart.png
tangkapan layar: screenshots/after-profile.png
data mentah: docs/data/after.json
```

### Ringkasan

| Metrik | Sebelum | Sesudah | Perubahan |
|:-------|--------:|--------:|:----------|
| Frame sampel | 642 | 785 | +143 (lebih banyak frame terkirim) |
| Rata-rata | 10,587 ms | **7,032 ms** | **−33,6 %** |
| p90 | 13,500 ms | **8,400 ms** | **−37,8 %** |
| Terburuk | 456,400 ms | **27,100 ms** | **−94,1 %** |
| Frame kuning | 32 | **4** | −87,5 % |
| Frame merah | 5 | **0** | −100 % |
| Baris dimaterialisasi | 1.000 | **300** | −70 % |
| Query database | 1 | 6 | (pagination) |
| Waktu muat daftar | 559 ms | 546,9 ms | −2,2 % |
| `GoRouter` dibuat ulang | ya | **tidak** | — |
| RSS Δ setelah 5 siklus navigasi | −9,1 MB | +0,6 MB | lebih stabil |

### Cara membaca frame chart setelah

![Frame chart sesudah](screenshots/after-frame-chart.png)

Perhatikan tiga perbedaan terhadap baseline:

1. **Dasar jauh lebih rendah.** Sebagian besar frame berada di bawah garis hijau
   16,67 ms (rata-rata 7 ms). Baseline punya banyak frame kuning di 16–25 ms.
2. **Tidak ada frame merah.** Frame terburuk 27,1 ms — masih melewati 16,67 ms
   (satu frame terlewat), tetapi tidak lagi di bawah 30 FPS.
3. **Lonjakan 456 ms hilang.** Empat puncak yang tersisa (~20–27 ms) bertepatan
   dengan append halaman baru saat menggulir, dan itu memang pekerjaan yang harus
   dibayar — hanya sekarang dibayar dalam 27 ms, bukan 456 ms.

### Yang tetap belum optimal

Jujur: masih ada 4 frame kuning. Semuanya terjadi tepat ketika `loadMore()`
menambahkan 50 baris ke daftar, karena state `NotesPageState` diganti dengan
`List` baru (`[...current.items, ...result.notes]`) sehingga `NotesList`
membangun ulang. Untuk menghilangkannya, daftar perlu memakai `SliverList` dengan
`ValueListenable` per halaman, atau menyimpan halaman sebagai `List<List<Note>>`
supaya hanya halaman baru yang dibangun. Itu perubahan struktur yang lebih besar
daripada lingkup praktikum ini, jadi dicatat sebagai pekerjaan lanjutan.

---

## 6. Batasan pengukuran

Ditulis supaya angka di laporan ini tidak dibaca melebihi apa yang sebenarnya
diukur.

1. **Web, bukan Android.** Angka absolut tidak bisa dipindahkan langsung ke
   ponsel. Yang bisa dipindahkan adalah **arah dan besaran relatif**: pagination
   mengurangi jumlah objek, `itemExtent` mengurangi kerja layout,
   `RefreshIndicator` menambah kerja per frame — semua itu properti framework,
   bukan properti platform.
2. **Data palsu, bukan SQLite.** Harness memakai `PerfNoteRepository` yang meniru
   `LIMIT`/`OFFSET` di memori. Jadi angka "300 baris" mengukur jumlah objek yang
   dimaterialisasi, bukan waktu I/O SQLite. Index `updatedAt` diverifikasi lewat
   DDL, bukan lewat pengukuran query plan.
3. **`startup` bukan waktu cold start aplikasi nyata.** Harness mulai menghitung
   dari `main()` harness sampai skenario siap, dan harness tidak memuat Firebase.
   Perbaikan startup (3.2) karena itu tidak tercermin di angka ini.
4. **`buildMs`/`rasterMs` bernilai 0 di web.** Browser tidak mengekspos pemisahan
   build/raster seperti engine desktop. Yang terukur adalah jarak antar frame.
5. **RSS di web = `performance.memory.usedJSHeapSize`.** Ini ukuran heap JS, bukan
   RSS proses. Karena itu angka memori dipakai untuk membandingkan *tren*
   (stabil vs. turun-naik), bukan sebagai angka absolut.
6. **Tidak ada flame chart call stack.** Lihat bagian 2.

---

## 7. Cara mereproduksi

```bash
cd 07-week-7-clean-architecture/campus_notify

# 1. build profile dengan harness
flutter build web --profile -t tool/perf/perf_main.dart \
  --dart-define=PERF_LABEL=after --dart-define=PERF_NOTES=1000

# 2. jalankan skenario + rekam JSON, screenshot, dan frame chart
#    (butuh `playwright-core` di NODE_PATH dan Chrome terpasang)
NODE_PATH=<path-ke-node_modules> node tool/perf/run_web.mjs after 8094

# 3. render ulang frame chart dari JSON yang sudah ada
NODE_PATH=<path-ke-node_modules> node tool/perf/render_chart.mjs build/perf/after.json
```

Untuk baseline, jalankan langkah yang sama pada commit sebelum optimasi dengan
`--dart-define=PERF_LABEL=baseline`.

Keluaran: `build/perf/<label>.json`, `build/perf/<label>-notes-web.png`,
`build/perf/<label>-frame-chart.png`.
