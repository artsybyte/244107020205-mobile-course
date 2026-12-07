Berkas `lcov.info` di sini adalah **salinan** keluaran `flutter test --coverage`
dari project `07-week-7-clean-architecture/campus_notify`, bukan sumber utama.

Sumber kanonik: `07-week-7-clean-architecture/campus_notify/coverage/lcov.info`
(di-*ignore* oleh `.gitignore` project, jadi tidak ikut repository).

## Cara membuat ulang

```bash
cd 07-week-7-clean-architecture/campus_notify
flutter test --coverage
copy coverage/lcov.info ..\..\12-week-12-testing-quality-assurance\coverage\
```

## Isi snapshot

| Item | Nilai |
|:-----|:------|
| Tanggal pengambilan | 7 Desember 2026 |
| Flutter / Dart | 3.47.2 / 3.13.2 |
| Hasil test | 50 test, semua lulus |
| Berkas tersentuh | 16 |
| Baris tertutup | 221 dari 302 |
| Cakupan total | **73,18 %** |

Satu penyesuaian dari keluaran asli: prefix `SF:` yang di Windows berisi
backslash (`lib\core\failure.dart`) diubah menjadi garis miring
(`lib/core/failure.dart`) agar cocok dengan keluaran runner Linux di CI dan bisa
dibaca `genhtml`/Codecov. Angka `LF`/`LH` tidak diubah.

Angka ini snapshot, bukan jaminan: menjalankan ulang `flutter test --coverage`
setelah kode berubah akan menghasilkan nilai berbeda. Rincian per berkas ada di
[`../README.md`](../README.md) §8.
