-- Step 3 (P0): Izin akses anggota board yang persisten & ditegakkan.
-- Jalankan di Supabase SQL Editor. Aman dijalankan ulang (idempotent).
--
-- Perubahan:
-- 1. Kolom izin anggota di `boards` dengan default sesuai UI sebelumnya.
-- 2. Helper `board_member_can` / `task_member_can` (security definer).
-- 3. Policy RLS `tasks`, `subtasks`, `task_attachments` mengikuti izin board.
-- 4. RPC `invite_board_member_by_email` untuk undangan yang memeriksa izin
--    `invite_member` di server dan tetap bisa membaca profil meski RLS ketat.

begin;

alter table public.boards
  add column if not exists allow_member_create_card boolean not null default true,
  add column if not exists allow_member_edit_card boolean not null default true,
  add column if not exists allow_member_delete_card boolean not null default false,
  add column if not exists allow_member_invite_member boolean not null default false;

-- Mengembalikan true bila user aktif boleh melakukan aksi pada board.
-- Manager/Owner/Admin/creator board selalu boleh. Anggota biasa mengikuti
-- kolom allow_member_*; `view` selalu boleh untuk anggota aktif.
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

-- Helper untuk tabel anak task (subtasks, task_attachments) yang hanya
-- menyimpan task_id.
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

-- Ganti seluruh policy CRUD pada tasks, subtasks, dan task_attachments agar
-- izin create/edit/delete card benar-benar ditegakkan di database.
do $$
declare
  pol record;
begin
  for pol in
    select tablename, policyname
    from pg_policies
    where schemaname = 'public'
      and tablename in ('tasks', 'subtasks', 'task_attachments')
  loop
    execute format(
      'drop policy if exists %I on public.%I',
      pol.policyname,
      pol.tablename
    );
  end loop;
end $$;

alter table public.tasks enable row level security;
alter table public.subtasks enable row level security;
alter table public.task_attachments enable row level security;

create policy "tasks_select_board_members"
on public.tasks for select to authenticated
using (public.board_member_can(board_id, 'view'));

create policy "tasks_insert_create_card"
on public.tasks for insert to authenticated
with check (public.board_member_can(board_id, 'create_card'));

create policy "tasks_update_edit_card"
on public.tasks for update to authenticated
using (public.board_member_can(board_id, 'edit_card'))
with check (public.board_member_can(board_id, 'edit_card'));

create policy "tasks_delete_delete_card"
on public.tasks for delete to authenticated
using (public.board_member_can(board_id, 'delete_card'));

create policy "subtasks_select_board_members"
on public.subtasks for select to authenticated
using (public.task_member_can(task_id, 'view'));

create policy "subtasks_insert_edit_card"
on public.subtasks for insert to authenticated
with check (public.task_member_can(task_id, 'edit_card'));

create policy "subtasks_update_edit_card"
on public.subtasks for update to authenticated
using (public.task_member_can(task_id, 'edit_card'))
with check (public.task_member_can(task_id, 'edit_card'));

create policy "subtasks_delete_edit_card"
on public.subtasks for delete to authenticated
using (public.task_member_can(task_id, 'edit_card'));

create policy "task_attachments_select_board_members"
on public.task_attachments for select to authenticated
using (public.task_member_can(task_id, 'view'));

create policy "task_attachments_insert_edit_card"
on public.task_attachments for insert to authenticated
with check (public.task_member_can(task_id, 'edit_card'));

create policy "task_attachments_update_edit_card"
on public.task_attachments for update to authenticated
using (public.task_member_can(task_id, 'edit_card'))
with check (public.task_member_can(task_id, 'edit_card'));

create policy "task_attachments_delete_edit_card"
on public.task_attachments for delete to authenticated
using (public.task_member_can(task_id, 'edit_card'));

-- Undangan anggota via email. Security definer agar lookup profil tetap
-- berjalan meski RLS `profiles` hanya mengizinkan profil board yang sama.
create or replace function public.invite_board_member_by_email(
  p_board_id uuid,
  p_email text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_caller uuid := auth.uid();
  v_email text := lower(trim(coalesce(p_email, '')));
  v_user_id uuid;
  v_name text;
  v_board_title text;
begin
  if v_caller is null then
    return jsonb_build_object(
      'success', false,
      'message', 'Sesi pengguna tidak ditemukan.'
    );
  end if;

  if v_email = '' then
    return jsonb_build_object(
      'success', false,
      'message', 'Masukkan email anggota.'
    );
  end if;

  select b.title
    into v_board_title
  from public.boards b
  where b.id = p_board_id;

  if not found then
    return jsonb_build_object(
      'success', false,
      'message', 'Board tidak ditemukan.'
    );
  end if;

  if not public.board_member_can(p_board_id, 'invite_member') then
    return jsonb_build_object(
      'success', false,
      'message', 'Anda tidak memiliki izin mengundang anggota ke board ini.'
    );
  end if;

  select p.id, p.name
    into v_user_id, v_name
  from public.profiles p
  where lower(trim(p.email)) = v_email
  limit 1;

  if v_user_id is null then
    return jsonb_build_object(
      'success', false,
      'message', 'Pengguna dengan email "' || v_email || '" tidak ditemukan.'
    );
  end if;

  if v_user_id = v_caller then
    return jsonb_build_object(
      'success', false,
      'message', 'Anda sudah memiliki akses ke board ini.'
    );
  end if;

  if exists (
    select 1
    from public.board_members bm
    where bm.board_id = p_board_id
      and bm.user_id = v_user_id
  ) then
    return jsonb_build_object(
      'success', false,
      'message', 'Pengguna ini sudah tergabung di board.'
    );
  end if;

  insert into public.board_members (board_id, user_id, role, status)
  values (p_board_id, v_user_id, 'Member', 'approved');

  return jsonb_build_object(
    'success', true,
    'userId', v_user_id,
    'name', coalesce(v_name, 'Anggota'),
    'message', coalesce(v_name, 'Anggota') || ' berhasil ditambahkan ke board'
  );

exception
  when unique_violation then
    return jsonb_build_object(
      'success', false,
      'message', 'Pengguna ini sudah tergabung di board.'
    );
end;
$$;

revoke all on function public.invite_board_member_by_email(uuid, text) from public;
grant execute on function public.invite_board_member_by_email(uuid, text) to authenticated;

commit;
