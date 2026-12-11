'use strict';
const { attendre, verifier, attendreCondition } = require('../outils.js');

// Mode Mécanicien (tourner et accélérer en même temps ; « la voiture ne braque pas ») : sur téléphone en paysage.
// 1 bis. Golf IV de départ au clavier : rayon maximal à 10, 30, 50 et 80 km/h, roues qui braquent en 0,2 s, demi-tour à 50 km/h,
//    coup de volant franc à 130 km/h sans tête-à-queue.
// 1. physique : 206 HDi 70 de série, Golf 7 et propulsion, pied au plancher et volant à fond, depuis 0, 20 et 50 km/h :
//    la voiture démarre toujours (avant : une traction braquée à fond restait sur place), prend de la vitesse et tourne ;
//    l'anti-patinage ne coûte presque rien quand les pneus tiennent ; rayon de braquage au pas réaliste (5 à 5,6 m) ;
// 2. tactile : pédales d'accélérateur et de frein au volant, multi-touch avec le joystick (deux doigts suivis séparément) ;
// 3. clavier (Z + Q) et manette (stick + gâchette, manette factice) depuis l'arrêt, avec la voiture de départ.
// Captures dans BEA_CAPTURES (sinon le dossier temporaire).
const os = require('os');
const path = require('path');
const DOSSIER = process.env.BEA_CAPTURES || os.tmpdir();

