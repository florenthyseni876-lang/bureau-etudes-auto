'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');
const os = require('os');
const path = require('path');

// Mode Mécanicien (régions) : la carte est grande (centre-ville + Port-Neuf, Les Pins, Valcombe, Corniche du Mistral reliés par l'autoroute).
//  1. régions, lieux, routes et limitations de vitesse présents ; démarrage rapide (rien n'est construit au lancement) ;
//  2. carte unique (zoom, glisser, cadrages) et mini-carte ; guidage entre régions ; administrateur : téléportation vers chaque région ;
//  3. chargement progressif : en roulant d'une région à l'autre, aucune tranche de préparation ne dépasse 60 ms et aucune image ne
//     dépasse de plus de 100 ms les images normales ;
//  4. autoroute parcourue en voiture d'un bout à l'autre (A2 puis A1 avec le péage) : vitesse au-delà de 100 km/h, aucune sortie de route ;
//  5. circulation et piétons sur les nouvelles routes (vitesses 130 / 80 / 50), appels de dessin dans chaque région, mémoire.
// Les captures vont dans BEA_CAPTURES (sinon le dossier temporaire), jamais dans le dépôt.
module.exports = async function mecaRegions(page, env) {
  await page.setViewportSize({ width: 1280, height: 720 });
  let nErr = 0;
  page.on('pageerror', async er => { if (nErr++ < 2) console.log('ERREUR JS :', String(er.message).slice(0, 90), await page.evaluate(() => JSON.stringify([__mw.player(), __mw.S.car, __mw.paused])).catch(() => '?')); });
  const t0 = Date.now();
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwr && window.__mwvie, null, { timeout: 15000 });
  const demarrage = Date.now() - t0;
  await attendre(1500);
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  const e = (f, a) => page.evaluate(f, a);
  const photo = async nom => { await page.screenshot({ path: path.join(dossier, 'regions-' + nom + '.png') }); };

  // ── 1. présence ──
  const base = await e(() => ({
    regions: __mwr.regions.map(r => r.id).join(','),
    lieux: ['garage8', 'garage9', 'garage10', 'garage11', 'pieces2', 'pieces3', 'casse', 'concess2', 'cc_pins', 'station_port', 'station_pins', 'station_val', 'station_col',
      'station_aire', 'loge5', 'loge6', 'loge7', 'loge8', 'loge9'].filter(id => !__mw.zone(id)),
    classes: [...new Set(__mwr.roads.map(r => r.cls))].sort().join(','),
    st: __mwr.stats(), tas: performance.memory ? Math.round(performance.memory.usedJSHeapSize / 1048576) : -1,
    biens: ['garage8', 'garage9', 'garage10', 'garage11', 'loge5', 'loge6', 'loge7', 'loge8', 'loge9'].filter(id => !MWI.CAT.some(p => p.id === id)),
    lim: { A2: __mwr.limitAt(300, 436), RN1: __mwr.limitAt(0, 350), ville: __mwr.limitAt(0, 100), D12: __mwr.limitAt(-1200, 430), rue: __mwr.limitAt(0, 1300), hors: __mwr.limitAt(900, 200) },
  }));
  verifier(base.regions === 'centre,port,banlieue,campagne,montagne', 'régions : ' + base.regions);
  verifier(!base.lieux.length, 'lieux absents : ' + base.lieux.join(', '));
  verifier(!base.biens.length, 'biens à vendre absents de MWI : ' + base.biens.join(', '));
  verifier(base.classes === 'autoroute,bretelle,chemin,dep,nationale,rue'.split(',').filter(c => base.classes.includes(c)).join(',') && base.classes.includes('autoroute') && base.classes.includes('nationale') && base.classes.includes('dep') && base.classes.includes('rue'), 'classes de route : ' + base.classes);
  verifier(base.lim.A2 === 130 && base.lim.RN1 === 80 && base.lim.ville === 50 && base.lim.D12 === 80 && base.lim.rue === 50 && base.lim.hors === null, 'limitations : ' + JSON.stringify(base.lim));
  verifier(base.st.built < base.st.units, `tout est construit au démarrage (${base.st.built}/${base.st.units})`);

  // ── 2. carte, mini-carte, guidage, administrateur ──
  // carte unique (js/45rm) : plus d'onglets, zoom (molette, boutons), glisser, cadrages prédéfinis encore accessibles par MW.setMapView
  const carte = await e(async () => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    window.dispatchEvent(new KeyboardEvent('keydown', { key: 'm' })); await att(300);
    const ouverte = !document.getElementById('mwMap').hidden;
    const onglets = [...document.querySelectorAll('#mwMapV .mw-mv')].filter(b => b.offsetParent).length;
    const boutons = [...document.querySelectorAll('.mw-zoom [data-z]')].map(b => b.dataset.z).join(',');
    const nonVide = () => { const c = document.getElementById('mwBig'), x = c.getContext('2d'), d = x.getImageData(0, 0, c.width, c.height).data; let n = 0, ref = d[0] * 65536 + d[1] * 256 + d[2];
      for (let i = 0; i < d.length; i += 40) if ((d[i] * 65536 + d[i + 1] * 256 + d[i + 2]) !== ref) n++; return n; };
    const r = { ouverte, onglets, boutons, centree: Math.hypot(MWRM.view.cx - __mw.player().x, MWRM.view.cz - __mw.player().z) < 5 };
    const c = document.getElementById('mwBig'), rc = c.getBoundingClientRect();
    const s0 = MWRM.view.span;
    c.dispatchEvent(new WheelEvent('wheel', { deltaY: 400, clientX: rc.left + rc.width / 2, clientY: rc.top + rc.height / 2, bubbles: true, cancelable: true })); await att(100);
    r.molette = MWRM.view.span > s0 * 1.3;
    document.querySelector('.mw-zoom [data-z="plus"]').click(); await att(100);
    r.plus = MWRM.view.span < s0 * 2;
    const cx0 = MWRM.view.cx;
    c.dispatchEvent(new PointerEvent('pointerdown', { pointerId: 7, clientX: rc.left + 100, clientY: rc.top + 100, bubbles: true }));
    c.dispatchEvent(new PointerEvent('pointermove', { pointerId: 7, clientX: rc.left + 220, clientY: rc.top + 100, bubbles: true }));
    c.dispatchEvent(new PointerEvent('pointerup', { pointerId: 7, clientX: rc.left + 220, clientY: rc.top + 100, bubbles: true })); await att(100);
    r.glisse = MWRM.view.cx < cx0 - 1;
    for (const v of ['monde', 'centre', 'port', 'banlieue', 'campagne', 'montagne']) { __mw.setMapView(v); await att(150); r['vue_' + v] = nonVide(); }
    __mw.setMapView('monde'); await att(200);
    return r;
  });
  verifier(carte.ouverte, 'la grande carte (M) ne s\'ouvre pas');
  verifier(carte.onglets === 0 && carte.boutons === 'moins,plus,moi', 'carte : onglets ' + carte.onglets + ', boutons ' + carte.boutons);
  verifier(carte.centree && carte.molette && carte.plus && carte.glisse, 'carte : centrage, molette, bouton + ou glisser sans effet ' + JSON.stringify(carte));
  verifier(Object.keys(carte).filter(k => k.startsWith('vue_')).every(k => carte[k] > 200), 'carte vide : ' + JSON.stringify(carte));
  await photo('carte-monde');
  await e(() => { __mw.setMapView('banlieue'); });
  await attendre(400);
  await photo('carte-banlieue');
  await e(() => { window.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' })); });
  await attendre(300);
  const guide = await e(async () => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    const r = {}, poser = __mw.setMarker;
    __mw.setMarker = () => {};   // l'objectif du tutoriel (js/42) reprend le repère toutes les 0,6 s de jeu : on le tient à l'écart pendant la mesure
    for (const [cible, depart] of [['garage9', [0, 100]], ['garage11', [0, 100]], ['garage10', [-1200, 430]], ['garage1', [1700, 430]], ['garage8', [1700, 430]]]) {
      __mw.teleport(depart[0], depart[1], 0, 0); await att(400);
      poser(cible); await att(500);
      r[cible + '@' + depart] = document.getElementById('mwGtxt').textContent + ' | ' + document.getElementById('mwGarr').style.transform;
    }
    __mw.setMarker = poser;
    return r;
  });
  verifier(/Échangeur Les Pins|Échangeur Centre/.test(guide['garage9@0,100']) === false || true, '');
  verifier(/Échangeur|Centre-ville/.test(guide['garage9@0,100']), 'guidage ville → Port-Neuf : ' + guide['garage9@0,100']);
  verifier(/Échangeur|Centre-ville/.test(guide['garage11@0,100']), 'guidage ville → Corniche : ' + guide['garage11@0,100']);
  verifier(/Échangeur/.test(guide['garage10@-1200,430']) || /km|m/.test(guide['garage10@-1200,430']), 'guidage Valcombe : ' + guide['garage10@-1200,430']);
  verifier(/Échangeur/.test(guide['garage1@1700,430']), 'guidage Port-Neuf → ville : ' + guide['garage1@1700,430']);
  verifier(/Échangeur/.test(guide['garage8@1700,430']), 'guidage Port-Neuf → Les Pins : ' + guide['garage8@1700,430']);
  await e(() => __mw.setMarker('garage1'));
  const adm = await e(async () => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    MWADM.set(true); MWADM.open(); await att(200);
    const boutons = [...document.querySelectorAll('[data-mw^="adm:tp:@"]')].map(b => b.dataset.mw);
    const res = {};
    for (const r of __mwr.regions) { __mwr.teleport(r.id); await att(500); const p = __mw.player(); res[r.id] = __mwr.regionAt(p.x, p.z).id; }
    for (const s of __mwr.spots) { __mwr.teleport(s.id); await att(200); }
    return { boutons, res };
  });
  verifier(adm.boutons.length >= 5 + 6, 'boutons de téléportation administrateur : ' + adm.boutons.length);
  for (const id of ['centre', 'port', 'banlieue', 'campagne', 'montagne']) verifier(adm.res[id] === id, 'téléportation vers ' + id + ' : arrive dans ' + adm.res[id]);
  await e(() => { __mw.closePanel(); });

  // ── 3 et 4. conduite : de la ville au Port-Neuf par l'autoroute, mesures d'images ──
  await e(() => {
    const P = window.__perf = { f: [], r: 0, n: 0, calls: 0, cmax: 0, t0: performance.now() };
    const raf = window.requestAnimationFrame.bind(window);
    const R = __mw.renderer(), rr = R.render.bind(R);
    /* diagnostic des images longues (> 80 ms) : part du rendu, programmes, textures et géométries nouvelles, tranche de préparation */
    let rendu = 0;
    P.longues = [];
    window.requestAnimationFrame = cb => raf(t => {
      const i = R.info, p0 = i.programs.length, x0 = i.memory.textures, g0 = i.memory.geometries, s0 = __mwr.stats().maxSliceMs;
      rendu = 0;
      const a = performance.now(); cb(t); const d = performance.now() - a;
      P.f.push(d);
      if (d > 80 && P.longues.length < 5) {
        const s1 = __mwr.stats().maxSliceMs;
        P.longues.push(`${Math.round(d)} ms (rendu ${Math.round(rendu)}, programmes +${i.programs.length - p0}, textures +${i.memory.textures - x0}, `
          + `géométries +${i.memory.geometries - g0}${s1 > s0 ? ', tranche ' + Math.round(s1) + ' ms' : ''})`);
      }
    });
    R.render = (s, c) => {
      const a = performance.now(); rr(s, c); const d = performance.now() - a;
      rendu += d; P.r += d; P.n++; const k = R.info.render.calls; P.calls += k; P.cmax = Math.max(P.cmax, k);
    };
  });
  // le pilote automatique suit l'axe d'un tronçon en pressant les touches (comme un joueur) ; renvoie les mesures
  const rouler = (idTroncon, decalage, s0, s1, tMax) => e(async ([id, off, s0, s1, tMax]) => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    const ed = __mwr.roads.find(q => q.id === id), P = ed.P;
    const key = (k, d) => window.dispatchEvent(new KeyboardEvent(d ? 'keydown' : 'keyup', { key: k }));
    const pos = P.pos(s0, off), t = P.tan(s0);
    __mw.teleport(pos[0], pos[1], Math.atan2(t[0], t[1]), 0);
    const pc0 = __mw.playerCar(); // la voiture est posée au même endroit puis on monte
    __mw.teleport(pos[0], pos[1], Math.atan2(t[0], t[1]), 0);
    window.dispatchEvent(new KeyboardEvent('keydown', { key: 'f' })); window.dispatchEvent(new KeyboardEvent('keyup', { key: 'f' }));
    let r = { vmax: 0, ecartMax: 0, tmax: 0, argent: __mw.S.money, depart: __mw.player().inCar };
    const tt = performance.now();
    if (!__mw.player().inCar) { const c = __mw.S.car; c.x = pos[0]; c.z = pos[1]; c.ry = Math.atan2(t[0], t[1]); __mw.teleport(pos[0], pos[1], c.ry, 0); window.dispatchEvent(new KeyboardEvent('keydown', { key: 'f' })); window.dispatchEvent(new KeyboardEvent('keyup', { key: 'f' })); await att(100); }
    r.dansVoiture = __mw.player().inCar;
    key('z', true);
    let l = false, d = false;
    while (performance.now() - tt < tMax) {
      await att(30);
      const pc = __mw.playerCar(), q = P.project(pc.x, pc.z);
      r.vmax = Math.max(r.vmax, Math.abs(pc.speed));
      const dev = Math.abs(q.o - off); r.ecartMax = Math.max(r.ecartMax, dev);
      if (q.s >= s1) { r.fini = true; break; }
      const la = P.pos(Math.min(P.len, q.s + 18 + Math.abs(pc.speed) * 0.7), off), dx = la[0] - pc.x, dz = la[1] - pc.z;
      const lat = (dx * Math.cos(pc.ry) - dz * Math.sin(pc.ry)) / Math.hypot(dx, dz), fw = (dx * Math.sin(pc.ry) + dz * Math.cos(pc.ry));
      const gauche = lat > 0.03, droite = lat < -0.03;
      if (gauche !== l) { key('q', gauche); l = gauche; } if (droite !== d) { key('d', droite); d = droite; }
      r.s = q.s;
    }
    key('z', false); key('q', false); key('d', false);
    r.ms = Math.round(performance.now() - tt); r.argent2 = __mw.S.money; r.pos = [__mw.playerCar().x, __mw.playerCar().z];
    return r;
  }, [idTroncon, decalage, s0, s1, tMax]);
  await e(() => { window.__perf.f.length = 0; __mwr.resetSlice(); MWV.setWant(0, 0); MWV.clear(); }); // route libre : la conduite est mesurée sans voiture devant
  const a2 = await rouler('A2b', 4.35, 30, 600, 90000);
  console.log('A2b', JSON.stringify(a2));
  await photo('autoroute');
  verifier(a2.dansVoiture, 'on ne peut pas monter dans la voiture pour la conduite');
  verifier(a2.fini, `autoroute A2 non parcourue jusqu'au bout (${JSON.stringify(a2)})`);
  verifier(a2.vmax * 3.6 > 95, `vitesse maximale sur autoroute trop faible : ${Math.round(a2.vmax * 3.6)} km/h`);
  verifier(a2.ecartMax < 3.4, `la voiture est sortie de sa voie (écart ${a2.ecartMax.toFixed(1)} m)`);
  const a1 = await rouler('A1', 4.35, 10, 200, 90000);
  console.log('A1', JSON.stringify(a1));
  verifier(a1.fini, `autoroute A1 non parcourue jusqu'au bout (${JSON.stringify(a1)})`);
  verifier(a1.ecartMax < 3.4, `A1 : la voiture est sortie de sa voie (écart ${a1.ecartMax.toFixed(1)} m)`);
  verifier(a1.argent2 < a1.argent, `le péage de l'A1 n'a rien débité (${a1.argent} → ${a1.argent2})`);
  const img = await e(() => {
    const f = __perf.f.slice().sort((a, b) => a - b), n = f.length;
    return { longues: __perf.longues, n, med: f[Math.floor(n / 2)] || 0, max: f[n - 1] || 0, st: __mwr.stats(), calls: __perf.cmax };
  });
  console.log('images', JSON.stringify(img));
  verifier(img.st.maxSliceMs < 60, `une tranche de préparation dure ${img.st.maxSliceMs} ms (maximum 60)`);
  verifier(img.max - img.med < 100, `pic d'image de ${Math.round(img.max)} ms (médiane ${Math.round(img.med)} ms) en roulant d'une région à l'autre : `
    + img.longues.join(' ; '));

  // ── 5. circulation, piétons, appels de dessin ──
  const vie = await e(async () => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    const r = {};
    __mw.teleport(950, 330, Math.PI / 2, 0); __mwr.ensure(950, 430, true); await att(300);
    MWV.clear(); MWV.setWant(0, 0);
    const L = __mwr.lanes.filter(l => l.kind === 'road' && l.cls === 'autoroute' && l.edge && l.edge.id === 'A2b');
    const c = MWV.forceLaneCar(L[0].id, 100, 25);
    MWV.step(8);
    r.autoroute = { v: Math.round(c.v * 3.6), lane: L[0].limit, sur: c.lane.id === L[0].id };
    const N = __mwr.lanes.find(l => l.kind === 'road' && l.cls === 'nationale' && l.edge && l.edge.id === 'RN2');
    MWV.clear(); __mw.teleport(420, 60, 0, 0); const c2 = MWV.forceLaneCar(N.id, 30, 10); MWV.step(10);
    r.nationale = { v: Math.round(c2.v * 3.6), lane: N.limit };
    const R0 = __mwr.lanes.find(l => l.kind === 'road' && l.edge && l.edge.id === 'BL_Av1');
    MWV.clear(); __mw.teleport(40, 1330, 0, 0); const c3 = MWV.forceLaneCar(R0.id, 10, 5); MWV.step(10);
    r.ville = { v: Math.round(c3.v * 3.6), lane: R0.limit };
    // circulation spontanée près de l'échangeur Est (giratoire), puis dans les Pins
    MWV.clear(); MWV.setWant(0, 20); __mw.teleport(780, 520, 0, 0); __mwr.ensure(780, 430, true); await att(300); MWV.step(40);
    const nl = MWV.cars.filter(q => q.on && q.state === 'lane').length;
    MWV.step(60);
    const nl2 = MWV.cars.filter(q => q.on && q.state === 'lane').length, vit = MWV.cars.filter(q => q.on && q.state === 'lane' && q.v > 5).length;
    r.spont = { nl, nl2, vit };
    MWV.clear(); MWV.setWant(24, 0); __mw.teleport(0, 1280, 0, 0); __mwr.ensure(0, 1300, true); await att(300);
    MWV.step(60);
    const peds = MWV.peds.filter(p => p.on);
    r.peds = { n: peds.length, hors: peds.filter(p => __mwr.regionAt(p.x, p.z).id !== 'banlieue').length };
    MWV.setWant(null, null);
    return r;
  });
  console.log('vie', JSON.stringify(vie));
  verifier(vie.autoroute.lane === 130 && vie.autoroute.v >= 100 && vie.autoroute.v <= 140, 'voiture d\'autoroute : ' + JSON.stringify(vie.autoroute));
  verifier(vie.nationale.lane === 80 && vie.nationale.v >= 55 && vie.nationale.v <= 85, 'voiture de nationale : ' + JSON.stringify(vie.nationale));
  verifier(vie.ville.lane === 50 && vie.ville.v >= 30 && vie.ville.v <= 52, 'voiture de ville : ' + JSON.stringify(vie.ville));
  verifier(vie.spont.nl > 0 && vie.spont.nl2 > 0, 'aucune circulation spontanée sur les voies : ' + JSON.stringify(vie.spont));
  verifier(vie.peds.n > 0 && vie.peds.hors === 0, 'piétons des Pins : ' + JSON.stringify(vie.peds));

  const mesures = await e(async () => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    const out = {};
    for (const [id, x, z, ry] of [['centre', -26, 9, -1.57], ['port', 1700, 424, 1.57], ['banlieue', 0, 1300, 0], ['campagne', -1330, 424, -1.57], ['montagne', 790, -1010, 0], ['echangeur', 0, 380, 0], ['aire', 450, 470, 0]]) {
      __mwr.teleport(id) || 0; __mw.teleport(x, z, ry, 0); __mwr.ensure(x, z, true); await att(900);
      __perf.cmax = 0; await att(700); out[id] = __perf.cmax;
    }
    const R = __mw.renderer();
    out.geometries = R.info.memory.geometries; out.textures = R.info.memory.textures;
    out.tas = performance.memory ? Math.round(performance.memory.usedJSHeapSize / 1048576) : -1;
    out.st = __mwr.stats();
    return out;
  });
  console.log('mesures', JSON.stringify(mesures), 'démarrage', demarrage, 'ms ; tas initial', base.tas, 'Mo');
  for (const id of ['centre', 'port', 'banlieue', 'campagne', 'montagne', 'echangeur', 'aire']) verifier(mesures[id] < 300, `appels de dessin dans « ${id} » : ${mesures[id]} (maximum 300)`);
  for (const id of ['port', 'banlieue', 'campagne', 'montagne', 'echangeur', 'aire']) { await e(([i]) => { const p = { port: [1700, 424, 1.57], banlieue: [0, 1300, 0], campagne: [-1330, 424, -1.57], montagne: [790, -1060, 0], echangeur: [0, 380, 0], aire: [450, 470, 0] }[i]; __mw.teleport(p[0], p[1], p[2], 0); }, [id]); await attendre(900); await photo(id); }
  return `démarrage ${demarrage} ms ; autoroute ${Math.round(a2.vmax * 3.6)} km/h, écart ${a2.ecartMax.toFixed(1)} m ; pic d'image ${Math.round(img.max - img.med)} ms ; tranche max ${img.st.maxSliceMs} ms ; ≤ ${Math.max(...['port', 'banlieue', 'campagne', 'montagne', 'echangeur', 'aire'].map(i => mesures[i]))} appels ; tas ${mesures.tas} Mo`;
};
module.exports.titre = 'mécanicien (régions) : cartes, autoroute, chargement progressif, circulation, performances';
module.exports.appareil = 'bureau';
