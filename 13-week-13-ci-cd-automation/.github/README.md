Folder ini menjelaskan isi `.github/` di root repository. Isinya hanya
dokumentasi; berkas workflow yang sesungguhnya tetap di
`.github/workflows/` root.

## Isi `.github/` di root repo

| Path | Isi | Terpicu oleh |
|:-----|:----|:-------------|
| `.github/workflows/ci.yml` | Workflow lama (minggu 5 + 7): job `week5_offline_notes` dan `week7_campus_notify`, hanya `pub get` / `analyze` / `test` | `pull_request` ke `develop` dan `main`, `push` ke `develop` |
| `.github/workflows/flutter-ci.yml` | Workflow minggu 13: format → analyze → test → build APK/AAB → unggah artefak | `push`/`pull_request` ke `main`, `workflow_dispatch` |
| `.github/modernize/` | Berkas bantu tooling lokal (bukan CI) | — |

Keduanya sengaja dibiarkan berjalan berdampingan: `ci.yml` adalah gerbang cepat
tanpa build Android, `flutter-ci.yml` adalah gerbang lengkap yang menghasilkan
artefak. Menghapus `ci.yml` akan mengubah riwayat minggu 5–12.

Salinan `flutter-ci.yml` untuk keperluan laporan ada di
[`../workflows/flutter-ci.yml`](../workflows/flutter-ci.yml).
