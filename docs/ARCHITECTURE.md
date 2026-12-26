# Arsitektur Aplikasi — TimKerja

Dokumen ini menjelaskan struktur arsitektur kode Flutter pada proyek **TimKerja** versi **1.2.0**, pola pengelolaan *state*, alur komunikasi dengan backend Supabase, serta mekanisme otorisasi, sinkronisasi data *real-time*, dan pengelolaan berkas.

---

## 1. Gambaran Umum Pola Arsitektur

**TimKerja** menerapkan pendekatan **Layered Architecture (3 Lapis)** yang dipadukan dengan **Centralized Reactive State Management** menggunakan `ChangeNotifier` bawaan Flutter:

```text
┌─────────────────────────────────────────────────────────────────┐
│                    1. PRESENTATION LAYER (UI)                   │
│   screens/ (BoardScreen, TaskDetailScreen, BoardChatScreen...)  │
│   widgets/ (AttachmentViewer, MentionSuggestionBox, ...)        │
│   theme/   (AppColors, AppTextStyles, AppRadius, AppSpacing)    │
└───────────────────────────────┬─────────────────────────────────┘
                                │ ListenableBuilder / Action Calls
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                 2. STATE & DOMAIN LAYER (MEMORY)                │
│   data/app_data.dart  ──► AppDataController (ChangeNotifier)    │
│   models/             ──► BoardModel, TaskModel, Notification   │
└───────────────────────────────┬─────────────────────────────────┘
                                │ Async Service Calls
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│               3. SERVICE & INFRASTRUCTURE LAYER                 │
│   services/  ──► AuthService, ProfileService, BoardService,     │
│                  TaskService, ChatService, PollService,         │
│                  NotificationService, LocalNotificationService, │
│                  PdfReportService, SupportService, Preferences  │
│   main.dart  ──► Global SupabaseClient & Realtime Channels      │
└───────────────────────────────┬─────────────────────────────────┘
                                │ HTTPS / WebSocket (WSS)
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                       SUPABASE BACKEND                          │
│   PostgreSQL + RLS  │  Supabase Auth  │  Realtime  │  Storage   │
└─────────────────────────────────────────────────────────────────┘
```

---

## 2. Pembagian Tanggung Jawab Tiap Lapisan

### A. Presentation Layer (`lib/screens/`, `lib/widgets/`, `lib/theme/`)
Lapisan ini bertugas merender antarmuka dan menangkap interaksi pengguna. Sebagian besar aksi diteruskan ke `AppDataController` atau service:

* **Screens (`lib/screens/`)**: alur autentikasi (`splash_screen.dart`, `sign_in_screen.dart`, `sign_up_screen.dart`), navigasi utama 4 tab (`home_tab.dart`, `tasks_tab.dart`, `notifications_tab.dart`, `profile_tab.dart`), ruang kerja kolaborasi (`board_screen.dart`, `task_detail_screen.dart`, `board_chat_screen.dart`), serta sub-modul pengaturan di `board_settings/` (`general_tab`, `members_tab`, `lists_tab`, `polling_tab`, `files_tab`, `reports_tab`) dan `settings/` (akun, tampilan, FAQ, bantuan, tentang).
* **Widgets (`lib/widgets/`)**: komponen antarmuka yang dapat digunakan ulang, termasuk `AttachmentViewer` untuk pratinjau gambar layar penuh (*pinch-to-zoom*) dan modal unduhan dokumen, serta `MentionSuggestionBox` untuk saran @mention.
* **Theme (`lib/theme/app_theme.dart`)**: sumber kebenaran untuk palet warna (`AppColors`), gaya tipografi (`AppTextStyles`), sudut lengkung (`AppRadius`), jarak tata letak (`AppSpacing`), `AppThemeController` (mode terang/gelap), dan skala ukuran teks (`AppTextSize`).

### B. State Management Layer (`lib/data/app_data.dart`)
Seluruh *state* sesi pengguna, daftar *board*, daftar *task*, aktivitas, dan notifikasi disimpan di dalam singleton **`AppDataController.instance`**:

