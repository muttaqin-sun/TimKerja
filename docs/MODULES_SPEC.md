# Spesifikasi Fitur & Modul — TimKerja

Dokumen ini menjabarkan spesifikasi fungsional, alur interaksi pengguna, serta aturan pemrosesan data pada setiap modul aplikasi **TimKerja** versi **1.2.0**.

---

## 1. Autentikasi & Manajemen Profil

* **File Terkait:** `splash_screen.dart`, `sign_in_screen.dart`, `sign_up_screen.dart`, `profile_tab.dart`, `settings/account_settings_screen.dart`, `settings/appearance_screen.dart`, `auth_service.dart`, `profile_service.dart`, `app_preferences.dart`, `remember_me_storage.dart`
* **Alur Fungsional:**
  1. **Pengecekan Sesi Awal:** Saat aplikasi dibuka, `SplashScreen` memeriksa status sesi Supabase Auth (`currentSession`), memuat profil, daftar *board*, daftar tugas, notifikasi, aktivitas, dan memulai *deadline watcher* sebelum masuk ke `MainNavigationScreen`.
  2. **Registrasi & Login:** Mendukung registrasi dan login email/kata sandi serta **Lanjut/Daftar dengan Google**. Peran akun global (`Anggota Tim` atau `Pembuat Board/Manager`) dipilih saat pendaftaran; peran ini bukan penentu otorisasi di dalam board (lihat bagian 2).
  3. **Lupa Kata Sandi:** Mengirim email reset kata sandi melalui `AuthService.resetPassword`.
  4. **Ingat Saya:** Preferensi "Ingat saya" dan email terakhir disimpan lokal; sesi yang dipersistenkan dikelola `RememberMeStorage` dan dibersihkan saat logout.
  5. **Profil & Inisial Otomatis:** Pengguna dapat mengubah nama, foto avatar (unggah ke bucket `avatars`, URL disimpan di `profiles.avatar_url`), dan kata sandi. Inisial 1–2 huruf dibentuk otomatis sebagai fallback avatar.
  6. **Tampilan:** Pengguna dapat memilih tema Terang/Gelap dan skala ukuran teks Kecil/Normal/Besar melalui `AppearanceScreen`; preferensi disimpan di `SharedPreferences` dan diterapkan kembali saat aplikasi dibuka.
  7. **Reset Sesi:** Saat logout, `AppDataController.resetUserSession()` membersihkan profil, `boards`, `tasks`, `notifications`, `recentActivities`, dan indeks navigasi dari memori lokal.

---

## 2. Manajemen Board & Keanggotaan

* **File Terkait:** `home_tab.dart`, `create_board_screen.dart`, `settings/my_boards_screen.dart`, `board_settings/`, `board_service.dart`, `app_data.dart`
* **Alur Fungsional:**
  1. **Pembuatan Board:** Pengguna menentukan judul, deskripsi, warna tema, cover opsional (bucket `board-covers`), dan privasi:
     * **Private:** hanya anggota terundang; bergabung via kode membuat permintaan `pending` yang menunggu persetujuan pengelola.
     * **Workspace:** tidak tampil di daftar publik; siapa pun dengan kode board langsung bergabung sebagai anggota `approved`.
     * **Public:** tampil di daftar Board Publik dan dapat langsung diikuti sebagai anggota `approved`.
     Database otomatis menghasilkan kode undangan unik (`code`) dan mendaftarkan pembuat sebagai Owner di `board_members`.
  2. **Bergabung via Kode / Board Publik:** `joinBoardByCode` memanggil RPC server-side `join_board_by_code`; `joinPublicBoard` memvalidasi privasi `Public` lalu menambahkan keanggotaan.
  3. **Undangan via Email:** Pengguna dengan izin `invite_member` (pengelola selalu boleh; anggota biasa mengikuti kolom `allow_member_invite_member`) mengundang via RPC `invite_board_member_by_email`.
  4. **Persetujuan Bergabung:** Pengelola melihat daftar `pendingMembers` pada `MembersTab` dan dapat menyetujui (`approved`) atau menolak (menghapus baris `board_members`).
  5. **Peran per-Board:** Otorisasi memakai `canManageBoard(boardId)` — pembuat board atau anggota berstatus `approved` dengan role `owner`, `manager`, atau `admin` (ditampilkan sebagai **Admin**). Pengelola dapat mengubah anggota lain menjadi Admin Board (`Manager`) atau Anggota Biasa (`Member`) melalui `MembersTab`.
  6. **Izin Anggota Board:** Pengelola dapat mengatur izin anggota biasa di `GeneralTab`, tersimpan di kolom `boards`:
     * `create_card` (`allow_member_create_card`, default `true`)
     * `edit_card` (`allow_member_edit_card`, default `true`)
     * `delete_card` (`allow_member_delete_card`, default `false`)
     * `invite_member` (`allow_member_invite_member`, default `false`)
     Izin ditegakkan di UI dan RLS database (lihat `docs/DATABASE_SUPABASE.md`).
  7. **Aksi Lain:** Pengelola dapat mengubah pengaturan umum, mengarsipkan board (judul diberi awalan `[Arsip]` dan privasi menjadi `Private`), atau menghapus board permanen. Anggota biasa dapat keluar dari board (`leaveBoard`).

