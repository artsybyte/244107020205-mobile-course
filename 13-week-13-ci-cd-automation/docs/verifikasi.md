# Verifikasi

Semua keluaran di bawah diambil dari eksekusi nyata (lokal: Flutter 3.47.2 /
Dart 3.13.2; CI: GitHub Actions `ubuntu-latest`), bukan dikarang.

Project: `07-week-7-clean-architecture/campus_notify`
Branch kerja: `ci/week13-pipeline`
Workflow: `.github/workflows/flutter-ci.yml`

---

## 1. Pemeriksaan lokal sebelum push

Codelab meminta menjalankan perintah yang sama dengan workflow sebelum push.

### 1.1 Sebelum perbaikan format

```
$ dart format --output=none --set-exit-if-changed lib test integration_test tool
Changed lib\core\providers.dart
Changed lib\data\token_store.dart
Changed lib\features\auth\data\models\auth_session_model.dart
Changed lib\features\auth\domain\entities\auth_session.dart
Changed lib\features\auth\domain\repositories\auth_repository.dart
Changed lib\features\notes\domain\entities\note.dart
Changed lib\features\notes\domain\usecases\add_note.dart
Changed lib\pages\announcement_page.dart
Changed lib\providers\fcm_provider.dart
Formatted 52 files (9 changed) in 0.45 seconds.
# exit code 1
```

Artinya step `dart format` di workflow akan **merah** pada run pertama. Sesuai
arahan codelab, yang diperbaiki adalah formatnya (`dart format .`), bukan
menghapus step dari workflow. Commit: `2632928`.

### 1.2 Sesudah perbaikan format

```
$ dart format --output=none --set-exit-if-changed lib test integration_test tool
Formatted 52 files (0 changed) in 0.35 seconds.
# exit code 0

$ flutter analyze --fatal-infos
Analyzing campus_notify...
No issues found! (ran in 5.0s)

$ flutter test --coverage
00:07 +50: All tests passed!
```

Cakupan lokal: **73,18 %** (221/302 baris) — sama dengan laporan Minggu 12.

### 1.3 Kenapa `dart format` dijalankan pada empat folder, bukan `.`

Di mesin pengembang ini, `dart format .` gagal dengan
`PathNotFoundException` karena direktori `build/` (artefak build lama, tidak
di-commit) berisi path hasil transformasi Gradle yang rusak di Windows:

```
PathNotFoundException: Directory listing failed, path = '.\build\firebase_messaging\.transforms\...'
```

Di runner CI, `build/` tidak ada karena repository di-checkout bersih, sehingga
`dart format --output=none --set-exit-if-changed .` berjalan normal — dan
terbukti lulus pada run #1 (lihat §3). Jadi perbedaan ini murni artefak lokal,
bukan masalah kode.

### 1.4 Build Android tidak bisa dijalankan lokal

```
$ flutter devices
Found 3 connected devices:
  Windows (desktop) • windows • windows-x64    • Microsoft Windows [Version 10.0.26300.9974]
  Chrome (web)      • chrome  • web-javascript • Google Chrome 158.0.8127.108
  Edge (web)        • edge    • web-javascript • Microsoft Edge 158.0.4370.61

$ flutter doctor
[!] Android toolchain - develop for Android devices
    Unable to locate Android SDK.
```

Karena itu `flutter build apk` / `flutter build appbundle` **hanya** diverifikasi
di CI. Ini alasan utama workflow minggu ini dibuat.

---

## 2. Workflow yang dipakai

`.github/workflows/flutter-ci.yml` (salinan di
[`../workflows/flutter-ci.yml`](../workflows/flutter-ci.yml)):

| Bagian | Nilai |
|:-------|:------|
| Event | `push` ke `main`, `pull_request` ke `main`, `workflow_dispatch` |
| Permission | `contents: read` |
| Concurrency | `${{ github.workflow }}-${{ github.ref }}`, `cancel-in-progress: true` |
| Runner | `ubuntu-latest` |
| Flutter | dipin `3.47.2`, `channel: stable`, `cache: true` |
| Working directory | `07-week-7-clean-architecture/campus_notify` |
| Artefak | `android-builds` (APK + AAB), `retention-days: 7`, `if-no-files-found: error` |

---

## 3. Run #1 — hijau (commit `1502e8e`, push ke `main`)

<https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47750458894>

```
Flutter CI #1 · push · main · 1502e8e
status: completed   conclusion: success
mulai 04:36:24Z     selesai 04:43:55Z     (7 m 31 s)
```

| # | Step | Hasil | Durasi |
|--:|:-----|:------|-------:|
| 1 | Set up job | success | 1 s |
| 2 | `actions/checkout@v4` | success | 2 s |
| 3 | `subosito/flutter-action@v2` | success | 40 s |
| 4 | `flutter pub get` | success | 9 s |
| 5 | `dart format` | success | < 1 s |
| 6 | `flutter analyze` | success | 15 s |
| 7 | `flutter test (dengan cakupan)` | success | 19 s |
| 8 | `flutter build apk` | success | 5 m 16 s |
| 9 | `flutter build appbundle` | success | 14 s |
| 10 | `upload artefak Android` | success | 5 s |

Artefak:

