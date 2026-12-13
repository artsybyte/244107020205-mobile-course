# Security Review — Campus Notify 1.0.3+4

Lingkup: `07-week-7-clean-architecture/campus_notify`, Flutter 3.47.2,
commit sebelum hardening `9738069`, sesudah hardening: lihat README.
Perangkat uji: SM S908E, Android 9 (API 28).

Format temuan mengikuti codelab §8.3. Enam temuan diperbaiki, tiga diterima,
satu tidak dapat diuji.

---

## SEC-001 — Token FCM utuh di logcat build release

| Field | Isi |
|:--|:--|
| OWASP | M1 Improper Credential Usage, M6 Inadequate Privacy Controls |
| Severity | **Tinggi** |
| Status | ✅ Diperbaiki |

**Bukti sebelum** — logcat dari APK release `1.0.2 (3)` yang terpasang:

```
12-13 21:04:33.626  I flutter : FCM Token: fC3b0FkfS2Oa… (142 karakter)
```

Baris itu muncul **tiga kali** (21:04:33, 21:05:04, 21:07:32), dengan nilai
utuh 142 karakter pada logcat asli. Nilai lengkapnya sengaja tidak disalin ke
dokumen ini. `debugPrint` tidak dimatikan pada build release, jadi token penuh
tertulis ke buffer log yang bisa dibaca siapa pun yang punya akses `adb` ke
perangkat, dan ikut terbawa bila pengguna mengirim laporan bug.

**Dampak** — token FCM dapat dipakai mengirim notifikasi ke perangkat tersebut.
Pada perangkat yang di-root atau lewat `adb` di komputer bersama, nilainya
tinggal dibaca.

**Mitigasi** — `lib/main.dart`:

```dart
if (kDebugMode) {
  debugPrint('FCM token diterima: ${redactSecret(token)}');
}
```

`redactSecret` (`lib/core/redact.dart`) menyisakan 12 karakter awal + panjang.
Nilai sependek/lebih pendek dari batas disamarkan total (`***`), sehingga tidak
ada jalur yang mengembalikan nilai utuh.

**Verifikasi sesudah** — logcat build debug:

```
I flutter : FCM token diterima: e9DMXijmSlCO… (142 karakter)
```

Build release: **tidak ada baris token sama sekali**.

---

## SEC-002 — Kartu "Debug Status Token FCM" tampil di build rilis

| Field | Isi |
|:--|:--|
| OWASP | M6 Inadequate Privacy Controls |
| Severity | **Tinggi** |
| Status | ✅ Diperbaiki |

**Bukti sebelum** — `screenshots/01-home-release-bocor-token.png`, diambil dari
APK release 1.0.2 (3). Kartu ungu di atas daftar pengumuman menampilkan
`Token: fC3b0FkfS2Oa...`.

**Dampak** — siapa pun yang memegang perangkat melihat pengenal perangkat tanpa
perlu alat apa pun. Ini juga mengotori UI rilis dengan elemen debug.

**Mitigasi** — `lib/pages/home_page.dart`: kartu hanya dibangun bila
`kDebugMode`; jumlah item `ListView.builder` ikut menyesuaikan.

**Verifikasi sesudah** — `screenshots/02-home-release-tanpa-kartu-token.png`
(build release, kartu hilang) dan `screenshots/03-home-debug-token-disamarkan.png`
(build debug, kartu tetap ada dengan token tersamarkan).

---

## SEC-003 — `allowBackup` terbuka, cleartext dan CA tidak dibatasi

| Field | Isi |
|:--|:--|
| OWASP | M8 Security Misconfiguration, M9 Insecure Data Storage, M5 Insecure Communication |
| Severity | **Tinggi** |
| Status | ✅ Diperbaiki |

**Bukti sebelum** — `android/app/src/main/AndroidManifest.xml` tidak menyatakan
`allowBackup`, `usesCleartextTraffic`, maupun `networkSecurityConfig`. Dump APK
1.0.2 (3) mengonfirmasi ketiganya tidak ada:

```
$ aapt2 dump xmltree app-release.apk --file AndroidManifest.xml | Select-String 'allowBackup|usesCleartextTraffic|networkSecurityConfig'
(tidak ada keluaran)
```