---

## 3. Papan Kanban & Sinkronisasi Realtime

* **File Terkait:** `board_screen.dart`, `task_service.dart`, `app_data.dart`
* **Alur Fungsional:**
  1. **Manajemen Kolom List (`board_lists`):**
     * **Tambah List:** Menyimpan kolom baru dengan `position` sesuai urutan kolom.
     * **Ubah Nama (`renameBoardList`):** Memperbarui judul di `board_lists` dan menyinkronkan `tasks.list_name` untuk seluruh task di kolom tersebut.
     * **Kunci Kolom (`toggleListLock`):** Menandai `is_locked = true` sehingga kartu di kolom terkunci dari perubahan/penambahan sesuai aturan UI.
     * **Hapus List (`deleteBoardList`):** Menghapus task pada `tasks` di kolom tersebut terlebih dahulu (mencegah konflik foreign key), lalu menghapus baris `board_lists` dan memverifikasi hasil dengan `.select()`.
  2. **Interaksi Kartu Task:** Pengguna dapat memindahkan kartu antar kolom maupun mengatur ulang posisinya (`moveTaskToList`), serta mengurutkan kartu **Selesai ke Bawah** (`sortTasksByStatus`) dan menyimpan urutan ke kolom `tasks.position` (`saveTaskOrder`). Jika penyimpanan urutan gagal, board dimuat ulang dari server.
  3. **Sinkronisasi Langsung:** `BoardScreen` membuka `RealtimeChannel` pada tabel `board_lists` dan `tasks`; perubahan dari anggota lain memicu `loadTasksForBoard(boardId)`. Sinkronisasi global di `AppDataController` juga mendengarkan `tasks`, `task_members`, dan `activity_logs` untuk memperbarui Home/Tasks.

---

## 4. Detail Task, Penugasan, Validasi, Subtask, Komentar & Lampiran

