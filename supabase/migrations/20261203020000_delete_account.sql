-- A4 ลบบัญชีและข้อมูลทั้งหมด: deletes the caller's auth user. Every synced
-- table and devices reference auth.users on delete cascade, so the rows go
-- with it, and Supabase drops the user's sessions and identities.
--
-- security definer: the authenticated role cannot touch auth.users itself.
-- The function runs as its owner (postgres, which runs migrations) and only
-- ever deletes auth.uid(), so a caller can delete nobody but themselves.
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  delete from auth.users where id = me;
end;
$$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- Replaced by delete_my_account (the cascade removes the same rows).
drop function public.delete_my_data();
