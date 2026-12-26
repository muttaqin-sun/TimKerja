# Skema Database & Backend Supabase — TimKerja

Dokumen ini merinci struktur database PostgreSQL, relasi antar-tabel, kebijakan keamanan **Row Level Security (RLS)**, konfigurasi **Supabase Storage**, serta saluran **Supabase Realtime** yang digunakan pada proyek **TimKerja** versi **1.2.0**.

> **Sumber kebenaran migrasi RLS:** `docs/sql/2026-12-25_step3_board_member_permissions.sql` dan `docs/sql/2026-12-25_step8_task_member_self_assign.sql`. Jalankan keduanya secara berurutan di Supabase SQL Editor.

## 1. Diagram Relasi Antar-Tabel (ERD)

```text
┌──────────────┐        ┌───────────────────┐        ┌──────────────────────┐
│   profiles   │◄───────│   board_members   │───────►│        boards        │
│ (auth.users) │        │ (role, status)    │        │ (code, privacy, izin)│
└──────┬───────┘        └───────────────────┘        └──────────┬───────────┘
       │                                                       │
       │                  ┌────────────────────────────────────┼─────────────────────┐
       │                  ▼                                    ▼                     ▼
       │          ┌─────────────────┐                 ┌─────────────────┐   ┌─────────────────┐
       │          │   board_lists   │                 │      tasks      │   │      polls      │
       │          │ (title, locked) │                 │ (cover, dates,  │   │ (question, due) │
       │          └─────────────────┘                 │  review, dll.)  │   └────────┬────────┘
       │                                              └────────┬────────┘            │
       │                        ┌──────────────────────────────┼──────────┬──────────┘
       │                        ▼                              ▼          ▼          ▼
       │                ┌─────────────────┐        ┌─────────────────┐ ┌──────────────┐ ┌─────────────────┐
       │                │  task_comments  │        │    subtasks     │ │ task_members │ │  poll_options   │
       │                └─────────────────┘        └─────────────────┘ └──────┬───────┘ └────────┬────────┘
       │                                                                     │                  │
       │                        ┌──────────────────────────────┐             │                  ▼
       │                        ▼                              ▼             ▼          ┌─────────────────┐
       │                ┌─────────────────┐        ┌────────────────────┐   │          │   poll_votes    │
       │                │ task_attachments│        │  activity_logs     │   │          │ (option_id)     │
       │                └─────────────────┘        └────────────────────┘   │          └─────────────────┘
       │                                                                     │
       │          ┌─────────────────┐        ┌─────────────────┐              │
       └─────────►│    messages     │        │  notifications  │◄─────────────┘ (user_id)
                  │ (sender_id)     │        │ (user_id)       │
                  └─────────────────┘        └─────────────────┘
       │
       └─────────►┌─────────────────┐
                  │ support_tickets │
                  └─────────────────┘
```

## 2. Daftar Tabel Utama (Skema `public`)

### A. Tabel Operasional Aktif