* **File Terkait:** `task_detail_screen.dart`, `attachment_viewer.dart`, `task_service.dart`, `app_data.dart`, `upload_progress_card.dart`
* **Alur Fungsional:**
  1. **Cover Kartu (`setTaskCover`):** Mendukung pilihan warna preset dengan dua mode tampilan: *Header* (mewarnai area atas) dan *Full* (banner penuh di bagian atas layar detail).
  2. **Deskripsi & Status:** Deskripsi disimpan dengan tombol konfirmasi/batal. Status kelengkapan mengikuti `is_done`/`status` dan dapat dipengaruhi progres subtask.
  3. **Jadwal, Pengingat & Add me to the card:**
     * Mendukung `start_date`/`start_time` dan `due_date`/`due_time` (pilihan cepat maupun pemilih kustom).
     * Setiap task memiliki pilihan *reminder*; `reminderLeadTimeFor` mengubahnya menjadi ambang waktu sebelum tenggat. `checkAndNotifyTaskDeadlines` hanya mengirim notifikasi setelah ambang tercapai, lalu menandai `due_notified = true` agar tidak berulang.
     * Menerima notifikasi **Due Dates** adalah anggota task yang ditugaskan; bila task belum punya assignee, fallback ke anggota board. Pengelola board juga disertakan sebagai penerima pengingat.
     * Opsi **Add me to the card** menambahkan pengguna saat ini ke `task_members` (jika belum menjadi anggota task) selama ia lolos `canUserEditTask`; kegagalan menambah diri tidak membatalkan jadwal yang sudah tersimpan (`TaskDueDateUpdateResult.successAddSelfFailed`).
  4. **Checklist Subtask & Kalkulasi Status:** Pengguna dapat menambah, mencentang, dan menghapus subtask. Status task dihitung otomatis dari progres subtask: `0` selesai → **To Do**, sebagian → **In Progress**, semua selesai → **Done**.
  5. **Anggota Ditugaskan (`task_members`):**
     * **Pengelola board** dapat memilih/melepas anggota board mana pun melalui modal "Tugaskan Anggota". Penyimpanan memakai pola diff `syncTaskMembers` (insert yang baru, hapus yang dilepas) dan menyinkronkan state lokal hanya setelah database sukses; bila gagal, state dimuat ulang dari server.
     * **Anggota biasa** tidak dapat menugaskan orang lain; ia hanya dapat menambahkan dirinya sendiri lewat *Add me to the card* (wajib punya izin `edit_card`).
     * Penugasan ke anggota baru mengirim notifikasi kategori **Assignments** ke anggota tersebut (kecuali diri sendiri).
  6. **Validasi Manager:**
     * Saat anggota biasa menandai tugas selesai, status pengajuan menjadi `review_status = 'pending_review'` dan pengelola board menerima notifikasi **Perlu Validasi Tugas**.
     * Pengelola dapat **Menyetujui (Valid)** (`review_status = 'approved'`, task selesai) atau **Minta Revisi** beserta catatan (`review_status = 'revision'`, task kembali **In Progress**). Keputusan dikirim sebagai notifikasi ke anggota task.
  7. **Penguncian Overdue:** `canUserEditTask` mengizinkan pengelola selalu; anggota biasa wajib memiliki izin `edit_card` dan **tidak** terkunci oleh keterlambatan. Anggota biasa tidak dapat mengubah tugas yang sudah melewati tenggat hingga pengelola memperpanjang tenggat.
  8. **Komentar & @mention:** Komentar disimpan ke `task_comments`; teks yang menyebut anggota board memicu notifikasi kategori **Mentions** ke pengguna yang disebut.
  9. **Lampiran Multi-Sumber (`task_attachments` & `AttachmentViewer`):**
     * Saat `TaskDetailScreen` dibuka/dimuat ulang, lampiran diambil dari relasi `task_attachments` (termasuk lewat `fetchTaskById` untuk deep-link).
     * **Sumber input:** Kamera (`image_picker`), File (`file_picker`), Clipboard, dan Tautan URL.
     * Berkas fisik diunggah ke bucket `task-attachments` dengan tipe `'image'`/`'file'`; indikator unggah memakai `CircularProgressIndicator` *indeterminate* selama proses nyata berlangsung.
     * Ketuk gambar → pratinjau layar penuh dengan pinch-to-zoom dan unduh; ketuk dokumen → modal **Buka File** (cache + `open_filex`) atau **Download** (folder Download); ketuk tautan → salin URL ke clipboard. Tekan lama → konfirmasi hapus.

---

## 5. Rekap Tugas Lintas Board, Beranda & Aktivitas

* **File Terkait:** `home_tab.dart`, `tasks_tab.dart`, `task_service.dart`, `app_data.dart`
* **Alur Fungsional:**
  * `HomeTab` menampilkan daftar board yang diikuti pengguna, pintasan tugas jatuh tempo hari ini (`todayTasks`), serta log aktivitas terbaru (`recentActivities`) yang disimpan di tabel `activity_logs`.
  * `TasksTab` menampilkan tugas dari seluruh board yang diikuti pengguna. Filter **Tugas Saya** menyaring task yang `task_members`-nya memuat `userId` aktif. Tersedia filter status (`All`, `To Do`, `In Progress`, `Done`) dan pencarian judul.
  * `fetchAllUserTasks`/`fetchTasksForBoards` dibatasi keanggotaan board melalui relasi `board_members` dan RLS `tasks`, sehingga tugas board pribadi pengguna lain tidak bocor.

