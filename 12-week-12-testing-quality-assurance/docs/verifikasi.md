# Verifikasi

Semua keluaran di bawah diambil dari eksekusi nyata di mesin pengembang
(Flutter 3.47.2 / Dart 3.13.2), bukan dikarang.

Project: `07-week-7-clean-architecture/campus_notify`
Branch: `test/week12-testing-quality`

---

## 1. `flutter pub get`

```
$ flutter pub get
...
+ webdriver 3.2.0
Changed 7 dependencies!
```

`integration_test` (SDK) ditambahkan ke `dev_dependencies`, sehingga ikut
terpasang bersama `flutter_test` dan `webdriver`.

---

## 2. `flutter test`

```
$ flutter test
00:00 +0: loading .../test/auth_login_usecase_test.dart
00:00 +0: ... LoginUseCase menolak email kosong tanpa memanggil repository
00:00 +1: ... LoginUseCase menolak email tanpa tanda @ (kasus tepi)
00:00 +2: ... LoginUseCase menolak kata sandi 5 karakter, menerima 6 karakter
00:00 +3: ... LoginUseCase memangkas spasi di awal dan akhir email sebelum diteruskan
00:00 +4: ... LoginUseCase meneruskan kegagalan repository apa adanya
...
00:04 +49: ... LoginPage login gagal menampilkan SnackBar, bukan diam saja
00:04 +50: All tests passed!
```

50 test di 10 berkas:

| Berkas | Jumlah | Cakupan perilaku |
|:-------|-------:|:-----------------|
| `test/auth_login_usecase_test.dart` | 5 | validasi email/kata sandi, trim, penerusan failure |
| `test/auth_notifier_test.dart` | 5 | status awal, login sukses/gagal, logout |
| `test/auth_push_test.dart` | 3 | `routeFromMessage`, payload, route kosong |
| `test/core_format_test.dart` | 3 | `normalizeRoute`, `parseRouteParameter`, `formatDisplayDate` |
| `test/failure_mapping_test.dart` | 7 | pemetaan `Failure.fromObject` + kasus tepi |
| `test/get_notes_test.dart` | 4 | penerusan `limit`/`offset`, daftar kosong, failure |
| `test/login_page_widget_test.dart` | 5 | tampilan awal, 2 input tidak valid, sukses, gagal |
| `test/note_model_test.dart` | 5 | `fromMap`/`toMap`, kolom hilang, regresi `updatedAt` |
| `test/notes_notifier_test.dart` | 7 | pagination, `loadMore`, error, `refresh` |
| `test/notes_page_widget_test.dart` | 6 | loading, error, kosong, daftar, retry, footer |
| **Total** | **50** | |

`test/support/fakes.dart` berisi `FakeNoteRepository`, `FakeAuthRepository`,
dan `FakeTokenStore` (bukan berkas test, tidak dihitung).

---

## 3. `flutter test --coverage`

```
$ flutter test --coverage
00:02 +50: All tests passed!
```

Ringkasan `coverage/lcov.info`:

```
TOTAL LF=302 LH=221 coverage=73,18%
```

Per berkas (hanya berkas yang di-import test):

```
  18/20     90,0%  lib/core/format.dart
   2/3      66,7%  lib/routes.dart
  24/25     96,0%  lib/core/failure.dart
   6/6     100,0%  lib/features/auth/domain/usecases/login_usecase.dart
   1/7      14,3%  lib/data/token_store.dart
   1/1     100,0%  lib/features/auth/domain/entities/auth_session.dart
   1/1     100,0%  lib/features/notes/domain/entities/note.dart
   1/16      6,3%  lib/features/auth/data/repositories/auth_repository_impl.dart
  20/21     95,2%  lib/features/auth/presentation/providers/auth_providers.dart
   3/3     100,0%  lib/features/notes/domain/usecases/get_notes.dart
  32/34     94,1%  lib/features/notes/presentation/providers/notes_providers.dart
  15/21     71,4%  lib/features/notes/data/models/note_model.dart
   0/26      0,0%  lib/features/notes/data/repositories/note_repository_impl.dart
  53/59     89,8%  lib/features/notes/presentation/pages/notes_page.dart
  41/41    100,0%  lib/pages/login_page.dart
   3/18     16,7%  lib/data/api_errors.dart
```

---

## 4. `flutter analyze`

