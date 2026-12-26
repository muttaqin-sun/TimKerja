# TimKerja

**TimKerja** adalah aplikasi manajemen proyek dan kolaborasi tim berbasis Kanban yang dibangun menggunakan **Flutter** dan **Supabase**. Aplikasi ini dirancang untuk mempermudah pengelolaan papan proyek (*board*), pembagian kolom kerja (*list*), pelacakan tugas (*task*) secara *real-time*, diskusi tim, polling, notifikasi, serta pengelolaan berkas lampiran.

Versi aplikasi saat ini: **v1.2.0 (build 4)**.

---

## Fitur Utama & Status Pengembangan

| Modul | Status | Deskripsi Fungsional |
| :--- | :---: | :--- |
| **Autentikasi & Profil** | Selesai | Registrasi, login email/kata sandi, login Google, lupa kata sandi, pembaruan profil & foto avatar, inisial avatar otomatis, mode "Ingat saya", dan manajemen sesi. |
| **Manajemen Board** | Selesai | Pembuatan *board* dengan warna, cover, dan privasi (*Private* / *Workspace* / *Public*), kode unik *board*, bergabung via kode atau daftar publik, persetujuan permintaan bergabung, undangan anggota via email, pengaturan *board*, serta manajemen peran & izin anggota per *board*. |
| **Kanban Board & Realtime** | Selesai | Pembuatan, pengubahan nama, penguncian (*lock*), pengurutan, dan penghapusan kolom *list*; pemindahan & pengurutan *task* yang tersinkronisasi ke kolom `position` dan disiarkan secara *real-time* via Supabase Realtime. |
| **Detail Task & Lampiran** | Selesai | Kustomisasi warna/ukuran *cover*, status selesai & validasi manager, deskripsi, jadwal mulai/tenggat + pengingat per task, opsi *Add me to the card*, *checklist* subtask otomatis, komentar dengan @mention, anggota yang ditugaskan, serta lampiran (kamera, unggah file ke Supabase Storage, *clipboard*, tautan URL) dengan pratinjau layar penuh & unduhan lokal. |
| **Diskusi / Board Chat** | Selesai | Ruang obrolan khusus per *board* menggunakan Supabase Realtime, termasuk deteksi @mention untuk notifikasi. |
| **Polling & Voting** | Selesai | Pembuatan jajak pendapat dengan beberapa opsi, batas waktu, visibilitas hasil sebelum memilih, notifikasi pembuatan/penutupan, dan sinkronisasi *realtime*. |
| **Notifikasi** | Selesai | Pusat notifikasi aktivitas *real-time* (penugasan, tenggat waktu, mention, validasi/revisi, polling), status baca, hapus notifikasi, notifikasi sistem perangkat, dan navigasi langsung ke detail tugas/board terkait. |
| **Berkas & Laporan PDF** | Selesai | Pusat berkas yang mengagregasi seluruh lampiran tugas per *board*, serta laporan progres dan ekspor PDF. |
| **Pengaturan & Bantuan** | Selesai | Tema terang/gelap, preferensi skala ukuran teks yang tersimpan lokal, FAQ, About aplikasi, formulir Hubungi Kami, dan Laporkan Masalah yang tersimpan ke tabel `support_tickets`. |

> **Catatan:** Konten FAQ dan halaman About masih berada di kode aplikasi (statis) dan belum dikelola dari database.

---

## Teknologi & Package Utama

* **Framework UI:** Flutter (Dart)
* **Backend & Database:** Supabase (PostgreSQL, Auth, Realtime, Storage)
* **Package Terpasang:**
  * `supabase_flutter` — Klien utama untuk autentikasi, *query* database, *storage*, dan *realtime listener*.
  * `google_fonts` — Tipografi aplikasi.
  * `image_picker` — Pengambilan foto langsung dari kamera perangkat untuk lampiran *task* dan avatar profil.
  * `file_picker` — Pemilihan dokumen/berkas lokal untuk diunggah ke Supabase Storage.
  * `dio` — Pengunduhan berkas lampiran.
  * `path_provider` — Akses direktori *cache* sementara dan folder penyimpanan perangkat.
  * `open_filex` — Membuka berkas unduhan (PDF, dokumen, gambar) menggunakan aplikasi penampil bawaan perangkat.
  * `pdf` & `printing` — Pembuatan, pratinjau, dan ekspor laporan PDF.
  * `shared_preferences` — Penyimpanan preferensi lokal (tema, skala teks, "Ingat saya").
  * `flutter_local_notifications` — Menampilkan notifikasi sistem perangkat untuk aktivitas baru.

---

## Struktur Direktori Proyek

