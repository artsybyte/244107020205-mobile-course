# Minggu 15 — Secure Mobile Development

Codelab: <https://jti-polinema.github.io/flutter-codelab/15-minggu-15-secure-mobile-development/>
Project: `07-week-7-clean-architecture/campus_notify`
Versi: `1.0.2+3` → **`1.0.3+4`** (patch keamanan, tanpa fitur baru)
Perangkat uji: SM S908E, Android 9 (API 28)

Minggu ini bukan menambah fitur, melainkan menutup kebocoran yang sudah ada.
Enam temuan diperbaiki di kode dan konfigurasi, tiga risiko diterima dengan
justifikasi tertulis, dua tidak dapat diuji dan **tidak** diklaim beres.

---

## 1. Ringkasan hasil

| Yang diminta codelab | Bukti |
|:---------------------|:------|
| `docs/threat-model.md` (≥5 aset) | 7 aset, 14 ancaman — [tautan](./docs/threat-model.md) |
| `docs/security-review.md` | 11 temuan dengan bukti + status — [tautan](./docs/security-review.md) |
| `docs/risk-register.md` | 9 risiko sisa + keputusan — [tautan](./docs/risk-register.md) |
| Minimal 3 perbaikan nyata | **6** perbaikan (§3) |
| Bukti sebelum/sesudah + cara verifikasi | tiap perbaikan punya berkas di `docs/data/` |
| `screenshots/` berisi bukti tersamarkan | 3 tangkapan layar |

| Pemeriksaan | Hasil |
|:------------|:------|
| `dart format --set-exit-if-changed` | `Formatted 55 files (0 changed)` |
| `flutter analyze --fatal-infos` | `No issues found!` |
| `flutter test` | **57 test lulus** (sebelumnya 50) |
| `flutter build apk --release --obfuscate` | 48,6 MB (sebelumnya 51,6 MB) |

