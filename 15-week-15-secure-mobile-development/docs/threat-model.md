# Threat Model — Campus Notify

Lingkup: aplikasi Flutter `campus_notify` (`com.example.campus_notify`), build
`1.0.3+4`, beserta konfigurasi Android-nya. Backend (`example-campus-api.test`)
belum ada, sehingga ancaman sisi server hanya dicatat sebagai **asumsi
kontrol yang belum dapat diuji** — bukan diklaim sudah aman.

Metode: empat pertanyaan codelab (aset → pelaku → jalur serangan → kontrol),
lalu tiap baris dipetakan ke OWASP Mobile Top 10 (2024).

## 1. Aset

| # | Aset | Di mana | Klasifikasi |
|--:|:--|:--|:--|
| A1 | Access & refresh token | secure storage perangkat | Terbatas |
| A2 | Token FCM (pengenal perangkat) | memori + dikirim ke backend | Konfidensial |
| A3 | Email & kata sandi saat login | field input, memori | Terbatas |
| A4 | Isi catatan pengguna | SQLite lokal (`sqflite`) | Konfidensial |
| A5 | API key Firebase | `google-services.json` (di repo) | Internal |
| A6 | Keystore penandatanganan rilis | *belum ada* | Terbatas |
| A7 | Reputasi institusi (notifikasi palsu) | kanal FCM | Publik |

## 2. Pelaku dan jalur serangan

| Pelaku | Akses | Jalur |
|:--|:--|:--|
| Penyerang dengan akses fisik singkat | perangkat tidak terkunci | layar, notifikasi, clipboard |
| Penyerang dengan perangkat ter-root / backup | filesystem aplikasi | `shared_prefs`, SQLite, cache |
| Penyerang di jaringan publik | Wi-Fi kafe, captive portal | MITM, sertifikat palsu, downgrade ke HTTP |
| Pembaca log | `adb logcat`, laporan bug | log debug yang bocor |
| Pembaca repository | GitHub publik | `google-services.json`, riwayat Git |
| Pihak ketiga rantai pasok | pub.dev, GitHub Actions | paket usang, tag action yang bisa dipindah |

## 3. Tabel ancaman

Skala: Kemungkinan (K) dan Dampak (D) = Rendah / Sedang / Tinggi.
Severity = kombinasi keduanya, bukan rata-rata.

| ID | Aset | Ancaman | OWASP | K | D | Severity awal | Kontrol |
|:--|:--|:--|:--|:--|:--|:--|:--|
| T1 | A1, A2 | Token tertulis utuh ke logcat pada build release | M1, M6 | Tinggi | Tinggi | **Tinggi** | log hanya di `kDebugMode`, nilai disamarkan |
| T2 | A2 | Token FCM tampil di UI build rilis | M6 | Tinggi | Sedang | **Tinggi** | kartu debug dibatasi `kDebugMode` |
| T3 | A1, A4 | Data aplikasi ikut `adb backup` | M8, M9 | Sedang | Tinggi | **Tinggi** | `allowBackup="false"` |
| T4 | A1, A4 | MITM dengan CA yang di-install penyerang | M5 | Sedang | Tinggi | **Tinggi** | `networkSecurityConfig` hanya CA sistem, cleartext ditolak |
| T5 | seluruh kode | Binary dibongkar untuk memahami alur & mengambil string | M7 | Sedang | Sedang | Sedang | `--obfuscate --split-debug-info` |
| T6 | A3 | Token mock memuat email, jadi identitas ikut tersimpan | M6 | Tinggi | Sedang | **Tinggi** | token opak tanpa `@` |
| T7 | A5 | API key Firebase ter-commit dan dapat dipakai pihak lain | M1 | Tinggi | Sedang | **Tinggi** | **belum dimitigasi** — lihat risk register R1 |
| T8 | A6 | Rilis ditandatangani debug keystore | M8 | Tinggi | Tinggi | **Tinggi** | **belum dimitigasi** — R2 |
| T9 | A1 | `DioException` dicetak utuh: URL + header `Authorization` | M1 | Sedang | Tinggi | **Tinggi** | log hanya `e.runtimeType` |
| T10 | A1 | Token tidak dicabut di server saat logout | M3 | Sedang | Tinggi | **Tinggi** | **tidak dapat diuji** — backend belum ada, R3 |
| T11 | dependensi | Paket usang / action dipin per tag | M2 | Sedang | Sedang | Sedang | 17 paket sengaja ditahan; R4 |
| T12 | A7 | Notifikasi FCM palsu bila server key bocor | M3 | Rendah | Tinggi | Sedang | di luar kendali klien; R5 |
| T13 | A3, A4 | Kata sandi / isi catatan ikut Analytics atau Crashlytics | M6 | Rendah | Tinggi | Sedang | hanya `screen_name` dikirim; non-fatal uji pakai pesan tetap |
| T14 | A1 | Token disalin ke clipboard / screenshot | M6 | Rendah | Sedang | Rendah | tidak ada fitur salin; `FLAG_SECURE` belum dipasang (R6) |

## 4. Yang **tidak** masuk lingkup

- Otorisasi server, rate limiting, audit log — tidak ada backend untuk diuji.
- Certificate pinning — mem-pin `example-campus-api.test` yang tidak pernah
  resolve hanya akan membuktikan bahwa pinning *memutus* koneksi, bukan bahwa
  ia melindungi sesuatu. Ditunda sampai ada host nyata (R7).
- iOS — project belum pernah dibangun untuk iOS di mesin ini.
- Uji perangkat ter-root — perangkat uji tidak bisa di-root (`adb root` ditolak,
  `run-as` gagal dengan `setegid(AID_PACKAGE_INFO) failed`).

## 5. Kesimpulan prioritas

Urutan penanganan mengikuti severity × kemudahan perbaikan:

1. T1, T2, T9 — kebocoran lewat log dan UI. Murah diperbaiki, dampak langsung.
2. T3, T4 — konfigurasi platform. Satu berkas manifest + satu berkas XML.
3. T6 — kualitas token mock. Satu ekspresi.
4. T5 — obfuscation. Satu flag build.
5. T7, T8, T10 — butuh keputusan pemilik project (console Google Cloud, akun
   Play, backend). Diterima sebagai risiko sisa dengan justifikasi tertulis.
