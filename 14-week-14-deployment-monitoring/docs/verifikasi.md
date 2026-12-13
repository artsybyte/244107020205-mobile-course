# Pemeriksaan rilis 1.0.2+3 — keluaran mentah

Semua dijalankan di `07-week-7-clean-architecture/campus_notify`,
Flutter 3.47.2 / Dart 3.13.2, Windows 11, 13 Des 2026.

## 1. Pemeriksaan lokal

```
$ flutter pub get
Got dependencies!
49 packages have newer versions incompatible with dependency constraints.

$ dart format --output=none --set-exit-if-changed lib test integration_test tool
Formatted 52 files (0 changed) in 0.29 seconds.

$ flutter analyze --fatal-infos
Analyzing campus_notify...
No issues found! (ran in 130.3s)

$ flutter test --coverage
00:04 +50: All tests passed!
```

Catatan: `dart format .` gagal di mesin ini (`runDartdev` crash) karena
direktori `build/` lokal rusak — alasan yang sama dengan Minggu 13. Di CI
perintahnya tetap `.` dan lulus.

## 2. Build

```
$ flutter build appbundle --release
Running Gradle task 'bundleRelease'...  384,4s
√ Built build\app\outputs\bundle\release\app-release.aab (51.5MB)

$ flutter build apk --release
Running Gradle task 'assembleRelease'...  45,2s
√ Built build\app\outputs\flutter-apk\app-release.apk (51.6MB)
```

Peringatan Gradle yang muncul (tidak menggagalkan build):

```
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP):
firebase_analytics, firebase_core, firebase_crashlytics
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.
```

Ini peringatan dari Flutter, bukan error. Akan jadi masalah pada Flutter
berikutnya; dicatat sebagai risiko di laporan.

Hash:

| Artefak | SHA-256 |
|:--|:--|
| `app-release.aab` | `6FC464C66F3FAC166DF7745E858DB48FAEA32C2544E4CBA7FF53E91CBE469C61` |
| `app-release.apk` | `AB5F864AFFC1351E55D039734FA4994BBC88B123619033311249f24528A1B487` |

## 3. Telemetri di perangkat (SM S908E, Android 9/API 28)

Build uji: `flutter build apk --release --dart-define=SEND_TEST_CRASH=true`
lalu `adb install -r`.

```
$ adb logcat -s FirebaseCrashlytics:V FA:V
I FirebaseCrashlytics: Initializing Firebase Crashlytics 20.1.1 for com.example.campus_notify
D FirebaseCrashlytics: Automatic data collection is enabled. Allowing upload.
D FirebaseCrashlytics: disk worker: log non-fatal event to persistence
I FA: App measurement enabled for app package, google app id: com.example.campus_notify, 1:910636541724:android:369f77862f5e28f4fcfcd9
V FA: Logging telemetry for logEvent from database
```

Dua baris `Logging telemetry for logEvent` = `beta_build_opened` dan
non-fatal `StateError('uji non-fatal minggu 14')` masuk ke buffer upload.
Log mentah: [`crashlytics-logcat.txt`](./data/crashlytics-logcat.txt).

## 4. Distribusi

Lihat [`appdistribution-release.txt`](./data/appdistribution-release.txt).

## 4b. Pipeline CI pada commit rilis

Run [#8](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/49119651785)
pada `main` @ `00cd9f9` (commit yang ditandai `v1.0.2`): **success**, 5 m 49 s.

| Step | Hasil |
|:--|:--|
| `flutter pub get` | success |
| `dart format` | success |
| `flutter analyze` | success |
| `flutter test` | success |
| `flutter build apk` | success (4 m 4 s) |
| `flutter build appbundle` | success |
| `upload artefak Android` | success |

Ini run pertama yang membangun dengan `firebase_crashlytics` +
`firebase_analytics`, jadi menambah dua plugin Firebase tidak merusak pipeline.
Data mentah: [`run-8.json`](./data/run-8.json).

## 5. Uji perangkat

| Alur | Hasil | Bukti |
|:--|:--|:--|
| Login + sesi tersimpan | lolos | [`01-login.png`](../screenshots/01-login.png) |
| Beranda & pengumuman | lolos | sama |
| Token FCM diterima | lolos | token tampil, `fC3b0FkfS2Oa0…` |
| Halaman Catatan (kosong) | lolos | [`02-notes.png`](../screenshots/02-notes.png) |
| Kirim token ke backend | **gagal** | `Failed host lookup: 'example-campus-api.test'` |

Kegagalan terakhir bukan bug rilis: `ApiClient` masih memakai host contoh
`example-campus-api.test` yang tidak pernah ada. Sudah ada sejak Minggu 4.
