'use strict';
// Mesure la PRÉSENCE de la police dans la version web (référence du test « Police : même présence que le web ») :
// le vrai code (js/62i, MWPOLIA.tick) avance de N fois 10 minutes, joueur à pied immobile en ville.
//   node godot/outils/mesurer_police_web.js   → godot/tests/domaines/police_references.json
const path = require('path');
const http = require('http');
const fs = require('fs');
const { chromium } = require('playwright');

const RACINE = path.resolve(__dirname, '../..');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml' };

(async () => {
  const s = http.createServer((req, res) => {
    const p = path.join(RACINE, decodeURIComponent(req.url.split('?')[0]).replace(/\/$/, '/index.html'));
    if (!p.startsWith(RACINE) || !fs.existsSync(p) || fs.statSync(p).isDirectory()) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'Content-Type': TYPES[path.extname(p)] || 'application/octet-stream' });
    fs.createReadStream(p).pipe(res);
  });
  await new Promise((ok) => s.listen(0, '127.0.0.1', ok));
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await nav.newPage({ viewport: { width: 640, height: 360 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  await page.goto(`http://127.0.0.1:${s.address().port}/`, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await new Promise((r) => setTimeout(r, 1500));
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    if (await page.waitForFunction(() => window.__mw && window.__mw.S, null, { timeout: 45000 }).then(() => true, () => false)) break;
  }
  const mesures = [];
  for (const niveau of ['moyenne', 'haute']) {
    for (const nuit of [false, true]) {
      const m = await page.evaluate(({ niveau, nuit }) => {
        const RUNS = 120;   /* 30 parties : ± 0,6 point sur « voit le joueur », trop peu pour comparer */
        const DT = 1 / 30;                         /* au-dessus de 28 images/s : pas de réduction pour lenteur */
        let g = 12345;
        MWPOL.hasard = () => { g = (g * 1103515245 + 12345) % 2147483648; return g / 2147483648; };
        const isNight = MW.isNight;
        const avant = MWD.Q.level;
        MW.isNight = () => nuit;
        MWD.Q.level = niveau;
        const p = MW.player();
        p.x = -40; p.z = 8.5; p.inCar = false;
        const sirene = MWPOLV.sirene, effets = MWPOLV.effets;
        MWPOLV.sirene = MWPOLV.effets = () => {};
        for (let i = 0; i < 400; i++) MWPOLIA.tick(DT, null);      /* moyenne des images stabilisée */
        const parPartie = [];
        for (let r = 0; r < RUNS; r++) {
          MWPOLIA.reset();
          MWPOLIA.nouveauTirage();
          let presence = 0, somme = 0, vues = 0, n = 0;
          for (let i = 0; i < 600 / DT; i++) {
            MWPOLIA.tick(DT, null);
            if (i % 15) continue;
            const l = MWPOLIA.unites.filter((u) => u.etat === 'patrouille');
            n++;
            somme += l.length;
            if (l.length) presence++;
            if (l.some((u) => MWPOLIA.voit(u, p.x, p.z))) vues++;
          }
          parPartie.push([presence / n, somme / n, vues / n]);
        }
        MWPOLIA.reset();
        MWPOLV.sirene = sirene; MWPOLV.effets = effets;
        MW.isNight = isNight; MWD.Q.level = avant;
        const moy = (k) => parPartie.reduce((a, x) => a + x[k], 0) / RUNS;
        return { niveau, nuit, parties: RUNS, presence: moy(0), patrouilles: moy(1), voit_joueur: moy(2),
          presence_mini: Math.min(...parPartie.map((x) => x[0])), presence_maxi: Math.max(...parPartie.map((x) => x[0])),
          joueur: [p.x, p.z], lieu: MWPOLIA.presence(p.x, p.z) };
      }, { niveau, nuit });
      console.log(JSON.stringify(m));
      mesures.push(m);
    }
  }
  const but = path.resolve(__dirname, '../tests/domaines/police_references.json');
  const { bareme } = JSON.parse(fs.readFileSync(but, 'utf8'));      /* écrit par references_bareme_police.js : conservé */
  fs.writeFileSync(but, JSON.stringify({
    _source: 'js/62i-meca-police-ia.js (MWPOLIA.tick), 10 minutes simulées par partie, joueur à pied immobile en ville',
    _extrait_par: 'godot/outils/mesurer_police_web.js', mesures, bareme }, null, 1) + '\n');
  await nav.close();
  s.close();
})();