```text
lib/
├── main.dart                     # Titik masuk aplikasi & inisialisasi Supabase
├── data/
│   └── app_data.dart             # State management terpusat (AppDataController)
├── models/
│   ├── board_model.dart          # Model data board
│   ├── notification_model.dart   # Model data notifikasi
│   └── task_model.dart           # Model data task
├── services/
│   ├── app_preferences.dart      # Preferensi lokal (tema, teks, Ingat saya)
│   ├── auth_service.dart         # Layanan autentikasi pengguna
│   ├── profile_service.dart      # Layanan baca/ubah profil & avatar
│   ├── board_service.dart        # Layanan CRUD board, anggota & izin
│   ├── task_service.dart         # Layanan CRUD list, task, subtask, komentar, lampiran & anggota tugas
│   ├── chat_service.dart         # Layanan chat board realtime
│   ├── poll_service.dart         # Layanan polling & voting
│   ├── notification_service.dart # Layanan notifikasi database
│   ├── local_notification_service.dart # Notifikasi sistem perangkat
│   ├── pdf_report_service.dart   # Layanan pembuatan laporan PDF
│   ├── remember_me_storage.dart  # Penyimpanan sesi "Ingat saya"
│   └── support_service.dart      # Pengiriman tiket bantuan
├── screens/
│   ├── splash_screen.dart        # Layar pembuka & pengecekan sesi login
│   ├── sign_in_screen.dart       # Halaman masuk
│   ├── sign_up_screen.dart       # Halaman pendaftaran
│   ├── main_navigation_screen.dart # Navigasi bawah utama
│   ├── home_tab.dart             # Ringkasan board & tugas hari ini
│   ├── tasks_tab.dart            # Daftar seluruh tugas pengguna lintas board
│   ├── notifications_tab.dart    # Pusat notifikasi
│   ├── profile_tab.dart          # Profil & menu pengaturan akun
│   ├── create_board_screen.dart  # Form pembuatan board baru
│   ├── board_screen.dart         # Papan Kanban utama (Realtime)
│   ├── board_chat_screen.dart    # Halaman chat internal board
│   ├── task_detail_screen.dart   # Halaman detail lengkap tugas
│   ├── board_settings/           # Pengaturan board (general, members, lists, polling, files, reports)
│   └── settings/                 # Pengaturan akun, tampilan, bantuan, & tentang aplikasi
├── theme/
│   └── app_theme.dart            # Definisi warna, tipografi, radius, dan spasi global
└── widgets/
    ├── attachment_viewer.dart    # Full-screen image viewer & modal unduh dokumen
    └── ...                       # Komponen UI reusable lainnya
docs/
├── sql/
│   ├── 2026-12-25_step3_board_member_permissions.sql
│   └── 2026-12-25_step8_task_member_self_assign.sql
├── ARCHITECTURE.md
├── DATABASE_SUPABASE.md
├── GIT_WORKFLOW.md
├── MODULES_SPEC.md
└── ROADMAP_CHANGELOG.md
```

---

## Panduan Instalasi & Menjalankan Proyek

### 1. Prasyarat
* Flutter SDK (disarankan versi stabil terbaru)
* Akun dan proyek aktif di [Supabase](https://supabase.com)
* Android Studio / VS Code dengan perangkat fisik atau emulator

### 2. Konfigurasi Lokal
1. **Clone repositori dan pindah ke branch pengembangan:**
   ```bash
   git clone https://github.com/muttaqin-sun/TimKerja.git
   cd TimKerja
   git checkout develop
   ```
2. **Pasang seluruh dependensi Flutter:**
   ```bash
   flutter pub get
   ```
3. **Konfigurasi Kredensial Supabase:**
   Pastikan `SUPABASE_URL` dan `SUPABASE_ANON_KEY` pada inisialisasi di `lib/main.dart` telah disesuaikan dengan kredensial proyek Supabase milikmu.
4. **Siapkan Skema Database, Storage & RLS:**
   * Buat *bucket* publik `task-attachments`, `board-covers`, dan `avatars` di Supabase Storage sesuai konfigurasi di [`docs/DATABASE_SUPABASE.md`](docs/DATABASE_SUPABASE.md).
   * Pastikan tabel dasar, fungsi RPC (`join_board_by_code`, `invite_board_member_by_email`), serta publikasi Realtime tersedia.
   * Jalankan skrip migrasi di **Supabase SQL Editor** secara berurutan:
     1. `docs/sql/2026-12-25_step3_board_member_permissions.sql`
     2. `docs/sql/2026-12-25_step8_task_member_self_assign.sql`
5. **Jalankan Aplikasi:**
   ```bash
   flutter run
   ```

---

## Build Rilis APK & AAB

```powershell
flutter clean
flutter pub get
flutter test
flutter build apk --release
flutter build appbundle --release
```

Hasil build:
* **APK:** `build/app/outputs/flutter-apk/app-release.apk`
* **AAB:** `build/app/outputs/bundle/release/app-release.aab`

Konfigurasi signing release Android memakai `android/key.properties` dan file keystore lokal. Jangan commit file tersebut ke repositori publik.

---

## Dokumentasi Teknis Terkait

Dokumentasi proyek dipisahkan berdasarkan perannya di dalam folder `docs/`:
1. [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — Arsitektur lapisan UI, *state management*, *service*, dan *realtime*.
2. [`docs/DATABASE_SUPABASE.md`](docs/DATABASE_SUPABASE.md) — Skema tabel PostgreSQL, *policy* RLS, Storage, dan Realtime.
3. [`docs/MODULES_SPEC.md`](docs/MODULES_SPEC.md) — Spesifikasi alur kerja setiap fitur aplikasi.
4. [`docs/GIT_WORKFLOW.md`](docs/GIT_WORKFLOW.md) — Aturan *branching* Git Flow (`main`, `develop`, `feature/*`).
5. [`docs/ROADMAP_CHANGELOG.md`](docs/ROADMAP_CHANGELOG.md) — Peta jalan pengembangan dan catatan riwayat perbaikan.
6. [`docs/sql/`](docs/sql/) — Skrip migrasi SQL untuk izin anggota board dan penugasan mandiri task.