```
$ flutter analyze
Analyzing campus_notify...
No issues found! (ran in 4.0s)
```

---

## 5. `dart format`

```
$ dart format lib\pages\login_page.dart lib\pages\home_page.dart \
    lib\features\notes\presentation\pages\notes_page.dart test integration_test
Formatted test\auth_login_usecase_test.dart
Formatted test\auth_notifier_test.dart
Formatted test\auth_push_test.dart
Formatted test\failure_mapping_test.dart
Formatted test\get_notes_test.dart
Formatted test\login_page_widget_test.dart
Formatted test\notes_notifier_test.dart
Formatted test\notes_page_widget_test.dart
Formatted test\support\fakes.dart
Formatted 15 files (9 changed) in 0.09 seconds.
```

> Catatan: `dart format --set-exit-if-changed lib test` untuk **seluruh**
> project masih gagal pada 9 berkas lama Minggu 7 yang sengaja tidak
> direformat (lihat `11-week-11-performance-optimization/docs/verifikasi.md`).
> Minggu ini hanya berkas yang disentuh yang diformat, dan CI
> `campus_notify` tidak menjalankan pemeriksaan format.

---

## 6. Integration test (tidak dapat dijalankan di mesin ini)

### 6.1 Perangkat yang terdeteksi

```
$ flutter devices
Found 3 connected devices:
  Windows (desktop) • windows • windows-x64    • Microsoft Windows [Version 10.0.26300.9974]
  Chrome (web)      • chrome  • web-javascript • Google Chrome 158.0.8127.108
  Edge (web)        • edge    • web-javascript • Microsoft Edge 158.0.4370.61
```

Tidak ada perangkat/emulator Android (`flutter doctor`: *Unable to locate
Android SDK*).

### 6.2 Percobaan di Chrome

```
$ flutter test integration_test/app_test.dart -d chrome
Web devices are not supported for integration tests yet.
```

### 6.3 Percobaan di Windows

```
$ flutter test integration_test/app_test.dart -d windows
00:00 +0: loading .../integration_test/app_test.dart
Building Windows application...
CMake Error at .../build/windows/x64/extracted/firebase_cpp_sdk_windows/CMakeLists.txt:17 (cmake_minimum_required):
  CMake 3.22 or higher is required.  You are running version 3.20.21032501-MSVC_2
Building Windows application...                                    71,3s
00:00 +0 -1: loading .../integration_test/app_test.dart [E]
  Failed to load ".../integration_test/app_test.dart": Unable to generate build files
00:00 +0 -1: Some tests failed.
```

Kegagalan terjadi saat **build**, bukan saat test berjalan: `firebase_cpp_sdk`
menuntut CMake ≥ 3.22 sedangkan Visual Studio Build Tools 2019 di mesin ini
menyediakan 3.20.

### 6.4 Perintah yang seharusnya dipakai

```bash
flutter test integration_test/app_test.dart -d <device_id>
# contoh:
flutter test integration_test/app_test.dart -d emulator-5554
```

---

## 7. Bukti bug yang ditemukan test

Sebelum perbaikan, widget test menampilkan:

```
Expected: exactly one matching candidate
  Actual: _TextWidgetFinder:<Found 0 widgets with text "Data lokal tidak bisa dibuka.": []>
   Which: means none were found but one was expected
```

Penyebabnya: `NotesPage` menulis `message: '$error'` dan `Failure` tidak punya
`toString()` ramah, sehingga layar menampilkan `Instance of 'LocalFailure'`.
Setelah `message` memakai `Failure.message`, test tersebut lulus.

---

## 8. CI

PR [#24](https://github.com/artsybyte/244107020205-mobile-course/pull/24)
di-merge ke `main` sebagai `800c52d` (7 Des 2026). Workflow `ci` pada PR
tersebut:

```
ci #32 · pull_request #24 · test/week12-testing-quality
completed successfully · 1m 30s
```

Kedua job hijau: `week5_offline_notes` dan `week7_campus_notify`
(`flutter pub get --enforce-lockfile`, `flutter analyze`, `flutter test`).

> Catatan: workflow hanya terpicu oleh `pull_request` ke `develop`/`main` dan
> `push` ke `develop`, sehingga merge ke `main` **tidak** memicu run baru.
> `develop` kemudian di-fast-forward ke `main` dan push tersebut memicu run
> pada branch `develop`.

