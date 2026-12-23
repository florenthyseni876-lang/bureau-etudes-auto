'use strict';
// Lot 10 : références de la VERSION WEB (js/58, MWTUNE §4 et §8) pour les clients de la personnalisation : devis, étapes, factures,
// notes, expérience, paie, coût et fréquence des pannes des moteurs préparés, prix de la révision, rythme des clients.
// → godot/tests/domaines/tuning_clients_references.json (lu par tests/domaines/tuning_clients.gd).
// Usage (racine du dépôt) : node godot/outils/tuning_clients_web.js   (nécessite Playwright)
const path = require('path');
const http = require('http');
const fs = require('fs');
const { chromium } = require('playwright');

const RACINE = path.resolve(__dirname, '../..');
const SORTIE = path.resolve(__dirname, '../tests/domaines/tuning_clients_references.json');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.webmanifest': 'application/manifest+json' };
const MODELES = ['golfgti', 'clio4', 'mustang', 'p3008'];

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
  const page = await nav.newPage({ viewport: { width: 800, height: 450 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  // js/58 garde Math.random dès le chargement : on y met un interrupteur avant
  await page.addInitScript(() => { const vrai = Math.random; Math.random = () => (window.__fixe == null ? vrai() : window.__fixe); });
  await page.goto(`http://127.0.0.1:${s.address().port}/`, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await new Promise((r) => setTimeout(r, 1500));
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    if (await page.waitForFunction(() => window.__mw && window.__mwcars && window.__mwphys && window.__mwt, null, { timeout: 45000 }).then(() => true, () => false)) break;
  }
  await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwj && window.MWST !== null, null, { timeout: 45000 });
  const res = await page.evaluate((modeles) => {
    const S = __mw.S, T = () => S.tune, r = { commandes: [], factures: [], pannes: {}, couts: [], revisions: [], rythme: [], usure: [] };
    __mwt.hasard = false; S.min = 600; S.money = 1e6; S.rep = 50; __mwj.clear(); S.jobs.next = 1e12;
    const modele = (id) => MWC.setCar({ id: 'ref', nom: id, kind: 'sport', color: 0x2244aa, model: id });
    const xp = (n) => { S.xp.preparation = 50 * (n - 1) * (n - 1); S.xp.moteur = 0; S.xp.liaison = 0; };
    const vide = () => { for (const o of T().orders.slice()) __mwt.drop(o.id, 'test'); T().next = 1e12; __mw.closePanel(); };
    const TPL = { tune1: ['stage1', 'stage1x', 'admexh', 'stage2', 'frpn', 'circuit', 'allege', 'boite', 'rabarb', 'rabjan', 'suspsp'], tune2: ['rabarb', 'rabjan', 'mat', 'nacre', 'bicolore', 'bandes', 'vitres', 'kit', 'jant', 'led'] };
    for (const [zone, emploi] of [['tune1', 'prepa'], ['tune2', 'style']]) {
      MWC.hire(emploi);
      for (const m of modeles) for (const tpl of TPL[zone]) {
        vide(); xp(5);
        const o = __mwt.spawn({ zone, tpl, model: m });
        if (!o) { r.commandes.push({ zone, m, tpl, non: 1 }); continue; }
        __mwt.accept(o.id);
        r.commandes.push({ zone, m, tpl, devis: o.devis, parts: o.parts, labor: o.labor, items: o.items.map((x) => __mwt.itemName(x)), etapes: o.steps.map((s) => [s.txt, s.mo]) });
      }
      for (const [tpl, m] of zone === 'tune1' ? [['stage1x', 'golfgti'], ['frpn', 'clio4'], ['stage2', 'mustang']] : [['nacre', 'clio4'], ['jant', 'p3008'], ['kit', 'golfgti']])
        for (const q of [0.35, 0.6, 0.8, 0.95]) for (const retard of [0, 1600]) {
          vide(); xp(5); S.rep = 50; S.min = 1100; S.day = 40;
          const o = __mwt.spawn({ zone, tpl, model: m }); __mwt.accept(o.id);
          o.q = [q]; o.step = o.steps.length; o.ot0 -= retard;
          const d = __mwt.deliver(o.id);
          r.factures.push({ zone, tpl, m, q, retard, facture: d.facture, tip: d.tip, pay: d.pay, stars: d.stars, xp: d.xp, rep: Math.round((S.rep - 50) * 100) / 100, moteur: S.xp.moteur, liaison: S.xp.liaison });
        }
    }
    vide(); MWC.hire('prepa'); S.min = 600; S.day = 5;
    for (let i = 0; i < 400; i++) { vide(); const t0 = S.day * 1440 + S.min; T().next = 0; __mw.emit('minute'); if (T().orders.length) r.rythme.push(T().next - t0); }
    vide();
    const cfg = { p: { ecu: 'ecu3', adm: 'adm2', exh: 'exh3', boost: 'trbh', clutch: 'clt1', inter: 'inter', fly: 'fly' } };
    for (const m of modeles) {
      modele(m); __mwt.setCfg(null, JSON.parse(JSON.stringify(cfg)));
      const k = __mwt.keyOf(), st = __mwt.status();
      for (const id of ['turbo', 'patine', 'surchauffe', 'bimasse', 'culasse', 'cata']) { delete T().panne[k]; r.couts.push([m, id, __mwt.breakdown(id).cost]); }
      delete T().panne[k]; r.usure.push([m, st.rel, st.rel0]);
      for (const w of [0, 20, 60]) { T().wear[k] = w; const a = S.money; __mwt.service({ zone: 'tune1' }); r.revisions.push([m, w, Math.round(a - S.money)]); T().wear[k] = w; r.revisions[r.revisions.length - 1].push(__mwt.reliability()); }
    }
    modele('golfgti'); __mwt.setCfg(null, JSON.parse(JSON.stringify(cfg)));
    for (let i = 0; i < 6000; i++) { const k = __mwt.keyOf(); delete T().panne[k]; const p = __mwt.breakdown(); r.pannes[p.id] = (r.pannes[p.id] || 0) + 1; }
    // probabilité d'une panne par minute de route : le hasard est fixé, on cherche par moitiés la valeur où la panne cesse d'arriver
    r.risque = [];
    const k = __mwt.keyOf();
    const joueur = MW.player, auto = MW.playerCar;
    MW.player = () => Object.assign({}, joueur(), { inCar: true });     // au volant, en train de rouler
    MW.playerCar = () => Object.assign({}, auto(), { speed: 10 });
    __mwt.hasard = true;
    for (const w of [0, 20, 60]) {
      let a = 0, b = 1;
      for (let i = 0; i < 40; i++) {
        const c = (a + b) / 2; delete T().panne[k]; T().wear[k] = w; S.min = 600; window.__fixe = c;
        try { __mw.emit('minute'); } finally { window.__fixe = null; }
        if (T().panne[k]) a = c; else b = c;
      }
      r.risque.push([w, (a + b) / 2]);
    }
    __mwt.hasard = false; MW.player = joueur; MW.playerCar = auto;
    r.cfg = cfg;
    return r;
  }, MODELES);
  fs.writeFileSync(SORTIE, JSON.stringify(res));
  console.log(res.commandes.length, 'commandes,', res.factures.length, 'factures,', res.rythme.length, 'arrivées,', res.pannes, res.couts.length, 'coûts, risque', JSON.stringify(res.risque));
  await nav.close(); s.close();
})();
