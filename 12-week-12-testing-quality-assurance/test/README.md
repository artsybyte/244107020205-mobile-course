Folder ini adalah **salinan** isi `07-week-7-clean-architecture/campus_notify/test/`
ditambah `integration_test/app_test.dart`. Sumber kanonik tetap di project
Minggu 7.

Jalankan dari project kanonik:

```bash
cd 07-week-7-clean-architecture/campus_notify
flutter test                    # 50 test
flutter test --coverage         # + coverage/lcov.info
```

## Rincian berkas

| Berkas | Jenis | Jumlah test | Yang diuji |
|:-------|:------|------------:|:-----------|
| `auth_login_usecase_test.dart` | unit | 5 | validasi email/kata sandi, trim, penerusan failure |
| `auth_notifier_test.dart` | unit | 5 | status awal dari token, login sukses/gagal, logout |
| `auth_push_test.dart` | unit | 3 | `routeFromMessage` untuk payload FCM |
| `core_format_test.dart` | unit | 3 | format tanggal & normalisasi route |
| `failure_mapping_test.dart` | unit | 7 | `Failure.fromObject` + kasus tepi |
| `get_notes_test.dart` | unit | 4 | penerusan `limit`/`offset`, daftar kosong, failure |
| `note_model_test.dart` | unit | 5 | `NoteModel.fromMap`/`toMap`, regresi `updatedAt` |
| `notes_notifier_test.dart` | unit | 7 | pagination `hasMore`, `loadMore`, error, `refresh` |
| `login_page_widget_test.dart` | widget | 5 | tampilan awal, input tidak valid, sukses, gagal |
| `notes_page_widget_test.dart` | widget | 6 | loading, error + retry, kosong, daftar, footer |
| `support/fakes.dart` | pendukung | — | `FakeNoteRepository`, `FakeAuthRepository`, `FakeTokenStore` |
| `../integration_test/app_test.dart` | integrasi | 1 | login → Beranda → daftar Catatan |

## Fake repository

| Fake | Menggantikan | Kemampuan |
|:-----|:-------------|:----------|
| `FakeNoteRepository` | `NoteRepositoryImpl` (SQLite) | data terkontrol, kegagalan permanen, gagal-sekali, `handler` bebas, mencatat `(limit, offset)` |
| `FakeAuthRepository` | `AuthRepositoryImpl` (jaringan + jeda 500 ms) | sesi sukses, `Failure` tertentu, melempar exception |
| `FakeTokenStore` | `TokenStore` (`flutter_secure_storage`) | penyimpanan in-memory, hitungan `save`/`clear` |

Catatan: `test/widget_test.dart` lama (isinya `expect(true, isTrue)`) dihapus
pada minggu ini karena tidak memeriksa perilaku apa pun.
