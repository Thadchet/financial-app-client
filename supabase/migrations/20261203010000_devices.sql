-- Signed-in devices (A4 อุปกรณ์ที่เข้าสู่ระบบ). Each install checks in when
-- it syncs; signing a device out from another one sets revoked_at, and the
-- device wipes its local data and returns to A1 on its next check-in.

create table public.devices (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  platform text not null check (platform in ('ios', 'android', 'other')),
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  revoked_at timestamptz
);

create index devices_user on public.devices (user_id, last_seen_at desc);

alter table public.devices enable row level security;

create policy "own rows" on public.devices for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

grant select, insert, update, delete on public.devices to authenticated;

-- Deleting the account's data also forgets its devices.
create or replace function public.delete_my_data() returns void
language sql security invoker as $$
  delete from public.transactions where user_id = auth.uid();
  delete from public.categories where user_id = auth.uid();
  delete from public.accounts where user_id = auth.uid();
  delete from public.devices where user_id = auth.uid();
$$;
