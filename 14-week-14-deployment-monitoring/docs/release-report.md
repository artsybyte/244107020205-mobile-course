# Laporan Rilis Beta — 1.0.2+3

| Field | Nilai |
|:--|:--|
| Aplikasi | Campus Notify (`com.example.campus_notify`) |
| Versi / build | `1.0.2+3` (versionName `1.0.2`, versionCode `3`) |
| Commit | `00cd9f9` — `feat(week14): beta 1.0.2+3 dengan Crashlytics dan Analytics` |
| Tag | `v1.0.2` → `00cd9f9` |
| CI | run [#8](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/49119651785) — success, 5 m 49 s |
| Tanggal rilis | 13 Desember 2026 |
| Kanal | Firebase App Distribution (project `campus-notify-20`) |
| Release ID | `48pcani0lvsn0` |
| Tester | `martaprama@gmail.com` |
| Perangkat uji | SM S908E, Android 9 (API 28), `localhost:5555` |

## Artefak

| Artefak | Ukuran | SHA-256 |
|:--|--:|:--|
| `app-release.aab` | 53.959.572 B | `6FC464C66F3FAC166DF7745E858DB48FAEA32C2544E4CBA7FF53E91CBE469C61` |
| `app-release.apk` | 51,6 MB | `AB5F864AFFC1351E55D039734FA4994BBC88B123619033311249f24528A1B487` |

APK inilah yang diunggah ke App Distribution (hash cocok dengan URL unduhan
Firebase) dan yang dipasang di perangkat. AAB tidak bisa diunggah — lihat
"Kendala distribusi".

## Hasil pemeriksaan sebelum rilis

| Pemeriksaan | Hasil |
|:--|:--|
| `dart format --output=none --set-exit-if-changed` | 52 berkas, 0 berubah |
| `flutter analyze --fatal-infos` | `No issues found!` |
| `flutter test --coverage` | 50 test lulus |
| `flutter build appbundle --release` | sukses, 384 s |
| `flutter build apk --release` | sukses, 45 s |

## Distribusi

```
+  uploaded new release 1.0.2 (3) successfully!
+  distributed to testers/groups successfully
```

Tautan tester:
<https://appdistribution.firebase.google.com/testerapps/1:910636541724:android:369f77862f5e28f4fcfcd9/releases/48pcani0lvsn0>

Catatan rilis yang dikirim: "Beta 1.0.2+3 - Crashlytics + Analytics aktif,
tanpa perubahan fitur."

### Kendala distribusi

AAB ditolak:

```
Failed to upload release. There's been an error uploading your app bundle.
Your Firebase project needs to be connected to your Google Play developer account.
```

Penyebab: App Distribution hanya menerima AAB bila project Firebase tertaut ke
akun Play Developer. Tidak ada akun Play Developer pada praktikum ini. Solusi:
unggah APK. Keduanya dibangun dari commit yang sama.

## Hasil uji di perangkat

| # | Langkah | Hasil diharapkan | Hasil aktual | Status |
|--:|:--|:--|:--|:--|
| 1 | Buka aplikasi dari cold start | Beranda tampil tanpa crash | Beranda tampil | lolos |
| 2 | Lihat daftar pengumuman | 3 pengumuman, tanggal terformat | sesuai | lolos |
| 3 | Tunggu token FCM | Token muncul di kartu debug | `fC3b0FkfS2Oa0…` | lolos |
| 4 | Buka halaman Catatan | Keadaan kosong tampil | "Belum ada catatan." | lolos |
| 5 | Kirim token ke backend | POST `/devices` sukses | `Failed host lookup: 'example-campus-api.test'` | **gagal** |

Bukti: `screenshots/01-login.png`, `screenshots/02-notes.png`.

## Temuan

### T-1 — Backend belum ada (severity: tinggi untuk fungsionalitas, bukan regresi)

`lib/data/api_client.dart` memakai `baseUrl: 'https://example-campus-api.test'`,
host contoh yang tidak pernah resolve. Akibatnya login, sinkronisasi catatan,
dan registrasi token perangkat tidak bisa diuji ujung-ke-ujung.

- Dampak: tiga alur data tidak punya bukti jalan di perangkat.
- Bukan regresi: konfigurasi ini sudah ada sejak Minggu 4.
- Tindak lanjut: ganti dengan URL backend nyata atau mock server; setelah itu
  rilis ulang sebagai `1.0.3+4`.

### T-2 — Release ditandatangani debug keystore (severity: tinggi)

`android/app/build.gradle.kts` masih `signingConfig = signingConfigs.getByName("debug")`.
Artefak tidak bisa diunggah ke Play Store dan tidak bisa diverifikasi asalnya.

- Dampak: tidak layak distribusi di luar tester yang sudah mengenal pemilik.
- Tindak lanjut: buat keystore rilis, simpan sebagai secret, decode hanya di
  workflow rilis.

### T-3 — Peringatan KGP pada plugin Firebase (severity: sedang, terjadwal)

```
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP):
firebase_analytics, firebase_core, firebase_crashlytics
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.
```

- Dampak: build akan gagal pada Flutter berikutnya bila plugin belum migrasi.
- Tindak lanjut: pantau rilis plugin Firebase; jangan naikkan versi Flutter
  sebelum plugin mendukung Built-in Kotlin.

### T-4 — Dashboard Crashlytics belum diperiksa manual (severity: rendah)

Sisi klien terbukti mengantrekan laporan (`log non-fatal event to persistence`,
`Automatic data collection is enabled. Allowing upload.`), tetapi tampilan
dashboard belum dibuka karena butuh login console.

- Dampak: tidak ada konfirmasi sisi server bahwa laporan diterima.
- Tindak lanjut: buka console, cari issue `StateError: uji non-fatal minggu 14`
  dengan versi `1.0.2 (3)`.

## Dampak

| Siapa | Dampak |
|:--|:--|
| Pengguna akhir | belum ada — belum ada distribusi publik |
| Tester (1 orang) | bisa memakai beranda, pengumuman, catatan lokal; alur jaringan gagal |
| Pemilik project | punya jalur telemetri yang terbukti, siap dipakai untuk bug nyata |

## Keputusan

**Lanjutkan ke satu tester, tahan perluasan.**

Dasar: tidak ada crash pada alur yang bisa diuji; telemetri terbukti sampai
antrean upload sehingga bug tester akan punya stack trace; satu kegagalan
diketahui penyebabnya dan tidak berdampak pada pengguna.

Penahan perluasan: signing debug (T-2), cakupan perangkat hanya satu
(Android 9), dan dashboard belum dikonfirmasi (T-4).

## Langkah berikutnya

1. Buat keystore rilis + workflow rilis terpisah (T-2). **Prasyarat perluasan.**
2. Ganti `baseUrl` dengan backend nyata atau mock, lalu uji ulang alur jaringan
   (T-1).
3. Buka dashboard Crashlytics, konfirmasi issue `1.0.2 (3)`, simpan tangkapan
   layar ke `screenshots/` (T-4).
4. Uji pada minimal satu perangkat lain (Android 12+).
5. Pantau migrasi plugin Firebase ke Built-in Kotlin sebelum naik Flutter (T-3).
6. Naikkan ke `1.0.3+4` setelah T-1 dan T-2 selesai.
