'use strict';
// Valeurs de RÉFÉRENCE du banc d'essai (js/08, 12, 14, boucle de js/06).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_banc_references.js
// Écrit godot/tests/domaines/bureau_banc_references.json, lu par tests/domaines/bureau.gd : pour chaque moteur, charge tenue, pannes
// provoquées, puis accélération à fond ; états relevés en route.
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
    const garde = JSON.parse(JSON.stringify(S)), MO = ENGINES.flatMap(([, l]) => l), F = Object.keys(FAULTS), cas = [];
    let g = 777; const rnd = () => { g = (g * 48271) % 2147483647; return g / 2147483647; };
    const moteur = () => { M.E = computeEngine(S); };
    const pas = (dt) => {   // js/06 engLoop, sans dessin
      if (ui.sweep) {
        const E = M.E, sw = ui.sweep, J = .9 * E.L + .4, K = 30 / Math.PI, fricT = (r) => (E.fmep(r) + .7) * 1e5 * E.dispM3 / (4 * Math.PI);
        for (let i = 0, h = dt / 4; i < 4; i++) {
          sw.t += h; const rf = ui.rpm / E.limiter;
          if (sw.ph < 2) {
            const th = Math.min(1, sw.t / .35);
            if (sw.cut && ui.rpm < E.limiter - 70) sw.cut = false;
            if (ui.rpm >= E.limiter) { sw.cut = true; if (sw.ph === 0) { sw.ph = 1; sw.t1 = 0; } }
            if (E.turbo) { const tau = (.25 + 1.3 * S.turboSize / 100) * E.tauK / (.3 + rf); sw.bf += ((sw.cut ? .7 : th) - sw.bf) * (1 - Math.exp(-h / tau)); } else sw.bf = 1;
            ui.rpm += (sw.cut ? -fricT(ui.rpm) / (J * .15) : E.tq(ui.rpm, sw.bf) * th / J) * K * h; ui.load = sw.cut ? 0 : Math.round(th * 100);
            if (sw.ph === 1) { sw.t1 += h; if (sw.t1 > 1.1) sw.ph = 2; }
          } else { ui.load = 0; sw.bf *= Math.exp(-h / .35); ui.rpm -= fricT(ui.rpm) / (J * .1) * K * h; if (ui.rpm <= E.idle) { ui.rpm = E.idle; ui.sweep = null; break; } }
        }
      }
      const b = benchState();
      if (ui.run && !ui.broken) {
        const st = M.E.stressAt(b.rpm, b.ld, ui.sweep ? ui.sweep.bf : 1, ui.T ? ui.T.oil : 95);
        if (ui.T) { st.cool = Math.max(st.cool, ui.T.water / 112); st.oil = Math.max(st.oil, ui.T.oil / 140); }
        const kb = dmgStep(ui.dmg, st, dt); if (kb) { ui.broken = { k: kb, rpm: b.rpm }; ui.run = false; ui.sweep = null; ui.load = 0; }
      }
      stepHeat(b, dt); return b;
    };
    const releve = (b) => ({ rpm: ui.rpm, load: ui.load, tq: b.tq, pw: b.pw, pr: b.pr, lh: b.lh, bsfc: b.bsfc, pOil: b.pOil, duty: b.dutyNow, T: Object.assign({}, ui.T), dmg: Object.assign({}, ui.dmg), casse: ui.broken ? ui.broken.k : '' });
    for (let i = 0; i < 40; i++) {
      Object.assign(S, DEF, ENG_BASE, MO[(i * 7) % MO.length][1], i % 3 === 2 ? { boost: 2.4, limiter: 8500, cr: 11.5, oilFill: 60, injSize: 500 } : {}); sanitize();
      ui.faults = {}; ui.dmg = {}; ui.broken = null; ui.T = null; ui.sweep = null; ui.run = true; moteur();
      const c = { S: JSON.parse(JSON.stringify(S)), etapes: [] };
      const f = [F[i % 9], F[(i * 4 + 3) % 9]], r = Math.round(M.E.idle + rnd() * (M.E.limiter - M.E.idle)), l = Math.round(rnd() * 100);
      c.f = f; c.r = r; c.l = l; ui.rpm = r; ui.load = l; let b;
      for (let k = 0; k < 200; k++) { b = pas(.05); if (k % 50 === 0) c.etapes.push(releve(b)); }
      for (const x of f) ui.faults[x] = true; moteur();
      c.noms = f.map((x) => [FAULTS[x].n(M.E), FAULTS[x].d(M.E), faultOn(x)]); c.peakP = M.E.peakP;
      for (let k = 0; k < 200; k++) { b = pas(.05); if (k % 50 === 0) c.etapes.push(releve(b)); }
      ui.faults = {}; moteur();
      if (!ui.broken) { ui.rpm = M.E.idle; ui.sweep = { t: 0, ph: 0, bf: M.E.turbo ? 0 : 1, cut: false, t1: 0 }; }
      for (let k = 0; k < 400; k++) { b = pas(.03); if (k % 25 === 0) c.etapes.push(releve(b)); }
      cas.push(c);
    }
    Object.assign(S, garde); ui.faults = {}; ui.dmg = {}; ui.broken = null; ui.T = null; ui.sweep = null;
    return cas;
  });
  const sortie = path.join(__dirname, 'bureau_banc_references.json');
  const DEF = JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../donnees/bureau_etudes.json'), 'utf8')).DEF;
  for (const c of d) c.S = Object.fromEntries(Object.entries(c.S).filter(([k, v]) => JSON.stringify(v) !== JSON.stringify(DEF[k])));
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/08, 12, 14), calculé par godot/tests/domaines/bureau_banc_references.js', cas: d }) + '\n');
  const casses = {}; for (const c of d) { const k = c.etapes[c.etapes.length - 1].casse || 'aucune'; casses[k] = (casses[k] || 0) + 1; }
  console.log(`${d.length} moteurs → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko), casses :`, JSON.stringify(casses));
  await nav.close();
  s.close();
})();
