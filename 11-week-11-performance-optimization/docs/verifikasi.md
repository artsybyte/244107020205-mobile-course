# Verifikasi

Semua keluaran di bawah diambil dari eksekusi nyata di mesin pengembang
(Flutter 3.47.2 / Dart 3.13.2), bukan dikarang.

Project: `07-week-7-clean-architecture/campus_notify`

---

## 1. Baseline sebelum optimasi

### `flutter analyze`

```
$ flutter analyze
Analyzing campus_notify...
No issues found! (ran in 144.6s)
```

### `flutter test`

```
$ flutter test
00:00 +14: All tests passed!
```

Baseline memang sudah hijau. Artinya **tidak ada satu pun masalah performa di
bawah ini yang terdeteksi oleh analyzer atau test** — semuanya hanya terlihat
ketika aplikasi dijalankan dalam profile mode dengan data yang cukup banyak.

---

## 2. Sesudah optimasi

### `flutter analyze`

```
$ flutter analyze
Analyzing campus_notify...
No issues found! (ran in 3.9s)
```

### `flutter test`

```
$ flutter test
00:00 +14: All tests passed!
```

Rincian 14 test (tidak ada yang dihapus, `test/get_notes_test.dart` disesuaikan
dengan signature `fetchNotes(limit, offset)` yang baru):

| Berkas | Isi |
|:-------|:----|
| `test/auth_login_usecase_test.dart` | 2 test — validasi email & sesi |
| `test/auth_push_test.dart` | 4 test — `routeFromMessage`, payload, status token |
| `test/core_format_test.dart` | 6 test — format tanggal & normalisasi route |
| `test/get_notes_test.dart` | 2 test — `GetNotes` meneruskan daftar & failure |

### `dart format --set-exit-if-changed`

Diperiksa hanya pada berkas yang disentuh minggu ini:

```
$ dart format --output=none --set-exit-if-changed <23 berkas yang diubah>
Formatted 23 files (0 changed) in 0.05 seconds.
# exit code 0
```

Berkas yang diubah: `lib/router.dart`, `lib/main.dart`, `lib/routes.dart`,
`lib/pages/home_page.dart`, `lib/pages/login_page.dart`,
`lib/messaging/push_service.dart`, 6 berkas di `lib/features/notes/**`,
`test/get_notes_test.dart`, dan `tool/perf/**`.

> **Catatan jujur:** `dart format --set-exit-if-changed lib test` untuk
> **seluruh** project tetap gagal pada **9 berkas lama** yang tidak disentuh
> minggu ini (mis. `lib/pages/announcement_page.dart`,
> `lib/providers/fcm_provider.dart`, `lib/core/providers.dart`). Berkas-berkas
> itu sudah tidak sesuai format sejak Minggu 7 dan sengaja **tidak** saya
> reformat, supaya diff minggu 11 hanya berisi perubahan performa. Kalau
> diinginkan, reformat bisa dilakukan sebagai commit terpisah.

### `flutter build web --profile`

```
$ flutter build web --profile -t tool/perf/perf_main.dart \
    --dart-define=PERF_LABEL=after --dart-define=PERF_NOTES=1000
Compiling tool/perf/perf_main.dart for the Web...                 36,4s
√ Built build\web
```

---

## 3. Bukti pengukuran

| Berkas | Isi |
|:-------|:----|
| `docs/data/baseline.json` | 642 frame mentah, 1.000 baris, router dibuat ulang |
| `docs/data/after.json` | 785 frame mentah, 300 baris, router stabil |
| `screenshots/before-frame-chart.png` | frame chart baseline (32 kuning, 5 merah, max 456 ms) |
| `screenshots/after-frame-chart.png` | frame chart sesudah (4 kuning, 0 merah, max 27 ms) |
| `screenshots/before-profile.png` | tangkapan layar daftar catatan, baseline |
| `screenshots/after-profile.png` | tangkapan layar daftar catatan, sesudah |

