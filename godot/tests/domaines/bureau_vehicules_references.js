'use strict';
// Valeurs de RÉFÉRENCE du modèle véhicule du bureau d'études (js/04 computeCar).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_vehicules_references.js
// Écrit godot/tests/domaines/bureau_vehicules_references.json, lu par tests/domaines/bureau.gd : les voitures toutes prêtes (PRESETS) et des
// conceptions tirées au hasard, avant et après sanitize (js/02).
const path = require('path');
const http = require('http');
const fs = require('fs');
const { chromium } = require('playwright');

const RACINE = path.resolve(__dirname, '../../..');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.webmanifest': 'application/manifest+json' };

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
  const page = await nav.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  await page.goto(`http://127.0.0.1:${s.address().port}/`, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await new Promise((r) => setTimeout(r, 1500));
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    const ouvert = await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwj, null, { timeout: 45000 }).then(() => true, () => false);
    if (ouvert) break;
  }
  await new Promise((r) => setTimeout(r, 1000));
  const d = await page.evaluate(() => {
    let g = 4041; const rnd = () => { g = (g * 48271) % 2147483647; return g / 2147483647; }, un = (l) => l[Math.floor(rnd() * l.length)];
    const S = (0, eval)('S'), garde = JSON.parse(JSON.stringify(S)), cas = [], K = Object.keys;
    const CLES = ['mass', 'mP', 'fw', 'h', 'cd', 'A', 'CdA', 'cl', 'down200', 'od', 'r', 'wR', 'tireStr', 'etaD', 'launch', 'spin', 'vmax', 'vg', 'vlim', 'brake100', 'capFac', 'fade', 'discMax', 'cvt', 'gLat', 'gAero', 'bal', 'handling', 'comfort', 'safety', 'pract', 'off', 'prest', 'cargo', 'co2', 'cost', 'price', 'pwr', 'gbxCap', 'gbxR', 'issues'];
    const mesurer = (nom, brut) => {
      const c = JSON.parse(JSON.stringify(S)), E = computeEngine(S), C = computeCar(S, E), v = {};
      for (const k of CLES) v[k] = C[k]; v.autonomie = C.range; v.Ftr = C.dyn.Ftr;
      const temps = {}; for (const k of ['t80', 't100', 't120', 't200', 't400', 'v400', 't1000', 'v1000']) if (C[k] !== undefined) temps[k] = C[k];
      cas.push({ nom, brut, S: c, v, temps, gears: C.gears, shiftRpm: C.shiftRpm, parts: C.parts, costs: C.costs, conso: C.conso, seg: C.seg, best: C.best, fit: C.fit, controles: C.checks, trace: C.trace.filter((_, i) => i % 60 === 0) });
    };
    for (const k of K(PRESETS)) { Object.assign(S, DEF, PRESETS[k].s); sanitize(); mesurer(PRESETS[k].label); }
    const MO = ENGINES.flatMap(([, l]) => l);
    for (let i = 0; i < 70; i++) {
      Object.assign(S, DEF, ENG_BASE, un(MO)[1], { body: un(K(BODY)), enginePos: un(K(POS)), chassis: un(K(CHAS)), panels: un(K(PANEL)), wing: un(['none', 'lip', 'wing']), splitter: rnd() < .3, flatFloor: rnd() < .3, gearbox: un(K(GBX)), gears: 4 + Math.floor(rnd() * 5), first: 2.6 + Math.round(rnd() * 20) / 10, top: .6 + Math.round(rnd() * 5) / 10, final: 2.8 + Math.round(rnd() * 20) / 10,
        drive: un(K(DRV)), diff: un(['open', 'lsd', 'active']), suspF: un(K(SUSP)), suspR: un(K(SUSP)), stiff: Math.round(rnd() * 100), gc: 85 + Math.round(rnd() * 140), arbF: Math.round(rnd() * 100), arbR: Math.round(rnd() * 100), rim: 14 + Math.floor(rnd() * 8), tireW: 145 + 10 * Math.floor(rnd() * 20), profile: 30 + 5 * Math.floor(rnd() * 9), stagger: un([0, 0, 10, 30]), compound: un(K(TYRE)), rimType: un(['steel', 'alloy', 'forged']),
        brakeF: un(K(BRK)), brakeFd: 230 + 10 * Math.floor(rnd() * 18), brakeR: un(K(BRK)), brakeRd: 220 + 10 * Math.floor(rnd() * 16), seats: un([2, 4, 5, 7]), trim: un(K(TRIM)), media: un(K(MEDIA)), passive: un(K(PASS)), abs: rnd() < .7, tc: rnd() < .6, esp: rnd() < .6, steering: un(K(STEER)), style: un(K(STYLE)), bumper: un(K(BUMPER)), lights: un(K(LIGHTS)), mirrors: un(K(MIRROR)),
        gMat: un(K(GMAT)), gWidth: Math.round(rnd() * 100), gTeeth: un(K(GTEETH)), gSync: un(K(GSYNC)), clutch: un(K(CLUTCH)), gCool: rnd() < .3, gearSet: un(['', '', un(K(GEARSETS))]), ecuVmax: rnd() < .3, launchCtl: rnd() < .3, startStop: rnd() < .3, fuel: un(['sp95', 'sp98', 'e85', 'sp98']), muffler: un(K(EXH.muf)), aspiration: un([S.aspiration, 'turbo', 'rien']) });
      const brut = JSON.parse(JSON.stringify(S)); sanitize(); mesurer('hasard ' + i, brut);
    }
    Object.assign(S, garde); return cas;
  });
  const sortie = path.join(__dirname, 'bureau_vehicules_references.json');
  const DEF = JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../donnees/bureau_etudes.json'), 'utf8')).DEF;
  const reduire = (s) => s && Object.fromEntries(Object.entries(s).filter(([k, v]) => JSON.stringify(v) !== JSON.stringify(DEF[k])));
  for (const c of d) { c.S = reduire(c.S); c.brut = reduire(c.brut); }
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/02, js/04), calculé par godot/tests/domaines/bureau_vehicules_references.js', cas: d }) + '\n');
  console.log(`${d.length} voitures → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko)`);
  await nav.close();
  s.close();
})();