**Dampak** — dengan `allowBackup` default `true`, isi data aplikasi (termasuk
SQLite catatan) ikut `adb backup` pada perangkat yang mengizinkannya. Tanpa
pembatasan CA, proxy MITM dengan CA yang di-install pengguna bisa membaca lalu
lintas HTTPS.

**Mitigasi** — manifest + `res/xml/network_security_config.xml`:

```xml
android:allowBackup="false"
android:usesCleartextTraffic="false"
android:networkSecurityConfig="@xml/network_security_config"
```

```xml
<base-config cleartextTrafficPermitted="false">
  <trust-anchors><certificates src="system" /></trust-anchors>
</base-config>
```

**Verifikasi sesudah** — `docs/data/manifest-after.txt`:

```
A: android:allowBackup=false
A: android:usesCleartextTraffic=false
A: android:networkSecurityConfig=@0x7f100000
```

dan `docs/data/network-security-config-after.txt` (isi `res/8G.xml`):
`cleartextTrafficPermitted=false`, `certificates src="system"`.

**Catatan** — `adb backup` tidak bisa diuji langsung karena perangkat uji
menolak `run-as`/`adb root`; bukti yang tersedia adalah atribut manifest pada
APK yang benar-benar dibangun.

---

## SEC-004 — Build release tanpa obfuscation

| Field | Isi |
|:--|:--|
| OWASP | M7 Insufficient Binary Protections |
| Severity | Sedang |
| Status | ✅ Diperbaiki |

**Bukti sebelum** — APK 1.0.2 (3) dibongkar, lalu dicari nama kelas di
`lib/arm64-v8a/libapp.so`:

```
$ rg -a -c "TokenStore|readAccess|AuthRepositoryImpl" libapp.so
3
$ rg -a -o "mock-access-for" libapp.so | Measure-Object -Line
1
```

Nama kelas dan string internal terbaca apa adanya.

**Dampak** — alur autentikasi dan struktur data mudah dipahami dari APK, tanpa
perlu menjalankan aplikasi.

**Mitigasi** — `--obfuscate --split-debug-info=build/symbols` pada kedua build
release, dan step CI di `.github/workflows/flutter-ci.yml` diperbarui agar
folder simbol ikut diunggah sebagai artefak.

**Verifikasi sesudah** — pencarian yang sama pada APK 1.0.3 (4): **0** dan **0**.
Ukuran APK turun 51,6 MB → 48,6 MB. Detail: `docs/data/obfuscation-before-after.txt`.

**Catatan** — folder `build/symbols` tidak di-commit (`build/` sudah di
`.gitignore`); ia harus disimpan sebagai artefak rilis agar stack trace
produksi tetap terbaca.

---

## SEC-005 — Token mock memuat email pengguna

| Field | Isi |
|:--|:--|
| OWASP | M6 Inadequate Privacy Controls |
| Severity | **Tinggi** (mudah diperbaiki, langsung terlihat) |
| Status | ✅ Diperbaiki |

**Bukti sebelum** — `lib/features/auth/data/repositories/auth_repository_impl.dart`:

```dart
access: 'mock-access-for-$trimmedEmail',
refresh: 'mock-refresh-for-$trimmedEmail',
```

**Dampak** — token yang tersimpan di perangkat sekaligus membawa identitas
pengguna. Siapa pun yang membaca penyimpanan mendapat email tanpa perlu
mendekripsi apa pun, dan token itu juga ikut ke header `Authorization` pada
setiap permintaan.

**Mitigasi** — token opak:

```dart
final seed = trimmedEmail.hashCode.toRadixString(16);
access: 'mock-access-$seed',
refresh: 'mock-refresh-$seed',
```

**Verifikasi** — `test/security_hardening_test.dart`:

```dart
expect(session.access, isNot(contains('@')));
expect(session.access, isNot(contains('user')));
expect(session.refresh, isNot(contains('@')));
```

**Catatan** — ini mock. Token sungguhan harus datang dari server dan tidak boleh
dapat dibalik menjadi identitas pengguna.

---

## SEC-006 — `DioException` dicetak utuh

| Field | Isi |
|:--|:--|
| OWASP | M1 Improper Credential Usage |
| Severity | **Tinggi** |
| Status | ✅ Diperbaiki |

**Bukti sebelum** — `lib/main.dart`:

```dart
debugPrint('Gagal mengirim token ke backend: $e');
```