| Nama Tabel | Kolom Utama & Tipe Data | Keterangan & Relasi |
| :--- | :--- | :--- |
| **`profiles`** | `id` (`uuid`, PK, ref `auth.users`), `name` (`text`), `email` (`text`), `avatar_color` (`bigint`), `avatar_url` (`text`), `role` (`text`) | Menyimpan data profil pengguna. Kolom `role` adalah peran akun global (`Pembuat Board` / `Anggota`) yang dipilih saat registrasi; otorisasi operasional tetap dihitung per-*board*. |
| **`boards`** | `id` (`uuid`, PK), `title` (`text`), `description` (`text`), `color` (`bigint`), `cover_url` (`text`), `privacy` (`text`: `Private` / `Workspace` / `Public`), `code` (`text`, unique), `created_by` (`uuid`, FK `profiles.id`), `allow_member_create_card` (`boolean`, default `true`), `allow_member_edit_card` (`boolean`, default `true`), `allow_member_delete_card` (`boolean`, default `false`), `allow_member_invite_member` (`boolean`, default `false`), `created_at` (`timestamptz`) | Menyimpan informasi papan proyek, gambar cover opsional, kode undangan unik, dan izin anggota biasa. Pembuat otomatis ditambahkan ke `board_members` melalui *database trigger*. |
| **`board_members`** | `id` (`uuid`, PK), `board_id` (`uuid`, FK `boards.id`), `user_id` (`uuid`, FK `profiles.id`), `role` (`text`), `status` (`text`: `approved` / `pending`), `joined_at` (`timestamptz`) | Tabel penghubung keanggotaan pengguna pada setiap *board*. Peran yang diakui: `owner`, `manager`, `admin` (pengelola), dan `member` (anggota biasa). Status `pending` dipakai untuk permintaan bergabung board *Private* yang menunggu persetujuan. |
| **`board_lists`** | `id` (`uuid`, PK), `board_id` (`uuid`, FK `boards.id`), `title` (`text`), `position` (`int4`), `is_locked` (`boolean`, default `false`), `created_at` (`timestamptz`) | Menyimpan kolom-kolom Kanban pada setiap *board*, urutan posisinya, serta status kunci kolom. |
| **`tasks`** | `id` (`uuid`, PK), `board_id` (`uuid`, FK `boards.id`), `list_name` (`text`), `title` (`text`), `description` (`text`), `status` (`text`: `To Do` / `In Progress` / `Done`), `priority` (`text`), `position` (`int4`), `is_done` (`boolean`), `cover_color` (`bigint`), `cover_size` (`text`), `start_date` (`text`), `start_time` (`text`), `due_date` (`text`), `due_time` (`text`), `reminder` (`text`), `add_me_to_card` (`boolean`), `review_status` (`text`: `none` / `pending_review` / `approved` / `revision`), `review_note` (`text`, nullable), `due_notified` (`boolean`, default `false`), `created_by` (`uuid`), `created_at` (`timestamptz`) | Menyimpan seluruh kartu tugas beserta kustomisasi *cover*, jadwal mulai/tenggat, pengingat, status penyelesaian, status validasi manager, catatan revisi, dan penanda notifikasi tenggat. |
| **`subtasks`** | `id` (`uuid`, PK), `task_id` (`uuid`, FK `tasks.id` `ON DELETE CASCADE`), `title` (`text`), `is_done` (`boolean`), `created_at` (`timestamptz`) | Menyimpan item *checklist* di dalam sebuah *task*. Status *task* induk dihitung dari persentase *subtask* yang selesai. |
| **`task_comments`** | `id` (`uuid`, PK), `task_id` (`uuid`, FK `tasks.id` `ON DELETE CASCADE`), `user_id` (`uuid`, FK `profiles.id`), `text` (`text`), `created_at` (`timestamptz`) | Menyimpan riwayat diskusi/komentar pada halaman detail *task*, termasuk teks @mention. |
| **`task_attachments`** | `id` (`uuid`, PK), `task_id` (`uuid`, FK `tasks.id` `ON DELETE CASCADE`), `name` (`text`), `url` (`text`), `type` (`text`: `'image'`, `'file'`, `'link'`), `created_at` (`timestamptz`) | Menyimpan tautan URL maupun *Public URL* berkas/foto yang diunggah ke Supabase Storage untuk sebuah *task*. |
| **`task_members`** | `id` (`uuid`, PK), `task_id` (`uuid`, FK `tasks.id`), `user_id` (`uuid`, FK `profiles.id`) | Daftar anggota *board* yang ditugaskan pada sebuah *task* (satu baris per pasangan task-user). Menjadi dasar tampilan "Anggota Ditugaskan", filter **Tugas Saya**, notifikasi penugasan/validasi, dan pengingat tenggat. |
| **`polls`** | `id` (`uuid`, PK), `board_id` (`uuid`, FK `boards.id`), `question` (`text`), `due_date` (`timestamptz`, nullable), `show_result_before_vote` (`bool`, default `true`), `notify_on_end` (`bool`, default `false`), `end_notified` (`bool`, default `false`), `created_by` (`uuid`, FK `profiles.id`), `created_at` (`timestamptz`) | Menyimpan pertanyaan polling per *board*, batas waktu penutupan (UTC), visibilitas hasil sebelum memilih, dan preferensi/penanda notifikasi selesai. |
| **`poll_options`** | `id` (`uuid`, PK), `poll_id` (`uuid`, FK `polls.id` `ON DELETE CASCADE`), `option_text` (`text`), `position` (`int4`) | Menyimpan daftar pilihan jawaban pada suatu polling beserta urutan tampilannya. |
| **`poll_votes`** | `id` (`uuid`, PK), `poll_id` (`uuid`, FK `polls.id` `ON DELETE CASCADE`), `option_id` (`uuid`, FK `poll_options.id` `ON DELETE CASCADE`), `user_id` (`uuid`, FK `profiles.id`), `voted_at` (`timestamptz`) | Menyimpan suara anggota pada polling tertentu (1 pengguna = 1 pilihan aktif yang dapat diubah selama polling aktif). |
| **`messages`** | `id` (`uuid`, PK), `board_id` (`uuid`, FK `boards.id`), `sender_id` (`uuid`, FK `profiles.id`), `text` (`text`), `attachment_url` (`text`, nullable), `created_at` (`timestamptz`) | Menyimpan pesan obrolan grup per *board* (Board Chat). |
| **`notifications`** | `id` (`uuid`, PK), `user_id` (`uuid`, FK `profiles.id`), `title` (`text`), `subtitle` (`text`), `type` (`text`: `Assignments` / `Due Dates` / `Mentions` / `Polls`), `priority` (`text`: `High` / `Medium` / `Low`), `is_read` (`boolean`, default `false`), `board_id` (`uuid`, nullable), `reference_id` (`uuid`/`text`, nullable), `created_at` (`timestamptz`) | Menyimpan notifikasi per pengguna. `reference_id` dipakai untuk membuka detail task/polling terkait. |
| **`activity_logs`** | `id` (`uuid`, PK), `board_id` (`uuid`, nullable), `user_id` (`uuid`, FK `profiles.id`), `user_name` (`text`), `action_text` (`text`), `target_type` (`text`), `target_id` (`text`/`uuid`, nullable), `created_at` (`timestamptz`) | Menyimpan log aktivitas pengguna untuk ringkasan aktivitas terbaru di Beranda. |
| **`support_tickets`** | `id` (`uuid`, PK), `user_id` (`uuid`, FK `profiles.id`, nullable), `type` (`text`: `'contact'`/`'bug'`), `category` (`text`), `subject` (`text`), `message` (`text`), `steps` (`text`, nullable), `metadata` (`jsonb`), `status` (`text`, default `'open'`), `created_at` (`timestamptz`) | Menyimpan tiket dari menu **Hubungi Kami** dan **Laporkan Masalah** pada Help & Support. Lihat SQL pembuatan tabel di bagian 7. |

