# Minggu 12 — Pengujian dan Jaminan Kualitas

Codelab: <https://jti-polinema.github.io/flutter-codelab/12-minggu-12-testing-quality-assurance/>

Project yang diuji: `07-week-7-clean-architecture/campus_notify`
(branch `test/week12-testing-quality`, diturunkan dari `perf/week11-optimasi-performa`,
di-merge lewat PR [#24](https://github.com/artsybyte/244107020205-mobile-course/pull/24)).

Sebelum minggu ini, `campus_notify` punya 14 test yang semuanya unit test
"permukaan" — tidak ada satu pun yang merender widget atau memeriksa alur.
Minggu ini suite tersebut diperluas menjadi **50 test**: unit test untuk aturan
bisnis dan notifier, widget test untuk layar Login dan Catatan, fake repository
untuk memisahkan akses data, serta satu integration test untuk alur utama.

---

## 1. Ringkasan hasil

| Pemeriksaan | Perintah | Hasil |
|:------------|:---------|:------|
| Seluruh test | `flutter test` | **50 test, semua lulus** (`00:04 +50: All tests passed!`) |
| Cakupan | `flutter test --coverage` | **73,18 %** baris (221/302) pada berkas yang tersentuh test |
| Analisis statis | `flutter analyze` | `No issues found!` |
| Format | `dart format` (berkas yang diubah) | `Formatted 15 files (9 changed)` → sudah diformat |
| Integration test | `flutter test integration_test/app_test.dart -d windows` | **gagal build** (kendala lingkungan, lihat §6) |
| PR | [#24](https://github.com/artsybyte/244107020205-mobile-course/pull/24) | **merged** ke `main` (`800c52d`) |
| CI | [run `ci` #32](https://github.com/artsybyte/244107020205-mobile-course/pull/24/checks) | **lulus**, 1m 30s — `week5_offline_notes` & `week7_campus_notify` hijau |

---

## 2. Jenis pengujian dan pembagiannya

| Jenis | Yang diperiksa di project ini | Berkas |
|:------|:------------------------------|:-------|
| Unit | `LoginUseCase`, `GetNotes`, `Failure.fromObject`, `NoteModel`, `NotesNotifier`, `AuthNotifier` | `test/*_test.dart` |
| Widget | Layar Login (validasi, sukses, gagal) dan layar Catatan (loading/error/kosong/daftar/retry) | `test/login_page_widget_test.dart`, `test/notes_page_widget_test.dart` |
| Integrasi | Login → Beranda → buka daftar Catatan | `integration_test/app_test.dart` |

Pembagian ini mengikuti prinsip codelab: unit test paling cepat dan paling
sering dijalankan, widget test memeriksa UI tanpa perangkat, integration test
hanya untuk alur yang benar-benar menyatukan beberapa bagian.

---

## 3. Skenario yang diuji (minimal 3, termasuk kasus tepi & kegagalan)

### 3.1 Unit test

| # | Perilaku | Jenis | Hasil |
|:--|:---------|:------|:------|
| 1 | Email kosong/spasi ditolak dan repository **tidak** dipanggil | kegagalan | lulus |
| 2 | Email tanpa `@` ditolak dengan pesan yang menyebut `@` | kasus tepi | lulus |
| 3 | Kata sandi 5 karakter ditolak, 6 karakter diterima (batas) | kasus tepi | lulus |
| 4 | Spasi di awal/akhir email dipangkas sebelum diteruskan | normal | lulus |
| 5 | Kegagalan repository diteruskan apa adanya, bukan jadi daftar kosong | kegagalan | lulus |
| 6 | `GetNotes` meneruskan `limit`/`offset` yang diminta | normal | lulus |
| 7 | `offset` melewati jumlah data → daftar kosong, bukan error | kasus tepi | lulus |
| 8 | Halaman penuh (50) → `hasMore: true`; halaman kurang → `false` | kasus tepi | lulus |
| 9 | `loadMore` meminta offset berikutnya dan menambah item | normal | lulus |
| 10 | `loadMore` diabaikan saat `hasMore == false` (tidak ada request sia-sia) | kasus tepi | lulus |
| 11 | `loadMore` gagal → data lama dipertahankan, spinner berhenti | kegagalan | lulus |
| 12 | Halaman pertama gagal → `AsyncError`, bukan daftar kosong | kegagalan | lulus |
| 13 | `refresh` memuat ulang dari offset 0 | normal | lulus |
| 14 | `Failure.fromObject` memetakan email/token/database/timeout/fallback | normal + tepi | lulus |
| 15 | String kosong/spasi → pesan cadangan; error tak dikenal → fallback | kasus tepi | lulus |
| 16 | `NoteModel.fromMap` membaca `updatedAt` (bukan `updated_at`) | regresi Minggu 11 | lulus |
| 17 | `NoteModel.fromMap` dengan map kosong memakai nilai aman | kasus tepi | lulus |
| 18 | `AuthNotifier` login sukses menyimpan token, gagal tidak menyimpan | normal + gagal | lulus |
| 19 | `AuthNotifier` logout menghapus token dan kembali "belum login" | normal | lulus |

### 3.2 Widget test

| # | Perilaku | Jenis | Hasil |
|:--|:---------|:------|:------|
| 1 | Layar Login menampilkan judul, dua field, dan tombol Masuk | tampilan awal | lulus |
| 2 | Email `bukan-email` → pesan `Email tidak valid`, repository tidak dipanggil | input tidak valid | lulus |
| 3 | Kata sandi `12345` → pesan `Kata sandi minimal 6 karakter` | input tidak valid | lulus |
| 4 | Login valid → token tersimpan, tidak ada SnackBar error | aksi sukses | lulus |
| 5 | Login ditolak server → SnackBar berisi pesan ramah, token tetap kosong | kegagalan | lulus |
| 6 | Layar Catatan menampilkan spinner selama data belum siap | loading | lulus |
| 7 | Error menampilkan pesan **dan** tombol `Coba Lagi` | kegagalan | lulus |
| 8 | Data kosong menampilkan `Belum ada catatan.` | kasus tepi | lulus |
| 9 | Daftar menampilkan judul setiap catatan | tampilan data | lulus |
| 10 | `Coba Lagi` memuat ulang lalu menampilkan data | aksi sukses | lulus |
| 11 | Footer spinner hanya muncul saat memuat halaman berikutnya | kasus tepi | lulus |

### 3.3 Integration test

| # | Alur | Hasil |
|:--|:-----|:------|
| 1 | `app.main()` → Login (email + kata sandi) → Beranda → ikon Catatan → layar `Catatan Kampus` | ditulis, **tidak dapat dijalankan** di mesin ini (§6) |

---

## 4. Fake repository: memisahkan dependensi

Akses data di `campus_notify` sudah berbentuk abstraksi
(`NoteRepository`, `AuthRepository`, `TokenStore`), jadi test tidak perlu
SQLite, jaringan, atau platform channel. Fake-nya ada di
`test/support/fakes.dart`:

| Fake | Menggantikan | Kemampuan |
|:-----|:-------------|:----------|
| `FakeNoteRepository` | `NoteRepositoryImpl` (SQLite) | data terkontrol, kegagalan permanen, gagal-sekali (`failFirstFetch`) untuk skenario retry, serta `handler` bebas; mencatat setiap `(limit, offset)` |
| `FakeAuthRepository` | `AuthRepositoryImpl` (jaringan + jeda 500 ms) | sesi sukses, `Failure` tertentu, atau melempar exception; mencatat email/kata sandi yang dikirim |
| `FakeTokenStore` | `TokenStore` → `flutter_secure_storage` | penyimpanan in-memory + hitungan `save`/`clear` |

Efeknya: test berjalan < 5 detik (bukan menunggu 500 ms per login), hasilnya
deterministik, dan **kegagalan bisa diuji** — sesuatu yang tidak mungkin
dilakukan dengan API sungguhan.

Contoh pemisahan yang diuji: `LoginUseCase` menerima `AuthRepository`, sehingga
aturan validasi email/kata sandi bisa diuji tanpa `AuthRepositoryImpl`. Di
widget test, `ProviderScope(overrides: [...])` mengganti provider repository —
tidak ada kode produksi yang diubah untuk itu.

---

## 5. Perubahan kode produksi

Hanya sebatas *testability*, tanpa mengubah aturan bisnis:

| Berkas | Perubahan | Alasan |
|:-------|:----------|:-------|
| `pubspec.yaml` | `integration_test` di `dev_dependencies` | syarat codelab |
| `lib/pages/login_page.dart` | `Key('login-email-field')`, `Key('login-password-field')`, `Key('login-submit-button')` | widget/integration test tidak rapuh terhadap teks |
| `lib/pages/home_page.dart` | `Key('home-notes-button')` | integration test |
| `lib/features/notes/presentation/pages/notes_page.dart` | `Key('notes-loading'/'notes-error'/'notes-retry'/'notes-empty'/'notes-list'/'notes-more-indicator')` | memilih state UI dengan tepat |
| `lib/features/notes/presentation/pages/notes_page.dart` | pesan error memakai `Failure.message` | **perbaikan bug yang ditemukan test** (§7) |
| `test/widget_test.dart` | dihapus | isinya `expect(true, isTrue)` — tidak memeriksa apa pun |

---

## 6. Integration test: kendala dan perintahnya

Test sudah ditulis di `integration_test/app_test.dart` dan lolos `flutter analyze`,
tetapi **tidak dapat dijalankan** di mesin ini. Yang sudah dicoba:

| Target | Perintah | Keluaran |
|:-------|:---------|:---------|
| Chrome | `flutter test integration_test/app_test.dart -d chrome` | `Web devices are not supported for integration tests yet.` |
| Windows | `flutter test integration_test/app_test.dart -d windows` | build gagal: `CMake 3.22 or higher is required. You are running version 3.20.21032501-MSVC_2` pada `firebase_cpp_sdk_windows` |
| Android | — | `flutter doctor`: `Unable to locate Android SDK`; `flutter devices` tidak menemukan perangkat/emulator |

Perintah yang seharusnya dipakai pada perangkat/emulator Android:

```bash
flutter test integration_test/app_test.dart -d <device_id>
```

atau pada emulator yang sudah dinyalakan:

```bash
flutter devices                      # salin device_id, mis. emulator-5554
flutter test integration_test/app_test.dart -d emulator-5554
```

Test-nya sengaja dibuat toleran: jika perangkat sudah punya token tersimpan,
langkah login dilewati dan pengujian langsung memeriksa Beranda → Catatan.

---

## 7. Temuan

1. **Bug nyata: pesan error tidak terbaca pengguna.** Widget test skenario
   "error menampilkan pesan" gagal karena layar menampilkan
   `Instance of 'LocalFailure'` — `Failure` tidak punya `toString()` yang ramah.
   Perbaikan: tampilkan `Failure.message` (atau `Failure.fromObject(error).message`
   untuk error non-`Failure`). Test yang sama sekarang lulus dan akan gagal lagi
   jika perbaikan ini dicabut.
2. **`Failure.fromObject` peka huruf besar/kecil.** `DatabaseException(...)`
   tanpa kata `sqflite` tidak dikenali sebagai kegagalan database dan jatuh ke
   pesan fallback. Ini bukan bug yang diperbaiki minggu ini, tetapi dicatat:
   pesan asli sqflite selalu menyertakan `sqflite`, jadi di lapangan polanya
   tetap cocok.
3. **Cakupan 0 % pada `NoteRepositoryImpl`** karena sengaja diganti fake.
   Menguji implementasi SQLite butuh `sqflite_common_ffi` atau perangkat —
   di luar cakupan minggu ini dan dicatat sebagai pekerjaan lanjutan.
4. **`test/widget_test.dart` lama menyesatkan**: namanya "widget test" tetapi
   isinya `expect(true, isTrue)`, sehingga `flutter test` hijau tanpa satu pun
   widget dirender. Sudah dihapus.
5. **Integration test tidak bisa diverifikasi di CI/mesin ini** (§6). Test tetap
   dipertahankan karena menjadi dokumentasi alur dan akan langsung berguna di
   mesin dengan Android SDK.

---

## 8. Cakupan kode

`flutter test --coverage` → `coverage/lcov.info`. Snapshot keluarannya disalin
ke [`coverage/lcov.info`](./coverage/lcov.info) (lihat
[`coverage/README.md`](./coverage/README.md)):

| Berkas | Baris tertutup | % |
|:-------|:--------------:|--:|
| `lib/pages/login_page.dart` | 41/41 | 100,0 |
| `lib/features/auth/domain/usecases/login_usecase.dart` | 6/6 | 100,0 |
| `lib/features/notes/domain/usecases/get_notes.dart` | 3/3 | 100,0 |
| `lib/core/failure.dart` | 24/25 | 96,0 |
| `lib/features/auth/presentation/providers/auth_providers.dart` | 20/21 | 95,2 |
| `lib/features/notes/presentation/providers/notes_providers.dart` | 32/34 | 94,1 |
| `lib/core/format.dart` | 18/20 | 90,0 |
| `lib/features/notes/presentation/pages/notes_page.dart` | 53/59 | 89,8 |
| `lib/features/notes/data/models/note_model.dart` | 15/21 | 71,4 |
| `lib/routes.dart` | 2/3 | 66,7 |
| `lib/features/auth/data/repositories/auth_repository_impl.dart` | 1/16 | 6,3 |
| `lib/data/token_store.dart` | 1/7 | 14,3 |
| `lib/data/api_errors.dart` | 3/18 | 16,7 |
| `lib/features/notes/data/repositories/note_repository_impl.dart` | 0/26 | 0,0 |
| **Total berkas tersentuh** | **221/302** | **73,18** |

Angka ini hanya menghitung berkas yang di-*import* oleh test. `main.dart`,
`router.dart`, `push_service.dart`, dan `home_page.dart` tidak muncul karena
tidak dijalankan di unit/widget test (butuh Firebase/plugin native).

Cakupan dipakai sebagai petunjuk, bukan target: `login_page.dart` 100 % karena
seluruh interaksinya diuji, sedangkan `note_repository_impl.dart` 0 % karena
sengaja diganti fake. Menambah test yang hanya "menyentuh baris" tanpa
memeriksa perilaku tidak dilakukan.

---

## 9. Bukti mesin hijau

```text
$ flutter test
00:04 +50: All tests passed!

$ flutter analyze
Analyzing campus_notify...
No issues found! (ran in 4.0s)

$ dart format lib\pages\login_page.dart lib\pages\home_page.dart \
    lib\features\notes\presentation\pages\notes_page.dart test integration_test
Formatted 15 files (9 changed) in 0.09 seconds.
```

Keluaran lengkap (termasuk kegagalan integration test) ada di
[`docs/verifikasi.md`](./docs/verifikasi.md).

---

## 10. Struktur folder

```text
12-week-12-testing-quality-assurance/
├── README.md                 # laporan ini
├── docs/
│   └── verifikasi.md         # keluaran mentah tiap perintah
├── lib/                      # salinan berkas produksi yang berubah
│   ├── README.md             # tabel pemetaan ke sumber kanonik
│   ├── pages/login_page.dart
│   ├── pages/home_page.dart
│   └── features/notes/presentation/pages/notes_page.dart
├── test/                     # salinan test (10 berkas + support/fakes.dart)
│   ├── README.md             # pemetaan & rincian tiap berkas
│   └── ...
├── coverage/
│   ├── lcov.info             # snapshot hasil flutter test --coverage
│   └── README.md             # cara membuat ulang + isi snapshot
├── integration_test/
│   └── app_test.dart         # alur utama (belum bisa dijalankan, §6)
└── screenshots/              # menyusul
```

`screenshots/` belum diisi; yang direncanakan: keluaran `flutter test` hijau dan
tangkapan `lcov`/ringkasan cakupan.

---

## 11. Penyimpangan dari codelab (dan alasannya)

1. **Tidak memakai project `testing_lab` baru.** Codelab memperbolehkan
   "project Flutter yang pernah Anda kerjakan"; dipakai `campus_notify` agar
   pengujian memberi nilai pada aplikasi nyata, bukan contoh terpisah.
2. **Integration test tidak dijalankan.** Bukan karena diabaikan, tetapi karena
   tidak ada Android SDK/emulator dan build desktop gagal (§6). Perintah dan
   kendalanya didokumentasikan sesuai instruksi codelab.
3. **Menambah `Key` di widget produksi.** Diperlukan agar widget test tidak
   bergantung pada teks yang bisa berubah; tidak ada logika yang diubah.
4. **Memperbaiki satu bug tampilan error.** Ditemukan oleh test, bukan
   direncanakan. Dicatat di §7 agar jelas bahwa minggu ini juga mengubah
   perilaku (satu baris) selain menambah test.

---

## 12. Refleksi

### 1) Bug apa yang paling mungkin terlewat tanpa pengujian yang Anda tulis?

Bug pesan error (`Instance of 'LocalFailure'`). Secara statis kode itu "benar":
`ErrorView` menerima `String`, dan `'$error'` memang bertipe `String`. Analyzer
tidak bisa tahu isinya tidak berguna bagi pengguna. Hanya widget test yang
merender layar dan mencari teks yang bisa menangkapnya. Bug kedua yang paling
mudah terlewat adalah `hasMore` yang salah: tanpa unit test batas 50 item,
daftar bisa terus meminta halaman kosong tanpa terlihat rusak.

### 2) Bagian mana yang perlu fake, dan bagaimana fake membuat pengujian lebih konsisten?

Tiga bagian: repository catatan (SQLite), repository autentikasi (jaringan +
`Future.delayed(500ms)`), dan penyimpanan token (`flutter_secure_storage`).
Dengan fake, login selesai dalam mikrodetik, tidak butuh platform channel, dan
kegagalan bisa dipicu tepat saat dibutuhkan (`failFirstFetch` untuk menguji
`Coba Lagi`, `handler` untuk membuat `loadMore` gagal setelah halaman pertama
sukses). Tanpa fake, test akan lambat, bergantung pada isi database perangkat,
dan hampir tidak mungkin menguji jalur error.

### 3) Apa perbedaan nilai pengujian widget dan integrasi pada fitur Anda?

Widget test memberi umpan balik cepat pada satu layar: validasi form, transisi
loading → data → error, dan reaksi tombol. Ia tidak membuktikan bahwa layar
tersebut benar-benar terpasang di aplikasi. Integration test menjawab pertanyaan
berbeda: apakah `routerProvider` mengarahkan ke Login, apakah login benar-benar
mengubah status auth sehingga Beranda muncul, dan apakah tombol di Beranda
membuka rute Catatan — yaitu hal-hal yang hanya muncul saat seluruh lapisan
(auth provider, router, halaman) bekerja bersama. Nilainya lebih mahal
(dibutuhkan perangkat) tetapi menangkap kesalahan integrasi yang tidak terlihat
di widget test.
