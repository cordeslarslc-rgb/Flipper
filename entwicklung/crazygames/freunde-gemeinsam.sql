-- Kugelblitz: Freunde-Website nutzt jetzt dieselbe Datenbank wie CrazyGames
-- Im Supabase-Projekt „Flipper Crazygames“: SQL Editor -> New query -> alles einfügen -> Run.
-- Voraussetzung: crazygames.sql und crazygames-battle.sql sind dort schon gelaufen.

-- ---------- 1. Spielerprofile (Statistik pro Gerät, über das Konto zusammengeführt) ----------
create table if not exists public.profiles (
  player  text primary key,
  key     text not null,
  n       text not null default '',
  d       jsonb not null default '{}'::jsonb,
  account uuid references public.accounts(id) on delete set null,
  seen    timestamptz not null default now()
);
create index if not exists profiles_account on public.profiles (account);
alter table public.profiles enable row level security;
revoke all on public.profiles from anon, authenticated;

create or replace function public.profile_save(p_player text, p_key text, p_n text, p_d jsonb, p_token text default null, p_out boolean default null)
returns void language plpgsql security definer set search_path = public as $$
declare acc uuid; old profiles;
begin
  if p_player is null or length(p_player) < 8 or length(p_player) > 64 or p_key is null or length(p_key) < 8 or length(p_key) > 128 then raise exception 'BAD_VALUE'; end if;
  if octet_length(p_d::text) > 60000 then raise exception 'TOO_BIG'; end if;
  select * into old from profiles where player = p_player;
  if found and old.key <> p_key then raise exception 'WRONG_KEY'; end if;
  acc := case when p_token is not null then _acc(p_token) when coalesce(p_out, false) then null else old.account end;
  insert into profiles (player, key, n, d, account, seen) values (p_player, p_key, left(coalesce(p_n, ''), 12), p_d, acc, now())
    on conflict (player) do update set n = excluded.n, d = excluded.d, account = excluded.account, seen = now();
end $$;

create or replace function public.profile_get(p_player text) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object('seen', p.seen, 'n', p.n, 'd', p.d, 'acc', a.name,
    'all', (select json_agg(json_build_object('seen', q.seen, 'd', q.d) order by q.seen desc) from profiles q
            where q.player = p.player or (p.account is not null and q.account = p.account)))
  from profiles p left join accounts a on a.id = p.account
  where p.player = p_player or p.account::text = p_player   -- Bestenliste speichert bei Konten die Konto-ID
  order by (p.player = p_player) desc, p.seen desc limit 1
$$;
grant execute on function public.profile_save(text, text, text, jsonb, text, boolean), public.profile_get(text) to anon, authenticated;

-- ---------- 2. Bisherige Bestenliste der Freunde übernehmen (aus den Screenshots) ----------
-- Jeder Name bekommt eine feste Geräte-ID, die Prüfung (Zeit/Tempo) wird dafür kurz ausgeschaltet.
alter table public.scores disable trigger scores_guard;
insert into public.scores (player, tbl, n, s, lv, at)
select md5('freunde:' || v.n)::uuid, v.tbl, v.n, v.s, v.lv, (v.at::timestamp at time zone 'Europe/Berlin')
from (values
  ('halloffame', 'Lars', 2382190, 7, '2026-12-05 17:14'),
  ('halloffame', 'Larskv00', 1387000, 6, '2026-12-05 10:58'),
  ('halloffame', 'sonich', 933220, 4, '2026-12-04 14:35'),
  ('halloffame', 'Lara', 384900, 2, '2026-12-04 14:31'),
  ('halloffame', 'Lars Test', 160400, 3, '2026-12-04 16:47'),
  ('halloffame', 'jogi', 159650, 2, '2026-12-04 16:26'),
  ('halloffame2', 'Lars', 3479300, 7, '2026-12-04 16:05'),
  ('halloffame2', 'Larskv00', 2765120, 5, '2026-12-05 11:05'),
  ('halloffame2', 'sonich', 2098240, 4, '2026-12-04 15:28'),
  ('halloffame2', 'Lars Test', 82750, 2, '2026-12-04 14:46'),
  ('halloffame3', 'sonich', 1848690, 3, '2026-12-05 17:54'),
  ('halloffame3', 'Lars', 1281310, 4, '2026-12-04 15:02'),
  ('halloffame3', 'Lars Test', 1002590, 3, '2026-12-04 14:52'),
  ('halloffame3', 'jogi', 393890, 3, '2026-12-04 16:30'),
  ('halloffame3', 'Lars2109', 80150, 1, '2026-12-07 15:59'),
  ('halloffame4', 'Lars', 7887360, 7, '2026-12-04 17:26'),
  ('halloffame4', 'sonich', 3589930, 7, '2026-12-04 15:40'),
  ('halloffame4', 'Lars Test', 187930, 2, '2026-12-04 14:26'),
  ('halloffame4', 'jogi', 178750, 2, '2026-12-04 17:09'),
  ('halloffame4', 'Lars2109', 33450, 1, '2026-12-07 16:03'),
  ('halloffame5', 'Lars', 2070000, 4, '2026-12-04 17:15'),
  ('halloffame5', 'jogi', 1551340, 3, '2026-12-04 16:55'),
  ('halloffame5', 'sonich', 662170, 2, '2026-12-04 14:41'),
  ('halloffame5', 'Lars Test', 184500, 1, '2026-12-04 16:50'),
  ('halloffame5', 'Lara', 51700, 1, '2026-12-04 14:14'),
  ('halloffame6', 'Lars', 1898030, 3, '2026-12-04 22:53'),
  ('halloffame6', 'Lara', 367500, 2, '2026-12-04 19:11')
) as v(tbl, n, s, lv, at)
where not exists (select 1 from public.scores x where x.player = md5('freunde:' || v.n)::uuid and x.tbl = v.tbl and x.s = v.s);
alter table public.scores enable trigger scores_guard;
