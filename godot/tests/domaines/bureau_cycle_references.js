'use strict';
// Valeurs de RÉFÉRENCE du cycle à quatre temps (js/10, cycPhys et cycDesc) : pression, température, part brûlée, textes.
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_cycle_references.js
// Écrit godot/tests/domaines/bureau_cycle_references.json, lu par tests/domaines/bureau.gd.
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
    const garde = JSON.parse(JSON.stringify(S)), gui = { rpm: ui.rpm, load: ui.load, T: ui.T, run: ui.run }, MO = ENGINES.flatMap(([, l]) => l), cas = [];
    for (let i = 0; i < 24; i++) {
      Object.assign(S, DEF, ENG_BASE, MO[(i * 5) % MO.length][1]); sanitize(); M.E = computeEngine(S);
      ui.run = true; ui.rpm = M.E.idle + (M.E.limiter - M.E.idle) * ((i * 7) % 10) / 10; ui.load = (i * 37) % 101; ui.T = { egt: 300 + i * 25, oil: 95 };
      const b = benchState(), pts = [];
      for (let a = 0; a < 720; a += 17) { const q = cycPhys(a * Math.PI / 180, b); pts.push([q.ph, q.p, q.T, q.W]); }
      cas.push({ S: JSON.parse(JSON.stringify(S)), ld: b.ld, pr: b.pr, egt: ui.T.egt, pts, textes: M.E.rot ? null : [0, 1, 2, 3].map(cycDesc) });
    }
    for (const k of Object.keys(S)) if (!(k in garde)) delete S[k];
    Object.assign(S, garde); Object.assign(ui, gui); M.E = computeEngine(S);
    return cas;
  });
  const sortie = path.join(__dirname, 'bureau_cycle_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/10), calculé par godot/tests/domaines/bureau_cycle_references.js', cas: d }) + '\n');
  console.log(`${d.length} moteurs → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko)`);
  await nav.close();
  s.close();
})();
