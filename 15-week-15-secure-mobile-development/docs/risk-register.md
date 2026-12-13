# Risk Register — Campus Notify 1.0.3+4

Register ini mencatat **risiko sisa**: yang tidak diperbaiki minggu ini, beserta
keputusan sadar untuk menerimanya. Risiko yang sudah diperbaiki ada di
`security-review.md`.

Skala: Kemungkinan (K), Dampak (D) = Rendah / Sedang / Tinggi.
Pemilik: siapa yang bisa menutup risiko ini.

| ID | Risiko | K | D | Level | Pemilik | Keputusan | Alasan | Pemicu untuk ditinjau ulang |
|:--|:--|:--|:--|:--|:--|:--|:--|:--|
| R1 | API key Firebase (`AIza…`) ada di repo publik dan riwayat Git | Tinggi | Sedang | **Tinggi** | pemilik project | **Diterima** | Mitigasi butuh Google Cloud Console (restrict key per package + SHA-1). Tanpa itu, perbaikan lain hanya kosmetik: menghapus berkas tidak menghapus riwayat. | Sebelum aplikasi dipakai pengguna nyata |
| R2 | Rilis ditandatangani debug keystore | Tinggi | Tinggi | **Tinggi** | pemilik project | **Diterima** | Keystore rilis adalah keputusan kepemilikan, bukan keputusan kode. Artefak saat ini hanya untuk tester sendiri. | Sebelum unggah ke Play Store / distribusi ke tester luar |
| R3 | Logout hanya menghapus token lokal; sesi server tetap hidup | Sedang | Tinggi | **Tinggi** | backend | **Diterima sementara** | `example-campus-api.test` tidak ada, jadi tidak ada endpoint revoke untuk dipanggil maupun diuji. | Begitu backend nyata tersedia |
| R4 | 17 dependensi tertahan versi lama | Sedang | Sedang | Sedang | pemilik project | **Diterima** | Flutter 3.47.2 dipin (Minggu 13). Menaikkan dependensi memaksa naik Flutter, yang memunculkan `deprecated_member_use` pada `flutter/material.dart` dan menggagalkan `analyze --fatal-infos`. | Saat plugin Firebase mendukung Built-in Kotlin |
| R5 | Notifikasi FCM palsu bila server key bocor | Rendah | Tinggi | Sedang | backend | **Diterima** | Sepenuhnya di luar kendali klien. Klien hanya menerima pesan; tidak ada cara membedakan asalnya. | Bila ada laporan notifikasi aneh dari pengguna |
| R6 | Enkripsi secure storage belum dibuktikan di perangkat | Sedang | Sedang | Sedang | pemilik project | **Diterima** | Perangkat uji menolak `run-as` (`setegid(AID_PACKAGE_INFO) failed`) dan `adb root`; tidak ada AVD di mesin ini. Yang terbukti hanya batas kode (mock kanal di unit test). | Tersedia emulator/AVD atau perangkat yang mengizinkan `run-as` |
| R7 | Certificate pinning belum dipasang | Sedang | Tinggi | **Tinggi** | pemilik project | **Ditunda** | Mem-pin `example-campus-api.test` yang tidak pernah resolve hanya membuktikan pinning memutus koneksi, bukan bahwa ia melindungi. Memasangnya sekarang menghasilkan build yang tidak bisa menghubungi apa pun. | Begitu ada domain API nyata + rencana rotasi sertifikat |
| R8 | `FLAG_SECURE` belum dipasang | Rendah | Sedang | Rendah | pemilik project | **Diterima** | Tidak ada layar yang menampilkan token, kata sandi, atau data pribadi setelah SEC-002 diperbaiki. Catatan bersifat teks biasa, bukan data terbatas. | Bila aplikasi mulai menampilkan data akademik/transaksi |
| R9 | `google-services.json` disuntikkan lewat secret, bukan di-commit | — | — | — | pemilik project | **Tidak dikerjakan** | Berbeda dari R1: menyuntikkan lewat secret menghilangkan kemudahan build lokal dan tidak memitigasi key yang sudah bocor di riwayat. Nilainya harus dirotasi lebih dulu, kalau tidak, tidak ada gunanya. | Setelah R1 ditutup |

## Risiko yang **ditutup** minggu ini

| ID | Risiko | Bukti |
|:--|:--|:--|
| SEC-001 | Token FCM di logcat release | `docs/data/after-logcat-token.txt` |
| SEC-002 | Kartu token di UI rilis | `screenshots/02-*`, `screenshots/03-*` |
| SEC-003 | `allowBackup`, cleartext, CA | `docs/data/manifest-after.txt` |
| SEC-004 | Tanpa obfuscation | `docs/data/obfuscation-before-after.txt` |
| SEC-005 | Token mock memuat email | `test/security_hardening_test.dart` |
| SEC-006 | `DioException` utuh di log | `docs/data/after-logcat-token.txt` |

## Keputusan yang paling sulit

**R7 (pinning) sengaja tidak dikerjakan.** Codelab menempatkan pinning sebagai
kontrol utama komunikasi, dan menggoda untuk sekadar menyalin contohnya. Tapi
pinning yang dipasang pada host yang tidak ada akan membuat aplikasi menolak
semua koneksi — kegagalan yang tampak seperti "keamanan berhasil" padahal hanya
mematikan jaringan. Menambahkan kode yang tidak bisa diverifikasi lebih buruk
daripada mencatat bahwa kontrol ini belum ada.

**R1 dan R2 diterima meski levelnya Tinggi.** Keduanya tidak bisa ditutup dari
dalam repository: satu butuh akses Google Cloud Console, satu butuh kepemilikan
keystore. Menerimanya secara tertulis lebih jujur daripada menambal manifest
lalu menyebut aplikasi "aman".

## Refleksi

- **Risiko paling berdampak:** R2. Signing debug membuat seluruh artefak tidak
  dapat dipercaya asalnya — semua kontrol lain menjadi tidak berarti bila APK
  bisa diganti siapa pun yang memegang kunci debug.
- **Kontrol yang gagal/absen:** pencabutan token di server (R3) dan pinning
  (R7). Keduanya berakar pada satu hal: tidak ada backend nyata. Ini
  menunjukkan bahwa sebagian besar keamanan aplikasi mobile memang bukan
  pekerjaan klien.
- **Risiko yang diterima:** R4, R6, R8 — semuanya berbiaya rendah dan
  dampaknya terbatas pada konteks praktikum.
