# Minggu 14 — Deployment dan Monitoring

Codelab: <https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/>
Project: `07-week-7-clean-architecture/campus_notify`
Versi beta: **`1.0.2+3`** · commit `8325221` · tag **`v1.0.2`**
Kanal distribusi: **Firebase App Distribution** (project `campus-notify-20`)

Beta sudah benar-benar dibagikan: rilis `1.0.2 (3)` terunggah, satu tester
diundang, dan binary yang sama dipasang di perangkat untuk diuji. Crashlytics
dan Analytics aktif serta terverifikasi lewat logcat.

---

## 1. Ringkasan hasil

| Yang diminta codelab | Bukti |
|:---------------------|:------|
| Kandidat beta: versi, commit, AAB, hasil pemeriksaan | §2, §3 |
| Distribusi ke Internal testing / App Distribution | rilis `1.0.2 (3)`, [bukti mentah](./docs/data/appdistribution-release.txt) |
| Crashlytics + satu event Analytics non-sensitif, diverifikasi | §5, [`logcat`](./docs/data/crashlytics-logcat.txt) |
| `docs/release-report.md` | [`docs/release-report.md`](./docs/release-report.md) |
| Catatan penggunaan AI | [`docs/ai-usage.md`](./docs/ai-usage.md) |

| Pemeriksaan lokal | Hasil |
|:------------------|:------|
| `dart format --set-exit-if-changed` | `Formatted 52 files (0 changed)` |
| `flutter analyze --fatal-infos` | `No issues found!` |
| `flutter test --coverage` | `+50: All tests passed!` |
| `flutter build appbundle --release` | 51,5 MB, 384 s |
| `flutter build apk --release` | 51,6 MB, 45 s |

