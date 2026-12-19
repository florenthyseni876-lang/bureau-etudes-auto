'use strict';
// Valeurs de RÉFÉRENCE de la carrière (lot 5), calculées par la version web elle-même (js/42 MWC).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/carriere_references.js
// Écrit godot/tests/domaines/carriere_references.json, lu par tests/domaines/carriere.gd : postes (employer, paieInfo),
// paie par voiture rendue (payFor), plafonds et prêts (loanMax, takeLoan), et 15 jours simulés (paie à la semaine au
// prorata de l'embauche, loyer du Garage du Coin, remboursement des prêts, fin d'un stage).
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
    const out = { postes: [], prets: [], jours: [], promotion: null };
    const job = { facture: 312.5, mainOeuvre: 124.33 };
    for (const id of ['aucun', 'apprenti', 'meca', 'patron', 'ventoux', 'aurele', 'brivio', 'prepa', 'style', 'ing', 'fondateur']) {
      MWC.hire(id);
      const e = MWC.employer();
      out.postes.push({ id, employeur: { nom: e.nom, zone: e.zone, paie: e.paie, part: e.part, sem: e.sem, mois: e.mois, niveauxAutorises: e.niveauxAutorises, loyer: e.loyer, net: e.net, rang: e.rang },
        paieInfo: MWC.paieInfo(id), payFor: MWC.payFor(job) });
    }
    // prêts : plafond selon la réputation et le poste, total et mensualité de chaque montant
    for (const [id, rep] of [['meca', 0], ['meca', 37.5], ['ventoux', 50], ['brivio', 80]]) {
      MWC.hire(id); __mw.S.rep = rep; const c = MWC.state(); c.loans = [];
      out.prets.push({ id, rep, max: MWC.loanRoom() });
    }
    MWC.hire('brivio'); __mw.S.rep = 100;
    const prets = [];
    for (const x of [1000, 3000, 10000, 30000, 100000]) { const c = MWC.state(); c.loans = []; MWC.takeLoan(x); prets.push(Object.assign({}, c.loans[0])); }
    out.totaux = prets;
    // 15 jours : embauché chez Ventoux le jour 3, Garage du Coin possédé, un prêt de 3 000 €, un stage de freinage
    const c = MWC.state(); c.loans = []; c.coin = true; c.form = null; __mw.S.xp = {}; __mw.S.day = 3; MWC.hire('ventoux');
    MWC.takeLoan(3000); c.form = { type: 'stage', id: 'stage_freinage', comp: 'freinage', xp: 120, fin: 6 };
    for (let jour = 4; jour <= 16; jour++) {
      const avant = __mw.S.money; __mw.S.day = jour; MW.emit('day', jour);
      out.jours.push({ jour, delta: Math.round((__mw.S.money - avant) * 100) / 100, reste: c.loans.length ? c.loans[0].rest : 0, xp_freinage: __mw.S.xp.freinage || 0, payFrom: c.payFrom });
    }
    // promotion : apprenti, 6 voitures, entretien niveau 4
    MWC.hire('apprenti'); c.coin = false; c.loans = []; c.stats.jobs = 5; __mw.S.xp = { entretien: 450 };
    MW.emit('jobDone', { travaux: ['huile', 'filtre_huile'], facture: 90, mainOeuvre: 36.17 }, 5);
    out.promotion = { emp: MWC.state().emp, jobs: MWC.state().stats.jobs, vid: MWC.state().stats.vid };
    // société du Garage du Coin (js/57) : apport, recettes et charges, salaire mensuel, dividendes, clôture d'exercice
    MWC.hire('meca'); delete __mw.S.soc; __mw.S.day = 20;
    const z = 'garage1', pid = MWS.pid();
    MWS.create(z, [{ pid, nom: 'Vous', apport: 1300 }], null); MWS.deposit(z, 500, 'Apport pour les premières pièces');
    MWS.revenu(z, 8000, 'Voitures rendues'); MWS.charge(z, 2150.4, 'Pièces');
    MWS.salaire(z, pid, 1500);
    const soc = { etapes: [] };
    const note = (quoi) => { const c = MWS.get(z); soc.etapes.push({ quoi, compte: c.compte, ca: c.ex.ca, ch: c.ex.ch, argent: __mw.S.money, dist: MWS.distribuable(z) }); };
    note('départ');
    for (let jour = 21; jour <= 50; jour++) { __mw.S.day = jour; MWS.tick(jour); }
    note('après 30 jours (un salaire)');
    MWS.dividendes(z, 1000); note('dividendes de 1 000 €');
    MWS.revenu(z, 60000, 'Grosse année'); __mw.S.day = 380; MWS.tick(380); note("clôture de l'exercice");
    out.societe = soc;
    return out;
  });
  const sortie = path.join(__dirname, 'carriere_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/42), calculé par godot/tests/domaines/carriere_references.js', ...d }, null, 1) + '\n');
  console.log(`${d.postes.length} postes, ${d.prets.length} plafonds, ${d.jours.length} jours → ${sortie}`);
  await nav.close();
  s.close();
})();
