-- Online-Bestenliste für den 3D-Flipper
-- In Supabase: SQL Editor -> New query -> alles einfügen -> Run

create table if not exists public.scores (
  id     bigint generated always as identity primary key,
  player uuid not null,
  tbl    text not null check (tbl in ('halloffame', 'halloffame2', 'halloffame3', 'halloffame4', 'halloffame5')),
  n      text not null,
  s      integer not null check (s > 0 and s < 100000000),
  lv     integer not null default 1 check (lv between 1 and 99),
  at     timestamptz not null default now()
);

alter table public.scores enable row level security;

-- Jeder darf lesen und neue Ergebnisse eintragen, aber nichts ändern oder löschen.
drop policy if exists "lesen" on public.scores;
create policy "lesen" on public.scores for select to anon using (true);
drop policy if exists "eintragen" on public.scores;
create policy "eintragen" on public.scores for insert to anon with check (true);

-- Bester Wert pro Gerät und Tisch
create or replace view public.bestenliste with (security_invoker = on) as
  select distinct on (tbl, player) player, tbl, n, s, lv
  from public.scores
  order by tbl, player, s desc;

grant select on public.bestenliste to anon;
grant select, insert on public.scores to anon;

-- Namen bis 12 Zeichen (Buchstaben inkl. Umlaute, Ziffern, Leerzeichen, . _ -)
alter table public.scores drop constraint if exists scores_n_check;
alter table public.scores add constraint scores_n_check check (n ~ '^[A-Za-zÄÖÜäöüß0-9 ._?-]{1,12}$');

-- Anzeige: bester Wert pro Gerät und Tisch, aber immer mit dem zuletzt benutzten Namen des Geräts
create or replace view public.bestenliste with (security_invoker = on) as
  select b.player, b.tbl, coalesce(l.n, b.n) as n, b.s, b.lv
  from (select distinct on (tbl, player) player, tbl, n, s, lv
        from public.scores order by tbl, player, s desc) b
  left join lateral (select x.n from public.scores x
                     where x.player = b.player order by x.at desc limit 1) l on true;

-- Upgrade für bestehende Datenbanken (Tisch 5 · Goldrausch):
-- alter table public.scores drop constraint if exists scores_tbl_check;
-- alter table public.scores add constraint scores_tbl_check check (tbl in ('halloffame','halloffame2','halloffame3','halloffame4','halloffame5'));
