'use strict';
// Valeurs de RÉFÉRENCE du montage du moteur (js/28) : étapes, pièces de chacune, consigne, outil, vis, couple.
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_montage_references.js
// Écrit godot/tests/domaines/bureau_montage_references.json, lu par tests/domaines/bureau.gd.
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
    const garde = JSON.parse(JSON.stringify(S)), MO = ENGINES.flatMap(([, l]) => l), cas = [];
    for (let i = 0; i < 14; i++) {
      Object.assign(S, DEF, ENG_BASE, MO[(i * 9) % MO.length][1]); sanitize(); M.E = computeEngine(S); M.C = computeCar(S, M.E);
      openAtelier('essai');
      if (!AT) throw new Error('atelier non ouvert');
      cas.push({ S: JSON.parse(JSON.stringify(S)), etapes: AT.steps.map((s) => ({ rang: s.rank, pieces: s.parts.map((p) => p.name), consigne: s.info[2], outil: s.info[3], vis: s.bolts, couple: s.info[5] })) });
      closeAtelier();
    }
    for (const k of Object.keys(S)) if (!(k in garde)) delete S[k];
    Object.assign(S, garde); M.E = computeEngine(S); M.C = computeCar(S, M.E);
    return cas;
  });
  const sortie = path.join(__dirname, 'bureau_montage_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/28), calculé par godot/tests/domaines/bureau_montage_references.js', cas: d }) + '\n');
  console.log(`${d.length} moteurs → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko)`);
  await nav.close();
  s.close();
})();
