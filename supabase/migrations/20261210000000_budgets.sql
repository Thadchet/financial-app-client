-- งบประมาณ (B1–B3): one spending limit per budget cycle, for an expense
-- category or, with category_id null, for all expenses. Synced like the
-- other tables (see 20261203000000_sync.sql).
--
-- Apply before shipping an app build that knows about budgets: that build
-- pulls this table on every sync.

create table public.budgets (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_seq bigint not null, -- set by sync_stamp()
  category_id uuid, -- null = งบรวม; no FK, same reason as transactions
  amount bigint not null check (amount > 0) -- satang per cycle
);

create index budgets_pull on public.budgets (user_id, server_seq);

create trigger budgets_stamp before insert or update on public.budgets
  for each row execute function public.sync_stamp();

alter table public.budgets enable row level security;

create policy "own rows" on public.budgets for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

grant select, insert, update, delete on public.budgets to authenticated;
