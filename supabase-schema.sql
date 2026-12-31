-- STARFIELD public guestbook
create table if not exists public.guestbook (
  id bigint generated always as identity primary key,
  nickname text not null check (char_length(btrim(nickname)) between 1 and 16),
  message text not null check (char_length(btrim(message)) between 1 and 200),
  created_at timestamptz not null default now()
);

alter table public.guestbook enable row level security;

drop policy if exists "Public can read guestbook" on public.guestbook;
create policy "Public can read guestbook"
on public.guestbook for select to anon using (true);

drop policy if exists "Public can add guestbook entries" on public.guestbook;
create policy "Public can add guestbook entries"
on public.guestbook for insert to anon
with check (
  char_length(btrim(nickname)) between 1 and 16
  and char_length(btrim(message)) between 1 and 200
);

revoke all on public.guestbook from public, anon, authenticated;
grant select, insert on public.guestbook to anon;
grant usage, select on sequence public.guestbook_id_seq to anon;

-- Basic per-nickname cooldown. This is friction, not strong anti-spam protection.
create or replace function public.guestbook_nickname_cooldown()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (
    select 1 from public.guestbook
    where lower(nickname) = lower(new.nickname)
      and created_at > now() - interval '30 seconds'
  ) then
    raise exception 'Please wait 30 seconds before posting again.';
  end if;
  return new;
end;
$$;

drop trigger if exists guestbook_nickname_cooldown on public.guestbook;
create trigger guestbook_nickname_cooldown
before insert on public.guestbook
for each row execute function public.guestbook_nickname_cooldown();
