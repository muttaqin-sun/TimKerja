# Roadmap Pengembangan & Changelog — TimKerja

Dokumen ini mencatat tahapan pengembangan proyek **TimKerja** dari awal inisiasi hingga rilis, serta merangkum riwayat pembaruan fitur dan perbaikan *bug* teknis yang telah diselesaikan. Versi terbaru: **v1.2.0 (build 4)**.

## 1. Roadmap Pengembangan Proyek

| Fase | Branch Git | Ruang Lingkup & Target Capaian | Status |
| :--- | :--- | :--- | :--- |
| **Fase 1** | `feature/auth`<br>`feature/profile` | **Fondasi, Autentikasi & Profil:** Inisialisasi proyek Flutter & Supabase, alur *Splash Screen*, registrasi & login email/Google, lupa kata sandi, manajemen sesi, "Ingat saya", serta pengelolaan profil dan inisial avatar otomatis. | Selesai |
| **Fase 2** | `feature/board` | **Manajemen Board & Keanggotaan:** Pembuatan *board* dengan warna, cover, dan privasi (*Private* / *Workspace* / *Public*), kode undangan unik, fitur bergabung via kode/daftar publik, persetujuan permintaan bergabung, undangan via email, peran per-board, izin anggota persisten, serta pengaturan umum dan daftar anggota *board*. | Selesai |
| **Fase 3** | `feature/task` | **Papan Kanban Realtime & Detail Task:** CRUD kolom *list* (tambah, ubah nama, kunci, hapus), pemindahan kartu *drag-and-drop* secara *real-time*, serta seluruh fitur `TaskDetailScreen` (*cover*, deskripsi, *start/due date*, pengingat per task, subtask, komentar + @mention, penugasan anggota, validasi manager, dan lampiran Storage + pratinjau penuh). | Selesai |
| **Fase 4** | `feature/chat` | **Diskusi Real-time Board:** Ruang obrolan langsung per *board* (`BoardChatScreen`) menggunakan kanal WebSocket Supabase Realtime untuk komunikasi antar-anggota, termasuk @mention. | Selesai |
| **Fase 5** | `feature/poll` | **Polling & Voting Board:** Pembuatan jajak pendapat (`polls`, `poll_options`, `poll_votes`), pengaturan batas waktu UTC, opsi visibilitas hasil sebelum memilih, preferensi notifikasi selesai (`notify_on_end`), pemungutan suara interaktif, dan sinkronisasi *realtime*. | Selesai |
| **Fase 6** | `feature/notification`<br>`feature/storage`<br>`release/v1.0.0` | **Notifikasi Realtime, Storage Board, Laporan PDF & Rilis:** Pusat notifikasi aktivitas *real-time* (`notifications`) + notifikasi sistem perangkat, pusat berkas yang mengagregasi lampiran tugas, ekspor laporan progres ke PDF, pembersihan data *dummy*, dan rilis ke `main`. | Selesai |
| **Fase 7** | `develop`<br>`release/v1.2.0` | **Pengerasan Operasional & Rilis v1.2.0:** Penegakan izin anggota board di UI + RLS, perbaikan alur penugasan task, indikator unggah nyata, deep-link notifikasi, preferensi tema & skala teks, serta sinkronisasi dokumentasi README dan RLS. | Selesai |

---

## 2. Catatan Pembaruan & Perbaikan Teknis (Changelog)

### Rilis v1.2.0 (build 4)

* **Izin Anggota Board Persisten & RLS (Step 3):**
  * Menambahkan kolom izin di `boards` (`allow_member_create_card`, `allow_member_edit_card`, `allow_member_delete_card`, `allow_member_invite_member`) beserta helper `board_member_can` dan `task_member_can`.
  * Mengganti policy CRUD `tasks`, `subtasks`, dan `task_attachments` agar mengikuti izin board, serta menambahkan RPC `invite_board_member_by_email` yang memeriksa izin `invite_member` di server (`docs/sql/2026-12-25_step3_board_member_permissions.sql`).