### B. Catatan Tabel Berkas & Laporan

Tidak ada tabel terpisah `files` atau `reports` yang dipakai layar aktif:

* **Pusat Berkas (`FilesTab`)** mengagregasi seluruh baris `task_attachments` dari tugas-tugas pada *board* (bukan tabel `files`).
* **Laporan (`ReportsTab` / `PdfReportService`)** menghitung ringkasan dari data `boards`, `tasks`, dan `subtasks` di sisi aplikasi lalu membuat PDF secara lokal; tidak menyimpan arsip laporan ke database.

## 3. Skrip SQL Skema Pendukung Task & Lampiran

> Skema dasar proyek (tabel inti, RPC `join_board_by_code`, dan trigger bawaan) sudah tersedia di proyek Supabase. Blok berikut merangkum penyesuaian kolom/tabel yang dipakai aplikasi.

```sql
-- 1. Pastikan kolom detail task tersedia di tabel tasks
alter table public.tasks add column if not exists cover_color bigint;
alter table public.tasks add column if not exists cover_size text default 'header';
alter table public.tasks add column if not exists start_date text;
alter table public.tasks add column if not exists start_time text;
alter table public.tasks add column if not exists due_date text;
alter table public.tasks add column if not exists due_time text;
alter table public.tasks add column if not exists reminder text default '1 hari sebelumnya';
alter table public.tasks add column if not exists add_me_to_card boolean default false;
alter table public.tasks add column if not exists review_status text default 'none';
alter table public.tasks add column if not exists review_note text;
alter table public.tasks add column if not exists due_notified boolean default false;

-- 2. Pastikan kolom status kunci list tersedia
alter table public.board_lists add column if not exists is_locked boolean default false;

-- 2b. Cover board opsional (gambar dari bucket board-covers)
alter table public.boards add column if not exists cover_url text;

-- 3. Tabel metadata lampiran task
create table if not exists public.task_attachments (
  id uuid default gen_random_uuid() primary key,
  task_id uuid references public.tasks(id) on delete cascade not null,
  name text not null,
  url text not null,
  type text default 'link',
  created_at timestamptz default now()
);

-- 4. Tabel anggota yang ditugaskan pada task
create table if not exists public.task_members (
  id uuid default gen_random_uuid() primary key,
  task_id uuid references public.tasks(id) on delete cascade not null,
  user_id uuid references public.profiles(id) on delete cascade not null,
  created_at timestamptz default now()
);
```

