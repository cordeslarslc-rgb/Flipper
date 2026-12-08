-- Kugelblitz · CrazyGames-Version · Online-Bestenliste
-- Supabase: SQL Editor -> New query -> alles einfügen -> Run (einmal reicht, darf aber auch mehrfach laufen)

create table if not exists public.scores (
  id     bigint generated always as identity primary key,
  player uuid not null,
  tbl    text not null,
  n      text not null,
  s      integer not null,
  lv     integer not null default 1,
  at     timestamptz not null default now()
);

-- Regeln für jeden Eintrag
alter table public.scores drop constraint if exists scores_tbl_check;
alter table public.scores add constraint scores_tbl_check
  check (tbl in ('halloffame','halloffame2','halloffame3','halloffame4','halloffame5','halloffame6','halloffame7','halloffame8'));
alter table public.scores drop constraint if exists scores_s_check;
alter table public.scores add constraint scores_s_check check (s > 0 and s < 50000000);
alter table public.scores drop constraint if exists scores_lv_check;
alter table public.scores add constraint scores_lv_check check (lv between 1 and 99);
alter table public.scores drop constraint if exists scores_n_check;
alter table public.scores add constraint scores_n_check check (n ~ '^[A-Za-zÄÖÜäöüß0-9 ._?-]{1,12}$');

create index if not exists scores_tbl_s on public.scores (tbl, s desc);
create index if not exists scores_tbl_at on public.scores (tbl, at desc);
create index if not exists scores_player_at on public.scores (player, at desc);

-- Schutz: Schimpfwörter, zu schnelle Einträge, unglaubwürdige Sprünge
create or replace function public.scores_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text; best int;
begin
  k := translate(lower(regexp_replace(new.n, '[ ._-]', '', 'g')), '013457äöü', 'oieastaou');
  if k ~ '(fuck|fick|shit|scheis|bitch|cunt|nigg|neger|nazi|hitler|fotze|hure|wichs|wixx|wixer|penis|vagina|porn|sex|arsch|asshole|cock|pussy|fag|schwuchtel|spast|mongo|kanake|retard|whore|slut|rape|vergewalt|kkk|isis|missgeburt|bastard|titten|tits|boobs|kys)' then
    new.n := 'Spieler';
  end if;
  -- höchstens ein Eintrag alle 20 Sekunden pro Gerät
  if exists (select 1 from scores where player = new.player and at > now() - interval '20 seconds') then
    raise exception 'zu schnell';
  end if;
  -- höchstens 30 Einträge pro Tag und Gerät
  if (select count(*) from scores where player = new.player and at > now() - interval '1 day') >= 30 then
    raise exception 'genug für heute';
  end if;
  -- Punkte müssen zum Level passen (großzügig)
  if new.s > 1500000 * new.lv + 3000000 then
    raise exception 'unglaubwürdig';
  end if;
  new.at := now();
  return new;
end $$;

drop trigger if exists scores_guard on public.scores;
create trigger scores_guard before insert on public.scores
  for each row execute function public.scores_guard();

-- Zugriff: alle dürfen lesen und eintragen, aber nichts ändern oder löschen
alter table public.scores enable row level security;
drop policy if exists "lesen" on public.scores;
create policy "lesen" on public.scores for select to anon using (true);
drop policy if exists "eintragen" on public.scores;
create policy "eintragen" on public.scores for insert to anon with check (true);
revoke all on public.scores from anon, authenticated;
grant select (player, tbl, n, s, lv, at), insert (player, tbl, n, s, lv) on public.scores to anon;

-- Anzeige: bester Wert pro Gerät und Tisch, mit dem zuletzt benutzten Namen
drop view if exists public.bestenliste;
create view public.bestenliste with (security_invoker = on) as
  select b.player, b.tbl, coalesce(l.n, b.n) as n, b.s, b.lv, b.at
  from (select distinct on (tbl, player) player, tbl, n, s, lv, at
        from public.scores order by tbl, player, s desc) b
  left join lateral (select x.n from public.scores x
                     where x.player = b.player order by x.at desc limit 1) l on true;
grant select on public.bestenliste to anon;
