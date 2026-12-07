Berkas di folder ini adalah **salinan** dari kode yang benar-benar dipakai
aplikasi, bukan sumber utama.

Sumber kanonik tetap di `07-week-7-clean-architecture/campus_notify/`. Salinan
dibuat agar folder portofolio minggu 12 bisa dibaca berdiri sendiri.

| Berkas di sini | Sumber kanonik |
|:---------------|:---------------|
| `pages/login_page.dart` | `07-week-7-clean-architecture/campus_notify/lib/pages/login_page.dart` |
| `pages/home_page.dart` | `07-week-7-clean-architecture/campus_notify/lib/pages/home_page.dart` |
| `features/notes/presentation/pages/notes_page.dart` | `07-week-7-clean-architecture/campus_notify/lib/features/notes/presentation/pages/notes_page.dart` |

Berkas yang **tidak** disalin karena tidak berubah minggu ini:
`lib/core/**`, `lib/data/**`, `lib/features/auth/**`,
`lib/features/notes/data/**`, `lib/features/notes/domain/**`,
`lib/features/notes/presentation/providers/**`, `lib/messaging/**`,
`lib/providers/**`, `lib/pages/announcement_page.dart`, `lib/router.dart`,
`lib/routes.dart`, `lib/main.dart`.

Yang berubah di ketiga berkas di atas hanya penambahan `Key` (agar widget test
dan integration test tidak bergantung pada teks) serta satu perbaikan pesan
error di `notes_page.dart` (memakai `Failure.message` alih-alih `'$error'`).
Tidak ada aturan bisnis yang diubah.

Perubahan lain di luar `lib/`: `pubspec.yaml` menambahkan
`integration_test: sdk: flutter` pada `dev_dependencies`.

Kalau kode berubah di project Minggu 7, salinan ini harus disamakan kembali.