> Untuk kelengkapan kolom tabel `messages`, `notifications`, `activity_logs`, `polls`, dan `support_tickets`, gunakan skrip pembuatan tabel yang sudah berjalan di proyek Supabase masing-masing; nama kolom yang dipakai aplikasi tercantum pada tabel bagian 2.

## 4. Kebijakan Keamanan Row Level Security (RLS)

### A. Izin Anggota Board & Helper (Step 3)

Migrasi `docs/sql/2026-12-25_step3_board_member_permissions.sql` menambahkan kolom izin di `boards`, helper `board_member_can` dan `task_member_can`, serta mengganti seluruh policy CRUD pada `tasks`, `subtasks`, dan `task_attachments`.

```sql
alter table public.boards
  add column if not exists allow_member_create_card boolean not null default true,
  add column if not exists allow_member_edit_card boolean not null default true,
  add column if not exists allow_member_delete_card boolean not null default false,
  add column if not exists allow_member_invite_member boolean not null default false;

create or replace function public.board_member_can(
  p_board_id uuid,
  p_permission text
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.boards b
    where b.id = p_board_id
      and (
        b.created_by = auth.uid()
        or exists (
          select 1
          from public.board_members bm
          where bm.board_id = b.id
            and bm.user_id = auth.uid()
            and coalesce(bm.status, 'approved') = 'approved'
            and (
              lower(coalesce(bm.role, 'member')) in ('owner', 'manager', 'admin')
              or p_permission = 'view'
              or (p_permission = 'create_card' and coalesce(b.allow_member_create_card, true))
              or (p_permission = 'edit_card' and coalesce(b.allow_member_edit_card, true))
              or (p_permission = 'delete_card' and coalesce(b.allow_member_delete_card, false))
              or (p_permission = 'invite_member' and coalesce(b.allow_member_invite_member, false))
            )
        )
      )
  );
$$;

create or replace function public.task_member_can(
  p_task_id uuid,
  p_permission text
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.tasks t
    where t.id = p_task_id
      and public.board_member_can(t.board_id, p_permission)
  );
$$;

revoke all on function public.board_member_can(uuid, text) from public;
grant execute on function public.board_member_can(uuid, text) to authenticated;
revoke all on function public.task_member_can(uuid, text) from public;
grant execute on function public.task_member_can(uuid, text) to authenticated;
```

**Ringkasan policy setelah Step 3:**

