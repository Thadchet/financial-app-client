-- Server side of offline-first sync (lib/sync). Mirrors the app's Drift
-- tables; the app owns ids (UUID v4) and timestamps, the server owns
-- server_seq and user_id.

create sequence public.sync_seq;

create table public.accounts (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_seq bigint not null, -- set by sync_stamp()
  type text not null check (type in ('cash', 'ewallet', 'bank', 'credit')),
  name text not null check (char_length(name) between 1 and 60),
  icon text not null,
  color bigint not null,
  opening_balance bigint not null default 0,
  sort integer not null default 0,
  archived boolean not null default false
);

create table public.categories (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_seq bigint not null, -- set by sync_stamp()
  kind text not null check (kind in ('expense', 'income')),
  name text not null check (char_length(name) between 1 and 40),
  icon text not null,
  color bigint not null,
  sort integer not null default 0,
  archived boolean not null default false
);

-- No foreign keys to accounts/categories: devices push in table order, but
-- last-write-wins merges must never be blocked by ordering. Rows are only
-- soft-deleted, so references stay resolvable.
create table public.transactions (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_seq bigint not null, -- set by sync_stamp()
  kind text not null check (kind in ('expense', 'income')),
  amount bigint not null check (amount > 0), -- satang
  account_id uuid not null,
  category_id uuid not null,
  note text not null default '',
  occurred_on date not null
);

create index accounts_pull on public.accounts (user_id, server_seq);
create index categories_pull on public.categories (user_id, server_seq);
create index transactions_pull on public.transactions (user_id, server_seq);

-- Every accepted write gets the next server_seq and the caller's user_id.
-- An update older than the stored row is ignored (last write wins); the
-- upsert then returns the stored row so the client adopts it.
create function public.sync_stamp() returns trigger
language plpgsql as $$
begin
  if tg_op = 'UPDATE' then
    if new.user_id is distinct from old.user_id then
      raise exception 'row belongs to another user' using errcode = '42501';
    end if;
    if new.updated_at < old.updated_at then
      return old;
    end if;
  end if;
  new.user_id := auth.uid();
  new.server_seq := nextval('public.sync_seq');
  return new;
end $$;

create trigger accounts_stamp before insert or update on public.accounts
  for each row execute function public.sync_stamp();
create trigger categories_stamp before insert or update on public.categories
  for each row execute function public.sync_stamp();
create trigger transactions_stamp before insert or update on public.transactions
  for each row execute function public.sync_stamp();

alter table public.accounts enable row level security;
alter table public.categories enable row level security;
alter table public.transactions enable row level security;

create policy "own rows" on public.accounts for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "own rows" on public.categories for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "own rows" on public.transactions for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- A4 ลบข้อมูลทั้งหมด: hard-delete the caller's rows.
create function public.delete_my_data() returns void
language sql security invoker as $$
  delete from public.transactions where user_id = auth.uid();
  delete from public.categories where user_id = auth.uid();
  delete from public.accounts where user_id = auth.uid();
$$;

grant usage on sequence public.sync_seq to authenticated;
grant select, insert, update on public.accounts, public.categories,
  public.transactions to authenticated;
grant delete on public.accounts, public.categories, public.transactions
  to authenticated;
grant execute on function public.delete_my_data() to authenticated;
