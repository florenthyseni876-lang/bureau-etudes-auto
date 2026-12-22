'use strict';
// Valeurs de RÉFÉRENCE des suivi de gestion (lot 5, 2e livraison), calculées par la version web (js/65 MWGEST).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/gestion_references.js
// Écrit godot/tests/domaines/gestion_references.json, lu par tests/domaines/carriere.gd : 40 voitures rendues inscrites
// au registre (joueur, mécanicien, apprenti, accueil), puis rentabilité, verdicts, tableau de bord et séries par période.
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
    const z = 'garage1', G = MWGEST, E = MWEMP, S = __mw.S;
    const c = MWC.state(); c.coin = true; MWC.hire('patron'); delete S.emp; delete S.soc; delete S.gest;
    S.day = 1; S.min = 360; MWS.ensure(z);
    const suite = (graine, n) => { const l = []; let x = graine; for (let i = 0; i < n; i++) { x = (x * 48271) % 2147483647; l.push(x / 2147483647); } return l; };
    const emp = [];
    for (const [po, q, g, sal] of [['mecanicien', 0.6, 31, 2300], ['apprenti', 0.3, 32, 1200], ['receptionniste', 0.5, 33, 1800]]) {
      __suite = suite(g, 200); const cv = E.genCV(z, po, 0, q); __suite = []; E.G(z).cv.push(cv); emp.push(E.hire(z, cv.id, sal)); }
    const data = G.data(z), moi = 'p:' + MWS.pid(), r = suite(77, 2000); let k = 0; const R = () => r[k++];
    const pieces = ['huile', 'plaq_av', 'batterie', 'bougies', 'pneus', 'embrayage', 'alternateur'];
    const out = { emp: emp.map((e) => ({ id: e.id, nom: e.nom, poste: e.poste, salaire: e.salaire })), jobs: [], ops: [], jours: [], mesures: [] };
    const qui = [moi, emp[0].id, emp[1].id];
    const nom = (q) => (q === moi ? 'moi' : q);
    const mesure = (quoi) => {
      const m = { quoi, jour: S.day, equipe: {}, bord: {} };
      for (const p of ['sem', 'mois', 'tout']) {
        m.equipe[p] = G.equipe(z, p).map((x) => ({ qui: nom(x.qui), n: x.n, ca: x.ca, achat: x.achat, gar: x.gar, sal: x.sal, marge: x.marge, brut: x.brut, note: x.note, tErr: x.tErr, tLate: x.tLate, occ: x.occ, caH: x.caH,
          k: x.verdict.k, txt: x.verdict.txt, why: x.verdict.why, serie: x.serie.map((s) => s.v), labs: x.serie.map((s) => s.lab) }));
        const b = G.bord(z, p);
        m.bord[p] = { ca: b.ca, charges: b.charges, benefice: b.benefice, sansVous: b.sansVous, joueur: b.joueur, employes: b.employes, nRec: b.nRec, top: b.top.map((t) => [t.lib, t.n, t.ca, t.marge]), serie: b.serie.map((s) => [s.ca, s.ch, s.b]) };
      }
      m.registre = G.records(z, { tri: 'marge' }).map((x) => x.n); m.erreurs = G.records(z, { err: 1 }).map((x) => x.n);
      out.mesures.push(m);
    };
    G.cfg.garantie = 1;
    for (let jour = 1; jour <= 32; jour++) {
      S.day = jour;
      for (let i = 0; i < 2; i++) {
        if (R() < 0.35) continue;
        const q = qui[Math.floor(R() * 3)], staff = q !== moi, n = 1 + Math.floor(R() * 2), t = [];
        for (let j = 0; j < n; j++) { const id = pieces[Math.floor(R() * pieces.length)]; if (!t.includes(id)) t.push(id); }
        const rate = q === emp[1].id && R() < 0.4, symp = R() < 0.25, pi = Math.round(R() * (q === emp[0].id ? 230000 : 60000)) / 100, mo = Math.round(R() * 12000) / 100, ot0 = jour * 660;
        const job = { id: 'j' + out.jobs.length, zone: z, client: 'Client ' + out.jobs.length, voiture: 'Renault Clio IV', plaque: 'AA-1-BB', km: 90000, travaux: t, facture: Math.round((pi + mo) * 100) / 100, pieces: pi, mainOeuvre: mo,
          pay: staff ? 0 : Math.round((pi + mo) * 1.1), avance: 0, note: rate ? 2 : 3 + Math.floor(R() * 3), resolu: true, staff, emp: staff ? q : undefined,
          suivi: { marque: 'Renault', modele: 'Clio IV', kind: 'citadine', mdl: 'clio4', an: 2015, type: symp ? 'symptome' : 'travaux', nom: 'Travail ' + t[0], ot0, fin: ot0 + 60 + Math.floor(R() * 200), t1: ot0 + 20, retardMin: R() < 0.2 ? 25 : 0,
            manque: rate ? ['huile'] : [], inut: [], besoin: rate ? ['huile'] : [], achat: Math.round(pi * 70) / 100, err: rate ? 'oublie' : null, garantie: null, acc: staff ? emp[2].id : null } };
        const reg = data.reg, prev = data.gar.find((g) => g.due <= jour);
        if (prev && staff) { job.suivi.garantie = prev.n; job.suivi.acc = null; job.facture = 0; }
        __suite = [0.5]; const rec = G.record(job, q); __suite = [];
        const mins = staff ? 30 + Math.floor(R() * 120) : null;
        if (staff) { data.jours[jour].p[q].min += mins; rec.min = mins; }
        out.jobs.push({ jour, qui: nom(q), mins, job: JSON.parse(JSON.stringify(job)), rec: { lib: rec.lib, cat: rec.cat, min: rec.min, encaisse: rec.encaisse, marge: rec.marge, retour: rec.retour } });
        const x = staff ? job.facture : job.pay; if (x > 0) { MWS.revenu(z, x, 'Voiture rendue : test'); out.ops.push([jour, x, 'Voiture rendue : test', 'ca']); }
      }
      MWS.charge(z, 120, 'Loyer du garage'); out.ops.push([jour, -120, 'Loyer du garage', 'ch']);
      if (R() < 0.4) { const p = Math.round(R() * 9000) / 100 + 1; MWS.charge(z, p, 'Pièces Auto Express : commande en ligne'); out.ops.push([jour, -p, 'Pièces Auto Express : commande en ligne', 'ch']); }
      const J = data.jours[jour], jj = { jour, p: {}, pl: [Math.floor(R() * 4), Math.floor(R() * 8)] };
      J.pl = jj.pl.slice();
      for (const e of emp) { const p = J.p[e.id] || (J.p[e.id] = { n: 0, ca: 0, achat: 0, gar: 0, min: 0, note: 0, err: 0, late: 0, pres: 0, occ: 0, sal: 0, an: 0, aca: 0, am: 0 });
        p.pres = 600; p.occ = Math.floor(R() * 600); p.sal = Math.round(e.salaire / 30 * 1.45 * 100) / 100; jj.p[e.id] = { pres: 600, occ: p.occ, sal: p.sal }; }
      out.jours.push(jj);
      if ([5, 16, 25, 32].includes(jour)) mesure('jour ' + jour);
    }
    return out;
  });
  const sortie = path.join(__dirname, 'gestion_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/65), calculé par godot/tests/domaines/gestion_references.js', ...d }) + '\n');
  console.log(`${d.jobs.length} voitures, ${d.mesures.length} mesures → ${sortie}`);
  console.log(d.mesures.map((m) => m.equipe.mois.map((x) => x.qui + ':' + x.k + ' ' + x.why).join('\n')).join('\n'));
  await nav.close();
  s.close();
})();