CI pada commit hardening: run [#11](https://github.com/artsybyte/244107020205-mobile-course/actions/runs/49124488405)
— hijau, 6 m 53 s, artefak `android-builds` kini memuat `build/symbols/*`.
Data mentah: [`run-11.json`](./docs/data/run-11.json).

---

## 2. Temuan paling serius

Bukti ini diambil dari APK release `1.0.2 (3)` yang benar-benar terpasang di
perangkat — bukan dari build debug:

```
$ adb logcat -s flutter:V
I flutter : FCM Token: fC3b0FkfS2Oa… (142 karakter)
```

Token penuh, tiga kali, pada build release. Nilai lengkapnya tidak disalin ke
laporan ini — menyalinnya berarti mengulangi kebocoran yang sedang dilaporkan.
Ditambah kartu "Debug Status Token FCM" yang tampil di layar rilis:

![Sebelum: token bocor di log dan di layar](./screenshots/01-home-release-bocor-token.png)

Penyebabnya sederhana: `debugPrint` tidak dimatikan pada build release, dan
kartu debug dibangun tanpa syarat mode. Dua baris kode, dampak langsung.

---

## 3. Enam perbaikan

| ID | Temuan | Perbaikan | Bukti |
|:--|:--|:--|:--|
| SEC-001 | Token FCM utuh di logcat release | `kDebugMode` + `redactSecret()` | [`after-logcat-token.txt`](./docs/data/after-logcat-token.txt) |
| SEC-002 | Kartu token debug tampil di rilis | `if (kDebugMode)` pada `home_page.dart` | [`02`](./screenshots/02-home-release-tanpa-kartu-token.png), [`03`](./screenshots/03-home-debug-token-disamarkan.png) |
| SEC-003 | `allowBackup` terbuka, cleartext & CA tak dibatasi | manifest + `network_security_config.xml` | [`manifest-after.txt`](./docs/data/manifest-after.txt), [`network-security-config-after.txt`](./docs/data/network-security-config-after.txt) |
| SEC-004 | Release tanpa obfuscation | `--obfuscate --split-debug-info`, CI unggah simbol | [`obfuscation-before-after.txt`](./docs/data/obfuscation-before-after.txt) |
| SEC-005 | Token mock memuat email | token opak dari hash | [`security_hardening_test.dart`](../07-week-7-clean-architecture/campus_notify/test/security_hardening_test.dart) |
| SEC-006 | `DioException` dicetak utuh | log `e.runtimeType` saja | [`after-logcat-token.txt`](./docs/data/after-logcat-token.txt) |

### Kode yang berubah

`lib/core/redact.dart` (baru) — satu fungsi, satu tanggung jawab:

```dart
String redactSecret(String? value, {int keep = 12}) {
  if (value == null || value.isEmpty) return 'belum tersedia';
  if (value.length <= keep) return '*' * value.length;
  return '${value.substring(0, keep)}… (${value.length} karakter)';
}
```

Nilainya tidak pernah dikembalikan utuh — termasuk bila panjangnya di bawah
batas, kasus yang mudah terlewat dan justru paling sering bocor.

`lib/main.dart`:

```dart
if (kDebugMode) {
  debugPrint('FCM token diterima: ${redactSecret(token)}');
}
...
} catch (e) {
  if (kDebugMode) {
    debugPrint('Gagal mengirim token ke backend: ${e.runtimeType}');
  }
}
```

`lib/pages/home_page.dart` — kartu debug ikut `kDebugMode`, dan jumlah item
`ListView.builder` menyesuaikan supaya indeks tidak meleset:

```dart
itemCount: _announcements.length + (kDebugMode ? 2 : 1),
if (kDebugMode && index == 0) return const _FcmTokenCard();
final headerIndex = kDebugMode ? 1 : 0;
```

`android/app/src/main/AndroidManifest.xml` + `res/xml/network_security_config.xml`:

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

`lib/features/auth/data/repositories/auth_repository_impl.dart`:

```dart
final seed = trimmedEmail.hashCode.toRadixString(16);
access: 'mock-access-$seed',
refresh: 'mock-refresh-$seed',
```

`.github/workflows/flutter-ci.yml` — kedua build memakai `--obfuscate`, folder
simbol ikut diunggah sebagai artefak.

---

## 4. Test yang ditambahkan

| Berkas | Isi | Alasan |
|:--|:--|:--|
| `test/security_hardening_test.dart` | 4 test: redaksi token, token mock bebas email | regresi supaya kebocoran tidak kembali |
| `test/security_token_store_test.dart` | 3 test: `TokenStore` hanya memakai kanal secure storage | pengganti demo `run-as` yang tidak bisa dijalankan |

Total **57 test lulus**, naik dari 50.

Contoh:

```dart
test('nilai sependek atau lebih pendek dari batas disamarkan total', () {
  expect(redactSecret('abc'), '***');
  expect(redactSecret('abcdefghijkl'), '************');
});
```

---

## 5. Risiko yang **diterima**, bukan disembunyikan

| ID | Risiko | Level | Alasan diterima |
|:--|:--|:--|:--|
| R1 | API key Firebase ter-commit sejak `3958ad7` | Tinggi | Perbaikan butuh Google Cloud Console; menghapus berkas tidak menghapus riwayat |
| R2 | Rilis ditandatangani debug keystore | Tinggi | Keystore rilis = keputusan pemilik project |
| R3 | Logout hanya menghapus token lokal | Tinggi | Backend belum ada, tidak ada endpoint revoke untuk diuji |
| R7 | Certificate pinning belum dipasang | Tinggi | Mem-pin host yang tidak resolve hanya mematikan jaringan, bukan melindungi |

Detail dan pemicu peninjauan ulang: [`docs/risk-register.md`](./docs/risk-register.md).

---

## 6. Batasan pengujian

Jujur soal apa yang **tidak** bisa dibuktikan:

1. **`run-as` ditolak perangkat.** Demo codelab §3.3 (membaca `shared_prefs`)
   gagal: `setegid(AID_PACKAGE_INFO) failed: Operation not permitted`.
   `adb root` juga ditolak (`whoami` tetap `shell`). Tidak ada AVD di mesin ini.
   Pengganti: unit test yang mem-mock kanal
   `plugins.it_nomads.com/flutter_secure_storage` dan membuktikan `TokenStore`
   hanya menulis ke kanal itu. Yang terbukti adalah **batas kode**, bukan
   enkripsi di perangkat.
2. **`adb backup` tidak diuji.** Bukti SEC-003 berasal dari dump manifest APK
   yang benar-benar dibangun (`allowBackup=false`), bukan dari percobaan backup.
3. **Pinning tidak diuji** karena tidak ada domain API nyata.
4. **iOS tidak diuji** — project belum pernah dibangun untuk iOS di mesin ini.

---

## 7. Struktur folder

```text
15-week-15-secure-mobile-development/
├── README.md
├── docs/
│   ├── threat-model.md
│   ├── security-review.md
│   ├── risk-register.md
│   ├── ai-review.md
│   └── data/
│       ├── before-logcat-token.txt
│       ├── after-logcat-token.txt
│       ├── manifest-before.txt
│       ├── manifest-after.txt
│       ├── network-security-config-after.txt
│       ├── obfuscation-before-after.txt
│       ├── run-11.json
│       └── secret-scan.txt
└── screenshots/
    ├── 01-home-release-bocor-token.png
    ├── 02-home-release-tanpa-kartu-token.png
    └── 03-home-debug-token-disamarkan.png
```

---

## 8. Refleksi

### 1) Risiko keamanan apa yang paling berdampak, dan mengapa?

Token FCM di logcat — bukan karena token itu paling berharga, tetapi karena
kebocorannya **tidak memerlukan serangan**. Cukup colok kabel USB, jalankan
`adb logcat`, dan nilainya ada di sana, pada build yang saya sendiri sebut
"release". Yang membuatnya lebih buruk: saya sudah menulis di laporan Minggu 14
bahwa event Analytics "hanya membawa `screen_name`" — dan itu benar — sementara
tiga baris di atasnya di logcat yang sama memuat token penuh. Saya memeriksa
satu saluran kebocoran dan melewatkan saluran lain di berkas yang sama.

### 2) Kontrol mana yang gagal atau belum ada, dan bagaimana memprioritaskan?

Tiga kelompok. **Gagal karena tidak dipasang:** log release, kartu debug di UI,
`allowBackup`. **Belum ada karena keputusan orang lain:** keystore rilis, rotasi
API key, endpoint revoke. **Sengaja ditunda:** pinning, karena host API belum
ada.

Prioritas saya susun dari rasio dampak terhadap usaha: tiga temuan pertama
selesai dalam satu berkas dan satu manifest. Yang butuh console atau akun Play
saya terima secara tertulis, karena menambal manifest lalu menyebut aplikasi
"aman" adalah kebohongan yang rapi.

### 3) Bagian mana dari hasil AI yang ditolak setelah verifikasi?

Dua, keduanya di [`docs/ai-review.md`](./docs/ai-review.md) §4. Yang paling
penting: saran menambahkan `encryptedSharedPreferences: true` pada
`AndroidOptions` — snippet yang muncul di codelab dan banyak tutorial. Pada
`flutter_secure_storage` 11.2.0 parameter itu **sudah dihapus**; menyalinnya
akan menggagalkan build. Saya menolaknya setelah membaca sumber paket yang
benar-benar terpasang, bukan setelah menganggap dokumentasi lama masih berlaku.

### 4) Risiko sisa apa yang diterima, dan dengan justifikasi apa?

R1 (API key ter-commit) dan R2 (signing debug) — keduanya level Tinggi dan
keduanya diterima. Justifikasinya sama bentuknya: perbaikannya bukan perubahan
kode, melainkan tindakan pemilik akun (rotate key di Google Cloud, buat
keystore). Menerima risiko secara tertulis, dengan pemicu peninjauan ulang yang
jelas, lebih dapat dipertanggungjawabkan daripada mengerjakan perbaikan
setengah yang membuat risiko tampak tertutup padahal tidak.

R7 (pinning) saya tolak untuk dikerjakan meski codelab menempatkannya sebagai
kontrol utama. Pinning pada `example-campus-api.test` akan membuat aplikasi
menolak semua koneksi — kegagalan yang *terlihat* seperti keamanan berhasil.
Menambahkan kode yang tidak bisa diverifikasi lebih buruk daripada mencatat
bahwa kontrol itu belum ada.
