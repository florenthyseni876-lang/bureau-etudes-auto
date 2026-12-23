'use strict';
// Valeurs de RÉFÉRENCE du mode constructeur (js/20, 21, 29, 30, 31).
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_entreprise_references.js
// Écrit godot/tests/domaines/bureau_entreprise_references.json, lu par tests/domaines/bureau.gd : des parties complètes jouées par le
// même joueur automatique (joueur() ici, _jouer() dans bureau.gd), avec la même suite de hasard.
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
    let g = 1; Math.random = () => { g = (g * 48271) % 2147483647; return g / 2147483647; };
    // le navigateur change l'ordre des comparaisons de son tri quand il l'optimise : tri fixe, le même que OutilsBE.trier, pour que les
    // mélanges « sort(() => hasard - 0.5) » consomment la même suite de hasard
    const natif = Array.prototype.sort;
    Array.prototype.sort = function (c) {
      if (!c || this.length > 400) return natif.call(this, c);
      for (let i = 1; i < this.length; i++) { const x = this[i]; let a = 0, b = i; while (a < b) { const m = a + ((b - a) >> 1); if (c(x, this[m]) < 0) b = m; else a = m + 1; } for (let k = i; k > a; k--) this[k] = this[k - 1]; this[a] = x; }
      return this;
    };
    const copie = (o) => JSON.parse(JSON.stringify(o, (k, v) => (k === 'rv' ? undefined : v)));
    const calculer = () => {   // js/19 render, sans l'affichage
      sanitize(); if (ERA) { eraFix(); sanitize(); }
      if (!S.injSize || !S.ecuIdle) { const fresh = !S.injSize; if (fresh && !FUEL[S.fuel].diesel) S.ecuFuel = S.fuel; const E0 = computeEngine(Object.assign({}, S, { injSize: 1e6, ecuIdle: 0, fuelPress: 3 })); if (fresh) S.injSize = clamp(Math.round(E0.injNeed * 1.25 / 10) * 10, 60, 3000); if (!S.ecuIdle) S.ecuIdle = E0.idle0; }
      M.E = computeEngine(S); if (!S.oilInt) { S.oilInt = M.E.oilRec; M.E = computeEngine(S); }
      M.C = computeCar(S, M.E); };
    const lancer = (nom) => { if (G.y >= 1965) S.passive = 'std'; if (G.y >= 1990) { S.fuelSys = 'mpi'; S.cat = G.y < 2008 ? 'tri' : 'gpf'; } if (G.y >= 2000) { S.abs = true; S.esp = true; } calculer(); const met = measure(M.E, M.C), uc = unitCost(met, Math.min(FAC[G.fac][1], 2000)); return launchModel(nom, uc * 1.35); };
    // un trimestre du joueur automatique ; n = numéro du trimestre
    const joueur = (n) => {
      const y = yq(), prod = () => G.models.filter((m) => m.st === 'prod'), refus = [];
      if (n === 0) refus.push(lancer('Premier'));
      else if (n % 22 === 0) { startWiz0(n % 44 === 0 ? G.models[G.models.length - 1] : null); refus.push(lancer('Modèle ' + n)); }
      while (G.resL.length < resSlots()) { const t = TECHS.find((x) => x[3] <= G.y && !G.techs.includes(x[0]) && !G.resL.some((r) => r.id === x[0])); if (!t || startResearch(t[0]) !== null) break; }
      if (G.lastQ && !G.build && G.fac < 5 && G.cash > 3 * facCost(G.fac + 1, y) && G.models.some((m) => m.last && m.last.lim)) buildFactory();
      if (!G.labBuild && (G.lab || 0) < 3 && G.cash > 6 * labCost((G.lab || 0) + 1, y)) buildLab();
      const m = mk(); m.ch.affiche = n % 12 > 3; m.ch.radio = n % 20 > 14; m.target = prod().length && n % 8 > 4 ? prod()[0].id : 0;
      if (m.loss > .1) { const c = mkNetStepCost(y); if (c > 0 && G.cash > 2 * c) { G.cash -= c; m.net++; } }
      for (const s of mkSalonsOpen()) if (prod().length && n % 3 === 0) refus.push(mkSalonGo(s.id, prod()[0].id));
      if (m.pend) mkResolve(n % 2, true);
      const ev = calOf(G.y).find((e) => e.q === G.q);
      if (ev && prod().length && n % 2 === 0) { const cs = compCars(); refus.push(compEnter(ev.key, cs[n % 4 === 0 ? cs.length - 1 : 0].id, compPilots(G.y)[2].n, n % 4)); }
      return refus.filter((x) => x !== undefined).map((x) => x || '');
    };
    const startWiz0 = (base) => { const f = setTab, h = saveGame; setTab = () => {}; startWiz(base); setTab = f; calculer(); };
    const parties = [];
    const jouer = (nom, creer, n, graine) => {
      creer(); g = graine; const depart = { G: copie(G), S: copie(S) }, suivi = [], points = {};
      for (let i = 0; i < n && !G.over; i++) {
        const refus = joueur(i); nextQuarter();
        suivi.push([g, G.cash, G.debt, G.rep, mk().N, G.news.length, G.lastQ ? G.lastQ.units : 0, refus.join('|'), G.news[0].t + ' / ' + G.news[0].d]);
        compSt().show.length = 0;
        if (i === n - 1 || G.over) points[i] = copie(G);
      }
      const st = rivStats(); parties.push({ nom, graine, n, depart, suivi, points, classement: st.rows.map((r) => [r.name, r.u, r.rank, r.share]), rival: rivTodo() });
    };
    for (const [y, diff, n, gr] of [[1900, 'nor', 160, 11], [1920, 'fac', 100, 22], [1950, 'dur', 100, 33], [1950, 'nor', 140, 44], [1980, 'nor', 120, 55], [2000, 'fac', 100, 66]])
      jouer(`${y} ${diff}`, () => { G = null; syncEra(); newGame({ y, diff, co: 'Marque ' + y }); sanitize(); eraFix(); tuneSafe(); }, n, gr);
    let sauve = ''; try { JSON.stringify(G); sauve = 'ok'; } catch (e) { sauve = e.message.split('\n')[0]; }
    jouer('fondation', () => { MWC.startConstructor({ co: 'Automobiles Durand', y: 2026, cash: 184200000, debt: 15000, fac: 2, rep: 43 }); delete G.riv; }, 60, 77);
    const lim = {}; for (const y of [1900, 1937, 1965, 1999, 2022]) { ERA = { y, has: new Set() }; lim[y] = {}; for (const k of Object.keys(ERA_CAP)) lim[y][k] = capOf(k, y); }
    // moteurs tout prêts et boîtes accessibles : au départ d'une partie (technologies d'il y a quatre ans) et avec toutes celles de l'année
    const acces = [];
    for (const y of [1900, 1930, 1950, 1965, 1980, 1995, 2010, 2024]) for (const recul of [4, 0]) {
      ERA = { y, has: new Set(TECHS.filter((t) => t[3] <= y - recul).map((t) => t[0])) };
      const l = []; ENGINES.forEach((g, gi) => g[1].forEach((e, ei) => { if (eraOK(Object.assign({}, ENG_BASE, e[1]))) l.push(gi * 100 + ei); }));
      acces.push({ y, recul, moteurs: l, raisons: ['config|V8', 'fuelSys|di', 'gearbox|dct', 'abs|true', 'style|bio'].map((x) => { const [k, v] = x.split('|'); return eraDis(k, v === 'true' ? true : v) || ''; }) });
    }
    const cal = {}; for (const y of [1900, 1912, 1916, 1955, 1987, 2024]) cal[y] = { ev: calOf(y).map((e) => [e.key, e.q, e.date, e.n, e.track]), pil: compPilots(y) };
    const mon = [[1234567, 1900], [-45600, 1958], [987, 1975], [6.4, 2020], [2.35e9, 2010], [1.5e8, 1990], [0.3, 1950]].map(([x, y]) => [x, y, moneyF(x, y), curName(y)]);
    return { parties, lim, acces, cal, mon, sauve };
  });
  console.log('Sauvegarde web avec des rivaux :', d.sauve);
  const sortie = path.join(__dirname, 'bureau_entreprise_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/20 à js/31), calculé par godot/tests/domaines/bureau_entreprise_references.js', ...d }) + '\n');
  for (const p of d.parties) console.log(p.nom, p.suivi.length, 'trimestres, caisse', Math.round(p.suivi[p.suivi.length - 1][1]), 'modèles', Object.values(p.points).pop().models.length, Object.values(p.points).pop().over ? 'faillite' : '');
  console.log(`→ ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko)`);
  await nav.close();
  s.close();
})();
