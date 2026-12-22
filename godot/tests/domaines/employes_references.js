'use strict';
// Valeurs de RÉFÉRENCE des employés (lot 5, 2e livraison), calculées par la version web (js/60 MWEMP).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/employes_references.js
// Écrit godot/tests/domaines/employes_references.json, lu par tests/domaines/carriere.gd : CV tirés avec une suite de hasard imposée,
// quinze matins (salaires, humeur, formation), plans de travail (durées des étapes).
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
    // suite pseudo-aléatoire reproductible (même formule en GDScript) : x ← (x × 48271) mod 2147483647
    const suite = (graine, n) => { const l = []; let x = graine; for (let i = 0; i < n; i++) { x = (x * 48271) % 2147483647; l.push(x / 2147483647); } return l; };
    const out = { cvs: [], jours: [], plans: [] };
    const z = 'garage1', E = MWEMP;
    const c = MWC.state(); c.coin = true; MWC.hire('patron'); delete __mw.S.emp; delete __mw.S.soc; MWS.ensure(z);
    E.cfg.maladie = 0; E.cfg.erreurs = 0;
    const cas = [['mecanicien', 0.55, 11], ['apprenti', 0.3, 12], ['chef', 0.8, 13], ['receptionniste', 0.5, 14], ['preparateur', 0.65, 15], ['mecanicien', 0.1, 16], ['mecanicien', 0.95, 17], ['apprenti', 0.7, 18]];
    for (const [po, q, graine] of cas) {
      __suite = suite(graine, 200); __lus = 0;
      const cv = E.genCV(z, po, 0, q);
      const lus = __lus; __suite = [];
      out.cvs.push({ po, q, graine, lus, nom: cv.nom, age: cv.age, ap: cv.ap, vrai: cv.vrai, decl: cv.decl, perso: cv.perso, enj: cv.enj, faux: cv.faux, trou: cv.trou, dipl: cv.dipl, exp: cv.exp, qual: cv.qual, def: cv.def, pret: cv.pret });
    }
    // deux salariés embauchés le jour 3, quinze matins (hasard fixé à 0,5) : salaires de la semaine, humeur, formation
    __mw.S.day = 3;
    const g = E.G(z);
    __suite = suite(21, 200); const cv1 = E.genCV(z, 'mecanicien', 0, 0.6); __suite = suite(22, 200); const cv2 = E.genCV(z, 'apprenti', 0, 0.4); __suite = [];
    g.cv.push(cv1, cv2);
    const e1 = E.hire(z, cv1.id, 2300), e2 = E.hire(z, cv2.id, 1000);
    MWS.deposit(z, 5000, 'Apport');
    for (let jour = 4; jour <= 18; jour++) {
      __mw.S.day = jour;
      if (jour === 9) E.former(z, e1.id);
      __suite = new Array(50).fill(0.5); E.dayStep(); __suite = [];
      out.jours.push({ jour, compte: MWS.solde(z), e1: { humeur: e1.humeur, motiv: e1.motiv, fatigue: e1.fatigue, etat: e1.etat, due: e1.due, sk: Object.assign({}, e1.sk), demande: e1.demande }, e2: { humeur: e2.humeur, motiv: e2.motiv, due: e2.due, demande: e2.demande } });
    }
    out.cv1 = cv1.id; out.e1 = { sk: e1.sk, salaire: e1.salaire }; out.e2 = { sk: e2.sk, salaire: e2.salaire };
    // plans de travail : durées des étapes selon les compétences, la motivation et la présence d'un chef
    __mw.S.day = 20; __mw.S.min = 600; E.cfg.erreurs = 0;
    for (const [tpl, motiv, sk] of [['plaq_av', 50, 4], ['vidange', 80, 2], ['pneus', 30, 6], ['distri', 65, 7], ['embr', 50, 8], ['batterie', 95, 1]]) {
      for (const k of Object.keys(e1.sk)) e1.sk[k] = sk;
      e1.motiv = motiv; e1.etat = 'libre'; e1.car = null; e1.plan = null; e2.etat = 'absent'; e2.absent = 99;
      for (const x of MWJ.jobs().slice()) MWJ.remove(x, true);
      const car = E.spawnFor(z, { tpl });
      if (!car) { out.plans.push({ tpl, erreur: 'pas de voiture' }); continue; }
      E.tickMin();
      out.plans.push({ tpl, motiv, sk, ordre: car.ordre.slice(), etapes: (e1.plan || []).filter((s) => s.k !== 'walk' && s.k !== 'take').map((s) => [s.k, s.min, s.id || null]) });
      for (const x of MWJ.jobs().slice()) MWJ.remove(x, true);
    }
    return out;
  });
  const sortie = path.join(__dirname, 'employes_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/60), calculé par godot/tests/domaines/employes_references.js', ...d }, null, 1) + '\n');
  console.log(`${d.cvs.length} CV, ${d.jours.length} jours → ${sortie}`);
  await nav.close();
  s.close();
})();
