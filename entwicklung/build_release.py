# Baut die Website-Version: flipper3d.html -> ../index.html. Aufruf im Ordner entwicklung/
s=open('flipper3d.html').read()
def r(a,b):
    global s
    assert s.count(a)==1,a; s=s.replace(a,b)
r('<link rel="artifact-thumbnail" href="thumb.jpg">\n','')
r('<link rel="preconnect" href="https://fonts.googleapis.com">\n','')
r('<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Bungee&family=Barlow+Condensed:wght@500;700&display=swap">\n','')
r('<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Lilita+One&display=swap">\n','')
r('<meta name="claude:viewport-fit-sides" content="cover">\n','')
r('"three": "https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js",','"three": "./vendor/three/three.module.js",')
r('"three/addons/": "https://cdn.jsdelivr.net/npm/three@0.160.0/examples/jsm/"','"three/addons/": "./vendor/three/addons/"')
s=s.replace("'Die 3D-Engine lädt nicht. Prüfe die Verbindung und lade die Seite neu.'","'Die 3D-Engine lädt nicht. Lade die Seite neu oder öffne sie über einen Webserver (nicht per Doppelklick).'")
import re
im=s.index('<script type="importmap">'); ie=s.index('</script>\n',im)+len('</script>\n'); s=s[:im]+s[ie:]
s=s.replace("from 'three';","from './vendor/three/three.module.js';").replace("from 'three/addons/","from './vendor/three/addons/")
s=s.replace("import('three/addons/","import('./vendor/three/addons/")
assert "from 'three" not in s
assert "import('three" not in s
r("<style>\n","""<style>
@font-face { font-family: "Bungee"; font-weight: 400; font-display: block; src: url("fonts/bungee-latin-400-normal.woff2") format("woff2"); }
@font-face { font-family: "Barlow Condensed"; font-weight: 500; font-display: swap; src: url("fonts/barlow-condensed-latin-500-normal.woff2") format("woff2"); }
@font-face { font-family: "Lilita One"; font-weight: 400; font-display: swap; src: url("fonts/lilita-one-latin-400-normal.woff2") format("woff2"); }
@font-face { font-family: "Barlow Condensed"; font-weight: 700; font-display: swap; src: url("fonts/barlow-condensed-latin-700-normal.woff2") format("woff2"); }
*, *::before, *::after { -webkit-tap-highlight-color: transparent; }
html, body { margin: 0; overscroll-behavior: none; }
body { touch-action: manipulation; -webkit-text-size-adjust: 100%; }
""")
title='<title>Kugelblitz – 3D-Flipper</title>\n'
assert s.startswith(title)
head=open('../index.html').read().split('<style>')[0]
import re
head=re.sub(r'<script>window\.__ERR = \[\];.*?</script>\n?', '', head, flags=re.S)   # Fehler-Mitschreiber kommt aus der Quelle, nicht doppelt übernehmen
head=re.sub(r"<script>try \{[^\n]*flipper-table[^\n]*</script>\n?", '', head)   # Vorladen der Tischbilder kommt ebenfalls aus der Quelle
s=s[len(title):]
sty=s.index('</style>')+len('</style>\n')
s=head+s[:sty]+'</head>\n<body>\n'+s[sty:]+'</body>\n</html>\n'
open('../index.html','w').write(s)
print('ok')