| Nama | Ukuran | Kedaluwarsa |
|:-----|-------:|:------------|
| `android-builds` | 76.981.622 byte (≈73,4 MiB) | belum (7 hari) |

Isi artefak: `app-release.apk` + `app-release.aab`, sesuai path di workflow.

---

## 4. Run #2 — merah karena test gagal (bukti kontrol)

<https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47751567195>

Branch sekali pakai `ci/week13-red-demo`, commit `a2c24b2`. Satu ekspektasi di
`test/core_format_test.dart` sengaja diubah menjadi `'10 Oktober 2026'`
(padahal helper menghasilkan `'10 Okt 2026'`), dan trigger `ci/**` ditambahkan
**hanya** di branch demo agar workflow berjalan.

```
Flutter CI #2 · push · ci/week13-red-demo · a2c24b2
status: completed   conclusion: failure
mulai 04:46:05Z     selesai 04:47:05Z     (1 m 0 s)
```

| # | Step | Hasil |
|--:|:-----|:------|
| 5 | `dart format` | success |
| 6 | `flutter analyze` | success |
| 7 | `flutter test (dengan cakupan)` | **failure** |
| 8 | `flutter build apk` | **skipped** |
| 9 | `flutter build appbundle` | **skipped** |
| 10 | `upload artefak Android` | **skipped** |

Anotasi yang dilaporkan GitHub pada job tersebut:

```
49 tests passed, 1 failed.
Process completed with exit code 1.
```

Yang dibuktikan: **kegagalan test menghentikan pipeline sebelum build**, dan
tidak ada artefak yang diunggah. Pipeline tidak "hijau palsu".

---

## 5. Run #3 — hijau setelah test dikembalikan (commit `1b3a52a`)

<https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47751772387>

```
Flutter CI #3 · push · ci/week13-red-demo · 1b3a52a
status: completed   conclusion: success
mulai 04:47:58Z     selesai 04:53:36Z     (5 m 38 s)
```

Semua step 4–10 success, artefak `android-builds` 76.981.620 byte. Branch demo
kemudian dihapus (remote dan lokal) setelah bukti diambil.

---

## 6. Run #4 — hijau di `main`, ditandai `v1.0.1` (commit `8ea2a89`)

<https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47752887219>

```
Flutter CI #4 · push · main · 8ea2a89
status: completed   conclusion: success
mulai 04:58:05Z     selesai 05:04:30Z     (6 m 25 s)
```

Run ini berjalan pada commit yang kemudian ditandai `v1.0.1`: `8ea2a89`
berisi workflow, versi `1.0.1+2`, dan laporan minggu ini. Semua step success
dan artefak `android-builds` (73,4 MB) tersedia. Tag `v1.0.1` dibuat
**setelah** run ini hijau.

### Run lanjutan setelah rilis (hanya dokumentasi)

Dua push berikutnya tidak mengubah kode aplikasi, tetapi tetap menjalankan
pipeline penuh karena `main` dipakai sebagai pemicu:

| Run | Commit | Isi commit | Hasil | Durasi |
|----:|:-------|:-----------|:------|-------:|
| [#5](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47754078536) | `5382474` | koreksi tautan run #4 + `docs/data/run-4.json` | success | 5 m 36 s |
| [#6](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47759567552) | `5c38d30` | struktur folder `.github/` + `workflows/`, snapshot `coverage` minggu 12, perbaikan satu tautan | success | 4 m 45 s |

Keduanya membuktikan pipeline tetap hijau setelah reorganisasi dokumentasi,
sekaligus menunjukkan biaya nyata menjadikan `push` ke `main` sebagai pemicu:
setiap commit dokumentasi memakai ~5 menit runner.

---

## 7. Ringkasan empat run

| Run | Commit | Branch | Hasil | Durasi | Artefak |
|----:|:-------|:-------|:------|-------:|:--------|
| [#1](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47750458894) | `1502e8e` | `main` | success | 7 m 31 s | 76.981.622 B |
| [#2](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47751567195) | `a2c24b2` | `ci/week13-red-demo` | failure | 1 m 0 s | — |
| [#3](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47751772387) | `1b3a52a` | `ci/week13-red-demo` | success | 5 m 38 s | 76.981.620 B |
| [#4](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47752887219) | `8ea2a89` | `main` | success | 6 m 25 s | 73,4 MB |

Data mentah per run (JSON hasil GitHub REST API) ada di
[`data/run-1.json`](./data/run-1.json), [`data/run-2.json`](./data/run-2.json),
[`data/run-3.json`](./data/run-3.json), [`data/run-4.json`](./data/run-4.json).

---

## 8. Catatan lingkungan

| Hal | Kondisi | Dampak |
|:----|:--------|:-------|
| Android SDK lokal | tidak terpasang | build APK/AAB hanya bisa diverifikasi di CI |
| `dart format .` lokal | gagal karena `build/` rusak | dipakai empat folder eksplisit; di CI tetap `.` dan lulus |
| `gh` CLI | belum login, `GH_TOKEN`/`GITHUB_TOKEN` kosong | PR tidak bisa dibuat; run dipicu lewat `push` ke `main` |
| Anotasi `Node.js 20 deprecated` | peringatan dari `actions/checkout@v4` | bukan kegagalan; dicatat sebagai pekerjaan lanjutan (naikkan ke versi action terbaru) |
