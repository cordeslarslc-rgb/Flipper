-- Online-Bestenliste für den 3D-Flipper
-- In Supabase: SQL Editor -> New query -> alles einfügen -> Run

create table if not exists public.scores (
  id     bigint generated always as identity primary key,
  player uuid not null,
  tbl    text not null check (tbl in ('halloffame', 'halloffame2', 'halloffame3', 'halloffame4')),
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
