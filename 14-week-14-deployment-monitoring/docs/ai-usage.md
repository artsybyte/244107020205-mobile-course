# Penggunaan AI — Minggu 14

## Ringkasan

AI dipakai untuk **dua hal** minggu ini: menulis dokumentasi dan memeriksa
penempatan handler Crashlytics. Semua saran diverifikasi dengan menjalankan
perintah sungguhan, bukan diterima apa adanya. Tidak ada log mentah yang
dikirim ke AI.

## 1. Konteks yang dikirim

Yang **dikirim**: potongan kode project sendiri (`main.dart`, `pubspec.yaml`,
`build.gradle.kts`), pesan error build/distribusi, dan nama perintah.

Yang **tidak dikirim**:

| Data | Alasan |
|:--|:--|
| `google-services.json` utuh | berisi `api_key` (`AIza…`) dan `mobilesdk_app_id` |
| Token FCM `fC3b0FkfS2Oa0…` | pengenal perangkat; sudah dipotong 12 karakter di UI |
| Stack trace dengan URL/header | `DioException` bisa memuat URL + `Authorization` |
| Email tester | identitas pribadi |
| Hash APK penuh | bukan rahasia, tapi tidak perlu untuk pertanyaan teknis |

Log yang dikirim disamarkan lebih dulu: token → `fC3b0…`, email →
`<tester>`, project ID → `campus-notify-20` (ID publik, aman).

## 2. Pertanyaan dan hasil

### Pertanyaan 1 — penempatan handler

> "Di mana sebaiknya `FlutterError.onError` dan
> `PlatformDispatcher.instance.onError` dipasang kalau `Firebase.initializeApp()`
> sengaja ditunda sampai frame pertama tampil?"

**Saran AI:** pasang setelah `await Firebase.initializeApp()` selesai, karena
`FirebaseCrashlytics.instance` akan menembak platform channel yang belum
terdaftar bila dipanggil lebih awal. Alternatif yang disarankan: pasang
sebelum `runApp` dan pindahkan init Firebase kembali ke `main()`.

**Verifikasi:** alternatif ditolak karena membatalkan optimasi startup Minggu 11
(firebase_core menambah ±300 ms ke frame pertama). Saran pertama diterapkan di
`lib/main.dart` dan diverifikasi lewat logcat: `Initializing Firebase Crashlytics
20.1.1` muncul **sebelum** `log non-fatal event to persistence`, artinya handler
memang aktif setelah SDK siap.

### Pertanyaan 2 — kegagalan unggah AAB

> "App Distribution menolak AAB dengan pesan 'Your Firebase project needs to be
> connected to your Google Play developer account'. Apa alternatifnya?"

**Saran AI:** (a) tautkan project ke Play Console, (b) unggah APK, (c) pakai
`firebase appdistribution:distribute` dengan APK dari build yang sama.

**Verifikasi:** (a) tidak mungkin tanpa akun Play Developer; (b) dan (c)
dijalankan. Hash APK lokal `ab5f864a…` sama dengan hash binary di URL unduhan
Firebase, membuktikan yang terunggah memang artefak yang sama dengan yang diuji.
Saran AI di sini benar dan cocok dengan dokumentasi Firebase.

### Pertanyaan 3 — event Analytics

> "Apakah `logEvent` dengan `screen_name` sebagai parameter sudah cukup
> non-sensitif, atau ada field yang tanpa sadar terkirim otomatis?"

**Saran AI:** `firebase_analytics` otomatis mengirim `app_version`,
`os_version`, dan `device_model` — bukan data pribadi. Yang harus dihindari:
`user_id`, `user_properties` berisi email/NIM, dan parameter berisi teks bebas
dari input pengguna.

**Verifikasi:** dicek di logcat, event hanya membawa `screen_name`. Tidak ada
`setUserId` dipanggil di seluruh `lib/` (dikonfirmasi dengan
`git grep "setUserId"` → 0 temuan). Kesimpulan AI diterima.

### Pertanyaan 4 — struktur laporan

> "Susun kerangka `docs/release-report.md` sesuai permintaan codelab."

**Saran AI:** kerangka bagian (versi/commit, artefak, distribusi, uji, temuan,
dampak, keputusan, langkah berikutnya).

**Verifikasi:** kerangka dipakai, isinya diisi dari keluaran nyata. Bagian
"Dashboard Crashlytics belum diperiksa" ditambahkan sendiri — AI cenderung
menyusun laporan yang terlihat lengkap dan bisa membuat klaim yang tidak
terbukti.

## 3. Saran AI yang ditolak

| Saran | Alasan ditolak |
|:--|:--|
| Jalankan `flutterfire configure` | akan menulis ulang `google-services.json` dan `firebase_options.dart` yang sudah teruji sejak Minggu 6, tanpa manfaat |
| Tambahkan tombol "Kirim Test Crash" di UI | meninggalkan jalur crash buatan di build rilis; diganti `--dart-define` |
| Buat `CrashlyticsService` + interface + provider | satu kelas dengan satu implementasi untuk tiga baris kode; YAGNI |
| Aktifkan `firebase_performance` sekalian | di luar permintaan codelab, menambah dependensi dan ukuran APK |

## 4. Prinsip yang dipakai

1. AI untuk hipotesis, perintah untuk bukti. Setiap klaim di laporan ini punya
   keluaran terminal atau logcat di `docs/data/`.
2. Jangan kirim rahasia ke AI — termasuk yang "kelihatannya tidak sensitif"
   seperti token FCM.
3. Jangan biarkan AI menulis bukti. Tangkapan layar dashboard yang tidak
   benar-benar dibuka tidak dilampirkan; batasannya ditulis di §9 laporan utama.