* **Penugasan Anggota Task & Add me to the card:**
  * Menambahkan policy insert mandiri `task_members_insert_self` agar anggota biasa dapat menambahkan dirinya sendiri ke task saat *Add me to the card* selama memiliki izin `edit_card` (`docs/sql/2026-12-25_step8_task_member_self_assign.sql`).
  * `setTaskDueDate` kini menghormati opsi *Add me to the card* dan membedakan hasil sukses penuh, jadwal tersimpan namun penambahan diri gagal, atau gagal total.
  * `updateTaskAssignees` + `syncTaskMembers` memakai pola diff atomik dan memuat ulang anggota dari server bila sinkronisasi gagal agar UI tidak menampilkan state palsu.
* **Pengingat Tenggat per Task:** `checkAndNotifyTaskDeadlines` menghormati ambang *reminder* masing-masing task (tidak selalu 1 hari sebelumnya) dan menandai `due_notified` di database.
* **Hapus Tugas Khusus Pengelola:** Tombol hapus tugas mengikuti izin `delete_card`/peran pengelola dan meminta konfirmasi sebelum menghapus permanen.
* **Privasi Board & Pengaturan:** Menyelaraskan perilaku dan teks privasi *Private* / *Workspace* / *Public*; menghapus aksi "simpan" palsu di header pengaturan board sehingga perubahan hanya terjadi melalui aksi yang benar-benar tersimpan.
* **Penyimpanan Urutan & Aksi My Boards:** Pengurutan kartu *Selesai ke Bawah* kini menyimpan `position` ke Supabase (`saveTaskOrder`) dan memulihkan state dari server jika penyimpanan gagal; navigasi dan aksi pada halaman **My Boards** difungsikan.
* **Tema & Skala Teks:** Preferensi skala ukuran teks (Kecil/Normal/Besar) disimpan lokal dan diterapkan ke seluruh aplikasi; preferensi tema juga bertahan setelah aplikasi dibuka ulang.
* **Perbaikan Upload & Notifikasi (Step 13–14):**
  * Menghapus simulasi progres unggah (`Timer.periodic`); indikator unggah kini memakai `CircularProgressIndicator` *indeterminate* sampai unggahan nyata ke Supabase selesai.
  * Menambahkan `TaskService.fetchTaskById` dan `AppDataController.ensureTaskLoaded` sehingga notifikasi penugasan/tenggat/validasi dapat memuat task yang belum ada di state lokal lalu membuka `TaskDetailScreen` dengan andal; tugas terhapus menampilkan pesan yang jelas.
* **Dokumentasi & Versi (Step 17):**
  * Menaikkan versi aplikasi menjadi **1.2.0+4** (`pubspec.yaml`, halaman About, metadata tiket bantuan).
  * Menyinkronkan README, arsitektur, spesifikasi modul, skema database, dan dokumentasi RLS/Storage/Realtime dengan implementasi serta skrip migrasi yang ada.

### Pembaruan Modul Polling & Voting (`feature/poll`)
* **Integrasi Penuh Backend & Realtime Polling:**
  * Membuat `PollService` (`lib/services/poll_service.dart`) untuk CRUD polling (`polls`, `poll_options`, `poll_votes`) dan menghubungkannya ke `AppDataController` (`loadPollsForBoard`, `addPoll`, `votePoll`, `deletePoll`).
  * Mengubah `PollingTab` menjadi reaktif terhadap saluran WebSocket Supabase Realtime pada tabel `polls`, `poll_options`, dan `poll_votes` sehingga perubahan pilihan suara langsung terlihat di seluruh perangkat anggota *board*.
  * Mengimplementasikan aturan *privacy* hasil suara (`show_result_before_vote`) yang menyembunyikan persentase dan *progress bar* sebelum pengguna memberikan suara apabila opsi tersebut dimatikan, serta menyimpan flag `notify_on_end` sebagai pemicu modul notifikasi.
