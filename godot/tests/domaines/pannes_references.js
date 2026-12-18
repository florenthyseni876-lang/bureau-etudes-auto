'use strict';
// Valeurs de RÉFÉRENCE des pannes (lot 4c), calculées par la version web elle-même (js/41 evalJob et done, js/51).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/pannes_references.js
// Écrit godot/tests/domaines/pannes_references.json, lu par tests/domaines/pannes.gd : pour des scénarios types de panne
// (bonne réparation, mauvaise pièce, dégâts en chaîne laissés ou réparés, pièce invisible trouvée à la valise), la facture,
// la note, l'expérience et la paie du mécanicien du Garage du Coin ; et les textes d'essai sur route (clueTxt) par situation.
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
    MWC.hire('meca'); __mw.S.min = 600; J.clear(); __mw.S.jobs.next = 1e12; __mw.S.jobs.stats.rendues = 5;
    // voiture fixée ; usures : tout à 20 %, coupable 95 %, fausses pistes 50 %, dégâts en chaîne 85 %
    const faire = (symp, mdl, o) => {
      const c = J.spawn({ symp, silencieux: true });
      const t = MWCARS.tuple(mdl), y = J.SYMP.find((x) => x.id === symp);
      Object.assign(c, { marque: t[0], modele: t[1], kind: t[2], mdl, fp: ({ citadine: 1, berline: 1.2, utilitaire: 1.2, suv: 1.5, sport: 2.2 })[t[2]], rend: false, promis: 1e9, comp: {} });
      for (const id in c.parts) { const na = !(MWCARS.applies(mdl, id) && MWP.applies(mdl, id)); c.parts[id] = na ? { u: 0, u0: 0, na: 1 } : { u: 20, u0: 20 }; }
      c.parts[y.c] = { u: 95, u0: 95 };
      for (const id of y.red || []) if (!c.parts[id].na) c.parts[id] = { u: 50, u0: 50 };
      for (const id of y.ch || []) if (!c.parts[id].na) c.parts[id] = { u: 85, u0: 85 };
      for (const id of o.done) c.done[id] = 1;
      if (o.comp) c.comp = Object.assign({}, o.comp);
      return c;
    };
    const cas = [
      ['frott', 'p208', { done: ['plaq_av'] }, 'bonne réparation'],
      ['frott', 'p208', { done: ['plaq_ar'] }, 'mauvaise pièce : panne non réparée'],
      ['plaq_metal', 'p208', { done: ['plaq_av'] }, 'dégâts en chaîne laissés (disques)'],
      ['plaq_metal', 'p208', { done: ['plaq_av', 'disq_av'] }, 'dégâts en chaîne réparés'],
      ['voyant', 'clio4', { done: ['alternateur'], comp: { diagnostic: 6 } }, 'pièce invisible trouvée à la valise et inspectée'],
      ['turbo', 'golf7', { done: ['turbo'] }, 'turbo changé, huile et filtre abîmés laissés'],
    ];
    const out = { cas: [], essais: [] };
    for (const [symp, mdl, o, titre] of cas) {
      __mw.S.rep = 10; __mw.S.xp = {};
      const c = faire(symp, mdl, o);
      const ev = J.evalJob(c);
      const avant = __mw.S.money;
      const job = J.done(c);
      out.cas.push({ symp, mdl, titre, opts: o, note: ev.note, facture: ev.facture, pieces: ev.pieces, mainOeuvre: ev.mainOeuvre, nonResolu: ev.nonResolu,
        chain: ev.chain, inut: ev.inut, extra: ev.extra, comp: ev.comp, pay: job.pay, pourboire: job.pourboire, rep: job.rep, gain: R2(__mw.S.money - avant),
        lignes: ev.lines.map((l) => ({ id: l.id, prix: l.prix })) });
    }
    // essais sur route : textes ressentis par situation pour chaque symptôme (sur une voiture compatible)
    for (const y of J.SYMP) {
      const pool = J.noirData.MODELS.garage1.concat(J.noirData.MODELS.garage2).concat(J.noirData.MODELS.garage3).map((m) => m[3]);
      const mdl = pool.find((m) => MWP.fuelOK(m, y) && [y.c].concat(y.ch || []).every((p) => MWCARS.applies(m, p) && MWP.applies(m, p)));
      if (!mdl) continue;
      const c = faire(y.id, mdl, { done: [] });
      const parSituation = {};
      for (const cat of Object.keys(J.ESS_NOM)) { const l = J.clueTxt(c, cat); if (l.length) parSituation[cat] = l; }
      out.essais.push({ symp: y.id, mdl, situations: parSituation, codes: J.codesOf(c), inspection: J.inspLine(c, y.c) });
      J.clear();
    }
    return out;
  });
  const sortie = path.join(__dirname, 'pannes_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/41, js/42, js/51), calculé par godot/tests/domaines/pannes_references.js', ...d }, null, 1) + '\n');
  console.log(`${d.cas.length} scénarios, ${d.essais.length} symptômes → ${sortie}`);
  await nav.close();
  s.close();
})();
