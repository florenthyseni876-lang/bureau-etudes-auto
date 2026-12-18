'use strict';
// Valeurs de RÉFÉRENCE de l'atelier, calculées par la version web elle-même (js/41 MWJ, js/42 MWC, js/44 MWCARS).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/atelier_references.js
// Écrit godot/tests/domaines/atelier_references.json, lu par la suite de tests « atelier » (tests/domaines/atelier.gd) :
//  · devis : MWJ.quote(pièces, type de voiture, taux) pour chaque modèle de travaux × type × garage ;
//  · factures : MWJ.evalJob sur une voiture réelle du garage (pièces et prix selon la voiture, js/44), travail complet ;
//  · paie : MWJ.done (mécanicien du Garage du Coin : 55 % de la main-d'œuvre, pourboire, réputation, expérience) ;
//  · cas de note : travail incomplet, pièce changée pour rien, retard.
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
    const J = __mwj, R2 = (x) => Math.round(x * 100) / 100;
    const KF = { citadine: 1, berline: 1.2, utilitaire: 1.2, suv: 1.5, sport: 2.2 };
    const ZF = { garage1: 1, garage2: 1, garage3: 1.5, garage4: 1.35, garage5: 1, garage6: 1.1, garage7: 1.25 };
    const TAUX = J.noirData.TAUX;
    const out = { devis: [], factures: [], paies: [], notes: [], noms: [] };
    // 1. devis
    for (const t of J.TPL) for (const kind of Object.keys(KF)) for (const z of ['garage1', 'garage2', 'garage3', 'garage4']) {
      const q = J.quote(t[2], kind, TAUX[z]);
      out.devis.push({ tpl: t[0], kind, zone: z, taux: TAUX[z], pieces: q.pieces, mo: q.mo, mainOeuvre: q.mainOeuvre, facture: q.facture, cout: q.cout });
    }
    // 2. factures sur voitures réelles : pour chaque modèle de travaux et chaque garage, la première voiture du garage qui a toutes les pièces
    MWC.hire('meca'); __mw.S.min = 600; J.clear(); __mw.S.jobs.next = 1e12;
    const voituresDe = (z) => J.noirData.MODELS[z] || [];
    const faire = (z, t, mdl, opts) => {
      opts = opts || {};
      const c = J.spawn({ travaux: t[2], silencieux: true });
      if (!c) return null;
      const m = MWCARS.get(mdl), tp = MWCARS.tuple(mdl);
      c.marque = tp[0]; c.modele = tp[1]; c.kind = tp[2]; c.mdl = mdl; c.zone = z; c.taux = TAUX[z];
      c.fp = KF[c.kind] * (ZF[z] || 1); c.rend = false; c.promis = 1e9; c.comp = {};
      for (const id in c.parts) { c.parts[id].u = c.parts[id].na ? 0 : 20; c.parts[id].u0 = c.parts[id].u; }
      for (const id of c.ordre) { c.parts[id].u = 80; c.parts[id].u0 = 80; }
      for (const id of c.ordre) if (!(opts.manque || []).includes(id)) c.done[id] = 1;
      for (const id of opts.inut || []) c.done[id] = 1;
      if (opts.retardMin) c.promis = J.openT() - opts.retardMin;
      const ev = J.evalJob(c);
      return { c, ev };
    };
    for (const z of ['garage1', 'garage2', 'garage3', 'garage4']) for (const t of J.TPL) {
      const mdl = voituresDe(z).map((m) => m[3]).find((id) => t[2].every((p) => MWCARS.applies(id, p) && MWP.applies(id, p)));
      if (!mdl) continue;
      const r = faire(z, t, mdl);
      if (!r) continue;
      out.factures.push({ tpl: t[0], zone: z, mdl, kind: r.c.kind, fp: r.c.fp, taux: r.c.taux, lignes: r.ev.lines.map((l) => ({ id: l.id, nom: l.nom, prix: l.prix, mo: l.mo })),
        pieces: r.ev.pieces, mainOeuvre: r.ev.mainOeuvre, facture: r.ev.facture, note: r.ev.note, comp: r.ev.comp });
      J.clear();
    }
    // 3. paie au Garage du Coin (mécanicien, 55 %) : done() réel, réputation et expérience
    for (const [tpl, mdl] of [['vidange', 'clio4'], ['plaq_av', 'p208'], ['revision', 'golf7'], ['pneus', 'megane3'], ['batterie', 'c3'], ['frein_av', 'p308']]) {
      const t = J.TPL.find((x) => x[0] === tpl);
      __mw.S.rep = 10; __mw.S.xp = {}; const avant = __mw.S.money;
      const r = faire('garage1', t, mdl);
      const job = J.done(r.c);
      out.paies.push({ tpl, mdl, facture: job.facture, mainOeuvre: job.mainOeuvre, pay: job.pay, pourboire: job.pourboire, note: job.note, rep: job.rep, comp: job.competences, gain: R2(__mw.S.money - avant), xp: Object.assign({}, __mw.S.xp) });
    }
    // 4. notes : travail incomplet, pièce changée pour rien, retard
    const cas = [['vidange', 'clio4', { manque: ['filtre_huile'] }], ['vidange', 'clio4', { inut: ['essuie'] }], ['plaq_av', 'p208', { retardMin: 65 }], ['revision', 'golf7', { manque: ['filtre_air', 'filtre_hab'], retardMin: 200 }]];
    for (const [tpl, mdl, o] of cas) {
      const t = J.TPL.find((x) => x[0] === tpl);
      const r = faire('garage1', t, mdl, o);
      out.notes.push({ tpl, mdl, opts: o, note: r.ev.note, facture: r.ev.facture, pieces: r.ev.pieces, mainOeuvre: r.ev.mainOeuvre, manque: r.ev.manque, inut: r.ev.inut, retard: r.ev.retard, comp: r.ev.comp });
      J.clear();
    }
    // 5. noms et prix des pièces selon la voiture (js/44)
    for (const mdl of ['clio4', 'golf7', 'p911', 'zoe', 'bmw320d', 'kangoo2', 'tiguan2']) for (const p of J.PARTS_LIST)
      out.noms.push({ mdl, id: p.id, nom: J.pn({ mdl }, p.id), prix: MWCARS.partPrice(mdl, p.id, p.prix), applique: MWCARS.applies(mdl, p.id) && MWP.applies(mdl, p.id) });
    return out;
  });
  const sortie = path.join(__dirname, 'atelier_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/41, js/42, js/44), calculé par godot/tests/domaines/atelier_references.js', ...d }, null, 1) + '\n');
  console.log(`${d.devis.length} devis, ${d.factures.length} factures, ${d.paies.length} paies, ${d.notes.length} notes, ${d.noms.length} pièces → ${sortie}`);
  await nav.close();
  s.close();
})();