* **Perbaikan Selisih Zona Waktu (+7 Jam) & UI Batas Waktu:**
  * *Masalah:* Pengaturan jam batas waktu polling sempat bergeser +7 jam saat disimpan karena `DateTime.toIso8601String()` dikirim tanpa konversi ke UTC, serta teks batas waktu di dalam modal berhimpitan (*overflow*) dengan judul instruksi.
  * *Solusi:* Menambahkan `.toUtc().toIso8601String()` sebelum menyimpan `due_date` ke PostgreSQL, menambahkan penjaga validasi tenggat waktu di `votePoll`, dan memindahkan indikator batas waktu menjadi *banner* kontras di bawah teks instruksi.

### Pembaruan Modul Detail Task & Lampiran (`feature/task`)
* **Penyimpanan & Pratinjau Lampiran Multi-Sumber:**
  * Mengintegrasikan `image_picker` dan `file_picker` untuk mengunggah foto kamera dan berkas dokumen ke *bucket* publik Supabase Storage **`task-attachments`**, sekaligus menyimpan tautan URL ke tabel `task_attachments`.
  * Membangun komponen `AttachmentViewer` untuk menampilkan pratinjau gambar layar penuh (*pinch-to-zoom* dengan `InteractiveViewer`) lengkap dengan tombol navigasi dan unduh berlatar kontras tinggi.
  * Memisahkan perilaku unduhan dokumen pada modal pratinjau: **Buka File** menyimpan sementara ke direktori *cache* (`getTemporaryDirectory()`) lalu membukanya via `open_filex`, sedangkan **Download** menyimpan berkas secara permanen ke folder publik `Download` perangkat.
* **Sinkronisasi Lampiran Pasca Force Close:**
  * Menambahkan `TaskService.fetchTaskAttachments` dan `AppDataController.loadTaskAttachments` yang dipanggil otomatis pada `initState()` halaman `TaskDetailScreen`, serta menyertakan relasi `task_attachments(*)` di dalam query tugas agar daftar lampiran selalu termuat utuh setelah aplikasi ditutup paksa.
* **Anggota yang Ditugaskan pada Task:**
  * Daftar **Anggota Ditugaskan** diambil dari tabel `task_members` (bukan sekadar daftar anggota board). Pengelola board dapat menetapkan/melepas anggota melalui modal penugasan; anggota biasa hanya dapat menambahkan dirinya sendiri lewat *Add me to the card*.

### Perbaikan Bug Kritis (Bug Fixes)
* **Perbaikan Runtime Type Error pada `.firstWhere(..., orElse: ...)`**
  * *Masalah:* Aplikasi mengalami *crash* (`type '() => Map<dynamic, dynamic>' is not a subtype of type '(() => Map<String, dynamic>)?' of 'orElse'`) saat menyimpan deskripsi, mengubah *cover*, menambah *subtask*, atau membuka *Board Chat* setelah list `boards` dan `tasks` terisi ulang dari Supabase.
  * *Solusi:* Mendeklarasikan tipe list secara eksplisit (`List<Map<String, dynamic>>`) di `AppDataController` serta menyeragamkan seluruh callback `orElse` menjadi `() => <String, dynamic>{}` di `app_data.dart`, `task_detail_screen.dart`, dan `board_chat_screen.dart`.
* **Penanganan Kebocoran Data Task Lintas Board ("Unknown Board")**
  * *Masalah:* Saat menguji dua akun berbeda pada perangkat yang sama, tugas dari *board* pribadi milik akun pembuat muncul di tab *Tasks* akun lain dengan label `"Unknown Board"`.
  * *Solusi:* Menambahkan filter keanggotaan melalui *inner join* (`boards.board_members.user_id = userId`) pada `TaskService.fetchAllUserTasks` dan memperketat kebijakan **Row Level Security (RLS)** pada tabel `tasks` agar hanya anggota *board* terdaftar yang dapat membaca maupun mengubah data tugas.
* **Konsistensi Penghapusan Kolom List Kanban**
  * *Masalah:* Penghapusan kolom pada papan Kanban berpotensi gagal akibat kendala relasi *foreign key* jika masih terdapat kartu tugas di dalamnya.
  * *Solusi:* Memperbarui `TaskService.deleteBoardList` agar menghapus seluruh baris `tasks` pada kolom terkait terlebih dahulu sebelum menghapus kolom di `board_lists` dan memverifikasinya menggunakan `.select()`.
