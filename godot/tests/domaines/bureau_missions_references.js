'use strict';
// Valeurs de RÉFÉRENCE des missions d'ingénieur (js/42, missionEval) : note de voitures variées pour chaque cahier des charges.
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_missions_references.js
// Écrit godot/tests/domaines/bureau_missions_references.json, lu par tests/domaines/bureau.gd.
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
  const source = fs.readFileSync(path.join(RACINE, 'js/42-meca-carriere.js'), 'utf8');
  const mis = new Function('return ' + source.match(/const MIS=(\[[\s\S]*?\]\]\]);/)[1])();
  const d = await page.evaluate((mis) => {
    const garde = JSON.parse(JSON.stringify(S)), MO = ENGINES.flatMap(([, l]) => l), P = Object.keys(PRESETS), voitures = [];
    for (let i = 0; i < 30; i++) {
      for (const k of Object.keys(S)) delete S[k];
      Object.assign(S, DEF, PRESETS[P[i % 6]].s, i < 6 ? { preset: P[i] } : MO[(i * 11) % MO.length][1]); S.injSize = 0; S.ecuIdle = 0;
      sanitize(); render();
      voitures.push({ S: JSON.parse(JSON.stringify(S)), base: i < 6 ? P[i] : '', P: M.E.peakP, cout: M.C.cost, notes: mis.map((m) => { const r = MWC.evalMission({ cahier: m[2] }); return { note: r.note, fit: r.fit, ok: r.rows.map((x) => x.ok), s: r.rows.map((x) => x.s) }; }) });
    }
    for (const k of Object.keys(S)) delete S[k];
    Object.assign(S, garde); render();
    return { missions: mis, voitures };
  }, mis);
  const sortie = path.join(__dirname, 'bureau_missions_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/42), calculé par godot/tests/domaines/bureau_missions_references.js', ...d }) + '\n');
  console.log(`${d.voitures.length} voitures, ${d.missions.length} missions → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko)`);
  await nav.close();
  s.close();
})();
