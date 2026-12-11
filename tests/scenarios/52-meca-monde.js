'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');
const monde = require('../outils-monde.js');
const os = require('os');

// Mode Mécanicien (le monde : routes, circulation, colliders, décor). Toutes les régions sont d'abord construites (MWR.buildAll).
//  0. DÉMARRAGE PROGRESSIF : depuis le clic sur « Carrière de mécanicien », premier rendu jouable en moins de 3 s et aucune tâche longue de
//     100 ms ou plus pendant le chargement (le monde se construit par tranches derrière l'écran de chargement, js/40 et js/45).
//  1. SENS DE CIRCULATION : chaque voie des régions est à droite de l'axe dans son sens de marche, les sens uniques sont parcourus dans le
//     bon sens, les giratoires tournent dans le sens anti-horaire vu de dessus, les entrées de giratoire tournent à droite, les raccords
//     se suivent sans trou ; en ville (js/53), une voiture posée dans chaque rue et chaque sens roule à droite ; aux nœuds, les chaussées
//     se rejoignent (deux tronçons : bord à bord ; carrefour : marges couvertes par la placette).
//  2. AUCUN MUR INVISIBLE : chaque collider fixe (ville et toutes les unités des régions) est comparé à la géométrie visible au-dessus
//     du sol : il doit être couvert et ne pas déborder de ce qu'on voit (outils-monde.js : couverture, suspects).
//  3. ROUTES LIBRES : aucune voie (régions et centre-ville) ne touche un collider ; aucune géométrie visible (relief, rochers, falaises,
//     arbres, bâtiments) entre 0,3 et 4,2 m sur les chaussées.
//  4. EN VOITURE : un pilote qui presse les touches sort de la ville par la RN1 (entrée de ville au sud) et par la RN5 (au nord) sans être
//     arrêté ; sur l'autoroute, la voiture lancée vers la glissière est arrêtée par elle (glissières solides, colliders en segments).
//  5. LIMITES DU MONDE : la clôture du pourtour est à l'intérieur des limites (MW.setBounds) et porte ses colliders.
//  6. PERFORMANCE : moins de 300 appels de dessin aux entrées de ville, sur l'autoroute (pont, portique), dans la campagne entre les
//     régions et dans chaque région, en qualité basse et haute, circulation comprise.
// Les captures vont dans BEA_CAPTURES (sinon le dossier temporaire), jamais dans le dépôt.
module.exports = async function mecaMonde(page, env) {
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  // ── 0 : démarrage progressif (js/40) : mesure des tâches longues et du premier rendu à partir du clic ──
  await page.evaluate(() => {
    window.__longues = [];
    new PerformanceObserver(l => { for (const x of l.getEntries()) window.__longues.push([x.startTime, x.duration]); }).observe({ entryTypes: ['longtask'] });
    document.addEventListener('click', ev => { if (ev.target.closest && ev.target.closest('#hMeca') && !window.__t0) window.__t0 = performance.now(); }, true);
  });
  await cliquer(page, '#hMeca');
  await page.evaluate(() => {
    const R = __mw.renderer(), rr = R.render.bind(R);
    R.render = (s, c) => { rr(s, c); if (!window.__premier && __mw.S && __mw.isOpen()) window.__premier = performance.now(); };
  });
  await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwr && window.__mwvie && window.__premier, null, { timeout: 30000 });
  await attendre(1500);
  const e = (f, a) => page.evaluate(f, a);
  const dem = await e(() => {
    const t0 = window.__t0, fin = __mw.loadInfo.fin + 500;
    const pendant = window.__longues.filter(([d, l]) => d >= t0 && d + l <= fin);
    return { premier: Math.round(window.__premier - t0), max: Math.round(Math.max(0, ...pendant.map(x => x[1]))), n: pendant.length, info: __mw.loadInfo };
  });
  console.log('démarrage', JSON.stringify({ premier: dem.premier, max: dem.max, n: dem.n, ms: dem.info.ms, tranches: dem.info.tranches, maxTranche: dem.info.maxTranche }));
  verifier(dem.premier < 3000, `premier rendu jouable ${dem.premier} ms après le clic (maximum 3 000)`);
  verifier(dem.max < 100, `tâche longue de ${dem.max} ms pendant le chargement (maximum 100) ; étapes lentes : ${JSON.stringify(dem.info.longues)}`);
  await monde.installer(page);

  // ── 0 bis : la chaussée devant le studio est de l'asphalte dès l'arrivée (vue de départ, regard horizontal vers l'ouest) ──
  // Image affichée (copiée juste après le rendu), puis couleur de trois points de la Rue Principale : ni vert dominant (la dalle d'herbe du sol
  // passait devant la chaussée en vue rasante, sous les lignes blanches), en qualité de départ puis en qualité haute.
  const chaussee = await e(async () => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    __mw.S.min = 12 * 60; __mw.teleport(-26, 9, -Math.PI / 2, 0);
    const R = __mw.renderer(), rr = R.render, out = {};
    for (const q of [MWD.Q.level, 'haute']) {
      if (q !== MWD.Q.level) MWD.setQuality(q, false);
      await att(600);
      /* l'image réellement affichée : copiée dans une toile 2D juste après son rendu (le tampon de dessin est encore valide) */
      const img = await new Promise(res => {
        R.render = function (sc, cam) {
          rr.call(R, sc, cam); R.render = rr;
          const cv = R.domElement, c2 = document.createElement('canvas'); c2.width = cv.width; c2.height = cv.height;
          const x = c2.getContext('2d'); x.drawImage(cv, 0, 0);
          res({ x, w: cv.width, h: cv.height, cam: cam.clone() });
        };
      });
      const vert = [];
      for (const [px0, z] of [[-42, 3.2], [-50, -3.2], [-36, -4.4]]) {
        const v = new THREE.Vector3(px0, 0.06, z).project(img.cam);
        const px = Math.round((v.x + 1) / 2 * img.w), py = Math.round((1 - v.y) / 2 * img.h), b = img.x.getImageData(px, py, 1, 1).data;
        if (b[1] > b[0] + 15 && b[1] > b[2] + 15) vert.push(`(${px0}, ${z}) : ${b[0]},${b[1]},${b[2]}`);
      }
      out[q] = vert;
    }
    return out;
  });
  for (const q in chaussee) verifier(!chaussee[q].length, `chaussée verte (herbe) devant le studio en qualité ${q} : ${chaussee[q].join(' ; ')}`);

  // ── 1 à 3 et 5 : analyses statiques ──
  const r = await e(() => {
    MWV.setWant(0, 0); MWV.clear();
    __mwr.buildAll();
    const out = { sens: __monde.sens(), jonctions: __monde.jonctions() };
    /* ville : une voiture par rue et par sens, au milieu d'un pâté de maisons */
    out.ville = [];
    for (const o of [0, 1]) for (let ax = 0; ax < 3; ax++) for (const dir of [1, -1]) {
      MWV.clear();
      const c = MWV.forceCar(o, ax, dir, 75, 0), axe = [-150, 0, 150][ax];
      const ecart = o === 0 ? c.z - axe : c.x - axe;      /* vers le sud (rue est-ouest) ou vers l'est (rue nord-sud) */
      const aDroite = o === 0 ? ecart * dir > 0.5 : ecart * dir < -0.5;   /* vers l'est, la droite est au sud ; vers le sud, à l'ouest */
      if (!aDroite) out.ville.push((o ? 'rue nord-sud ' : 'rue est-ouest ') + axe + ' sens ' + dir + ' : écart ' + ecart.toFixed(1));
    }
    MWV.clear();
    __monde.grille();
    const murs = __monde.murs();
    out.nMurs = murs.length;
    out.nSeg = murs.filter(w => w.seg).length;
    out.suspects = __monde.suspects(__monde.couverture(murs));
    out.bloques = __monde.voiesBloquees(1.0, murs);
    out.obstacles = __monde.obstaclesSurRoutes();
    const W = __mwr.WORLD, b = MWRV.belt;
    out.bord = { dedans: b.x0 > W.x0 && b.x1 < W.x1 && b.z0 > W.z0 && b.z1 < W.z1, murs: murs.filter(w => (w._src || '').startsWith('bord-')).length };
    out.ponts = MWRD.ponts.length;
    out.cases = MWRD.cases.length;
    return out;
  });
  console.log('monde', JSON.stringify({ murs: r.nMurs, segments: r.nSeg, ponts: r.ponts, cases: r.cases, bord: r.bord }));
  verifier(!r.sens.length, 'sens de circulation : ' + r.sens.slice(0, 6).join(' ; '));
  verifier(!r.ville.length, 'circulation en ville à gauche : ' + r.ville.join(' ; '));
  verifier(!r.jonctions.length, 'chaussées qui ne se rejoignent pas : ' + r.jonctions.slice(0, 6).join(' ; '));
  verifier(!r.suspects.length, `${r.suspects.length} collider(s) sans géométrie visible ou plus grands qu'elle : ` + JSON.stringify(r.suspects.slice(0, 4)));
  verifier(!r.bloques.length, `${r.bloques.length} voie(s) bloquée(s) par un collider : ` + JSON.stringify(r.bloques.slice(0, 4)));
  verifier(!r.obstacles.length, `${r.obstacles.length} obstacle(s) visible(s) sur les chaussées : ` + JSON.stringify(r.obstacles.slice(0, 4)));
  verifier(r.nSeg > 1000, `glissières sans colliders (${r.nSeg} segments)`);
  verifier(r.bord.dedans && r.bord.murs >= 30, 'clôture du bord du monde : ' + JSON.stringify(r.bord));
  verifier(r.ponts >= 4 && r.cases >= 20, `décor des routes et des campagnes absent (${r.ponts} ponts, ${r.cases} cases de campagne)`);

  // ── 4 : en voiture ──
  // le pilote suit une ligne brisée en pressant Z, Q et D ; il échoue s'il reste bloqué (vitesse nulle) avant le bout
  const piloter = (pts, tMax) => e(async ([pts, tMax]) => {
    const att = ms => new Promise(res => setTimeout(res, ms));
    const P = MWRT.path(pts), key = (k, d) => window.dispatchEvent(new KeyboardEvent(d ? 'keydown' : 'keyup', { key: k }));
    const t = P.tan(0), cap = Math.atan2(t[0], t[1]);
    MWV.clear();
    const c = __mw.S.car;
    c.x = pts[0][0]; c.z = pts[0][1]; c.ry = cap;
    __mw.teleport(pts[0][0] - t[0] * 2, pts[0][1] - t[1] * 2, cap, 0);
    __mwr.ensure(pts[0][0], pts[0][1], true);
    if (!__mw.player().inCar) { key('f', true); key('f', false); await att(150); }
    const res = { dansVoiture: __mw.player().inCar, fini: false, arret: 0, s: 0 };
    key('z', true);
    let l = false, d = false;
    const t0 = performance.now();
    while (performance.now() - t0 < tMax) {
      await att(30);
      const pc = __mw.playerCar(), q = P.project(pc.x, pc.z);
      res.s = Math.max(res.s, q.s);
      if (q.s >= P.len - 2) { res.fini = true; break; }
      if (performance.now() - t0 > 2500 && Math.abs(pc.speed) < 0.3) { res.arret++; if (res.arret > 40) break; } else res.arret = 0;
      const la = P.pos(Math.min(P.len, q.s + 10 + Math.abs(pc.speed) * 0.6), 0), dx = la[0] - pc.x, dz = la[1] - pc.z;
      const lat = (dx * Math.cos(pc.ry) - dz * Math.sin(pc.ry)) / Math.hypot(dx, dz);
      const g = lat > 0.03, dr = lat < -0.03;
      if (g !== l) { key('q', g); l = g; } if (dr !== d) { key('d', dr); d = dr; }
    }
    key('z', false); key('q', false); key('d', false);
    res.pos = [Math.round(__mw.playerCar().x), Math.round(__mw.playerCar().z)];
    return res;
  }, [pts, tMax]);
  const rn1 = await piloter([[-3.2, 200], [-3.2, 290], [-1.7, 345], [-1.7, 380]], 60000);
  console.log('RN1', JSON.stringify(rn1));
  verifier(rn1.dansVoiture && rn1.fini, 'sortie de ville par la RN1 : la voiture n\'arrive pas au bout ' + JSON.stringify(rn1));
  const rn5 = await piloter([[3.2, -200], [3.2, -290], [1.7, -345], [1.7, -358]], 60000);
  console.log('RN5', JSON.stringify(rn5));
  verifier(rn5.fini, 'sortie de ville par la RN5 : la voiture n\'arrive pas au bout ' + JSON.stringify(rn5));
  // vers la glissière de droite de l'A2 (à 12,7 m de l'axe) : la voiture doit s'arrêter avant
  const gl = await e(async () => {
    const att = ms => new Promise(res => setTimeout(res, ms));
    const ed = __mwr.roads.find(q => q.id === 'A2b'), s0 = 200, p = ed.P.pos(s0, 7.8), t = ed.P.tan(s0);
    const cap = Math.atan2(t[0], t[1]) - 0.45;   /* vers la droite (sud) : la glissière */
    const c = __mw.S.car;
    c.x = p[0]; c.z = p[1]; c.ry = cap;
    __mw.teleport(p[0], p[1], cap, 0); __mwr.ensure(p[0], p[1], true); await att(300);
    if (!__mw.player().inCar) {
      window.dispatchEvent(new KeyboardEvent('keydown', { key: 'f' })); window.dispatchEvent(new KeyboardEvent('keyup', { key: 'f' }));
      await att(150);
    }
    window.dispatchEvent(new KeyboardEvent('keydown', { key: 'z' }));
    let omax = 0;
    for (let i = 0; i < 100; i++) { await att(30); const pc = __mw.playerCar(); omax = Math.max(omax, ed.P.project(pc.x, pc.z).o); }
    window.dispatchEvent(new KeyboardEvent('keyup', { key: 'z' }));
    return { omax: +omax.toFixed(2), actifs: __mw.walls.filter(w => w.seg).length };
  });
  console.log('glissière', JSON.stringify(gl));
  verifier(gl.actifs > 0 && gl.omax < 12.6, 'la glissière de l\'A2 n\'arrête pas la voiture ' + JSON.stringify(gl));

  // ── 6 : appels de dessin, circulation comprise ──
  const PTS = [['centre', -26, 9, -1.57], ['entree-sud', 0, 300, 3.14], ['entree-nord', 0, -300, 0], ['entree-est', 300, 0, -1.57],
    ['echangeur', 0, 380, 0], ['pont-A2', 300, 445, 1.57], ['portique-A4', 830, -100, 3.14], ['campagne-entre', -600, 220, -1.57],
    ['port', 1700, 424, 1.57], ['pins', 0, 1300, 0], ['valcombe', -1330, 424, -1.57], ['corniche', 790, -1060, 0], ['bord-du-monde', -1700, 900, -1.57]];
  const appels = {};
  for (const q of ['basse', 'haute']) {
    await e(() => MWV.setWant(null, null));
    appels[q] = await e(([P, q]) => __monde.appels(P, q), [PTS, q]);
  }
  console.log('appels', JSON.stringify(appels));
  for (const q in appels) for (const k in appels[q]) verifier(appels[q][k] < 300, `appels de dessin « ${k} » en qualité ${q} : ${appels[q][k]} (maximum 300)`);

  await monde.captures(page, process.env.BEA_CAPTURES || os.tmpdir(), 'monde-', attendre);
  const max = Math.max(...Object.values(appels.haute));
  return `démarrage ${dem.premier} ms (tâche max ${dem.max} ms) ; ${r.nMurs} colliders couverts (${r.nSeg} segments) ; aucune voie bloquée ni obstacle ; sorties RN1 et RN5 ; glissière ${gl.omax} m ; ≤ ${max} appels`;
};
module.exports.titre = 'mécanicien (monde) : sens de circulation, murs invisibles, obstacles, raccords, glissières, performances';
module.exports.appareil = 'bureau';