Kedua screenshot diambil dari aplikasi yang benar-benar berjalan (build web
profile + Chrome headless), bukan mockup. Keduanya menampilkan layar
**Catatan Kampus** dengan data yang sama (1.000 catatan, judul/isi identik).
Posisi gulirnya berbeda — baseline tertangkap di tengah gulir (`Catatan kampus
322`…`333`), sesudah tertangkap di awal daftar (`14`…`23`) — karena tangkapan
layar otomatis berlomba dengan skenario gulir. Karena isi datanya identik,
perbedaan angka frame tidak bisa dijelaskan oleh perbedaan isi layar.

### Keluaran konsol harness

Baseline:

```
=== PERF baseline ===
list loaded        : true
startup            : 1629.0 ms
notes load         : 559.0 ms (1000 baris, 1 query)
frames             : 642 (kuning 32, merah 5)
frame avg/p90/max  : 10.59 / 13.50 / 456.40 ms
memory before/after: 65.2 -> 56.1 MB (delta -9.1 MB)
router recreated   : true
```

Sesudah:

```
=== PERF after ===
list loaded        : true
startup            : 1615.0 ms
notes load         : 546.9 ms (300 baris, 6 query)
frames             : 785 (kuning 4, merah 0)
frame avg/p90/max  : 7.03 / 8.40 / 27.10 ms
memory before/after: 39.9 -> 40.5 MB (delta 0.6 MB)
router recreated   : false
```

---

## 4. Uji manual (Chrome, hasil `flutter build web --profile`)

| Langkah | Hasil | Bukti |
|:--------|:------|:------|
| Buka aplikasi dengan token login palsu | langsung ke Beranda (tidak dilempar ke `/login`) | — |
| Tekan ikon catatan di AppBar Beranda | layar **Catatan Kampus** terbuka | `before-profile.png`, `after-profile.png` |
| Gulir sampai dasar | halaman berikutnya dimuat otomatis (50 baris per halaman) | `after.json`: 6 query, 300 baris |
| Tekan tombol **Muat ulang** | daftar kembali ke halaman pertama | — |
| Logout (dipanggil harness) | router **tidak** dibuat ulang | `after.json`: `routerRecreatedOnAuthChange: false` |
| 5× buka/tutup detail pengumuman | heap stabil (Δ +0,6 MB) | `after.json`: `memory.deltaBytes: 627466` |

---

## 5. Regresi yang dicek

| Yang dicek | Hasil |
|:-----------|:------|
| `test/get_notes_test.dart` — kontrak `GetNotes` | lulus setelah disesuaikan dengan `limit`/`offset` |
| `test/auth_push_test.dart` — `routeFromMessage` | lulus, `PushService` tetap mengekspor fungsi yang sama |
| `test/core_format_test.dart` | lulus, tidak tersentuh |
| `test/auth_login_usecase_test.dart` | lulus, `LoginPage` hanya berubah cara memantau state |
| Rute `/pengumuman/:id` | tetap terdaftar di `router.dart`, dipakai 5 siklus navigasi harness |
| `flutter analyze` | bersih |

---

## 6. Catatan lingkungan

| Hal | Kondisi | Dampak |
|:----|:--------|:-------|
| Android SDK | tidak terpasang | tidak bisa `flutter run --profile` di perangkat/emulator Android |
| Windows desktop | build gagal: komponen **ATL** tidak ada di VS BuildTools 2019 (`atlstr.h`), dan Firebase C++ SDK 13.12 butuh MSVC lebih baru | tidak bisa profiling native desktop |
| Web profile | **berhasil** | jalur pengukuran yang dipakai laporan ini |
| DevTools CPU flame chart | tidak tersedia (butuh device yang bisa di-attach) | diganti frame chart dari `FrameTiming`/`requestAnimationFrame`; keterbatasan dijelaskan di `docs/performance-report.md` §2 dan §6 |
