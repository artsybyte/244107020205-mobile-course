Berkas di folder ini adalah **salinan** dari workflow yang benar-benar dipakai
GitHub Actions, bukan sumber utama.

Sumber kanonik: `.github/workflows/flutter-ci.yml` di root repository.

| Berkas di sini | Sumber kanonik |
|:---------------|:---------------|
| `flutter-ci.yml` | `.github/workflows/flutter-ci.yml` |

Workflow ini menangani project `07-week-7-clean-architecture/campus_notify`
lewat `defaults.run.working-directory`, karena repository ini berisi banyak
project Flutter per minggu dan tidak punya `pubspec.yaml` di root.

Workflow lama `.github/workflows/ci.yml` tetap ada dan tidak diubah. Isinya
dua job (`week5_offline_notes`, `week7_campus_notify`) yang hanya menjalankan
`pub get`, `analyze`, dan `test` untuk branch `develop`/`main`. Duplikasi ini
disengaja agar riwayat minggu 5–12 tidak berubah; lihat
[`../README.md`](../README.md) §9 untuk alasannya.

Kalau workflow diubah, salinan ini harus disamakan kembali.
