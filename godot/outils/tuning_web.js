'use strict';
// Lot 10 : références de la VERSION WEB (js/58, MWTUNE) pour la personnalisation, sur plusieurs modèles et configurations :
// bilan (puissance, couple, masse, 0-100, vitesse maxi, freinage, tenue, fiabilité, bruit, garde, conformité), prix et pics du banc.
// → godot/tests/domaines/tuning_references.json (lu par tests/domaines/tuning.gd).
// Usage (racine du dépôt) : node godot/outils/tuning_web.js   (nécessite Playwright)
const path = require('path');
const http = require('http');
const fs = require('fs');
const { chromium } = require('playwright');

const RACINE = path.resolve(__dirname, '../..');
const SORTIE = path.resolve(__dirname, '../tests/domaines/tuning_references.json');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.webmanifest': 'application/manifest+json' };
const MODELES = ['golf4', 'golfgti', 'clio4', 'p206', 'twingo2', 'kangoo2', 'bmw320d', 'mustang', 'a110', 'p911', 'p3008', 'zoe', 'xc60', 'mx5nd'];
const CONFIGS = [
  { p: {} },
  { p: { ecu: 'ecu1' } },
  { p: { adm: 'adm2', exh: 'exh2', ecu: 'ecu2', tyres: 'tyr2', light: 'lt2', clutch: 'clt1' } },
  { p: { ecu: 'ecu3', adm: 'adm2', exh: 'exh3', boost: 'trbg', inter: 'inter', clutch: 'clt2', fly: 'fly', gear: 'gear', lsd: 'lsd', brakes: 'brk2', tyres: 'tyr2', susp: 'sus2', arb: 'arb2', light: 'lt3' }, h: -6, stiff: 1 },
  { p: { boost: 'cmp', ecu: 'ecu1', brakes: 'brk1', tyres: 'tyr1', susp: 'sus1', arb: 'arb1', light: 'lt1', exh: 'exh1', adm: 'adm1' } },
  { p: { spoiler: 'sp3', front: 'fr2', skirt: 'sk2', rear: 'rr2', arch: 'ar2', hood: 'hd1', tint: 'tn3', neon: 'nn1', tips: 'tp4', susp: 'sus0' }, wheels: { m: 'grille', i: 18, c: 0x16171a } },
  { p: { spoiler: 'sp1', arch: 'ar1', tint: 'tn2', susp: 'sus3' }, wheels: { m: 'etoile5', i: 17, c: 0xc4c8ce } },
];

function serveur() {
  return new Promise((ok) => {
    const s = http.createServer((req, res) => {
      const p = path.join(RACINE, decodeURIComponent(req.url.split('?')[0]).replace(/\/$/, '/index.html'));
      if (!p.startsWith(RACINE) || !fs.existsSync(p) || fs.statSync(p).isDirectory()) { res.writeHead(404); res.end(); return; }
      res.writeHead(200, { 'Content-Type': TYPES[path.extname(p)] || 'application/octet-stream' });
      fs.createReadStream(p).pipe(res);
    });
    s.listen(0, '127.0.0.1', () => ok(s));
  });
}

(async () => {
  const s = await serveur();
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await nav.newPage({ viewport: { width: 800, height: 450 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  await page.goto(`http://127.0.0.1:${s.address().port}/`, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await new Promise((r) => setTimeout(r, 1500));
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    if (await page.waitForFunction(() => window.__mw && window.__mwcars && window.__mwphys && window.__mwt, null, { timeout: 45000 }).then(() => true, () => false)) break;
  }
  const res = await page.evaluate(([modeles, configs]) => {
    const bilans = [], prix = [], pieces = __mwt.LIST.map((p) => p.id);
    for (const m of modeles) {
      configs.forEach((c0, i) => {
        const c = Object.assign({ p: {}, paint: null, wrap: null, wheels: null, h: 0, stiff: 0.5, neon: 0x30c0ff }, JSON.parse(JSON.stringify(c0)));
        const t = __mwt.stats(m, c), k = __mwt.curves(m, c);
        bilans.push({ m, i, ch: t.ch, nm: t.nm, mass: t.mass, t100: t.t100, t100s: t.t100s, vmax: t.vmax, vmax0: t.vmax0, grip: t.grip, brake: t.brake, turn: t.turn,
          rel: t.rel, db: t.db, gc: t.gc, over: t.over, acc: t.drv.acc, vm: t.drv.vm, legal: t.legal.map((x) => x.txt), banc: [k.peakCh, k.peakChRpm, k.peakNm, k.peakNmRpm] });
      });
      const vide = { p: {}, paint: null, wrap: null, wheels: null, h: 0, stiff: 0.5 };
      prix.push({ m, pieces: pieces.map((id) => __mwt.price(m, id)), pose: pieces.map((id) => (__mwt.fit(m, vide, id).ok ? 1 : 0)).join(''),
        peinture: __mwt.quote(m, { k: 'paint', f: 'nacre', c: 0x1f3a8a, c2: 0x101114 }, vide).price, film: __mwt.quote(m, { k: 'wrap', t: 'chrome', c: 0 }, vide).price,
        jantes: [14, 16, 18, 20].map((i) => { const q = __mwt.quote(m, { k: 'wheels', m: 'grille', i, c: 0 }, vide); return [q.price, q.niv, q.ok ? 1 : 0]; }) });
    }
    return { pieces, bilans, prix };
  }, [MODELES, CONFIGS]);
  fs.writeFileSync(SORTIE, JSON.stringify(Object.assign({ _source: 'js/58 (MWTUNE), extrait par godot/outils/tuning_web.js', configs: CONFIGS }, res)));
  console.log(`${res.bilans.length} bilans, ${res.prix.length} listes de prix`);
  await nav.close(); s.close();
})();
