'use strict';
// Valeurs de RÉFÉRENCE des réglages du patron (lot 5, 2e livraison), calculées par la version web (js/66 MWPAT).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/patron_references.js
// Écrit godot/tests/domaines/patron_references.json, lu par tests/domaines/patron.gd : prix, indice, affluence, exigence,
// travaux acceptés (familles, part), réputation et étoiles, objectifs.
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
    const out = { cas: [], familles: {}, etoiles: [], rendues: [], objectifs: null, intervalles: [] };
    const z = 'garage1', P = MWPAT;
    const c = MWC.state(); c.coin = true; MWC.hire('patron');
    delete __mw.S.pat;
    const mesure = (quoi) => out.cas.push({ quoi, taux: P.taux(z), marge: P.marge(z), indice: P.indice(z), flux: P.flux(z), exigence: P.exigence(z), part: P.part(z), rep: P.reputation(z), etoiles: P.etoiles(z), mine: P.mine(z) });
    mesure('prix habituels');
    P.setPrix(z, 80, 1.5); mesure('taux 80, marge 1,5');
    P.setPrix(z, 40, 1.1); mesure('taux 40 (borne basse), marge 1,1');
    P.setPrix(z, 500, 3); mesure('taux 500, marge 3 (bornes hautes)');
    P.G(z).rep = 80; mesure('prix hauts, réputation 80');
    P.G(z).rep = 30; P.setPrix(z, 61, 1.45); mesure('taux 61, marge 1,45');
    P.setPrix(z, P.tauxBase(z), 1.3);
    for (const k of ['rapide', 'vidanges', 'meca', 'tout']) { P.preset(z, k); mesure('préréglage ' + k); }
    P.basculer(z, 'pannes'); P.basculer(z, 'freins'); mesure('sans pannes ni freinage');
    P.preset(z, 'tout'); P.G(z).bonus = 0.1; P.G(z).contrat = { statut: 'encours', faits: 0, obj: 28 }; mesure('bonus 10 %, contrat de flotte');
    P.G(z).bonus = 0; P.G(z).contrat = null;
    for (const t of MWJ.TPL) out.familles[t[0]] = P.famille(t);
    for (const r of [0, 19.99, 20, 35, 59.5, 60, 80, 100]) { P.G(z).rep = r; out.etoiles.push({ rep: r, etoiles: P.etoiles(z) }); }
    // réputation : suite de voitures rendues (notes), avec un retour sous garantie
    P.G(z).rep = 30;
    for (const [note, garantie] of [[5, 0], [4, 0], [3, 0], [2, 0], [5, 1], [1, 0], [4, 0]]) {
      MW.emit('jobDone', { zone: z, note, suivi: garantie ? { garantie: 1 } : {}, travaux: [], facture: 100, mainOeuvre: 40 }, 5);
      out.rendues.push({ note, garantie, rep: P.reputation(z) });
    }
    P.G(z).obj = {}; P.G(z).niv = 0;
    out.objectifs = { avant: P.objectifs(z).map((o) => [o.id, o.fait, o.ok]) };
    out.niveaux = P.NIVEAUX; out.presets = Object.fromEntries(Object.entries(P.PRESETS).map(([k, v]) => [k, v.f]));
    return out;
  });
  const sortie = path.join(__dirname, 'patron_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/66), calculé par godot/tests/domaines/patron_references.js', ...d }, null, 1) + '\n');
  console.log(`${d.cas.length} cas, ${Object.keys(d.familles).length} familles, ${d.rendues.length} voitures rendues → ${sortie}`);
  await nav.close();
  s.close();
})();
