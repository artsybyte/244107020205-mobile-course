# Minggu 13 — CI/CD dan Otomatisasi

Codelab: <https://jti-polinema.github.io/flutter-codelab/13-minggu-13-ci-cd-automation/>

Project yang dipipelinekan: `07-week-7-clean-architecture/campus_notify`
Workflow: [`.github/workflows/flutter-ci.yml`](../.github/workflows/flutter-ci.yml)
Versi rilis: **`1.0.1+2`**, tag **`v1.0.1`**

Minggu ini menambahkan satu pipeline GitHub Actions yang menjalankan format,
analisis statis, test, build APK, build AAB, lalu menyimpan keduanya sebagai
artefak. Pipeline sudah dijalankan sungguhan: **3 run** — satu hijau, satu merah
karena test sengaja dirusak, satu hijau lagi setelah dikembalikan.

---

## 1. Ringkasan hasil

| Yang diminta codelab | Bukti |
|:---------------------|:------|
| Workflow CI dengan format, analisis, test | [run #1](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47750458894) — 3 step hijau |
| Build APK + AAB disimpan sebagai artefak | artefak `android-builds`, 76.981.622 byte |
| Dijalankan lewat PR/push ke branch utama, sertakan bukti + commit | run #1 pada `main` @ `1502e8e`; run #2/#3 di branch demo |
| Dokumentasi versi, pemeriksaan, risiko keamanan | §5, §6, §7 |

| Pemeriksaan lokal | Hasil |
|:------------------|:------|
| `dart format --set-exit-if-changed` | `Formatted 52 files (0 changed)` |
| `flutter analyze --fatal-infos` | `No issues found!` |
| `flutter test --coverage` | `+50: All tests passed!`, cakupan **73,18 %** |
| `flutter build apk` / `appbundle` | **tidak bisa lokal** (Android SDK tidak terpasang) |

---

## 2. Alur pipeline

```
commit / PR
   │
   ├─ checkout
   ├─ setup Flutter 3.47.2 (+ cache)
   ├─ flutter pub get --enforce-lockfile
   ├─ dart format --set-exit-if-changed .      ← gaya kode
   ├─ flutter analyze --fatal-infos            ← kesalahan statis
   ├─ flutter test --coverage                  ← 50 test perilaku
   ├─ flutter build apk --release              ← artefak internal
   ├─ flutter build appbundle --release        ← artefak Play Store
   └─ upload-artifact "android-builds" (7 hari)
```

Urutannya sengaja menaruh pemeriksaan murah di depan: kalau format gagal,
build 5 menit tidak perlu dijalankan. Run #2 membuktikan ini bekerja — job
berhenti dalam 1 menit dan step build **skipped**.

---

## 3. Isi workflow dan keputusan teknisnya

```yaml
name: Flutter CI
on:
  push: { branches: [main] }
  pull_request: { branches: [main] }
  workflow_dispatch:
permissions:
  contents: read
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: true
```

Empat hal yang berbeda dari contoh codelab, semuanya karena bentuk repo ini:

| Keputusan | Alasan |
|:----------|:-------|
| `defaults.run.working-directory: 07-week-7-clean-architecture/campus_notify` | Repo berisi banyak project per minggu dan **tidak punya `pubspec.yaml` di root**. Tanpa ini semua step akan gagal. |
| Path artefak ditulis lengkap dari root repo | `upload-artifact` **tidak** mengikuti `working-directory`. Kalau ditulis `build/app/outputs/...`, `if-no-files-found: error` akan menggagalkan job meski build sukses. |
| `flutter-version: 3.47.2` (dipin) | `stable` sekarang 3.50.0 yang men-deprecate `package:flutter/material.dart`; `flutter analyze --fatal-infos` akan merah karena `deprecated_member_use`, bukan karena kode project ini. |
| `flutter pub get --enforce-lockfile` | Memastikan CI memakai versi dependensi yang sama dengan `pubspec.lock`, bukan resolve ulang. |

`permissions: contents: read` dipakai karena job ini hanya membaca kode —
tidak ada langkah yang butuh menulis ke repository, issue, atau package.

`concurrency` dengan `cancel-in-progress: true` mencegah dua push beruntun
menjalankan dua build Android sekaligus untuk ref yang sama.

---

## 4. Bukti run

| Run | Commit | Branch | Hasil | Durasi | Artefak |
|----:|:-------|:-------|:------|-------:|:--------|
| [#1](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47750458894) | `1502e8e` | `main` | ✅ success | 7 m 31 s | 76.981.622 B |
| [#2](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47751567195) | `a2c24b2` | `ci/week13-red-demo` | ❌ failure | 1 m 0 s | — |
| [#3](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47751772387) | `1b3a52a` | `ci/week13-red-demo` | ✅ success | 5 m 38 s | 76.981.620 B |
| [#4](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47752887219) | `8ea2a89` | `main` | ✅ success | 6 m 25 s | 73,4 MB |

Run #4 adalah run pada commit yang **ditandai `v1.0.1`**: `8ea2a89` berisi
workflow, versi `1.0.1+2`, dan laporan ini. Perbaikan dokumentasi setelah tag
tidak mengubah kode maupun artefak.

Dua push dokumentasi berikutnya juga hijau: [#5](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47754078536)
(`5382474`, 5 m 36 s) dan [#6](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/47759567552)
(`5c38d30`, 4 m 45 s, commit yang merapikan struktur folder laporan).

Run #1, step demi step:

| Step | Hasil | Durasi |
|:-----|:------|-------:|
| `flutter pub get` | success | 9 s |
| `dart format` | success | < 1 s |
| `flutter analyze` | success | 15 s |
| `flutter test (dengan cakupan)` | success | 19 s |
| `flutter build apk` | success | 5 m 16 s |
| `flutter build appbundle` | success | 14 s |
| `upload artefak Android` | success | 5 s |

Artefak `android-builds` berisi `app-release.apk` dan `app-release.aab`,
disimpan 7 hari, dan bisa diunduh dari halaman run pada tab **Actions**.
Data mentah tiap run ada di [`docs/data/`](./docs/data/).

### Bukti bahwa kegagalan test benar-benar menggagalkan pipeline

Pada branch sekali pakai `ci/week13-red-demo`, satu ekspektasi di
`test/core_format_test.dart` sengaja diubah (`'10 Oktober 2026'` sementara
helper menghasilkan `'10 Okt 2026'`). Hasilnya run #2:

```
flutter test (dengan cakupan)   failure
flutter build apk               skipped
flutter build appbundle         skipped
upload artefak Android          skipped
```

Anotasi GitHub: `49 tests passed, 1 failed.` Setelah test dikembalikan, run #3
hijau. Branch demo lalu dihapus; `main` tidak pernah menerima commit rusak.

---

## 5. Versioning

| Item | Nilai | Alasan |
|:-----|:------|:-------|
| Sebelum | `1.0.0+1` | sejak Minggu 6 |
| Sesudah | `1.0.1+2` | patch: perbaikan pesan error NotesPage (Minggu 12) + optimasi performa (Minggu 11), tanpa fitur/API baru |
| Tag | `v1.0.1` | menunjuk `8ea2a89`, commit yang lolos run #4 |

Semantic versioning dipakai apa adanya: `1.0.1` menandakan hanya perbaikan,
`+2` adalah build number yang **wajib** naik setiap artefak baru diunggah
(Google Play menolak build number yang sama). Tag dibuat **setelah** run hijau,
bukan sebelum, supaya tag selalu menunjuk commit yang terbukti lolos.

Rencana berikutnya: `1.1.0+3` bila ada fitur baru (mis. pencarian lanjutan
atau AI chat yang sudah ada di `develop` tapi belum masuk rilis ini).

---

## 6. Pemeriksaan yang dijalankan

| Pemeriksaan | Perintah | Cakupan |
|:------------|:---------|:--------|
| Format | `dart format --output=none --set-exit-if-changed .` | seluruh project |
| Analisis | `flutter analyze --fatal-infos` | info level pun menggagalkan build |
| Test | `flutter test --coverage` | 50 test (unit + widget), cakupan 73,18 % |
| Build APK | `flutter build apk --release` | artefak instalasi/uji internal |
| Build AAB | `flutter build appbundle --release` | artefak distribusi Play Store |
| Artefak | `actions/upload-artifact@v4` | gagal bila berkas tidak ditemukan |

Yang **belum** dijalankan dan sebaiknya ditambahkan nanti: integration test
(Minggu 12 belum bisa jalan di mesin ini), `flutter build web`, dan pemeriksaan
lisensi dependensi.

---

## 7. Risiko keamanan yang belum ditangani

Ini bagian yang paling penting untuk jujur. Semua poin di bawah **masih ada**
di repository saat laporan ini ditulis.

| # | Risiko | Kondisi sekarang | Dampak | Perbaikan yang disarankan |
|--:|:-------|:-----------------|:-------|:--------------------------|
| 1 | **API key Firebase ter-commit** | `android/app/google-services.json` berisi `api_key` (`AIza…`) dan masuk repository publik | Key bisa disalahgunakan untuk memanggil layanan Firebase yang tidak dibatasi | Batasi key di Google Cloud Console (restriction per package + SHA-1, API yang diizinkan), atau suntikkan `google-services.json` lewat secret saat build |
| 2 | **Release ditandatangani debug keystore** | `android/app/build.gradle.kts`: `signingConfig = signingConfigs.getByName("debug")` | APK/AAB tidak layak distribusi; tidak bisa diunggah ke Play Store | Buat keystore rilis, simpan sebagai base64 di Actions Secrets, decode hanya di workflow rilis (bukan PR) |
| 3 | **Action dipin per tag, bukan commit SHA** | `actions/checkout@v4`, `upload-artifact@v4`, `subosito/flutter-action@v2` | Tag bisa dipindahkan pemilik action (supply-chain) | Pin ke SHA lengkap, perbarui lewat Dependabot |
| 4 | **Artefak dapat diunduh siapa pun yang punya akses repo** | Repo publik → artefak publik selama 7 hari | APK bisa dianalisis siapa pun; tidak ada data sensitif di dalamnya saat ini, tapi jangan tambahkan `--dart-define` berisi rahasia | Turunkan `retention-days`, atau batasi akses repo |
| 5 | **`--dart-define` bukan tempat rahasia** | Belum dipakai, tapi mudah tergoda | Nilai `--dart-define` bisa diekstrak dari APK | Gunakan hanya untuk konfigurasi publik (URL API, nama environment) |
| 6 | **`contents: read` sudah minimum, tapi `workflow_dispatch` terbuka** | Siapa pun dengan akses tulis bisa memicu run | Biaya menit Actions | Batasi collaborator; pantau pemakaian menit |
| 7 | **`gh`/token tidak tersedia di mesin ini** | Run dipicu lewat push ke `main`, bukan PR | Tidak ada review sebelum merge | Aktifkan branch protection: wajib PR + status check hijau |

Catatan: **tidak ada** password, token privat, atau keystore yang dimasukkan
minggu ini. `google-services.json` sudah ada sejak Minggu 6 dan bukan
ditambahkan sekarang — tetap dicatat karena relevan dengan pipeline.

---

## 8. Penyimpangan dari codelab (dan alasannya)

1. **Nama file `flutter-ci.yml`** sesuai codelab, dan diletakkan di
   `.github/workflows/` di root repo — bukan di dalam folder project, karena
   GitHub hanya membaca dari root. Project yang dibangun ditentukan lewat
   `working-directory`.
2. **Trigger `pull_request` ke `main` belum pernah terpakai** karena `gh` belum
   login di mesin ini; semua bukti berasal dari event `push`. Konfigurasinya
   tetap ada dan akan bekerja saat PR dibuat.
3. **`dart format .` dijalankan pada 4 folder secara lokal** (bukan `.`) karena
   direktori `build/` lokal rusak; di CI perintahnya tetap `.` dan lulus.
4. **Workflow lama `ci.yml` dibiarkan.** Menghapusnya akan mengubah riwayat
   Minggu 5–12 dan menghilangkan job `week5_offline_notes`. Konsekuensinya ada
   dua workflow yang berjalan pada PR ke `main`; keduanya komplementer
   (`ci.yml` = gerbang cepat tanpa build, `flutter-ci.yml` = gerbang lengkap
   dengan artefak).
5. **Run merah dibuat di branch sekali pakai**, bukan dengan sengaja merusak
   `main`. Tujuannya sama (membuktikan pipeline bisa gagal), risikonya nol.

---

## 9. Struktur folder

```text
13-week-13-ci-cd-automation/
├── README.md                  # laporan ini
├── .github/
│   └── README.md              # peta isi .github/ di root repo
├── workflows/
│   ├── flutter-ci.yml         # salinan workflow (tidak dieksekusi GitHub)
│   └── README.md              # pemetaan ke .github/workflows/flutter-ci.yml
├── docs/
│   ├── verifikasi.md          # keluaran mentah lokal + CI
│   └── data/
│       ├── run-1.json         # run hijau di main
│       ├── run-2.json         # run merah (test sengaja dirusak)
│       ├── run-3.json         # run hijau setelah dikembalikan
│       └── run-4.json         # run hijau penutup di main (tag v1.0.1)
└── screenshots/               # menyusul
```

`screenshots/` belum diisi. Yang direncanakan: halaman ringkasan run #1, #2,
dan #4, serta isi artefak `android-builds`.


---

## 10. Refleksi

### 1) Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?

Step `dart format` langsung menangkap 9 berkas yang tidak pernah diformat sejak
Minggu 7 — masalah yang lolos dari `flutter analyze` selama enam minggu karena
format bukan pelanggaran lint. Begitu step itu ada, gaya kode jadi konsisten
tanpa perlu diingat manual. Yang lebih penting: pipeline menangkap **regresi
test** secara otomatis. Pada run #2, satu ekspektasi yang salah membuat job
berhenti sebelum build, jadi APK cacat tidak pernah dihasilkan.

### 2) Informasi apa yang Anda butuhkan untuk menyelidiki build yang gagal?

Dari pengalaman tiga run ini, urutan yang saya pakai: (a) step mana yang merah
dan apakah step berikutnya `skipped` (menunjukkan kegagalan awal, bukan
kegagalan berantai), (b) anotasi job — GitHub memberi `49 tests passed, 1
failed` yang langsung menunjuk jenis masalahnya, (c) log lengkap step tersebut
(nama test + baris `expect` yang gagal), (d) commit SHA dan versi Flutter yang
dipakai. Untuk kegagalan build Android, yang paling sering dibutuhkan justru
log Gradle di sekitar baris `FAILURE: Build failed`, ditambah informasi
lingkungan (JDK, AGP, Gradle) karena runner bisa berbeda dari mesin lokal.

### 3) Bagian mana yang masih perlu persetujuan atau pemeriksaan manual sebelum rilis?

Empat hal, dan semuanya **belum** otomatis: (a) **signing** — release masih
memakai debug keystore, jadi artefak belum layak Play Store; (b) **uji di
perangkat nyata** — build sukses tidak membuktikan notifikasi FCM, SQLite, dan
penyimpanan token berjalan di Android; (c) **versi dan catatan rilis** — naik
`version` dan membuat tag masih manual, termasuk memastikan tag menunjuk commit
yang lolos CI; (d) **persetujuan keamanan** — pembatasan API key Firebase dan
pengelolaan keystore perlu keputusan pemilik project, bukan sesuatu yang pantas
diubah otomatis oleh pipeline. Workflow ini sengaja berhenti di "artefak siap
ditinjau", belum "rilis otomatis".