* **Reaktivitas UI**: halaman seperti `BoardScreen`, `TaskDetailScreen`, `HomeTab`, dan `TasksTab` membungkus pohon widget dengan `ListenableBuilder(listenable: AppDataController.instance, ...)`. Setiap `notifyListeners()` memicu render ulang UI terkait.
* **Konsistensi Tipe Data**: koleksi utama dideklarasikan eksplisit sebagai `List<Map<String, dynamic>>` (`boards` dan `tasks`), serta pencarian `.firstWhere()` memakai `orElse: () => <String, dynamic>{}` untuk mencegah *runtime type error*.
* **Otorisasi per-board**: `canManageBoard`, `canPerformBoardAction`, `canUserEditTask`, dan `canUserDeleteTask` menghitung hak akses dari data board lokal yang disinkronkan dengan kolom izin di database.
* **Strategi Pembaruan Data**:
  * *Optimistic Update*: dipakai pada interaksi cepat seperti mencentang subtask, memindahkan kartu, atau mengunci list agar UI terasa instan sebelum request jaringan selesai.
  * *Verified Update*: dipakai pada operasi destruktif atau yang bergantung pada ID database seperti menghapus list (`deleteBoardList`), membuat task (`addTask`), menyimpan penugasan (`updateTaskAssignees` + `syncTaskMembers`), dan mengunggah lampiran, di mana UI menunggu konfirmasi Supabase. Bila sinkronisasi penugasan gagal, state dimuat ulang dari server agar UI tidak berbeda dari database.

### C. Service & Backend Layer (`lib/services/`)
Setiap domain data diisolasi ke dalam kelas layanan statis yang berkomunikasi dengan klien global `supabase` dari `lib/main.dart`:

| File Service | Tanggung Jawab Utama |
| :--- | :--- |
| `auth_service.dart` | Registrasi, login email/kata sandi, login Google, reset kata sandi, logout, dan pengecekan sesi. |
| `profile_service.dart` | Membaca/memperbarui profil (`profiles`), mengganti kata sandi, dan mengunggah avatar ke bucket `avatars`. |
| `board_service.dart` | CRUD `boards`, kode undangan, bergabung via kode/RPC publik, persetujuan permintaan bergabung, undangan via email (RPC), daftar board, cover board, serta pengaturan izin anggota. |
| `task_service.dart` | CRUD `board_lists`, `tasks`, `subtasks`, `task_comments`, `task_attachments`, dan `task_members`; unggah/hapus berkas di bucket `task-attachments`; pencarian task tunggal untuk deep-link; validasi/revisi tugas. |
| `chat_service.dart` | Mengambil dan mengirim pesan `messages`, serta berlangganan channel Realtime pesan baru per board. |
| `poll_service.dart` | CRUD `polls`, `poll_options`, dan `poll_votes` beserta konversi batas waktu ke UTC. |
| `notification_service.dart` | Membuat, membaca, menandai baca, dan menghapus baris `notifications`. |
| `local_notification_service.dart` | Menampilkan notifikasi sistem perangkat (Android/iOS/Linux) dan meminta izin notifikasi. |
| `pdf_report_service.dart` | Menyusun dokumen PDF ringkasan board dari data lokal dan menampilkan pratinjau/ekspor melalui `printing`; logo bersifat opsional dan tidak menggagalkan pembuatan PDF bila tidak tersedia. |
| `support_service.dart` | Mengirim tiket **Hubungi Kami** dan **Laporkan Masalah** ke `support_tickets` lengkap dengan metadata perangkat dan versi aplikasi (`1.2.0`). |
| `app_preferences.dart` | Menyimpan preferensi lokal (`SharedPreferences`): tema, skala teks, "Ingat saya", dan email terakhir. |
| `remember_me_storage.dart` | Menyimpan/menghapus sesi yang dipersistenkan untuk fitur "Ingat saya". |

---

## 3. Alur Sinkronisasi Supabase Realtime

Agar perubahan dari satu anggota tim langsung muncul di layar anggota lain tanpa keluar ke halaman *Home* atau refresh manual, aplikasi menggunakan saluran WebSocket `RealtimeChannel`:

```text
User A (Menambah/Geser List atau Task)
   │
   ▼
Supabase PostgreSQL (INSERT / UPDATE / DELETE)
   │
   ▼ (Broadcast via publication: supabase_realtime)
RealtimeChannel ('public:board_<boardId>') di BoardScreen User B
   │
   ▼ (Trigger callback onPostgresChanges)
AppDataController.instance.loadTasksForBoard(boardId)
   │
   ▼ (Fetch ulang board_lists & tasks terbaru + notifyListeners())
UI Kanban User B otomatis ter-render ulang
```

Saluran realtime yang aktif:

| Lokasi | Tabel | Fungsi |
| :--- | :--- | :--- |
| `BoardScreen` | `board_lists`, `tasks` | Menyegarkan kolom dan kartu pada board yang sedang dibuka. |
| `PollingTab` | `polls`, `poll_options`, `poll_votes` | Memperbarui polling dan hasil suara secara langsung. |
| `BoardChatScreen` / `ChatService` | `messages` (INSERT) | Menambahkan pesan baru ke ruang obrolan board. |
| `AppDataController` (notifikasi) | `notifications` (INSERT, filter `user_id`) | Menambah notifikasi ke daftar dan menampilkan notifikasi sistem perangkat. |
| `AppDataController` (global sync) | `tasks`, `task_members`, `activity_logs` | Menyegarkan tugas, penugasan, dan aktivitas di Home/Tasks lintas board dengan debounce. |

