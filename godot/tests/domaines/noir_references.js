'use strict';
// Valeurs de RÉFÉRENCE des travail au noir (lot 5, 2e livraison), calculées par la version web (js/43 MWN).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/noir_references.js
// Écrit godot/tests/domaines/noir_references.json, lu par tests/domaines/carriere.gd : unité de prix, matériel, bruit des gestes selon l'heure et le jour,
// paiement selon la note, contrôle (amende, interdiction), mairie, heures et jours (encombrement, baisse).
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
    const N = MWN, out = { unite: N.unit(), prix: {}, mult: [], gestes: [], paie: [], controles: [], mairie: [], heures: [], jours: [], nuits: [] };
    for (const k of [0.12, 0.18, 0.3, 0.35, 0.6, 1, 1.1, 1.5, 2, 3, 3.5]) out.prix[k] = N.price(k);
    const n = N.state(), S = __mw.S;
    const remise = () => { n.gauge = 0; n.pal = {}; n.mat = { chandelles: 0, boulonneuse: 0, bache: 0, horaires: 0, absorbant: 0 }; n.mode = 'main'; n.alliee = 0; n.horairesOn = false; n.bacheOn = false; n.warnNuit = 0; n.flaques = []; n.actJour = false; };
    // multiplicateur selon l'heure, le dimanche, les horaires affichés, la voisine conciliante
    for (const [day, min, horaires, alliee] of [[1, 600, 0, 0], [1, 1380, 0, 0], [1, 450, 0, 0], [1, 1230, 0, 0], [7, 600, 0, 0], [7, 1380, 0, 0], [2, 600, 1, 0], [2, 1260, 1, 0], [3, 600, 0, 3], [14, 300, 1, 2]]) {
      remise(); S.day = day; S.min = min; if (horaires) { n.mat.horaires = 1; n.horairesOn = true; } n.alliee = alliee;
      out.mult.push({ day, min, horaires, alliee, mult: N.mult(), why: N.mult.why.slice() });
    }
    // bruit et temps des gestes (une voiture au noir, un client ou le service à la voisine)
    const P = MWJ.PARTS;
    for (const [k, id, m, pneu, service, min, day] of [['capot', null, 1, 0, 0, 600, 1], ['lever', null, 3, 0, 0, 600, 1], ['baisser', null, 2, 0, 0, 1380, 1], ['roues', null, 8, 0, 0, 600, 1], ['roues', null, 8, 1, 0, 600, 1],
      ['dep', 'plaq_av', 14, 0, 0, 600, 1], ['dep', 'plaq_av', 14, 1, 0, 600, 7], ['pose', 'bougies', 9, 0, 0, 600, 1], ['rem', 'bougies', 5, 1, 0, 600, 1], ['insp', 'batterie', 4, 0, 1, 600, 1], ['valise', null, 10, 0, 0, 1400, 7], ['dep', 'pneus', 20, 0, 1, 470, 2]]) {
      remise(); S.day = day; S.min = min; if (pneu) { n.mat.boulonneuse = 1; n.mode = 'pneu'; }
      const c = { noir: { service: !!service }, pont: 0 }, avant = S.day * 1440 + S.min;
      N.geste(c, k, id ? P[id] : null, m);
      out.gestes.push({ k, id, m, pneu, service, min, day, gauge: n.gauge, minutes: S.day * 1440 + S.min - avant });
    }
    // paiement selon la note
    for (const [note, nr, prix, service] of [[5, 0, 180, 0], [4, 0, 180, 0], [3, 0, 180, 0], [2, 0, 180, 0], [1, 0, 180, 0], [5, 1, 180, 0], [5, 0, 0, 1], [3, 0, 77, 0]])
      out.paie.push({ note, nr, prix, service, pay: N.payOf({ noir: { prix, service: !!service } }, { note, nonResolu: !!nr }) });
    // contrôles : amende selon les gains récents, l'argent, l'interdiction, le patron
    for (const [argent, gains, ban, patron, offenses] of [[2000, [150, 220], 0, 0, 0], [300, [150, 220, 90], 0, 0, 0], [5000, [400], 20, 0, 1], [5000, [], 0, 1, 2], [80, [], 0, 0, 3]]) {
      remise(); S.day = 10; S.min = 700; S.money = argent; n.gains = gains.map((x, i) => ({ j: 8 + (i % 2), x, client: 'c', voiture: 'v' })); n.lastCtl = 0; n.ban = ban; n.offenses = offenses; n.ae = false; n.ctlPending = null;
      MWC.state().coin = !!patron; MWC.hire(patron ? 'patron' : 'meca');
      const rep = N.controle('voisine');
      out.controles.push({ argent, gains, ban, patron, offenses, amende: rep.amende, double: rep.double, extra: rep.extra, jours: rep.jours, argentApres: S.money, rep: S.rep, gauge: n.gauge, banApres: n.ban });
    }
    // mairie (auto-entrepreneur)
    remise(); n.ae = true; n.mairie = 0; n.mairieT = -9; S.day = 12; S.money = 1000;
    N.mairie(); out.mairie.push({ mairie: n.mairie, gauge: n.gauge, argent: S.money });
    S.day = 15; N.mairie(); out.mairie.push({ mairie: n.mairie, gauge: n.gauge, argent: S.money });
    // jours : la jauge redescend (plus vite après une journée calme)
    for (const [g, act, alliee] of [[50, 1, 0], [50, 0, 2], [3, 0, 0]]) { remise(); n.gauge = g; n.actJour = !!act; n.alliee = alliee; N.onDay(); out.jours.push({ g, act, alliee, gauge: n.gauge, allieeApres: n.alliee }); }
    // dix nuits (du mardi 19 h 30) : l'agacement chaque matin à 7 h 30, selon la cour ; le temps passe par l'horloge du jeu (addMin)
    const jobs = MWJ.jobs, TRAVAIL = [['capot', null, 1], ['insp', 'plaq_av', 4], ['lever', null, 3], ['roues', null, 8], ['dep', 'plaq_av', 14], ['pose', 'plaq_av', 14], ['roues', null, 8], ['baisser', null, 2]];
    for (const [nom, dorment, vieilles, flaques, bache, travail, pneu] of [['cour vide', 0, 0, 0, 0, 0, 0], ['un travail par jour', 0, 0, 0, 0, 1, 0], ['un travail par jour, une voiture qui dort', 1, 0, 0, 0, 1, 0],
      ['deux voitures oubliées et deux flaques', 0, 2, 2, 0, 0, 0], ['deux voitures oubliées et deux flaques, bâche', 0, 2, 2, 1, 0, 0], ['deux voitures oubliées, deux flaques, un travail par jour', 0, 2, 2, 0, 1, 0],
      ['un travail par jour à la boulonneuse', 0, 0, 0, 0, 1, 1]]) {
      remise(); n.ae = true; n.ban = 0; n.annonce = null; n.dem = []; n.rdv = []; n.ctlPending = null; S.day = 2; S.min = 1170;
      if (bache) { n.mat.bache = 1; n.bacheOn = true; } if (pneu) { n.mat.boulonneuse = 1; n.mode = 'pneu'; }
      for (let i = 0; i < flaques; i++) n.flaques.push({ x: 0, z: 0, r: 0.5 });
      const cars = []; MWJ.jobs = () => cars;
      const matins = []; let plaintes = 0, menaces = 0;
      const suivre = (f) => { const a = !!n.pal.p30, b = !!n.pal.p60; f(); if (!a && n.pal.p30) plaintes++; if (!b && n.pal.p60) menaces++; };
      for (let i = 0; i < 10; i++) {
        cars.length = 0;
        for (let k = 0; k < dorment; k++) cars.push({ id: 'd' + k, noir: {}, arrive: S.day * 1440 + 960 });
        for (let k = 0; k < vieilles; k++) cars.push({ id: 'v' + k, noir: {}, arrive: 1 });
        suivre(() => __mw.addMin((1890 - S.min) % 1440 || 1440)); matins.push(n.gauge);
        suivre(() => __mw.addMin(150));
        if (travail) for (const [k, id, m] of TRAVAIL) suivre(() => N.geste({ noir: {}, pont: 0 }, k, id ? P[id] : null, m));
        suivre(() => __mw.addMin(1170 - S.min));
      }
      out.nuits.push({ nom, dorment, vieilles, flaques, bache, travail, pneu, matins, plaintes, menaces });
    }
    MWJ.jobs = jobs; n.flaques = [];
    n.ae = false;
    return out;
  });
  const sortie = path.join(__dirname, 'noir_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/43), calculé par godot/tests/domaines/noir_references.js', ...d }, null, 1) + '\n');
  console.log(`unité ${d.unite}, ${d.gestes.length} gestes, ${d.controles.length} contrôles → ${sortie}`);
  await nav.close();
  s.close();
})();
