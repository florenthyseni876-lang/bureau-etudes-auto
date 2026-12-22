'use strict';
// Valeurs de RÉFÉRENCE des concessions (lot 5, 2e livraison), calculées par la version web (js/42d MWDEAL).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/concessions_references.js
// Écrit godot/tests/domaines/concessions_references.json, lu par tests/domaines/carriere.gd : prix neufs et d'occasion, fiches,
// catalogues, annonces d'occasion du jour (graine mulberry32), parkings, reprises.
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
    const D = MWDEAL, out = { neuf: {}, fiches: {}, occasion: [], catalogues: {}, stocks: [], parkings: [], reprises: [], noms: {} };
    for (const car of MWCARS.list) {
      out.neuf[car.id] = D.priceNew(car);
      const f = D.fiche(car); out.fiches[car.id] = { ch: f.ch, nm: f.nm, mass: f.mass, drive: f.drive, trans: f.trans, cons: f.cons, consUnit: f.consUnit, zeroCent: f.zeroCent, vmax: f.vmax, carb: f.carb };
      out.noms[car.id] = `${car.mk} ${MWCARS.fullName(car)} ${car.eng.nom}`;
      for (const [y, km] of [[2010, 150000], [2019, 42000], [2024, 8000]]) out.occasion.push({ id: car.id, y, km, prix: D.priceUsed(car, y, km) });
    }
    for (const c of D.list()) out.catalogues[c.id] = D.catalog(c.id).map((o) => [o.id, o.prix]);
    if (!__mw.S.deal) __mw.S.deal = { sold: [] };
    for (const jour of [1, 2, 5, 30]) {
      __mw.S.day = jour; __mw.S.deal.sold = jour === 5 ? ['occ9', 'concess_rd-10'] : [];
      for (const c of D.list()) {
        out.stocks.push({ jour, c: c.id, sold: __mw.S.deal.sold.slice(), l: D.stock(c.id).map((a) => ({ id: a.id, model: a.model, year: a.year, km: a.km, color: a.color, prix: a.prix, slot: a.slot })) });
        out.parkings.push({ jour, c: c.id, l: D.parking(c.id).map((a) => (a ? a.id : null)) });
      }
    }
    for (const cur of [{ id: 'vieille' }, { id: 'achat:x', model: 'clio5' }, { id: 'achat:y', model: 'p911' }, { id: 'achat:z', model: 'golf7' }]) {
      const avant = MWC.getCar(); MWC.state().car = Object.assign({ nom: 'x', kind: 'berline', color: 0 }, cur);
      out.reprises.push({ car: cur, valeur: D.trade() });
    }
    return out;
  });
  const sortie = path.join(__dirname, 'concessions_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/42d), calculé par godot/tests/domaines/concessions_references.js', ...d }, null, 1) + '\n');
  console.log(`${Object.keys(d.neuf).length} voitures, ${d.stocks.length} stocks → ${sortie}`);
  await nav.close();
  s.close();
})();
