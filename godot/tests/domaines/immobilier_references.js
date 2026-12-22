'use strict';
// Valeurs de RÉFÉRENCE de l'immobilier (js/52 MWI) et de l'achat d'une voiture en gardant l'ancienne (js/42d buy).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/immobilier_references.js
// Écrit godot/tests/domaines/immobilier_references.json, lu par tests/domaines/carriere.gd : une suite d'opérations et l'état
// après chacune (argent, dettes, patrimoine, charges, comptes des garages, réputation, voitures garées).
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
    const S = __mw.S, C = MWC.state(), out = { pas: [], voitures: [] };
    const etat = () => { const t = MWI.totals(), soc = {}; for (const z in (S.soc || {})) soc[z] = { compte: S.soc[z].compte, prets: S.soc[z].prets.map((l) => l.rest) };
      return { argent: S.money, du: MWC.owed(), rep: S.rep, valeur: t.valeur, charges: t.charges, biens: t.biens, soc, libres: MWI.parkFree(), voiture: MWC.getCar().model, garees: MWI.state().cars.map((c) => c.model), emp: MWC.employer().id }; };
    S.immo = null; S.soc = {}; C.loans = []; C.coin = false; C.emp = 'aucun'; C.car = null; S.money = 900000; S.rep = 70; S.day = 10; S.min = 600; S.deal = { sold: [] };
    C.dipl = { cap: 1, bts: 1, ing: 1 }; for (const k of Object.keys(MWJ.SK_NOM)) S.xp[k] = 5000;
    const jour = (n) => { for (let i = 0; i < n; i++) { S.day++; MW.emit('day', S.day); } return true; };
    const ops = [['acheter', 'loge1', 'cash'], ['acheter', 'loge2', 'rent'], ['acheter', 'loge4', 'credit'], ['acheter', 'garage5', 'credit'], ['acheter', 'garage8', 'cash'], ['acheter', 'garage5', 'cash'], ['jours', 8],
      ['voiture', 'concess', 'cash', true], ['voiture', 'concess', 'credit', true], ['voiture', 'concess', 'cash', false], ['prendre', 0], ['garer'], ['travailler', 'garage5'], ['jours', 22], ['vendre', 'loge4'], ['vendre', 'loge1'], ['vendre', 'garage5'], ['vendre', 'loge2'], ['vendre', 'garage8'], ['jours', 7]];
    let nv = 0;
    for (const o of ops) {
      let r;
      if (o[0] === 'acheter') r = MWI.buy(o[1], o[2]);
      else if (o[0] === 'vendre') r = MWI.sell(o[1]);
      else if (o[0] === 'jours') r = jour(o[1]);
      else if (o[0] === 'prendre') r = MWI.takeCar(o[1]);
      else if (o[0] === 'garer') r = MWI.parkCurrent();
      else if (o[0] === 'travailler') { MWC.workAt(o[1]); r = true; }
      else { const offre = MWDEAL.catalog(o[1])[nv++]; o.push(offre.id); r = MWDEAL.buy(offre, o[2], o[3]).ok; }
      out.pas.push(Object.assign({ op: o, ok: !!r }, etat()));
    }
    return out;
  });
  const sortie = path.join(__dirname, 'immobilier_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/52, js/42d), calculé par godot/tests/domaines/immobilier_references.js', ...d }, null, 1) + '\n');
  for (const p of d.pas) console.log(JSON.stringify([p.op.join(' '), p.ok, p.argent, p.du, p.rep, p.charges, p.soc, p.libres, p.voiture, p.garees.join(), p.emp]));
  await nav.close();
  s.close();
})();
