# Review AI — Minggu 15

## Catatan kejujuran lebih dulu

Review awal minggu ini dikerjakan oleh **agen AI** (asisten pengkodean yang
dipakai di sesi praktikum), bukan oleh mahasiswa secara manual lalu "dibantu
AI". Pembagian kerjanya:

| Tahap | Dikerjakan oleh |
|:--|:--|
| Membaca codelab + audit statis kode | agen AI |
| Mengajukan hipotesis temuan | agen AI |
| Menjalankan perintah verifikasi (`adb`, `aapt2`, `rg`, `flutter test`) | agen AI, di mesin mahasiswa |
| Memutuskan temuan mana yang diperbaiki | mahasiswa (lewat persetujuan rencana) |
| Menjalankan ulang verifikasi secara mandiri | **belum** — lihat §7 |

Karena itu, daftar hipotesis di §3 **bukan** keluaran layanan AI eksternal.
Tidak ada prompt yang dikirim ke layanan pihak ketiga; seluruh analisis
berjalan lokal. Yang penting untuk dinilai adalah apakah setiap klaim punya
bukti yang bisa dijalankan ulang — dan itu ada di `docs/data/`.

## 1. Konteks yang **tidak** dikirim ke mana pun

Meski tidak ada layanan eksternal yang dipanggil, batasan yang sama tetap
dijaga agar kebiasaan ini terbentuk:

| Data | Alasan |
|:--|:--|
| `google-services.json` | berisi `api_key` (`AIza…`) dan `mobilesdk_app_id` |
| Token FCM nyata | pengenal perangkat; di dokumen ditulis potongannya saja |
| Email pengguna | di contoh ditulis `user@contoh.test` |
| Logcat utuh | hanya potongan relevan, token sudah dipotong |

## 2. Prompt yang akan dipakai bila review diserahkan ke layanan AI

Template di bawah ini disiapkan agar bisa dipakai ulang (misalnya di Mini
Project) tanpa perlu menulis ulang batasannya:

```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter, autentikasi token Bearer, Dio, penyimpanan lokal
  (sqflite + flutter_secure_storage 11.2.0), Firebase Messaging, target
  Android API 36, Flutter 3.47.2.
Tugas: petakan potongan kode berikut ke OWASP Mobile Top 10 (2024).
Untuk setiap temuan, berikan: kategori, alasan, dampak, bukti yang perlu
  diperiksa, dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang
  API atau perilaku paket.

Kode (sudah disamarkan):
[DAPATKAN_POTONGAN_KODE_RELEVAN]
```

Sebelum mengirim: hapus token, email, URL privat, dan isi
`google-services.json`.

## 3. Hipotesis dan hasil verifikasi

| # | Hipotesis | OWASP | Verifikasi | Hasil |
|--:|:--|:--|:--|:--|
| 1 | `debugPrint` aktif di release sehingga token bocor ke logcat | M1 | `adb logcat` pada APK release: token utuh muncul 3× | ✅ benar → SEC-001 |
| 2 | Kartu token di UI ikut ter-build pada rilis | M6 | Screenshot APK release menampilkan kartu | ✅ benar → SEC-002 |
| 3 | `allowBackup` tidak dibatasi | M8/M9 | `aapt2 dump xmltree` → atribut tidak ada | ✅ benar → SEC-003 |
| 4 | Error jaringan dicetak utuh, padahal membawa header | M1 | `debugPrint('...$e')` pada `catch` | ✅ benar → SEC-006 |
| 5 | Token mock memuat email | M6 | `'mock-access-for-$trimmedEmail'` | ✅ benar → SEC-005 |
| 6 | Tidak ada obfuscation pada build release | M7 | `rg -a` menemukan nama kelas di `libapp.so` | ✅ benar → SEC-004 |
| 7 | `badCertificateCallback` permisif sebaiknya diwaspadai | M5 | `api_client.dart` memakai `Dio()` default, tidak ada adapter kustom | ✅ benar (tidak ada callback permisif) |
| 8 | Dependensi perlu diperbarui | M2 | `flutter pub outdated`: 17 paket tertahan | ✅ benar, tapi lihat K1 |
| 9 | Tambahkan `encryptedSharedPreferences: true` pada `AndroidOptions` | M9 | Sumber `flutter_secure_storage-11.2.0/lib/options/android_options.dart`: parameter **tidak ada** | ❌ ditolak → K2 |
| 10 | Pasang `FLAG_SECURE` di MainActivity | M6 | Tidak ada layar menampilkan token setelah SEC-002 | ❌ ditolak → R8 |
| 11 | Pindahkan `--dart-define` ke secret manager | M1 | `--dart-define` hanya dipakai untuk `SEND_TEST_CRASH` (boolean) | ⚠️ dikoreksi → K3 |
| 12 | Pin sertifikat API sekarang | M5 | `example-campus-api.test` tidak resolve | ⚠️ ditunda → R7 |