| Tabel | Operasi | Policy | Aturan |
| :--- | :--- | :--- | :--- |
| `tasks` | `SELECT` | `tasks_select_board_members` | `board_member_can(board_id, 'view')` |
| `tasks` | `INSERT` | `tasks_insert_create_card` | `board_member_can(board_id, 'create_card')` |
| `tasks` | `UPDATE` | `tasks_update_edit_card` | `board_member_can(board_id, 'edit_card')` (using & with check) |
| `tasks` | `DELETE` | `tasks_delete_delete_card` | `board_member_can(board_id, 'delete_card')` |
| `subtasks` | `SELECT` | `subtasks_select_board_members` | `task_member_can(task_id, 'view')` |
| `subtasks` | `INSERT` / `UPDATE` / `DELETE` | `subtasks_insert_edit_card`, `subtasks_update_edit_card`, `subtasks_delete_edit_card` | `task_member_can(task_id, 'edit_card')` |
| `task_attachments` | `SELECT` | `task_attachments_select_board_members` | `task_member_can(task_id, 'view')` |
| `task_attachments` | `INSERT` / `UPDATE` / `DELETE` | `task_attachments_insert_edit_card`, `task_attachments_update_edit_card`, `task_attachments_delete_edit_card` | `task_member_can(task_id, 'edit_card')` |

**Aturan default izin anggota biasa:** `create_card = true`, `edit_card = true`, `delete_card = false`, `invite_member = false`. Owner/Manager/Admin board dan pembuat board selalu lolos untuk semua aksi.

### B. Penugasan Anggota Task (`task_members`)

* Policy lama (Step 1) mengizinkan Manager/Owner/Admin menulis `task_members`.
* Migrasi `docs/sql/2026-12-25_step8_task_member_self_assign.sql` menambahkan policy agar anggota biasa dapat menambahkan **dirinya sendiri** ke task (fitur *Add me to the card*) selama memiliki izin `edit_card`:

```sql
drop policy if exists "task_members_insert_self" on public.task_members;

create policy "task_members_insert_self"
on public.task_members
for insert
to authenticated
with check (
  user_id = auth.uid()
  and public.task_member_can(task_id, 'edit_card')
);
```

> Menambah/menghapus anggota lain pada `task_members` tetap memerlukan peran pengelola board sesuai policy admin yang dipertahankan dari Step 1.

### C. Undangan Anggota via Email (RPC)

Migrasi Step 3 juga membuat fungsi `public.invite_board_member_by_email(p_board_id uuid, p_email text)` bertipe `security definer` yang:

1. Memeriksa `board_member_can(p_board_id, 'invite_member')`.
2. Mencari profil berdasarkan email.
3. Menolak jika pengguna sudah menjadi anggota atau mengundang diri sendiri.
4. Menambahkan baris `board_members` dengan role `Member` dan status `approved`.

Fungsi ini menggantikan lookup profil langsung dari klien karena RLS `profiles` membatasi pembacaan profil.

### D. Isolasi Akses Polling (`polls`, `poll_options`, `poll_votes`)

```sql
alter table public.polls enable row level security;
alter table public.poll_options enable row level security;
alter table public.poll_votes enable row level security;

drop policy if exists "Board members can access polls" on public.polls;
create policy "Board members can access polls"
on public.polls for all to authenticated
using (
  exists (
    select 1 from public.board_members bm
    where bm.board_id = polls.board_id and bm.user_id = auth.uid()
  )
)
with check (
  exists (
    select 1 from public.board_members bm
    where bm.board_id = polls.board_id and bm.user_id = auth.uid()
  )
);

drop policy if exists "Board members can access poll_options" on public.poll_options;
create policy "Board members can access poll_options"
on public.poll_options for all to authenticated
using (
  exists (
    select 1 from public.polls p
    join public.board_members bm on bm.board_id = p.board_id
    where p.id = poll_options.poll_id and bm.user_id = auth.uid()
  )
)
with check (
  exists (
    select 1 from public.polls p
    join public.board_members bm on bm.board_id = p.board_id
    where p.id = poll_options.poll_id and bm.user_id = auth.uid()
  )
);

drop policy if exists "Board members can read poll_votes" on public.poll_votes;
create policy "Board members can read poll_votes"
on public.poll_votes for select to authenticated
using (
  exists (
    select 1 from public.polls p
    join public.board_members bm on bm.board_id = p.board_id
    where p.id = poll_votes.poll_id and bm.user_id = auth.uid()
  )
);

drop policy if exists "Board members can manage their own votes" on public.poll_votes;
create policy "Board members can manage their own votes"
on public.poll_votes for all to authenticated
using (user_id = auth.uid())
with check (
  user_id = auth.uid()
  and exists (
    select 1 from public.polls p
    join public.board_members bm on bm.board_id = p.board_id
    where p.id = poll_votes.poll_id and bm.user_id = auth.uid()
  )
);
```