module.exports = async function mecaVirageTactile(page, env, contexte) {
  await page.goto(env.url);
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 20000 });
  await page.tap('#hMeca');
  await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwphys && window.__mwcmd, null, { timeout: 60000 });
  await attendre(800);
  const e = (f, a) => page.evaluate(f, a);

  // 1. tableau vitesse / cap, pied au plancher, volant à fond (clavier)
  const tableau = await e(() => {
    const P = __mwphys;
    const ligne = (id, v0, aides, volant = 1) => {
      const p = P.specModele(id);
      const s = P.state(0, 0, 0);
      s.u = v0 / 3.6;
      const points = [];
      let vMin = s.u;
      for (let i = 1; i <= 400; i++) {
        P.step(s, p, { gaz: 1, volant, frein: false, aides }, 0.01);
        vMin = Math.min(vMin, s.u);
        if (i % 100 === 0) points.push({ kmh: s.u * 3.6, cap: Math.abs(s.ry) * 180 / Math.PI });
      }
      return { id, v0, points, vMin: vMin * 3.6 };
    };
    const lignes = [];
    for (const id of ['p206', 'golf7', 'bmw320d']) {
      for (const v0 of [0, 20, 50]) lignes.push(ligne(id, v0, true));
    }
    /* l'anti-patinage : comparé sans aides au demi-volant (les pneus ont de la marge : l'aide ne doit presque rien coûter),
       et volant à fond (sans aides, la traction part tout droit en sous-virage : plus vite, mais elle tourne moins) */
    const sansAides = ligne('p206', 0, false);
    const demiAvec = ligne('p206', 0, true, 0.5);
    const demiSans = ligne('p206', 0, false, 0.5);
    const rayons = {};
    for (const id of ['p206', 'golf7', 'bmw320d']) rayons[id] = P.simulerRayon(P.specModele(id), 5 / 3.6);
    return { lignes, sansAides, demiAvec, demiSans, rayons };
  });
  for (const l of tableau.lignes) {
    const fin = l.points[3];
    const texte = l.points.map((q, i) => `${i + 1} s : ${q.kmh.toFixed(0)} km/h ${q.cap.toFixed(0)}°`).join(', ');
    verifier(l.vMin > l.v0 - 1.5 && fin.kmh > l.v0 + (l.v0 >= 50 ? 8 : 12) && fin.cap > 90,
      `${l.id} depuis ${l.v0} km/h, pied au plancher et volant à fond : ${texte} (la voiture doit accélérer et tourner)`);
  }
  const demiA = tableau.demiAvec.points[3];
  const demiS = tableau.demiSans.points[3];
  verifier(demiA.kmh > demiS.kmh * 0.92,
    `l'anti-patinage coupe trop la 206 au demi-volant (${demiA.kmh.toFixed(0)} km/h contre ${demiS.kmh.toFixed(0)} sans aides)`);
  const fondA = tableau.lignes[0].points[3];
  const fondS = tableau.sansAides.points[3];
  verifier(fondA.cap > fondS.cap && fondA.kmh > 25,
    `volant à fond, la 206 aidée doit accélérer et tourner plus que sans aides (${fondA.kmh.toFixed(0)} km/h ${fondA.cap.toFixed(0)}° contre ` +
    `${fondS.kmh.toFixed(0)} km/h ${fondS.cap.toFixed(0)}°)`);
  for (const [id, r] of Object.entries(tableau.rayons)) {
    verifier(r > 4.8 && r < 5.9, `${id} : rayon de braquage au pas ${r.toFixed(2)} m (attendu 5 à 5,6 m environ)`);
  }

  // 1 bis. braquage franc au clavier (plainte « la voiture ne braque pas ») : Golf IV de départ, vitesse tenue, volant à fond
  const braquage = await e(() => {
    const P = __mwphys;
    const p = P.specModele('golf4');
    const tenir = (kmh) => {
      const s = P.state(0, 0, 0);
      s.u = kmh / 3.6;
      let t = 0;
      let demi = null;
      let t90 = null;
      const angles = [];
      while (t < 25) {
        const gaz = s.u < kmh / 3.6 ? 1 : s.u > kmh / 3.6 + 0.3 ? -0.15 : 0.2;
        P.step(s, p, { gaz, volant: -1, frein: false, aides: true }, 0.01);
        t += 0.01;
        angles.push([t, Math.abs(s.steer)]);
        if (demi == null && Math.abs(s.ry) >= Math.PI) demi = t;
        if (demi != null && t > demi + 0.5) break;
      }
      const fin = angles[angles.length - 1][1];
      t90 = angles.find((q) => q[1] >= 0.9 * fin)[0];
      const v = Math.hypot(s.u, s.w);
      return { kmh, rayon: v / Math.abs(s.r), g: v * Math.abs(s.r) / 9.81, demi, t90 };
    };
    /* coup de volant franc à 130 km/h (gauche 0,6 s, droite 0,6 s, puis lâché) : la voiture se rattrape seule */
    const coup = (() => {
      const s = P.state(0, 0, 0);
      s.u = 130 / 3.6;
      let wMax = 0;
      for (let t = 0; t < 6; t += 0.01) {
        P.step(s, p, { gaz: 0.5, volant: t < 0.6 ? -1 : t < 1.2 ? 1 : 0, frein: false, aides: true }, 0.01);
        wMax = Math.max(wMax, Math.abs(s.w));
      }
      return { wMax, rFinal: Math.abs(s.r) };
    })();
    return { mesures: [10, 30, 50, 80].map(tenir), coup };
  });
  const RAYON_MAXI = { 10: 5.6, 30: 11, 50: 28, 80: 75 };
  for (const m of braquage.mesures) {
    verifier(m.rayon <= RAYON_MAXI[m.kmh], `Golf IV à ${m.kmh} km/h, volant à fond : rayon ${m.rayon.toFixed(1)} m (au plus ${RAYON_MAXI[m.kmh]} m attendu)`);
    verifier(m.t90 <= 0.2, `Golf IV à ${m.kmh} km/h : les roues mettent ${m.t90.toFixed(2)} s à braquer (0,2 s au plus)`);
  }
  const m50 = braquage.mesures[2];
  verifier(m50.demi && m50.demi <= 6.5, `Golf IV : demi-tour à 50 km/h en ${m50.demi ? m50.demi.toFixed(1) : '> 25'} s (6,5 s au plus)`);
  verifier(braquage.coup.wMax < 3 && braquage.coup.rFinal < 0.05,
    `coup de volant à 130 km/h : dérive ${braquage.coup.wMax.toFixed(1)} m/s, lacet final ${braquage.coup.rFinal.toFixed(2)} rad/s ` +
    '(la voiture doit se rattraper)');

  // en jeu : la voiture de départ posée dans un grand champ de Valcombe (braquée à fond, elle décrit un cercle de 10 à 30 m)
  await e(() => {
    __mwvie.setWant(0, 0);
    __mwvie.clear();
    if (window.__mwt) __mwt.hasard = false;
    if (window.__mwdep) __mwdep.hasard = false;
  });
  const CHAMP = [-1255, 265];
  const poser = () => e((champ) => {
    const c = __mw.S.car;
    c.x = champ[0];
    c.z = champ[1];
    c.ry = 0;
    __mw.teleport(champ[0], champ[1], 0, 0);
  }, CHAMP);
  await e((champ) => { __mw.teleport(champ[0] - 2.5, champ[1], 0, 0); if (__mwr.ensure) __mwr.ensure(champ[0], champ[1], true); }, CHAMP);
  await attendre(1500);
  const libre = await e((champ) => {
    for (let a = 0; a < 24; a++) {
      for (const r of [0, 8, 16, 26]) {
        if (__mw.carHits(champ[0] + Math.cos(a * Math.PI / 12) * r, champ[1] + Math.sin(a * Math.PI / 12) * r, 0)) return false;
      }
    }
    return true;
  }, CHAMP);
  verifier(libre, 'le champ d\'essai de Valcombe n\'est plus dégagé (un obstacle à moins de 26 m)');
  await poser();
  await page.tap('#mwBtnF');
  await attendreCondition(page, () => __mw.player().inCar, 'on ne monte pas dans la voiture au tactile', 8000);
  const pedales = await e(() => {
    const g = document.querySelector('.mw-pedale.gaz');
    const f = document.querySelector('.mw-pedale.frein');
    const vis = (el) => el && el.getBoundingClientRect().width > 20 && getComputedStyle(el.parentNode).display !== 'none';
    return { gaz: vis(g), frein: vis(f) };
  });
  verifier(pedales.gaz && pedales.frein, `pas de pédales tactiles au volant (${JSON.stringify(pedales)})`);

  /* mesure : vitesse et cap après 3 s, à partir de l'arrêt */
  const mesurer = async (agir, relacher) => {
    await poser();
    await attendre(300);
    const depart = await e(() => __mw.playerCar().ry);
    await agir();
    await attendre(3000);
    const r = await e((ry0) => ({
      kmh: Math.abs(__mw.playerCar().speed) * 3.6,
      cap: Math.abs(Math.atan2(Math.sin(__mw.playerCar().ry - ry0), Math.cos(__mw.playerCar().ry - ry0))) * 180 / Math.PI,
    }), depart);
    await relacher();
    await e(() => { __mw.teleport(__mw.S.car.x, __mw.S.car.z, __mw.S.car.ry, 0); });
    return r;
  };

  // 2. tactile : deux doigts (joystick à fond à gauche + pédale d'accélérateur), envoyés comme de vrais appuis multi-touch
  const cdp = await page.context().newCDPSession(page);
  const boite = (sel) => e((s) => { const b = document.querySelector(s).getBoundingClientRect(); return [b.x, b.y, b.width, b.height]; }, sel);
  const j = await boite('#mwJoy');
  const g = await boite('.mw-pedale.gaz');
  const doigts = [{ x: j[0] + j[2] * 0.02, y: j[1] + j[3] / 2, id: 1 }, { x: g[0] + g[2] / 2, y: g[1] + g[3] / 2, id: 2 }];
  const tactile = await mesurer(async () => {
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: doigts });
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: doigts });
  }, async () => {
    await page.screenshot({ path: path.join(DOSSIER, '52-virage-tactile.png') });
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  });
  verifier(tactile.kmh > 20 && tactile.cap > 30,
    `au tactile, joystick à fond + pédale : ${tactile.kmh.toFixed(0)} km/h et ${tactile.cap.toFixed(0)}° après 3 s (accélérer ET tourner)`);
  const relache = await e(() => __mwcmd.etat().pedales);
  verifier(!relache.gaz && !relache.frein, `la pédale reste enfoncée après avoir levé le doigt (${JSON.stringify(relache)})`);

  // 3. clavier Z + Q depuis l'arrêt
  const clavier = await mesurer(async () => {
    await page.keyboard.down('z');
    await page.keyboard.down('q');
  }, async () => {
    await page.keyboard.up('q');
    await page.keyboard.up('z');
  });
  verifier(clavier.kmh > 15 && clavier.cap > 25, `au clavier Z + Q depuis l'arrêt : ${clavier.kmh.toFixed(0)} km/h et ${clavier.cap.toFixed(0)}° après 3 s`);

  // 4. manette (factice) : stick gauche à fond, gâchette droite
  const boutons = Array.from({ length: 16 }, (_, i) => ({ value: i === 7 ? 1 : 0, pressed: i === 7 }));
  const manette = await mesurer(
    () => e((b) => __mwcmd.manetteTest({ id: 'manette de test', connected: true, axes: [-1, 0, 0, 0], buttons: b }), boutons),
    () => e(() => __mwcmd.manetteTest(null)),
  );
  verifier(manette.kmh > 20 && manette.cap > 30,
    `à la manette, stick à fond + gâchette : ${manette.kmh.toFixed(0)} km/h et ${manette.cap.toFixed(0)}° après 3 s`);

  const t206 = tableau.lignes[0].points.map((q) => `${q.kmh.toFixed(0)} km/h ${q.cap.toFixed(0)}°`).join(' → ');
  const rayons = braquage.mesures.map((m) => `${m.kmh} km/h ${m.rayon.toFixed(1)} m`).join(', ');
  return `Golf IV volant à fond : ${rayons}, demi-tour à 50 km/h en ${m50.demi.toFixed(1)} s ; ` +
    `206 depuis l'arrêt, braquée : ${t206} ; rayon au pas ${tableau.rayons.p206.toFixed(1)} m ; en jeu après 3 s : tactile ` +
    `${tactile.kmh.toFixed(0)} km/h ${tactile.cap.toFixed(0)}°, clavier ${clavier.kmh.toFixed(0)} km/h ${clavier.cap.toFixed(0)}°, ` +
    `manette ${manette.kmh.toFixed(0)} km/h ${manette.cap.toFixed(0)}°`;
};
module.exports.titre = 'mécanicien (tourner en accélérant) : départ arrêté braqué, petite motorisation, tactile multi-touch, clavier, manette';
module.exports.appareil = 'iPhone 13 landscape';