## 4. Koreksi dan penolakan

### K1 — "perbarui semua dependensi"

Masuk akal secara umum, salah untuk konteks ini. Flutter dipin ke 3.47.2 sejak
Minggu 13 karena 3.50.0 men-deprecate `package:flutter/material.dart` dan
`analyze --fatal-infos` gagal karena `deprecated_member_use`, bukan karena kode
project. Menaikkan dependensi memaksa naik Flutter. Keputusan: **tahan versi**,
catat sebagai R4.

### K2 — `encryptedSharedPreferences: true`

Snippet ini muncul di codelab dan di banyak dokumentasi lama, tetapi pada
`flutter_secure_storage` **11.2.0** parameter itu sudah dihapus. Konstruktor
sekarang memakai `storageCipherAlgorithm` / `keyCipherAlgorithm`, default
`AES_GCM_NoPadding`. Menyalin saran itu akan membuat kode **tidak compile**.

Verifikasi: membaca sumber paket yang benar-benar terpasang di
`%LOCALAPPDATA%\Pub\Cache\hosted\pub.dev\flutter_secure_storage-11.2.0\lib\options\android_options.dart`.
Keputusan: tidak ada perubahan — default paket sudah AES-GCM 256-bit dengan
RSA-OAEP untuk pembungkusan kunci.

Ini jenis kesalahan yang paling berbahaya: saran yang *terlihat* seperti
hardening, padahal hanya menambah kode mati atau menggagalkan build.

### K3 — "secret manager untuk base URL"

Premisnya salah: `--dart-define` di project ini hanya membawa
`SEND_TEST_CRASH` (boolean, bukan rahasia). Base URL masih hardcoded di
`api_client.dart`; itu memang perlu dipindah ke `--dart-define`, tetapi sebagai
**konfigurasi**, bukan rahasia. Nilainya tetap dapat diekstrak dari binary, dan
untuk URL itu dapat diterima.

## 5. Celah yang tidak disebut di review awal

Dua hal ditemukan saat menulis laporan, bukan saat review:

1. **Bagian CA pada SEC-003.** Review menyebut `allowBackup` dan cleartext,
   tetapi tidak menyebut bahwa tanpa `network-security-config`, CA yang
   di-install pengguna dipercaya penuh sehingga MITM lewat proxy lebih mudah.
2. **Header ikut tercetak lewat `DioException`.** Review menyebut "jangan log
   token", tetapi tidak menghubungkannya dengan fakta bahwa objek exception Dio
   membawa `requestOptions.headers`. Itu yang membuat SEC-006 lebih berat
   daripada sekadar "log berisik".

Pelajaran: review AI cenderung berhenti di pola umum. Yang menutup celah adalah
membaca kode sendiri dan menghubungkan dua fakta yang terpisah.

## 6. Checklist verifikasi (dari codelab)

| Pertanyaan | Jawaban |
|:--|:--|
| Temuan merujuk kode yang benar-benar ada? | Ya — tiap temuan punya path + baris yang dibuka sendiri |
| Ada false positive karena konteks kurang? | Ya, dua (hipotesis 9 dan 10) |
| Ada false negative? | Ya, dua (§5) |
| Rekomendasi masih berlaku untuk versi paket? | Tidak untuk hipotesis 9 (API dihapus di v11) |
| Perbaikan berpotensi risiko baru? | Ya — `allowBackup="false"` menghapus kemampuan restore pengguna; diterima dan dicatat |
| Ada test/bukti pendukung? | Ya — 57 test, logcat, dump manifest, screenshot |

## 7. Yang belum dikerjakan: verifikasi independen

Codelab menuntut mahasiswa "membaca, memverifikasi, menguji, dan menjelaskan
setiap perubahan". Karena hampir semua perintah dijalankan agen AI, langkah yang
masih terbuka adalah **menjalankan ulang verifikasi secara mandiri**. Perintah
minimum:

```bash
cd 07-week-7-clean-architecture/campus_notify
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test
flutter build apk --release --obfuscate --split-debug-info=build/symbols
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -c && adb shell am start -n com.example.campus_notify/.MainActivity
adb logcat -d -s flutter:V | findstr "token"
# harapan: TIDAK ada baris token pada build release
```

Sampai perintah itu dijalankan ulang dan hasilnya dicatat, klaim di laporan ini
berstatus "terverifikasi oleh agen, belum diverifikasi ulang oleh mahasiswa".
