'use strict';
// Valeurs de RÉFÉRENCE du modèle moteur du bureau d'études (js/03 computeEngine).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_moteurs_references.js
// Écrit godot/tests/domaines/bureau_moteurs_references.json, lu par tests/domaines/bureau.gd : tous les moteurs connus (ENGINES) et des
// conceptions tirées au hasard (choix validés par sanitize), certaines avec des pannes.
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
    let g = 1303; const rnd = () => { g = (g * 48271) % 2147483647; return g / 2147483647; }, un = (l) => l[Math.floor(rnd() * l.length)];
    const S = (0, eval)('S'), ui = (0, eval)('ui'), garde = JSON.parse(JSON.stringify(S)), cas = [];
    const K = (o) => Object.keys(o);
    const CLES = ['L', 'disp', 'idle', 'peakP', 'peakPrpm', 'peakT', 'peakTrpm', 'mass', 'cost', 'rel', 'smooth', 'resp', 'agr', 'noise', 'sound', 'etaC', 'etaB', 'etaW', 'bmepMax', 'spLim', 'spMax', 'specT', 'tMax', 'knock', 'effCR', 'limit', 'floatRpm',
      'len', 'wid', 'hgt', 'duty', 'injNeed', 'nInj', 'tauK', 'tmMass', 'oilCap', 'oilReq', 'turboCap', 'life', 'oilRec', 'oilInt', 'mYear', 'mLife', 'rebuild', 'lope', 'lamAct', 'mism', 'injBig', 'idleLow', 'emis', 'dispM3'];
    const mesurer = (nom, pannes) => {
      ui.faults = pannes || {}; const c = JSON.parse(JSON.stringify(S)), E = computeEngine(S), v = {};
      for (const k of CLES) v[k] = E[k];
      const r = [1000, 2500, Math.round(S.limiter * .6), S.limiter];
      cas.push({ nom, S: c, pannes: ui.faults, v, courbe: E.curve.filter((_, i) => i % 7 === 0).map((p) => [p.rpm, p.tq, p.pw]), fails: Object.fromEntries(K(E.fails).map((k) => [k, [E.fails[k].r, E.fails[k].rpm]])),
        st: r.map((x) => E.stressAt(x, .85, .7, 95)), huile: r.map((x) => E.oilP(x, 60)), lifeF: E.lifeF, maint: E.maint, notes: E.notes, full: E.c.full, bf: r.map((x) => E.tq(x, .4)) });
      ui.faults = {};
    };
    for (const [grp, l] of ENGINES) for (const [nom, o] of l) { Object.assign(S, DEF, ENG_BASE, o); sanitize(); mesurer(nom); }
    const P = ['boost', 'cat', 'timing', 'lambda', 'misfire', 'headgasket', 'coolant', 'fuelpump', 'oilpump'];
    for (let i = 0; i < 160; i++) {
      Object.assign(S, DEF, { config: un(K(CFG)), bore: Math.round(60 + rnd() * 50), stroke: Math.round(55 + rnd() * 50), blockMat: un(K(BLOCK)), liner: un(K(LINER)), headMat: un(['alu', 'iron']), internals: un(['cast', 'forged', 'ti']), valvetrain: un(K(VT)), timing: un(K(TIMING)),
        cam: Math.round(rnd() * 100), camLift: Math.round(rnd() * 100), camOverlap: Math.round(rnd() * 100), camF: un(K(CAMF)), vvt: rnd() < .5, vvl: rnd() < .3, limiter: Math.round(35 + rnd() * 70) * 100, fuelSys: un(K(FS)), fuel: un(K(FUEL)), ecuFuel: un(['sp95', 'sp98', 'e85']), flex: rnd() < .2,
        cr: Math.round(70 + rnd() * 70) / 10, lambda: Math.round(80 + rnd() * 25) / 100, aspiration: un(K(NT)), boost: Math.round(rnd() * 22) / 10, boostLow: Math.round(rnd() * 12) / 10, turboSize: Math.round(rnd() * 100), turboSize2: Math.round(rnd() * 100), turboStage: un(K(STAGE)), seqRpm: 2500 + Math.round(rnd() * 25) * 100,
        turboType: un(K(TURBO)), turboBearing: un(K(BEAR)), scType: un(K(SCT)), intercooler: un(['none', 'air', 'water']), manifold: un(K(EXH.man)), cat: un(K(EXH.cat)), muffler: un(K(EXH.muf)), sump: un(K(SUMP)), valveMat: un(K(VALVE)), springs: un(K(SPRING)), intake: un(K(INTAKE)), cda: rnd() < .2,
        oilGrade: un(K(OIL)), oilFill: 50 + Math.round(rnd() * 90), oilInt: un([0, 0, 10000, 30000]), kmYear: un([0, 8000, 30000]), vAngle: un([0, 0, 60, 90]), ecuAdv: Math.round(rnd() * 14 - 6), ecuIdle: un([0, 0, 600, 1100]), injSize: un([0, 0, 180, 900]), fuelPress: 2 + Math.round(rnd() * 40) / 10, pops: rnd() < .2 });
      sanitize(); mesurer('hasard ' + i, rnd() < .4 ? { [un(P)]: 1, [un(P)]: 1 } : {});
    }
    Object.assign(S, garde); return cas;
  });
  const sortie = path.join(__dirname, 'bureau_moteurs_references.json');
  /* une conception ne garde que ce qui diffère des choix par défaut */
  const DEF = JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../donnees/bureau_etudes.json'), 'utf8')).DEF;
  for (const c of d) c.S = Object.fromEntries(Object.entries(c.S).filter(([k, v]) => JSON.stringify(v) !== JSON.stringify(DEF[k])));
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/03), calculé par godot/tests/domaines/bureau_moteurs_references.js', cas: d }) + '\n');
  console.log(`${d.length} moteurs → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko)`);
  await nav.close();
  s.close();
})();