**Dampak** — `DioException.toString()` memuat URL permintaan, dan pada beberapa
konfigurasi memuat header serta payload. Payload di sini berisi `fcm_token`;
header berisi `Authorization: Bearer <access token>`. Satu baris log bisa
membocorkan dua kredensial sekaligus.

**Mitigasi** — hanya jenis error, hanya pada build debug:

```dart
if (kDebugMode) {
  debugPrint('Gagal mengirim token ke backend: ${e.runtimeType}');
}
```

**Verifikasi** — logcat build debug: `Gagal mengirim token ke backend: DioException`
(tanpa URL, tanpa header, tanpa payload).

---

## Diterima sebagai risiko (tidak diperbaiki)

### SEC-101 — API key Firebase ter-commit

`android/app/google-services.json` berisi `api_key` (`AIza…`) dan sudah masuk
riwayat Git sejak commit `3958ad7`. Menghapusnya dari commit terakhir tidak
menghapus nilainya dari riwayat. Perbaikan yang benar adalah **rotasi key +
pembatasan di Google Cloud Console** (restrict per package name + SHA-1), yang
butuh akses console pemilik project. Justifikasi lengkap: `risk-register.md` R1.

### SEC-102 — Rilis ditandatangani debug keystore

`android/app/build.gradle.kts`: `signingConfig = signingConfigs.getByName("debug")`.
Warisan Minggu 14, sudah tercatat di laporan Minggu 13 §7 dan Minggu 14 §8.
Tidak diperbaiki minggu ini karena keystore rilis adalah keputusan pemilik
project. `risk-register.md` R2.

### SEC-103 — Dependensi sengaja ditahan

`flutter pub outdated` melaporkan 17 paket lebih baru dari constraint. Ini
disengaja: Flutter 3.47.2 dipin (Minggu 13) dan menaikkan dependensi akan
memaksa naik Flutter, yang memunculkan `deprecated_member_use` pada
`flutter/material.dart`. `risk-register.md` R4.

---

## Tidak dapat diuji

### SEC-201 — Pencabutan token di server

Klien menghapus token lokal saat logout (`TokenStore.clear`), tetapi sesi di
server tidak dapat dicabut karena backend belum ada. Codelab §4.4 menegaskan
"menghapus token di klien saja tidak membatalkan sesi di server" — karenanya ini
**tidak** diklaim sebagai kontrol yang bekerja. `risk-register.md` R3.

### SEC-202 — Isolasi secure storage pada perangkat

Rencana awal: membuktikan bahwa token tidak berada dalam bentuk terbaca di
`shared_prefs`. Perangkat uji menolaknya:

```
$ adb shell run-as com.example.campus_notify ls shared_prefs
run-as: setegid(AID_PACKAGE_INFO) failed: Operation not permitted

$ adb root
restarting adbd as root
$ adb shell whoami
shell
```

Tidak ada emulator AVD di mesin ini (`flutter emulators` → "Unable to find any
emulator sources"). Alternatif yang dipakai: `test/security_token_store_test.dart`
memasang mock pada kanal `plugins.it_nomads.com/flutter_secure_storage` dan
membuktikan `TokenStore` hanya memakai kanal itu (`write`, `read`, `deleteAll`)
— tidak ada jalur ke `SharedPreferences`. Ini membuktikan **batas penyimpanan di
kode**, bukan perilaku enkripsi di perangkat. `risk-register.md` R6.

---

## Ringkasan

| ID | Temuan | Severity | Status |
|:--|:--|:--|:--|
| SEC-001 | Token FCM utuh di logcat release | Tinggi | diperbaiki |
| SEC-002 | Kartu token debug tampil di rilis | Tinggi | diperbaiki |
| SEC-003 | `allowBackup`/cleartext/CA tidak dibatasi | Tinggi | diperbaiki |
| SEC-004 | Release tanpa obfuscation | Sedang | diperbaiki |
| SEC-005 | Token mock memuat email | Tinggi | diperbaiki |
| SEC-006 | `DioException` dicetak utuh | Tinggi | diperbaiki |
| SEC-101 | API key Firebase ter-commit | Tinggi | diterima |
| SEC-102 | Signing debug keystore | Tinggi | diterima |
| SEC-103 | Dependensi ditahan | Sedang | diterima |
| SEC-201 | Pencabutan token di server | Tinggi | tidak dapat diuji |
| SEC-202 | Isolasi secure storage di perangkat | Sedang | tidak dapat diuji |