* **Siklus Hidup Channel**: subscription dipasang di `initState()` layar aktif atau saat inisialisasi sesi, dan dilepas melalui `removeChannel(...)`/`unsubscribe()` pada `dispose()` atau saat inisialisasi ulang untuk mencegah kebocoran memori.
* **Publikasi Database**: daftar tabel yang perlu didaftarkan ke publikasi `supabase_realtime` ada di `docs/DATABASE_SUPABASE.md` bagian 6.

---

## 4. Arsitektur Pengelolaan Berkas & Lampiran

Alur unggah dan pratinjau lampiran pada `TaskDetailScreen` memisahkan penyimpanan fisik berkas dengan metadata database serta membedakan direktori lokal saat berkas dibuka vs diunduh permanen:

1. **Alur Unggah (`Upload`)**:
   * Pengguna memilih sumber lampiran: **Kamera** (`image_picker`), **File Lokal** (`file_picker`), **Clipboard**, atau **Tautan URL**.
   * Untuk foto/file fisik, `TaskService.uploadAndAttachFile()` mengunggah berkas ke bucket publik **`task-attachments`** di Supabase Storage dengan jalur `<taskId>/<timestamp>.<ext>`, mengambil *Public URL*-nya, lalu mencatat metadata (`name`, `url`, `type`) ke tabel `task_attachments`.
   * Indikator unggah bersifat *indeterminate* hingga unggahan selesai; tidak ada progres persentase simulasi.
2. **Alur Pratinjau & Unduhan (`AttachmentViewer`)**:
   * **Gambar (`type == 'image'`)**: dibuka dalam layar penuh (`_FullScreenImagePage`) dengan dukungan *pinch-to-zoom* (`InteractiveViewer`) dan tombol unduh langsung.
   * **Dokumen (`type == 'file'`)**: membuka *bottom sheet* informasi berkas dengan dua opsi unduhan menggunakan `Dio`:
     * **Buka File**: mengunduh ke direktori *cache* sementara (`getTemporaryDirectory()`) lalu membukanya via `open_filex`.
     * **Download**: mengunduh dan menyimpan berkas secara permanen ke direktori publik perangkat.
   * **Tautan (`type == 'link'`)**: menyalin URL langsung ke *clipboard* perangkat.
3. **Pusat Berkas Board (`FilesTab`)**: mengagregasi seluruh `task_attachments` dari task-task pada board, dengan pencarian, filter jenis (gambar/dokumen/tautan), pratinjau, dan pintasan membuka task terkait. Tidak ada tabel `files` terpisah.
4. **Cover Board & Avatar**: cover board diunggah ke bucket **`board-covers`** dengan jalur `<userId>/cover_<timestamp>.<ext>` dan URL-nya disimpan di `boards.cover_url`; avatar diunggah ke bucket **`avatars`** dengan jalur `<userId>/avatar_<timestamp>.<ext>` dan URL-nya disimpan di `profiles.avatar_url`.
5. **Laporan PDF (`ReportsTab` / `PdfReportService`)**: ringkasan progres dihitung dari data board/task/subtask di aplikasi lalu diekspor sebagai PDF melalui `printing`; tidak ada arsip laporan di database.

---

## 5. Keamanan & Otorisasi Berlapis

Otorisasi diterapkan di dua tempat:

1. **UI / Controller (Flutter)**:
   * `AppDataController.canManageBoard(boardId)` → pembuat board atau anggota berstatus `approved` dengan role `owner`/`manager`/`admin`.
   * `canPerformBoardAction(boardId, permission)` → pengelola selalu boleh; anggota biasa mengikuti `memberPermissions` board (`create_card`, `edit_card`, `delete_card`, `invite_member`).
   * `canUserEditTask(taskId)` → pengelola selalu boleh; anggota biasa wajib punya `edit_card` dan tidak terkunci karena tugas *overdue*.
   * `canUserDeleteTask(taskId)` → mengikuti izin `delete_card` (default anggota biasa: tidak boleh).
2. **Database (Supabase RLS & RPC)**:
   * Policy `tasks`, `subtasks`, dan `task_attachments` memakai helper `board_member_can`/`task_member_can` (`docs/sql/2026-12-25_step3_board_member_permissions.sql`).
   * Policy `task_members_insert_self` mengizinkan anggota menambahkan dirinya sendiri ke task jika memiliki `edit_card` (`docs/sql/2026-12-25_step8_task_member_self_assign.sql`).
   * `invite_board_member_by_email` memeriksa izin `invite_member` di server sebagai `security definer`.
   * Detail lengkap policy, Storage, dan Realtime ada di `docs/DATABASE_SUPABASE.md`.