---

## 6. Diskusi Board, Polling, Berkas, Laporan & Notifikasi

| Modul | File Terkait | Spesifikasi Alur |
| :--- | :--- | :--- |
| **Board Chat** | `board_chat_screen.dart`, `chat_service.dart` | Ruang diskusi *real-time* per board (`messages`) dengan identifikasi pengirim. Pesan baru disiarkan via Supabase Realtime. Teks @mention memicu notifikasi **Mentions** ke anggota yang disebut. |
| **Polling & Voting** | `board_settings/tabs/polling_tab.dart`, `create_poll_screen.dart`, `poll_service.dart`, `app_data.dart` | Membuat polling (`polls`, `poll_options`) dengan opsi jawaban, batas waktu (disimpan UTC), visibilitas hasil sebelum memilih, dan opsi notifikasi selesai (`notify_on_end`). Satu pengguna hanya memiliki satu suara aktif per polling (bisa diubah selama polling aktif). Perubahan disinkronkan realtime; pembuatan dan berakhirnya polling mengirim notifikasi **Polls**. |
| **Pusat Berkas** | `board_settings/tabs/files_tab.dart` | Mengagregasi seluruh lampiran dari `task_attachments` semua task pada board, lengkap dengan pencarian, filter Gambar/Dokumen/Tautan, pratinjau, dan tombol membuka task terkait. Tidak ada tabel `files` terpisah. |
| **Laporan Progres** | `board_settings/tabs/reports_tab.dart`, `pdf_report_service.dart` | Menampilkan ringkasan progres board (filter periode Semua Waktu/Minggu Ini/Bulan Ini), rincian anggota, dan aktivitas; menghasilkan serta mengekspor laporan PDF melalui `printing`. |
| **Notifikasi** | `notifications_tab.dart`, `notification_service.dart`, `local_notification_service.dart`, `app_data.dart` | Mengelompokkan notifikasi berdasarkan kategori (**Due Dates**, **Assignments**, **Mentions**, **Polls**), mendukung tandai dibaca, tandai semua dibaca, dan hapus. Notifikasi baru masuk via Realtime dan memicu notifikasi sistem perangkat. Mengetuk notifikasi tugas memuat task terlebih dahulu (`ensureTaskLoaded`) lalu membuka `TaskDetailScreen`; notifikasi polling/mention diarahkan ke layar board/chat terkait. Tugas yang sudah dihapus/tidak dapat diakses menampilkan pesan yang sesuai. |

---

## 7. Pengaturan, Bantuan & Tentang

| Modul | File Terkait | Spesifikasi Alur |
| :--- | :--- | :--- |
| **Pengaturan Akun** | `settings/account_settings_screen.dart` | Ubah nama, foto avatar, dan kata sandi; email terikat akun ditampilkan sebagai informasi. |
| **Tampilan** | `settings/appearance_screen.dart`, `theme/app_theme.dart`, `services/app_preferences.dart` | Pilih tema Terang/Gelap dan ukuran teks Kecil/Normal/Besar; preferensi disimpan lokal. |
| **FAQ & Tentang** | `settings/faq_screen.dart`, `settings/about_screen.dart` | Konten FAQ dan About masih **statis di kode** (termasuk versi aplikasi `v1.2.0`); tidak diambil dari database. |
| **Hubungi Kami & Laporkan Masalah** | `settings/contact_support_screen.dart`, `settings/report_problem_screen.dart`, `support_service.dart` | Formulir mengirim tiket ke tabel `support_tickets` dengan tipe `contact`/`bug`, kategori, subjek, pesan, langkah reproduksi (opsional), dan metadata perangkat + versi aplikasi `1.2.0`. |
