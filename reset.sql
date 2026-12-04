-- Kugelblitz: alle Spielerdaten löschen (Konten, Anmeldungen, Battles, Warteschlange, Online-Bestenliste).
-- Die Tabellen und Funktionen bleiben bestehen, nur der Inhalt wird geleert.
truncate table public.battle_queue, public.battles, public.sessions, public.accounts, public.scores restart identity cascade;
