Folder ini berisi **salinan** workflow yang benar-benar dipakai GitHub Actions,
bukan sumber utama.

Sumber kanonik: `.github/workflows/flutter-ci.yml` di root repository.

| Berkas di sini | Sumber kanonik |
|:---------------|:---------------|
| `flutter-ci.yml` | `.github/workflows/flutter-ci.yml` |

> **Salinan ini tidak dieksekusi GitHub.** GitHub hanya membaca
> `.github/workflows/` di root repository. Folder `workflows/` di dalam laporan
> minggu ini murni arsip agar pembaca bisa melihat workflow tanpa berpindah ke
> root repo. Kalau `flutter-ci.yml` diubah, salinan ini harus disamakan kembali.

Workflow ini menangani project `07-week-7-clean-architecture/campus_notify`
lewat `defaults.run.working-directory`, karena repository ini berisi banyak
project Flutter per minggu dan tidak punya `pubspec.yaml` di root.

Workflow lama `.github/workflows/ci.yml` (minggu 5 dan 7) tetap ada dan tidak
diubah, jadi tidak disalin ke folder ini. Isinya dua job (`week5_offline_notes`,
`week7_campus_notify`) yang hanya menjalankan `pub get`, `analyze`, dan `test`
untuk branch `develop`/`main`. Duplikasi ini disengaja agar riwayat minggu 5–12
tidak berubah; lihat [`../README.md`](../README.md) §8 butir 4 dan §9.
