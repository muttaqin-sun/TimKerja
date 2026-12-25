-- Step 8 (P1): Izinkan anggota board menambahkan dirinya sendiri ke task_members
-- saat menyimpan due date dengan opsi "Add me to the card".
-- Jalankan di Supabase SQL Editor. Aman dijalankan ulang (idempotent).
--
-- Policy lama dari step 1 hanya mengizinkan Manager/Owner/Admin (is_task_admin)
-- menulis task_members. Policy tambahan ini mengizinkan pengguna menambahkan
-- dirinya sendiri (user_id = auth.uid()) selama ia memiliki izin edit_card pada
-- board task tersebut, sehingga anggota biasa juga bisa memakai toggle tersebut.
-- Policy admin yang lama tetap dipertahankan.

begin;

drop policy if exists "task_members_insert_self" on public.task_members;

create policy "task_members_insert_self"
on public.task_members
for insert
to authenticated
with check (
  user_id = auth.uid()
  and public.task_member_can(task_id, 'edit_card')
);

commit;
