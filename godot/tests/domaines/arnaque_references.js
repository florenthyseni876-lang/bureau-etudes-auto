'use strict';
// Valeurs de RÉFÉRENCE des arnaques et honnêteté (lot 5, 2e livraison), calculées par la version web (js/49 MWA).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/arnaque_references.js
// Écrit godot/tests/domaines/arnaque_references.json, lu par tests/domaines/carriere.gd : risques selon les soupçons,
// factures gonflées (surplus, genres), découverte au comptoir et plus tard (argent, réputation, avertissements, licenciement).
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
  // hasard imposé : Math.random lit window.__suite quand elle n'est pas vide (même suite dans tests/domaines/carriere.gd)
  await page.addInitScript(() => {
    const natif = Math.random.bind(Math);
    window.__suite = []; window.__lus = 0;
    Math.random = () => { if (window.__suite.length) { window.__lus++; return window.__suite.shift(); } return natif(); };
  });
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
    const A = MWA, S = __mw.S, out = { risques: [], factures: [], suites: [] };
    const a = A.state();
    for (const susp of [0, 20, 47, 100]) for (const k of [['neuf'], ['mo'], ['fant'], ['vol'], ['stock'], ['neuf', 'mo'], ['mo', 'fant', 'vol'], ['neuf', 'mo', 'fant', 'vol']]) { a.susp = susp; out.risques.push({ susp, k, r: A.risk(k) }); }
    a.susp = 0;
    MWC.hire('meca'); S.min = 600;
    const parts = () => { const p = {}; for (const x of MWJ.PARTS_LIST) p[x.id] = { u: 10, u0: 10 }; p.plaq_av = { u: 0, u0: 80 }; p.disq_av = { u: 0, u0: 80 }; p.bougies = { u: 72, u0: 72 }; p.batterie = { u: 0, u0: 12 }; p.amort = { u: 55, u0: 55 }; return p; };
    for (const [nom, fraud, reemp, done, symp] of [['honnête', null, {}, ['plaq_av'], 0], ['mo', { mo: 1 }, {}, ['plaq_av'], 0], ['neuf', { neuf: 1 }, { disq_av: { u: 20 } }, ['plaq_av', 'disq_av'], 0], ['réemploi honnête', { neuf: 0 }, { disq_av: { u: 20 } }, ['plaq_av', 'disq_av'], 0],
      ['fant', { fant: ['bougies', 'amort'] }, {}, ['plaq_av'], 0], ['vol', null, { batterie: { u: 60 } }, ['plaq_av', 'batterie'], 0], ['tout', { mo: 1, neuf: 1, fant: ['bougies'] }, { disq_av: { u: 20 }, batterie: { u: 60 } }, ['plaq_av', 'disq_av', 'batterie'], 0]]) {
      const c = { id: 'x', zone: 'garage1', client: 'M. Test', mdl: 'clio4', kind: 'citadine', marque: 'Renault', modele: 'Clio IV', fp: 1, taux: 62, ordre: ['plaq_av'], symp: null, parts: parts(), done: Object.fromEntries(done.map((i) => [i, 1])), reemp: reemp, rem: {}, comp: {}, st: {}, promis: 1e9, avance: 0, fraud: fraud ? Object.assign({ neuf: 0, mo: 0, fant: [] }, fraud) : undefined };
      const e = MWJ.evalJob(c);
      out.factures.push({ nom, fraud: c.fraud || null, reemp, done, facture: e.facture, pieces: e.pieces, mo: e.mainOeuvre, kinds: e.fraude.kinds, gain: e.fraude.gain, vol: e.fraude.vol });
    }
    // découvertes en chaîne : salarié (avertissement, licenciement), ancien employeur, à son compte (double, amende)
    const etat = () => ({ argent: S.money, rep: S.rep, susp: a.susp, pris: a.pris, fraudes: a.fraudes, gain: a.gain, avert: Object.assign({}, a.avert), pend: a.pend.length, emp: MWC.employer().id });
    const raz = (id) => { a.pend = []; a.susp = 0; a.avert = {}; a.fraudes = 0; a.pris = 0; a.gain = 0; a.hist = []; S.money = 5000; S.rep = 60; S.day = 10; const c = MWC.state(); c.coin = id === 'patron'; MWC.hire(id); };
    for (const [quoi, id, l, force] of [['salarié', 'meca', [['mo'], ['fant', 'neuf'], ['mo']], 'pris'], ['patron', 'patron', [['mo'], ['fant'], ['neuf', 'mo']], 'pris'], ['jamais vu', 'ventoux', [['mo'], ['stock']], 'libre']]) {
      raz(id); const pas = [];
      for (const kinds of l) {
        __suite = [0.5]; if (kinds[0] === 'stock') A.stock({ id: 'pneus' }, 210); else A.after({}, { client: 'M. Test', voiture: 'Clio' }, { fraude: { kinds, gain: 84.4 } }); __suite = [];
        const due = a.pend[a.pend.length - 1].due;
        __suite = [0.5]; A.day(force); __suite = [];
        pas.push(Object.assign({ kinds, due }, etat()));
      }
      out.suites.push({ quoi, id, force, pas });
    }
    return out;
  });
  const sortie = path.join(__dirname, 'arnaque_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/49), calculé par godot/tests/domaines/arnaque_references.js', ...d }, null, 1) + '\n');
  console.log(`${d.risques.length} risques, ${d.factures.length} factures, ${d.suites.length} suites → ${sortie}`);
  console.log(JSON.stringify(d.factures.map((f) => [f.nom, f.facture, f.gain, f.kinds.join()])), JSON.stringify(d.suites.map((x) => x.pas.map((p) => [p.argent, p.rep, p.susp, p.emp]))));
  await nav.close();
  s.close();
})();
