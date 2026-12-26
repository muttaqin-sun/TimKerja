# TimKerja

**TimKerja** adalah aplikasi manajemen proyek dan kolaborasi tim berbasis Kanban yang dibangun dengan **Flutter** dan **Supabase**. Versi aplikasi saat ini: **v1.2.0 (build 4)**.

Dokumentasi lengkap berbahasa Indonesia tersedia di [`readme_timkerja.md`](readme_timkerja.md).

## Fitur Utama

| Modul | Status | Ringkasan |
| :--- | :---: | :--- |
| **Autentikasi & Profil** | Selesai | Registrasi, login email/kata sandi, login Google, reset kata sandi, profil, avatar, dan mode "Ingat saya". |
| **Board & Keanggotaan** | Selesai | Board Private/Workspace/Public, kode undangan, undangan via email, persetujuan bergabung, peran per-board, dan izin anggota yang tersimpan di database. |
| **Kanban & Realtime** | Selesai | CRUD kolom/list, kunci kolom, drag-and-drop kartu, pengurutan, penyimpanan posisi, dan sinkronisasi Supabase Realtime. |
| **Detail Task** | Selesai | Cover, deskripsi, jadwal & pengingat, subtask, komentar dengan @mention, anggota yang ditugaskan, validasi manager, dan penguncian tugas overdue. |
| **Lampiran & Berkas** | Selesai | Unggah foto/dokumen ke Supabase Storage, tautan, pratinjau, unduh lokal, serta pusat berkas yang mengagregasi lampiran tugas. |
| **Diskusi Board** | Selesai | Chat real-time per board melalui Supabase Realtime. |
| **Polling & Voting** | Selesai | Polling dengan opsi jawaban, batas waktu, visibilitas hasil, notifikasi, dan sinkronisasi real-time. |
| **Notifikasi & Laporan** | Selesai | Notifikasi real-time + notifikasi sistem perangkat, deep-link ke detail task, laporan PDF, dan tiket bantuan. |
| **Pengaturan & Tampilan** | Selesai | Tema terang/gelap, skala ukuran teks yang tersimpan di perangkat, FAQ, dan About. |

## Teknologi

- **Framework:** Flutter (Dart)
- **Backend:** Supabase (PostgreSQL, Auth, Realtime, Storage)
- **Package utama:** `supabase_flutter`, `google_fonts`, `image_picker`, `file_picker`, `dio`, `path_provider`, `open_filex`, `pdf`, `printing`, `shared_preferences`, `flutter_local_notifications`

## Menjalankan Proyek

```powershell
git clone https://github.com/muttaqin-sun/TimKerja.git
cd TimKerja
git checkout develop
flutter pub get
```

1. Sesuaikan `SUPABASE_URL` dan `SUPABASE_ANON_KEY` di `lib/main.dart`.
2. Siapkan proyek Supabase:
   - Buat bucket publik `task-attachments`, `board-covers`, dan `avatars`.
   - Pastikan skema dasar tabel dan RPC (`join_board_by_code`, `invite_board_member_by_email`) tersedia.
   - Jalankan migrasi SQL secara berurutan di **Supabase SQL Editor**:
     1. `docs/sql/2026-12-25_step3_board_member_permissions.sql`
     2. `docs/sql/2026-12-25_step8_task_member_self_assign.sql`
3. Jalankan aplikasi:

```powershell
flutter run
```

Detail skema database, RLS, Storage, dan Realtime ada di [`docs/DATABASE_SUPABASE.md`](docs/DATABASE_SUPABASE.md).

## Build Rilis

```powershell
flutter clean
flutter pub get
flutter test
flutter build apk --release
flutter build appbundle --release
```

- APK: `build/app/outputs/flutter-apk/app-release.apk`
- AAB: `build/app/outputs/bundle/release/app-release.aab`

Konfigurasi signing release Android memakai `android/key.properties` dan file keystore lokal. Jangan commit file tersebut ke GitHub.

## Dokumentasi

1. [`readme_timkerja.md`](readme_timkerja.md) — README lengkap proyek.
2. [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — Arsitektur lapisan UI, state management, service, dan realtime.
3. [`docs/DATABASE_SUPABASE.md`](docs/DATABASE_SUPABASE.md) — Skema tabel PostgreSQL, policy RLS, Storage, dan Realtime.
4. [`docs/MODULES_SPEC.md`](docs/MODULES_SPEC.md) — Spesifikasi alur kerja setiap fitur.
5. [`docs/GIT_WORKFLOW.md`](docs/GIT_WORKFLOW.md) — Aturan branching dan rilis Git Flow.
6. [`docs/ROADMAP_CHANGELOG.md`](docs/ROADMAP_CHANGELOG.md) — Roadmap pengembangan dan changelog rilis.
