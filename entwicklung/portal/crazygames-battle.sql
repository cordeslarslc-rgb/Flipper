-- Kugelblitz CrazyGames: Battle-Modus (1 gegen 1) mit Gast-Konten ohne Anmeldung
-- Einmal komplett im Supabase SQL Editor ausführen. Kann gefahrlos mehrfach ausgeführt werden.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.accounts (
  id      uuid primary key default gen_random_uuid(),
  name    text not null,
  name_lc text not null unique,
  pw      text not null,
  created timestamptz not null default now()
);
create table if not exists public.sessions (
  token   text primary key,
  account uuid not null references public.accounts(id) on delete cascade,
  created timestamptz not null default now()
);
create table if not exists public.battle_queue (
  account uuid primary key references public.accounts(id) on delete cascade,
  since   timestamptz not null default now()
);
create table if not exists public.battles (
  id      uuid primary key default gen_random_uuid(),
  p1      uuid not null references public.accounts(id) on delete cascade,
  p2      uuid not null references public.accounts(id) on delete cascade,
  tbl     text not null,
  s1      int[] not null default '{}',
  s2      int[] not null default '{}',
  run1    boolean not null default false,
  run2    boolean not null default false,
  seen1   boolean not null default false,
  seen2   boolean not null default false,
  created timestamptz not null default now(),
  updated timestamptz not null default now()
);
alter table public.battles add column if not exists left1 boolean not null default false;
alter table public.battles add column if not exists left2 boolean not null default false;
create index if not exists battles_p1 on public.battles (p1, created desc);
create index if not exists battles_p2 on public.battles (p2, created desc);

-- Kein direkter Zugriff von außen: alles läuft über die Funktionen unten.
alter table public.accounts     enable row level security;
alter table public.sessions     enable row level security;
alter table public.battle_queue enable row level security;
alter table public.battles      enable row level security;
revoke all on public.accounts, public.sessions, public.battle_queue, public.battles from anon, authenticated;

-- ---------- interne Helfer ----------
create or replace function public._acc(p_token text) returns uuid
language sql stable security definer set search_path = public as $$
  select account from sessions where token = p_token
$$;

create or replace function public._bview(p_id uuid, me uuid) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'id', b.id, 'tbl', b.tbl, 'created', b.created,
    'me',  case when b.p1 = me then b.s1 else b.s2 end,
    'opp', case when b.p1 = me then b.s2 else b.s1 end,
    'run', case when b.p1 = me then b.run1 else b.run2 end,
    -- rausgegangen: App verlassen, nach 10 Minuten noch nicht angefangen, oder seit 30 Minuten mitten im Spiel nichts mehr gemeldet
    'left', case when b.p1 = me then b.left1 or (not b.run1 and b.created < now() - interval '10 minutes') or (b.run1 and cardinality(b.s1) < 3 and b.updated < now() - interval '30 minutes')
                                else b.left2 or (not b.run2 and b.created < now() - interval '10 minutes') or (b.run2 and cardinality(b.s2) < 3 and b.updated < now() - interval '30 minutes') end,
    'oleft', case when b.p1 = me then b.left2 or (not b.run2 and b.created < now() - interval '10 minutes') or (b.run2 and cardinality(b.s2) < 3 and b.updated < now() - interval '30 minutes')
                                 else b.left1 or (not b.run1 and b.created < now() - interval '10 minutes') or (b.run1 and cardinality(b.s1) < 3 and b.updated < now() - interval '30 minutes') end,
    'oname', (select name from accounts where id = case when b.p1 = me then b.p2 else b.p1 end))
  from battles b where b.id = p_id and me in (b.p1, b.p2)
$$;

