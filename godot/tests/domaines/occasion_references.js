'use strict';
// Valeurs de RÉFÉRENCE des revente des pièces usagées (lot 5, 2e livraison), calculées par la version web (js/48 MWO).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/occasion_references.js
// Écrit godot/tests/domaines/occasion_references.json, lu par tests/domaines/atelier.gd : ferraille selon la matière, prix d'occasion,
// remise en état (gain, possible ou non), texte de la fiche.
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
    const O = MWO, out = { pieces: [] };
    const ids = Object.keys(O.R).filter((id) => MWJ.PARTS[id]);
    for (const id of ids) {
      for (const [k, u, ren, pv, src] of [['usagee', 10, 0, 0, null], ['usagee', 45, 0, 0, null], ['usagee', 68, 0, 137.5, null], ['usagee', 90, 0, 0, null], ['usagee', 30, 1, 0, null], ['neuve', 0, 0, 0, 'etagere'], ['neuve', 0, 0, 0, 'achat']]) {
        const it = { k, id, u, ren: ren || undefined, pv: pv || undefined, src: src || undefined, paye: src === 'achat' ? 64 : undefined };
        out.pieces.push({ it, ferraille: O.scrap(it), occ: O.occV(it), occOK: O.occOK(it), renOK: k === 'usagee' ? O.renOK(it) : false });
      }
    }
    return out;
  });
  const sortie = path.join(__dirname, 'occasion_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/48), calculé par godot/tests/domaines/occasion_references.js', ...d }, null, 1) + '\n');
  console.log(`${d.pieces.length} cas → ${sortie}`);
  await nav.close();
  s.close();
})();
