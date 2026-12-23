'use strict';
// Valeurs de RÉFÉRENCE des essais de la voiture (js/11 roulage, 14 casse, 17 fiche technique, 26 endurance).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_essais_references.js
// Écrit godot/tests/domaines/bureau_essais_references.json, lu par tests/domaines/bureau.gd.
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
    const garde = JSON.parse(JSON.stringify(S)), gui = Object.assign({}, ui), MO = ENGINES.flatMap(([, l]) => l), corps = Object.keys(BODY), cas = [];
    let g = 1; const vrai = Math.random; Math.random = () => { g = (g * 48271) % 2147483647; return g / 2147483647; };
    const KM = END_KM.map((x) => x[0]), STY = Object.keys(END_STYLE), CARE = Object.keys(END_CARE);
    for (let i = 0; i < 40; i++) {
      Object.assign(S, DEF, ENG_BASE, MO[(i * 7) % MO.length][1], { body: corps[i % corps.length], drive: ['fwd', 'rwd', 'awd'][i % 3], name: 'Essai ' + i, gearbox: ['man', 'auto', 'dct'][i % 3] }, i % 4 === 3 ? { boost: 2.2, limiter: 8500, oilFill: 60 } : {}); sanitize();
      ui.faults = {}; if (i % 4 === 1) { const F = Object.keys(FAULTS); ui.faults[F[i % 9]] = true; ui.faults[F[(i * 2 + 3) % 9]] = true; }
      M.E = computeEngine(S); M.C = computeCar(S, M.E); ui.dmg = {}; ui.broken = null;
      const tr = M.C.trace, c = { S: JSON.parse(JSON.stringify(S)), fiche: fiche(), pannes: Object.keys(FAULTS).filter(faultOn) };
      c.departs = [400, 1000].map((dist) => { let end = tr.findIndex((p) => p.x >= dist); if (end < 0) end = tr.length - 1; const rb = runBreak(end); return { i: rb.k ? rb.i : end, k: rb.k || '', d: rb.d }; });
      // js/11 stepCruise, sans dessin
      const D = M.C.dyn, E = M.E, C = M.C, n = D.gears.length, r = { t: 0, v: 0, x: 0, g: 0, sh: 0 }, vise = [130, 90, 250][i % 3]; c.vise = vise; c.route = [];
      let load = 0, mode = 0, casse = '';
      for (let k = 0; k < 900 && !casse; k++) {
        const vt = Math.min(k < 500 ? vise : 50, C.vmax) / 3.6;
        for (let j = 0, h = .05 / 5; j < 5; j++) {
          const rpm = D.wRpm(r.v, r.g); let a;
          if (r.v < vt - .15) {
            let rpmE = rpm, mult = 1; if (r.g === 0 && rpm < D.launch) { rpmE = D.launch; if (D.isAuto) mult = 1 + .7 * (1 - rpm / D.launch); }
            let F = rpm < D.lim ? E.tq(clamp(rpmE, E.idle, D.lim)) * mult * D.gears[r.g] * S.final * D.etaD / D.r : 0;
            if (r.sh > 0) { F *= D.cut; r.sh -= h; }
            F = Math.min(F, D.Ftr * .97); a = (F - D.res(r.v)) / (D.mP * 1.08); load = 1; mode = 0;
            if (r.sh <= 0 && r.g < n - 1 && D.wRpm(r.v, r.g) >= D.shiftRpm[r.g]) { r.g++; r.sh = D.shift; }
          } else if (r.v > vt + .4) { a = -D.res(r.v) / D.mP - 1.8; load = 0; mode = 2; if (r.g > 0 && rpm < 1300) r.g--; }
          else {
            a = (vt - r.v) * 2; mode = 1; const Pe = D.res(r.v) * r.v / D.etaD + 600; let q = 0;
            for (let gi = n - 1; gi >= 0; gi--) { const rr = D.wRpm(r.v, gi); if (gi === 0 || (rr >= Math.max(1250, E.idle + 250) && D.pAv(rr) * .85 >= Pe)) { q = gi; break; } }
            r.g = q; load = clamp(Pe / Math.max(1, D.pAv(clamp(D.wRpm(r.v, q), E.idle, D.lim))), 0, 1);
          }
          r.v = Math.max(0, r.v + a * h); r.x += r.v * h; r.t += h;
          const rr = clamp(D.wRpm(r.v, r.g), E.idle, D.lim), kb = dmgStep(ui.dmg, stressCar(rr, load), h); if (kb) { casse = kb; break; }
        }
        if (k % 60 === 0 || casse) c.route.push({ v: r.v, x: r.x, g: r.g, mode, charge: load, conso: r.v > 1 ? C.fuelW(r.v) / r.v / (C.lhv * 1e6) * 1e5 : 0, casse });
      }
      ui.endKm = KM[i % 5]; ui.endStyle = STY[i % 4]; ui.endCare = CARE[i % 7 < 3 ? 1 : 0]; g = 100 + i;
      const p = enduPlan();
      c.endu = { graine: 100 + i, km: ui.endKm, conduite: ui.endStyle, entretien: ui.endCare, organes: p.organs.map((o) => [o.k, o.life]), ev: p.ev.length, noms: p.ev.filter((v) => v.t !== 'maint').slice(0, 6).map((v) => [v.km, v.n, v.c]), maintC: p.maintC, repC: p.repC, moteurs: p.engines, premiere: p.firstDeath == null ? -1 : p.firstDeath, vie: p.life };
      cas.push(c);
    }
    Math.random = vrai; for (const k in S) if (!(k in garde)) delete S[k];
    Object.assign(S, garde); Object.assign(ui, gui); ui.faults = {}; M.E = computeEngine(S); M.C = computeCar(S, M.E);
    return cas;
  });
  const sortie = path.join(__dirname, 'bureau_essais_references.json');
  const DEF = JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../donnees/bureau_etudes.json'), 'utf8')).DEF;
  for (const c of d) c.S = Object.fromEntries(Object.entries(c.S).filter(([k, v]) => JSON.stringify(v) !== JSON.stringify(DEF[k])));
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/11, 14, 17, 26), calculé par godot/tests/domaines/bureau_essais_references.js', cas: d }) + '\n');
  console.log(`${d.length} voitures → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko) ; casses au départ arrêté : ${d.filter((c) => c.departs[1].k).length}, au roulage : ${d.filter((c) => c.route[c.route.length - 1].casse).length}`);
  await nav.close();
  s.close();
})();