-- ---------- Konten ----------
create or replace function public.acc_register(p_name text, p_pw text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare v_name text := btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')); v_id uuid; v_tok text;
begin
  if v_name !~ '^[A-Za-zÄÖÜäöüß0-9 ._-]{3,12}$' then raise exception 'BAD_NAME'; end if;
  if length(coalesce(p_pw, '')) < 4 or length(p_pw) > 72 then raise exception 'BAD_PW'; end if;
  if exists (select 1 from accounts where name_lc = lower(v_name)) then raise exception 'NAME_TAKEN'; end if;
  insert into accounts (name, name_lc, pw) values (v_name, lower(v_name), crypt(p_pw, gen_salt('bf', 8))) returning id into v_id;
  v_tok := encode(gen_random_bytes(24), 'hex');
  insert into sessions (token, account) values (v_tok, v_id);
  return json_build_object('token', v_tok, 'name', v_name, 'id', v_id);
end $$;

create or replace function public.acc_login(p_name text, p_pw text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare a accounts; v_tok text;
begin
  select * into a from accounts where name_lc = lower(btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')));
  if not found or a.pw <> crypt(coalesce(p_pw, ''), a.pw) then
    perform pg_sleep(0.4);
    raise exception 'BAD_LOGIN';
  end if;
  delete from sessions where account = a.id and created < now() - interval '180 days';
  v_tok := encode(gen_random_bytes(24), 'hex');
  insert into sessions (token, account) values (v_tok, a.id);
  return json_build_object('token', v_tok, 'name', a.name, 'id', a.id);
end $$;

create or replace function public.acc_me(p_token text) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object('name', a.name, 'id', a.id) from sessions s join accounts a on a.id = s.account where s.token = p_token
$$;

create or replace function public.acc_logout(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from sessions where token = p_token
$$;

-- ---------- Battle ----------
-- Warteschlange: wer sucht, ruft das alle paar Sekunden auf. Wartet schon jemand, wird ein Battle mit ausgelostem Tisch angelegt.
create or replace function public.battle_join(p_token text) returns json
language plpgsql security definer set search_path = public as $$
declare me uuid := _acc(p_token); opp uuid; b battles;
        tbls text[] := array['nachtfalter', 'tiefsee', 'jaguar', 'buehnenbrand', 'goldrausch', 'behemoth', 'wildfang', 'piratenbucht'];
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  select * into b from battles where p1 = me and not seen1 order by created desc limit 1;
  if found then
    update battles set seen1 = true where id = b.id;
    delete from battle_queue where account = me;
    return _bview(b.id, me);
  end if;
  select account into opp from battle_queue
    where account <> me and since > now() - interval '45 seconds'
    order by since limit 1 for update skip locked;
  if opp is not null then
    delete from battle_queue where account in (opp, me);
    insert into battles (p1, p2, tbl, seen2) values (opp, me, tbls[1 + floor(random() * array_length(tbls, 1))::int], true) returning * into b;
    return _bview(b.id, me);
  end if;
  insert into battle_queue (account, since) values (me, now()) on conflict (account) do update set since = now();
  return json_build_object('queued', true, 'waiting', (select count(*) from battle_queue where since > now() - interval '45 seconds'));
end $$;

create or replace function public.battle_leave(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from battle_queue where account = _acc(p_token)
$$;

create or replace function public.battle_get(p_token text, p_id uuid) returns json
language plpgsql stable security definer set search_path = public as $$
declare me uuid := _acc(p_token);
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  return _bview(p_id, me);
end $$;

-- Spiel beginnt: jeder darf sein Battle nur einmal starten
create or replace function public.battle_start(p_token text, p_id uuid) returns json
language plpgsql security definer set search_path = public as $$
declare me uuid := _acc(p_token); n int;
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  update battles set run1 = case when p1 = me then true else run1 end,
                     run2 = case when p2 = me then true else run2 end, updated = now()
   where id = p_id and ((p1 = me and not run1) or (p2 = me and not run2));
  get diagnostics n = row_count;
  if n = 0 then raise exception 'ALREADY'; end if;
  return _bview(p_id, me);
end $$;

-- Punktestand nach Kugel 1, 2 und 3 (jeweils Gesamtpunkte bis dahin)
create or replace function public.battle_ball(p_token text, p_id uuid, p_ball int, p_score int) returns json
language plpgsql security definer set search_path = public as $$
declare me uuid := _acc(p_token); n int;
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  if p_ball not between 1 and 3 or p_score not between 0 and 999999999 then raise exception 'BAD_VALUE'; end if;
  update battles set
     s1 = case when p1 = me then s1 || p_score else s1 end,
     s2 = case when p2 = me then s2 || p_score else s2 end, updated = now()
   where id = p_id and ((p1 = me and run1 and cardinality(s1) = p_ball - 1) or (p2 = me and run2 and cardinality(s2) = p_ball - 1));
  get diagnostics n = row_count;
  if n = 0 then raise exception 'BAD_STATE'; end if;
  return _bview(p_id, me);
end $$;

-- App verlassen / Spiel abgebrochen: gilt als rausgegangen (= verloren), fehlende Kugeln zählen mit dem letzten Stand
create or replace function public.battle_forfeit(p_token text, p_id uuid) returns json
language plpgsql security definer set search_path = public as $$
declare me uuid := _acc(p_token); b battles; s int[];
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  select * into b from battles where id = p_id and me in (p1, p2) for update;
  if not found then raise exception 'NOT_FOUND'; end if;
  s := case when b.p1 = me then b.s1 else b.s2 end;
  if cardinality(s) >= 3 then return _bview(p_id, me); end if;
  while cardinality(s) < 3 loop s := s || coalesce(s[cardinality(s)], 0); end loop;
  update battles set s1 = case when p1 = me then s else s1 end, s2 = case when p2 = me then s else s2 end,
                     run1 = case when p1 = me then true else run1 end, run2 = case when p2 = me then true else run2 end,
                     left1 = case when p1 = me then true else left1 end, left2 = case when p2 = me then true else left2 end, updated = now()
   where id = p_id;
  return _bview(p_id, me);
end $$;

-- Spiele-Postfach: Gesamtbilanz und die letzten 5 Battles
create or replace function public.battle_list(p_token text) returns json
language plpgsql stable security definer set search_path = public as $$
declare me uuid := _acc(p_token); st json; it json;
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  with v as (select _bview(id, me) j from battles where me in (p1, p2)),
       b as (select array(select json_array_elements_text(j->'me'))::int[] m, array(select json_array_elements_text(j->'opp'))::int[] o,
                    (j->>'left')::boolean lm, (j->>'oleft')::boolean lo from v),
       r as (select case when lm and lo then 'draw' when lm then 'lost' when lo then 'won'
                         when cardinality(m) = 3 and cardinality(o) = 3 then case when m[3] > o[3] then 'won' when m[3] < o[3] then 'lost' else 'draw' end
                         else 'open' end res from b)
  select json_build_object(
    'won',  count(*) filter (where res = 'won'),
    'lost', count(*) filter (where res = 'lost'),
    'draw', count(*) filter (where res = 'draw'),
    'open', count(*) filter (where res = 'open')) into st from r;
  select coalesce(json_agg(_bview(x.id, me) order by x.created desc), '[]'::json) into it
    from (select id, created from battles where me in (p1, p2) order by created desc limit 5) x;
  return json_build_object('stats', st, 'items', it);
end $$;

-- Zähler für den Battle-Button: wie viele gerade spielen / einen Gegner suchen
create or replace function public.battle_stats() returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'playing', (select count(*) from battles b, lateral (values (b.run1, b.s1, b.left1), (b.run2, b.s2, b.left2)) p(run, s, lft)
                 where not p.lft and cardinality(p.s) < 3
                   and ((p.run and b.updated > now() - interval '15 minutes') or (not p.run and b.created > now() - interval '2 minutes'))),
    'searching', (select count(*) from battle_queue where since > now() - interval '45 seconds'))
$$;
grant execute on function public.battle_stats() to anon, authenticated;

-- Rechte: nur die öffentlichen Funktionen sind von der Webseite aus aufrufbar
revoke execute on function public._acc(text), public._bview(uuid, uuid) from public, anon, authenticated;
grant execute on function public.acc_register(text, text), public.acc_login(text, text), public.acc_me(text), public.acc_logout(text),
  public.battle_join(text), public.battle_leave(text), public.battle_get(text, uuid), public.battle_start(text, uuid),
  public.battle_ball(text, uuid, int, int), public.battle_forfeit(text, uuid), public.battle_list(text) to anon, authenticated;

-- Kugelblitz: Herzschlag im Battle. Wer die App schließt, ohne dass sie sich abmelden kann,
-- gilt nach 45 Sekunden ohne Lebenszeichen als rausgegangen.
alter table public.battles add column if not exists ping1 timestamptz;
alter table public.battles add column if not exists ping2 timestamptz;

create or replace function public._bleft(lft boolean, seen boolean, run boolean, s int[], ping timestamptz, created timestamptz, updated timestamptz) returns boolean
language sql immutable as $$
  select lft or (cardinality(s) < 3 and (
       (not seen and created < now() - interval '30 seconds')            -- hat das gefundene Battle nie abgeholt
    or (ping is not null and ping < now() - interval '45 seconds')       -- App geschlossen: kein Herzschlag mehr
    or (not run and created < now() - interval '10 minutes')             -- nach 10 Minuten noch nicht angefangen
    or (run and updated < now() - interval '30 minutes')))               -- mitten im Spiel seit 30 Minuten nichts gemeldet
$$;

create or replace function public._bview(p_id uuid, me uuid) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'id', b.id, 'tbl', b.tbl, 'created', b.created,
    'me',  case when b.p1 = me then b.s1 else b.s2 end,
    'opp', case when b.p1 = me then b.s2 else b.s1 end,
    'run', case when b.p1 = me then b.run1 else b.run2 end,
    'left',  case when b.p1 = me then _bleft(b.left1, b.seen1, b.run1, b.s1, b.ping1, b.created, b.updated)
                                 else _bleft(b.left2, b.seen2, b.run2, b.s2, b.ping2, b.created, b.updated) end,
    'oleft', case when b.p1 = me then _bleft(b.left2, b.seen2, b.run2, b.s2, b.ping2, b.created, b.updated)
                                 else _bleft(b.left1, b.seen1, b.run1, b.s1, b.ping1, b.created, b.updated) end,
    'oname', (select name from accounts where id = case when b.p1 = me then b.p2 else b.p1 end))
  from battles b where b.id = p_id and me in (b.p1, b.p2)
$$;

-- Lebenszeichen, alle paar Sekunden solange ein Battle offen ist
create or replace function public.battle_ping(p_token text, p_id uuid) returns json
language plpgsql security definer set search_path = public as $$
declare me uuid := _acc(p_token);
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  update battles set ping1 = case when p1 = me then now() else ping1 end,
                     ping2 = case when p2 = me then now() else ping2 end
   where id = p_id and me in (p1, p2);
  return _bview(p_id, me);
end $$;

-- Starten geht nicht mehr, wenn man schon als rausgegangen gilt
create or replace function public.battle_start(p_token text, p_id uuid) returns json
language plpgsql security definer set search_path = public as $$
declare me uuid := _acc(p_token); n int;
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  if coalesce((_bview(p_id, me) ->> 'left')::boolean, false) then raise exception 'ALREADY'; end if;
  update battles set run1 = case when p1 = me then true else run1 end,
                     run2 = case when p2 = me then true else run2 end,
                     ping1 = case when p1 = me then now() else ping1 end,
                     ping2 = case when p2 = me then now() else ping2 end, updated = now()
   where id = p_id and ((p1 = me and not run1) or (p2 = me and not run2));
  get diagnostics n = row_count;
  if n = 0 then raise exception 'ALREADY'; end if;
  return _bview(p_id, me);
end $$;

grant execute on function public.battle_ping(text, uuid) to anon, authenticated;

-- ---------- Gast-Konten (CrazyGames: ohne Anmeldung) ----------
alter table public.accounts add column if not exists guest boolean not null default false;

create or replace function public._gname(p_name text) returns text
language plpgsql immutable as $$
declare v text := btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')); k text;
begin
  if v !~ '^[A-Za-zÄÖÜäöüß0-9 ._-]{2,12}$' then return null; end if;
  k := translate(lower(regexp_replace(v, '[ ._-]', '', 'g')), '013457äöü', 'oieastaou');
  if k ~ '(fuck|fick|shit|scheis|bitch|cunt|nigg|neger|nazi|hitler|fotze|hure|wichs|wixx|wixer|penis|vagina|porn|sex|arsch|asshole|cock|pussy|fag|schwuchtel|spast|mongo|kanake|retard|whore|slut|rape|vergewalt|kkk|isis|missgeburt|bastard|titten|tits|boobs|kys)' then return null; end if;
  return v;
end $$;

create or replace function public.acc_guest(p_name text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare v_name text := coalesce(_gname(p_name), 'Player' || (1000 + floor(random() * 9000))::int); v_id uuid := gen_random_uuid(); v_tok text;
begin
  if (select count(*) from accounts where guest and created > now() - interval '1 minute') > 60 then raise exception 'BUSY'; end if;
  insert into accounts (id, name, name_lc, pw, guest) values (v_id, v_name, 'guest:' || v_id, '-', true);
  v_tok := encode(gen_random_bytes(24), 'hex');
  insert into sessions (token, account) values (v_tok, v_id);
  return json_build_object('token', v_tok, 'name', v_name, 'id', v_id);
end $$;

create or replace function public.acc_rename(p_token text, p_name text) returns json
language plpgsql security definer set search_path = public as $$
declare me uuid := _acc(p_token); v text := _gname(p_name);
begin
  if me is null then raise exception 'NO_SESSION'; end if;
  if v is null then raise exception 'BAD_NAME'; end if;
  update accounts set name = v where id = me and guest;
  return json_build_object('name', v, 'id', me);
end $$;

revoke execute on function public._gname(text) from public, anon, authenticated;
grant execute on function public.acc_guest(text), public.acc_rename(text, text) to anon, authenticated;

-- ---------- Spieler online: jedes offene Spiel meldet sich alle 45 Sekunden ----------
create table if not exists public.here (
  dev  text primary key,
  seen timestamptz not null default now()
);
alter table public.here enable row level security;
revoke all on public.here from anon, authenticated;

create or replace function public.here_ping(p_dev text, p_on boolean) returns int
language plpgsql security definer set search_path = public as $$
begin
  if p_dev !~ '^[a-z0-9]{4,20}$' then raise exception 'BAD_VALUE'; end if;
  if p_on then
    insert into here (dev, seen) values (p_dev, now()) on conflict (dev) do update set seen = now();
  else
    delete from here where dev = p_dev;
  end if;
  if random() < 0.05 then delete from here where seen < now() - interval '10 minutes'; end if;
  return (select count(*) from here where seen > now() - interval '100 seconds');
end $$;
grant execute on function public.here_ping(text, boolean) to anon, authenticated;
