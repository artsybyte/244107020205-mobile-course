Berkas di folder ini adalah **salinan** dari kode yang benar-benar dipakai
aplikasi, bukan sumber utama.

Sumber kanonik tetap di `07-week-7-clean-architecture/campus_notify/`. Salinan
dibuat agar folder portofolio minggu 11 bisa dibaca berdiri sendiri.

| Berkas di sini | Sumber kanonik |
|:---------------|:---------------|
| `main.dart` | `07-week-7-clean-architecture/campus_notify/lib/main.dart` |
| `router.dart` | `07-week-7-clean-architecture/campus_notify/lib/router.dart` **(baru)** |
| `routes.dart` | `07-week-7-clean-architecture/campus_notify/lib/routes.dart` |
| `pages/home_page.dart` | `07-week-7-clean-architecture/campus_notify/lib/pages/home_page.dart` |
| `pages/login_page.dart` | `07-week-7-clean-architecture/campus_notify/lib/pages/login_page.dart` |
| `messaging/push_service.dart` | `07-week-7-clean-architecture/campus_notify/lib/messaging/push_service.dart` |
| `features/notes/data/models/note_model.dart` | `.../lib/features/notes/data/models/note_model.dart` |
| `features/notes/data/repositories/note_repository_impl.dart` | `.../lib/features/notes/data/repositories/note_repository_impl.dart` |
| `features/notes/domain/repositories/note_repository.dart` | `.../lib/features/notes/domain/repositories/note_repository.dart` |
| `features/notes/domain/usecases/get_notes.dart` | `.../lib/features/notes/domain/usecases/get_notes.dart` |
| `features/notes/presentation/pages/notes_page.dart` | `.../lib/features/notes/presentation/pages/notes_page.dart` |
| `features/notes/presentation/providers/notes_providers.dart` | `.../lib/features/notes/presentation/providers/notes_providers.dart` |

Berkas yang **tidak** disalin (tidak berubah, tetap dipakai apa adanya):
`lib/core/failure.dart`, `lib/core/format.dart`, `lib/data/*`,
`lib/features/auth/**`, `lib/providers/*`, `lib/pages/announcement_page.dart`.

Test yang disesuaikan: `test/get_notes_test.dart` (signature `fetchNotes`
sekarang menerima `limit` dan `offset`).

Harness profiling **tidak** disalin ke sini karena bukan bagian aplikasi.
Letaknya di `07-week-7-clean-architecture/campus_notify/tool/perf/`.

Kalau kode berubah di project Minggu 7, salinan ini harus disamakan kembali.