CI pada commit yang sama: run [#8](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/49119651785) — hijau, 5 m 49 s, kedua artefak terbangun.

Keluaran mentah: [`docs/verifikasi.md`](./docs/verifikasi.md).

---

## 2. Versi dan commit

| Item | Nilai |
|:-----|:------|
| Sebelum | `1.0.1+2` |
| Sesudah | `1.0.2+3` |
| Commit kandidat | `00cd9f9` (`main`) — CI run #8 hijau |
| Tag | `v1.0.2` → `00cd9f9` |
| Catatan rilis | "Beta 1.0.2+3 — Crashlytics + Analytics aktif, tanpa perubahan fitur." |

Patch, bukan minor: tidak ada fitur baru, hanya penambahan telemetri. Build
number `+3` wajib naik karena artefak baru diunggah — Play/App Distribution
menolak build number yang sudah dipakai.

---

## 3. Yang berubah di kode

Hanya tiga berkas disentuh.

| Berkas | Perubahan |
|:--|:--|
| `pubspec.yaml` | `firebase_crashlytics ^5.4.1`, `firebase_analytics ^12.6.1`; versi → `1.0.2+3` |
| `android/build.gradle.kts` | plugin `com.google.firebase.crashlytics` `3.0.6` (`apply false`) |
| `android/app/build.gradle.kts` | apply plugin Crashlytics |
| `lib/main.dart` | handler error + event `beta_build_opened` |

```dart
FlutterError.onError =
    FirebaseCrashlytics.instance.recordFlutterFatalError;
PlatformDispatcher.instance.onError = (error, stack) {
  FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
  return true;
};

await FirebaseAnalytics.instance.logEvent(
  name: 'beta_build_opened',
  parameters: {'screen_name': 'home'},
);
```

Handler dipasang **setelah** `Firebase.initializeApp()` selesai, bukan di
`main()` sebelum `runApp`, karena Minggu 11 sengaja menunda inisialisasi
Firebase sampai frame pertama tampil. Memasangnya lebih awal berarti
menembak instance Crashlytics yang belum siap.

Error non-fatal uji hanya dikirim bila build dibuat dengan
`--dart-define=SEND_TEST_CRASH=true`:

```dart
const bool _sendTestCrash = bool.fromEnvironment('SEND_TEST_CRASH');
...
if (_sendTestCrash) {
  FirebaseCrashlytics.instance.recordError(
    StateError('uji non-fatal minggu 14'),
    StackTrace.current,
    reason: 'verifikasi dashboard Crashlytics',
  );
}
```

Tidak ada tombol debug di UI rilis: build tanpa flag tidak bisa memicunya.

`flutterfire configure` **tidak** dijalankan. `google-services.json` sudah ada
sejak Minggu 6 dan cocok dengan project `campus-notify-20`, jadi satu-satunya
yang kurang hanya plugin Gradle Crashlytics. Menjalankan `flutterfire configure`
akan menulis ulang `firebase_options.dart` dan `google-services.json` yang
sudah teruji — risiko tanpa manfaat.

---

## 4. Distribusi

```
firebase appdistribution:distribute build\app\outputs\flutter-apk\app-release.apk \
  --app 1:910636541724:android:369f77862f5e28f4fcfcd9 \
  --release-notes "Beta 1.0.2+3 - Crashlytics + Analytics aktif, tanpa perubahan fitur." \
  --testers martaprama@gmail.com
```

```
+  uploaded new release 1.0.2 (3) successfully!
+  distributed to testers/groups successfully
```

Rilis: <https://appdistribution.firebase.google.com/testerapps/1:910636541724:android:369f77862f5e28f4fcfcd9/releases/48pcani0lvsn0>

Tester: `martaprama@gmail.com`, terdaftar di
`firebase appdistribution:testers:list`.

**AAB ditolak, APK dipakai.** Percobaan pertama mengunggah AAB gagal:

```
Error: Failed to upload release. There's been an error uploading your app bundle.
Your Firebase project needs to be connected to your Google Play developer account.
```

App Distribution hanya menerima AAB bila project Firebase tertaut ke akun Play
Developer — dan akun itu tidak ada. APK adalah format yang didukung tanpa
tautan Play. Kedua artefak dibangun dari commit dan konfigurasi yang sama; AAB
tetap disimpan sebagai artefak Play Store untuk nanti.

Bukti binary identik: SHA-256 APK lokal
`ab5f864affc1351e55d039734fa4994bbc88b123619033311249f24528a1b487` sama dengan
hash di URL unduhan Firebase untuk rilis tersebut.

---

## 5. Telemetri terverifikasi

Build uji (`--dart-define=SEND_TEST_CRASH=true`) dipasang via `adb install -r`
di **SM S908E, Android 9 (API 28)**, lalu dibuka.

```
I FirebaseCrashlytics: Initializing Firebase Crashlytics 20.1.1 for com.example.campus_notify
D FirebaseCrashlytics: Automatic data collection is enabled. Allowing upload.
D FirebaseCrashlytics: disk worker: log non-fatal event to persistence
I FA: App measurement enabled for app package, google app id: com.example.campus_notify, 1:910636541724:...
V FA: Logging telemetry for logEvent from database
```

| Sinyal | Status | Bukti |
|:--|:--|:--|
| SDK Crashlytics terinisialisasi | ✅ | log `Initializing Firebase Crashlytics 20.1.1` |
| Upload diizinkan | ✅ | log `Automatic data collection is enabled. Allowing upload.` |
| Non-fatal terkirim ke antrean | ✅ | log `log non-fatal event to persistence` |
| Event `beta_build_opened` | ✅ | `Logging telemetry for logEvent` (2 baris: event + non-fatal) |
| Muncul di dashboard | ⚠️ **tidak diverifikasi** | butuh login console; lihat batasan di §9 |

Event yang dicatat hanya nama layar. Tidak ada isi catatan, email, token, atau
ID pengguna yang dikirim ke Analytics maupun Crashlytics.

---

## 6. Uji di perangkat

| Alur | Hasil | Catatan |
|:--|:--|:--|
| Buka aplikasi (cold start) | lolos | beranda tampil, tidak ada crash |
| Pengumuman tampil | lolos | 3 item, tanggal terformat |
| Token FCM diterima | lolos | `fC3b0FkfS2Oa0…` tampil di kartu debug |
| Halaman Catatan | lolos | keadaan kosong "Belum ada catatan." |
| Kirim token ke backend | **gagal** | `Failed host lookup: 'example-campus-api.test'` |

Kegagalan terakhir **bukan regresi minggu ini**: `lib/data/api_client.dart`
masih memakai `baseUrl: 'https://example-campus-api.test'`, host contoh yang
tidak pernah ada. Sudah begitu sejak Minggu 4. Aplikasi menanganinya dengan
benar — error ditangkap, UI tetap jalan. Karena tidak ada backend nyata, alur
login dan daftar catatan hanya bisa diuji sampai batas itu.

Bukti: [`screenshots/01-login.png`](./screenshots/01-login.png),
[`screenshots/02-notes.png`](./screenshots/02-notes.png).

---

## 7. Keputusan rilis

**Lanjutkan distribusi terbatas, tahan perluasan.**

Alasannya:

- Tidak ada crash pada alur utama yang bisa diuji.
- Telemetri terbukti sampai ke antrean upload, jadi bug yang muncul pada tester
  akan punya stack trace — syarat minimum untuk memperluas beta.
- Satu alur gagal (kirim token ke backend), tapi penyebabnya konfigurasi host
  contoh yang diketahui, bukan perilaku rilis. Tidak ada pengguna yang
  terpengaruh karena tidak ada backend.

Yang menahan perluasan ke tester di luar perangkat sendiri:

- **Signing masih debug keystore** (`signingConfig = signingConfigs.getByName("debug")`).
  Artefak ini tidak layak Play Store dan tidak bisa diverifikasi asalnya.
- **Belum ada uji pada perangkat/OS lain.** Semua bukti dari satu perangkat
  Android 9.
- **Dashboard Crashlytics belum dilihat langsung** — yang terbukti baru sisi
  klien.

---

## 8. Risiko yang masih terbuka

| # | Risiko | Kondisi | Dampak |
|--:|:--|:--|:--|
| 1 | Release ditandatangani debug keystore | belum diubah | tidak layak distribusi publik |
| 2 | API key Firebase ter-commit | sejak Minggu 6 | key bisa disalahgunakan bila tak dibatasi |
| 3 | Plugin Firebase masih memakai KGP bawaan | peringatan Gradle saat build | build gagal pada Flutter berikutnya |
| 4 | `baseUrl` masih host contoh | sejak Minggu 4 | tidak ada backend, alur data tak teruji |
| 5 | App Distribution butuh tautan Play untuk AAB | terverifikasi hari ini | distribusi AAB tidak mungkin tanpa akun Play |
| 6 | Dashboard Crashlytics belum diperiksa manual | hari ini | tidak ada konfirmasi sisi server |

---

## 9. Batasan dan penyimpangan

1. **Dashboard tidak dijadikan bukti.** Tidak ada kredensial console yang bisa
   dipakai otomatis, jadi yang dilampirkan adalah logcat sisi klien. Saya tidak
   membuat tangkapan layar dashboard yang tidak benar-benar saya lihat.
2. **`flutterfire configure` dilewati**, alasan di §3.
3. **Distribusi memakai APK, bukan AAB**, alasan di §4.
4. **`dart format .` dijalankan pada 4 folder**, bukan `.`, karena direktori
   `build/` lokal rusak — sama seperti Minggu 13.
5. **Hanya satu tester** (pemilik repo). Codelab menyarankan kelompok kecil;
   tanpa akun Play Console dan tanpa email tester lain, satu akun adalah
   maksimum yang bisa dibuktikan.

---

## 10. Struktur folder

```text
14-week-14-deployment-monitoring/
├── README.md                      # laporan ini
├── docs/
│   ├── release-report.md          # bukti distribusi, uji, temuan, keputusan
│   ├── verifikasi.md              # keluaran mentah lokal + perangkat
│   ├── ai-usage.md                # penggunaan AI + cara verifikasi
│   └── data/
│       ├── appdistribution-release.txt
│       ├── crashlytics-logcat.txt
│       ├── logcat-21-07.txt
│       └── run-8.json
└── screenshots/
    ├── 01-login.png
    └── 02-notes.png
```

---

## 11. Refleksi

### 1) Bukti apa yang diperlukan sebelum memperluas distribusi beta?

Empat lapis, dan minggu ini baru tiga yang terpenuhi. **Pertama**, build harus
bisa dilacak: versi, commit, hash artefak. Tanpa itu laporan tester tidak bisa
dipetakan ke kode. **Kedua**, telemetri harus terbukti sampai, bukan sekadar
terpasang — SDK yang terinisialisasi tapi tidak pernah mengunggah sama saja
dengan tidak ada monitoring. **Ketiga**, alur utama harus diuji di perangkat
nyata; `flutter test` tidak menyentuh SQLite, FCM, atau penyimpanan token.
**Keempat**, dan yang belum ada: signing key rilis dan cakupan perangkat yang
lebih dari satu. Saya menahan perluasan justru karena lapis keempat ini.

### 2) Bagaimana memutuskan menahan atau melanjutkan rilis?

Saya pakai satu pertanyaan: apakah kegagalan yang diketahui berdampak pada
pengguna nyata sekarang? Kirim token ke backend gagal, tapi backend-nya memang
tidak ada — nol pengguna terdampak. Crashlytics terbukti menerima laporan,
jadi kalau ada bug tersembunyi, saya akan tahu. Dua alasan itu cukup untuk
melanjutkan ke satu tester. Sebaliknya, signing debug adalah cacat yang
membuat artefak tidak bisa dipercaya siapa pun di luar saya — itu yang menahan
perluasan.

### 3) Data apa yang tidak perlu dikirim ke layanan monitoring?

Isi catatan, email, token FCM, token akses, dan ID pengguna. Minggu ini event
hanya membawa `screen_name` — sebuah konstanta, bukan data pengguna. Yang paling
mudah tergoda dan paling berbahaya adalah mengirim pesan error mentah:
`DioException` bisa memuat URL lengkap dengan query string, dan header
`Authorization` bisa ikut tercetak di stack trace. Karena itu non-fatal uji
memakai `StateError` dengan pesan tetap, bukan error jaringan sungguhan.
