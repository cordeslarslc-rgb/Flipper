# Kugelblitz – Entwicklung

Ein Quellcode, zwei Fassungen:

```
flipper3d.html  (Quellcode: Tische, Physik, Menüs)
   ├─ build_release.py → ../index.html  (Website, GitHub Pages)
   └─ build_portal.py  → release/crazygames/  (CrazyGames: Englisch/Deutsch, SDK, Werbung, ohne PayPal)
```

Alle Befehle im Ordner `entwicklung/` ausführen.

## Website bauen
```
python3 build_release.py
```
Schreibt `../index.html`. Danach committen und pushen; GitHub Pages veröffentlicht automatisch.

## CrazyGames-Version bauen
Einmalig: `cd vb && npm i esbuild@0.24.2 --no-save && cd ..`

```
python3 build_release.py        # erst die Website, das Portal baut darauf auf
python3 build_portal.py --zip   # -> release/crazygames/ und kugelblitz-crazygames.zip
```
- `--test` statt `--zip`: Testbuild mit `window.__pin` (für die Testskripte in `portal/`), nicht hochladen.
- Hochladen bei CrazyGames: ZIP entpacken, **Inhalt** (index.html, lizenzen/, Icons) ins Upload-Feld ziehen
  (ZIPs werden nicht angenommen). Neue Version über „Submit new version“.
- Schriften und three.js sind in die index.html eingebettet (CrazyGames lud separate Modul-Dateien nicht).

## Portal-Teile (`portal/`)
- `head.js` – Sprache (Browser → `?lang` / Einstellungen) und CrazyGames-SDK-Anbindung (`window.CG`).
- `en_1..en_10.json` → `python3 merge.py` → `en.json` (Wörterbuch), `pats.json` (Muster für dynamische Texte).
- Neue deutsche Texte im Spiel brauchen eine Übersetzung: Testbuild bauen, `node portal/collect.js`
  listet fehlende Texte; ergänzen in einer `en_*.json`, dann `merge.py`.
- `online.json` – Supabase-Projekt „Flipper Crazygames“ (nur URL + öffentlicher Schlüssel). Die Website (Freunde) nutzt
  dieselbe Datenbank: gemeinsame Bestenliste, Konten, Battles und „Spieler online“. Profile: `freunde-gemeinsam.sql`.
- `crazygames.sql`, `crazygames-battle.sql` – Datenbank (Bestenliste, Battles, Gäste, Online-Zähler).
- Tests: `tsdk.js` (SDK/Werbung, mit `sdkmock.js`), `tbattle.js` (Battles), `tmenu.js` (Menüs),
  `collect.js` (Übersetzung); Bilder: `cover.html`/`cover.js`, `shots.js`, Video: `rec.js`.

## `crazygames/`
Genau die eingereichte Fassung (`spiel/`) plus Cover, Vorschauvideos, Store-Texte und SQL.

Nicht ins Repo: `freischalt-codes.txt`.