### E. Tabel Lain

* `board_lists` tidak diubah oleh migrasi Step 3; tabel ini masih memakai policy awal proyek (`Authenticated users full access on board_lists`). Pembatasan aksi pengelolaan daftar dilakukan di UI berdasarkan peran per-board.
* `support_tickets` memakai RLS di bagian 7 (pengguna hanya dapat membuat dan membaca tiketnya sendiri).
* `boards`, `board_members`, `profiles`, `messages`, `notifications`, dan `activity_logs` mengikuti policy proyek Supabase yang sudah ada; pastikan policy tersebut membatasi akses sesuai keanggotaan board dan kepemilikan data.

## 5. Konfigurasi Supabase Storage

Aplikasi menggunakan tiga *bucket* publik:

| Bucket | Jalur Berkas | Kegunaan |
| :--- | :--- | :--- |
| **`task-attachments`** | `<taskId>/<timestamp>.<ext>` | Lampiran foto/dokumen pada detail tugas. |
| **`board-covers`** | `<userId>/cover_<timestamp>.<ext>` | Gambar cover board. |
| **`avatars`** | `<userId>/avatar_<timestamp>.<ext>` | Foto profil pengguna. |

### Bucket `task-attachments`

```sql
insert into storage.buckets (id, name, public)
values ('task-attachments', 'task-attachments', true)
on conflict (id) do nothing;

drop policy if exists "Authenticated upload task-attachments" on storage.objects;
create policy "Authenticated upload task-attachments"
on storage.objects for insert to authenticated
with check (bucket_id = 'task-attachments');

drop policy if exists "Public read task-attachments" on storage.objects;
create policy "Public read task-attachments"
on storage.objects for select to public
using (bucket_id = 'task-attachments');

drop policy if exists "Authenticated delete task-attachments" on storage.objects;
create policy "Authenticated delete task-attachments"
on storage.objects for delete to authenticated
using (bucket_id = 'task-attachments');
```

### Bucket `board-covers`

```sql
insert into storage.buckets (id, name, public)
values ('board-covers', 'board-covers', true)
on conflict (id) do nothing;

drop policy if exists "Authenticated upload board-covers" on storage.objects;
create policy "Authenticated upload board-covers"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'board-covers'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Authenticated update board-covers" on storage.objects;
create policy "Authenticated update board-covers"
on storage.objects for update to authenticated
using (
  bucket_id = 'board-covers'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'board-covers'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Public read board-covers" on storage.objects;
create policy "Public read board-covers"
on storage.objects for select to public
using (bucket_id = 'board-covers');

drop policy if exists "Authenticated delete board-covers" on storage.objects;
create policy "Authenticated delete board-covers"
on storage.objects for delete to authenticated
using (
  bucket_id = 'board-covers'
  and (storage.foldername(name))[1] = auth.uid()::text
);
```

### Bucket `avatars`

Bucket harus bersifat publik dan pengguna hanya boleh menulis ke folder dengan `userId` miliknya sendiri:

```sql
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do nothing;

drop policy if exists "Authenticated upload avatars" on storage.objects;
create policy "Authenticated upload avatars"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Authenticated update avatars" on storage.objects;
create policy "Authenticated update avatars"
on storage.objects for update to authenticated
using (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "Public read avatars" on storage.objects;
create policy "Public read avatars"
on storage.objects for select to public
using (bucket_id = 'avatars');

drop policy if exists "Authenticated delete avatars" on storage.objects;
create policy "Authenticated delete avatars"
on storage.objects for delete to authenticated
using (
  bucket_id = 'avatars'
  and (storage.foldername(name))[1] = auth.uid()::text
);
```

## 6. Publikasi Supabase Realtime

Tabel-tabel berikut perlu terdaftar di publikasi `supabase_realtime` agar perubahan langsung disiarkan melalui WebSocket ke aplikasi klien:

```sql
alter publication supabase_realtime add table public.board_lists;
alter publication supabase_realtime add table public.tasks;
alter publication supabase_realtime add table public.subtasks;
alter publication supabase_realtime add table public.task_comments;
alter publication supabase_realtime add table public.task_attachments;
alter publication supabase_realtime add table public.task_members;
alter publication supabase_realtime add table public.polls;
alter publication supabase_realtime add table public.poll_options;
alter publication supabase_realtime add table public.poll_votes;
alter publication supabase_realtime add table public.messages;
alter publication supabase_realtime add table public.notifications;
alter publication supabase_realtime add table public.activity_logs;
```

> Jalankan sekali per proyek. Jika suatu tabel sudah terdaftar di publikasi, lewati baris `alter publication` untuk tabel tersebut.

**Kanal yang didengarkan aplikasi:**

* `BoardScreen`: perubahan `board_lists` dan `tasks` per board.
* `PollingTab`: perubahan `polls`, `poll_options`, dan `poll_votes` per board.
* `BoardChatScreen` (`ChatService`): pesan baru (`INSERT`) di `messages` per board.
* `AppDataController`: notifikasi baru per pengguna (`notifications`), serta sinkronisasi global `tasks`, `task_members`, dan `activity_logs`.

## 7. Tiket Bantuan (`support_tickets`)

Dibuat oleh menu **Hubungi Kami** (`type = 'contact'`) dan **Laporkan Masalah** (`type = 'bug'`) pada layar Help & Support. Setiap pengguna hanya dapat membuat dan membaca tiketnya sendiri; admin dapat membaca seluruh tiket melalui Dashboard Supabase.

```sql
create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete set null,
  type text not null default 'contact',
  category text,
  subject text not null,
  message text not null,
  steps text,
  metadata jsonb not null default '{}'::jsonb,
  status text not null default 'open',
  created_at timestamptz not null default now()
);

create index if not exists support_tickets_user_idx
  on public.support_tickets (user_id, created_at desc);

alter table public.support_tickets enable row level security;

drop policy if exists "Users can insert own support tickets" on public.support_tickets;
create policy "Users can insert own support tickets"
on public.support_tickets for insert to authenticated
with check (auth.uid() = user_id);

drop policy if exists "Users can read own support tickets" on public.support_tickets;
create policy "Users can read own support tickets"
on public.support_tickets for select to authenticated
using (auth.uid() = user_id);
```

## 8. Checklist Sinkronisasi Database

1. Jalankan `docs/sql/2026-12-25_step3_board_member_permissions.sql` di Supabase SQL Editor.
2. Jalankan `docs/sql/2026-12-25_step8_task_member_self_assign.sql` di Supabase SQL Editor.
3. Pastikan RPC `join_board_by_code` dan `invite_board_member_by_email` tersedia.
4. Pastikan bucket `task-attachments`, `board-covers`, dan `avatars` ada, publik untuk dibaca, dan policy Storage sesuai bagian 5.
5. Pastikan tabel pada bagian 6 terdaftar di publikasi `supabase_realtime`.
6. Uji dengan dua akun (manager dan anggota biasa): buat task, tugaskan anggota, nyalakan *Add me to the card*, kirim komentar @mention, dan buat polling.
