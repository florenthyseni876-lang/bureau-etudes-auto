'use strict';
const { attendre, attendreVisible, cliquer, verifier, attendreCondition } = require('../outils.js');

// Mode Mécanicien (performances et sensation de vitesse) :
// 1. chaque voiture sort ses chevaux : 0 à 100 km/h et vitesse maxi proches des chiffres constructeur (citadine, berline diesel,
//    sportive propulsion, 4×4, électrique), la fiche de la concession affiche la même valeur que la physique, la préparation améliore ;
// 2. en jeu, au clavier : la boîte passe les rapports, le compte-tours et le compteur s'affichent, le son suit le régime,
//    le champ de vision s'élargit et les lignes de vitesse apparaissent, la touche C change de vue ;
// 3. après une préparation, on accélère en braquant (le blocage signalé par le joueur).
// Captures dans BEA_CAPTURES (sinon le dossier temporaire).
const os = require('os');
const path = require('path');
const DOSSIER = process.env.BEA_CAPTURES || os.tmpdir();

/* chiffres constructeur : [0 à 100 km/h (s), vitesse maxi (km/h)] */
const REFERENCES = {
  clio4: { nom: 'citadine Clio IV dCi 90', ref: [11.7, 178] },
  golf7: { nom: 'berline diesel Golf VII TDI 105', ref: [10.7, 192] },
  m3g80: { nom: 'sportive propulsion M3 (480 ch)', ref: [4.2, 250] },
  xc60: { nom: '4×4 XC60 D4 AWD', ref: [8.4, 210] },
  zoe: { nom: 'électrique Zoé R135', ref: [9.5, 140] },
};
const PREPA = { p: { ecu: 'ecu2', adm: 'adm2', exh: 'exh2', tyres: 'tyr2', lsd: 'lsd', light: 'lt2', susp: 'sus1' }, h: 0, stiff: 0.5 };

module.exports = async function mecaPerformances(page, env) {
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  const pret = () => window.__mw && window.__mw.S && window.__mwphys && window.__mwvit && window.__mwson && window.__mwcock;
  await page.waitForFunction(pret, null, { timeout: 15000 });
  await attendre(800);
  const e = (f, a) => page.evaluate(f, a);
  const capturer = (nom) => page.screenshot({ path: path.join(DOSSIER, `52-performances-${nom}.png`) });

  // 1. 0 à 100 et vitesse maxi, de série et préparées
  const perf = await e(([ids, prepa]) => ids.map((id) => {
    const p = __mwphys.performances(__mwphys.specModele(id));
    const serie = MWTUNE.stats(id, { p: {}, h: 0, stiff: 0.5 });
    const prep = MWTUNE.stats(id, prepa);
    return { id, t100: p.t100, vmax: p.vmax, fiche: MWDEAL.fiche(id).zeroCent, serie: serie.t100, prepa: prep.t100, vPrepa: prep.vmax };
  }), [Object.keys(REFERENCES), PREPA]);
  const lignes = [];
  for (const r of perf) {
    const [t, v] = REFERENCES[r.id].ref;
    const nom = REFERENCES[r.id].nom;
    verifier(Math.abs(r.t100 / t - 1) <= 0.18, `${nom} : 0 à 100 km/h en ${r.t100.toFixed(1)} s, constructeur ${t} s (écart de plus de 18 %)`);
    verifier(Math.abs(r.vmax / v - 1) <= 0.08, `${nom} : vitesse maxi ${r.vmax.toFixed(0)} km/h, constructeur ${v} km/h (écart de plus de 8 %)`);
    verifier(r.fiche === (Math.round(r.t100 * 10) / 10).toString().replace('.', ','),
      `${nom} : la fiche de la concession (${r.fiche} s) ne correspond pas à la conduite (${r.t100.toFixed(1)} s)`);
    if (r.id !== 'zoe') {
      verifier(r.prepa < r.serie * 0.92, `${nom} : la préparation n'améliore pas le 0 à 100 (${r.serie} s → ${r.prepa} s)`);
    }
    lignes.push(`${r.id} ${r.t100.toFixed(1)} s (${t}) ${r.vmax.toFixed(0)} km/h (${v})`);
  }

  // 2. en jeu : monter dans la voiture, la poser sur l'autoroute A2 (longue ligne droite), pied au plancher
  await e(() => {
    __mwvie.setWant(0, 0);
    __mwvie.clear();
    if (window.__mwt) __mwt.hasard = false;
    if (window.__mwdep) __mwdep.hasard = false;
    localStorage.setItem('bea.meca.vue', 'poursuite');
  });
  const poserSurA2 = () => e(() => {
    const P = __mwr.roads.find((q) => q.id === 'A2b').P;
    const pos = P.pos(60, 4.35);
    const t = P.tan(60);
    const c = __mw.S.car;
    c.x = pos[0];
    c.z = pos[1];
    c.ry = Math.atan2(t[0], t[1]);
    __mw.teleport(pos[0], pos[1], c.ry, 0);
  });
  await poserSurA2();
  await page.keyboard.press('f');
  await attendreCondition(page, () => __mw.player().inCar, 'on ne monte pas dans la voiture', 8000);
  await poserSurA2();
  const arret = await e(() => ({ fov: __mwvit.etat().fov, compteurs: !!document.querySelector('.mw-compteurs:not([hidden])') }));
  await e(() => {
    window.__suivi = { rapports: new Set(), rpmMax: 0, fMin: 1e9, fMax: 0 };
    window.__offSuivi = __mw.on('tick', () => {
      const d = __mw.carDyn();
      const s = __mwson.etat();
      __suivi.rapports.add(d.rapport);
      __suivi.rpmMax = Math.max(__suivi.rpmMax, d.rpm);
      if (s.actif && s.frequence > 0) {
        __suivi.fMin = Math.min(__suivi.fMin, s.frequence);
        __suivi.fMax = Math.max(__suivi.fMax, s.frequence);
      }
    });
  });
  await page.keyboard.down('z');
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) * 3.6 > 105, "la voiture n'atteint pas 105 km/h sur l'autoroute", 60000);
  await attendre(600);
  await capturer('1-poursuite-vite');
  const vite = await e(() => {
    __offSuivi();
    return {
      vit: __mwvit.etat(), son: __mwson.etat(), kmh: Math.abs(__mw.playerCar().speed) * 3.6,
      rapports: [...__suivi.rapports].sort(), fMin: __suivi.fMin, fMax: __suivi.fMax,
    };
  });
  verifier(arret.compteurs, "le compte-tours et le compteur ne s'affichent pas au volant");
  verifier(vite.rapports.filter((k) => k >= 1).length >= 3, `la boîte ne passe pas les rapports (rapports vus : ${vite.rapports.join(', ')})`);
  verifier(vite.son.actif && vite.fMax > vite.fMin * 2, `le son du moteur ne suit pas le régime (${vite.fMin.toFixed(0)} à ${vite.fMax.toFixed(0)} Hz)`);
  verifier(vite.son.vent > 0.01, `aucun bruit de vent à ${vite.kmh.toFixed(0)} km/h`);
  verifier(vite.vit.fov > arret.fov + 6, `le champ de vision ne s'élargit pas avec la vitesse (${arret.fov.toFixed(0)}° → ${vite.vit.fov.toFixed(0)}°)`);
  verifier(vite.vit.lignes > 0.05, `pas de lignes de vitesse à ${vite.kmh.toFixed(0)} km/h (${vite.vit.lignes.toFixed(2)})`);
  verifier(vite.vit.distance > 7, `la caméra ne recule pas avec la vitesse (${vite.vit.distance.toFixed(1)} m)`);
  // la touche C change de vue : capot, cockpit, puis retour à la poursuite
  await page.keyboard.press('c');
  await attendre(300);
  await capturer('2-capot');
  const vueCapot = await e(() => __mwvit.vue());
  await page.keyboard.press('c');
  await attendre(300);
  await capturer('3-cockpit');
  const vueCockpit = await e(() => ({
    vue: __mwvit.vue(), carriere: !!document.querySelector('#mwPw:not([hidden])'), habitacle: __mwcock.etat(),
    bulles: document.querySelectorAll('.mw-t[data-cle="vue"]').length,
  }));
  await page.keyboard.press('c');
  await attendre(200);
  const retour = await e(() => ({
    vue: __mwvit.vue(), habitacle: __mwcock.etat().visible,
    caisse: __mw.playerCar().mesh.children.some((o) => o.isMesh && o.visible && o.name !== 'cockpit'),
  }));
  verifier(vueCapot === 'capot' && vueCockpit.vue === 'cockpit' && !vueCockpit.carriere && retour.vue === 'poursuite',
    `la touche C ne fait pas défiler les vues (${vueCapot}, ${vueCockpit.vue}, ${retour.vue})`);
  verifier(vueCockpit.habitacle.visible && vueCockpit.habitacle.cachees > 0 && vueCockpit.habitacle.sommets > 500,
    `la vue cockpit n'a pas d'habitacle dessiné (${JSON.stringify(vueCockpit.habitacle)})`);
  verifier(!retour.habitacle && retour.caisse, "en quittant la vue cockpit, la caisse de la voiture n'est pas rendue");
  verifier(vueCockpit.bulles === 1, `les bulles « Vue … » s'empilent (${vueCockpit.bulles} à l'écran)`);
  await page.keyboard.up('z');
  await page.keyboard.down('s');
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) < 1, 'la voiture ne freine pas', 30000);
  await page.keyboard.up('s');

  // 3. après préparation : pied au plancher, puis on braque ; la voiture doit continuer d'accélérer et tourner
  await e(() => {
    Object.assign(__mw.S.xp, { preparation: 900 });
    __mw.S.money = 1e6;
    for (const id of ['adm2', 'exh2', 'ecu2', 'tyr2', 'lt2', 'clt1', 'lsd', 'sus1', 'arb2', 'brk2', 'gear']) {
      __mwt.install({ k: 'part', id }, { zone: 'tune1' });
    }
  });
  // on mesure l'adhérence, pas les obstacles : l'essai a lieu dans un grand champ dégagé de Valcombe (sur l'autoroute, le virage
  // mène la voiture dans la glissière du terre-plein central) ; départ au bord ouest du champ, vers l'est
  await e(() => { __mw.teleport(-1285, 262.5, 0, 0); if (__mwr.ensure) __mwr.ensure(-1255, 265, true); });
  await attendre(1500);
  await e(() => { const c = __mw.S.car; Object.assign(c, { x: -1285, z: 265, ry: Math.PI / 2 }); __mw.teleport(-1285, 265, Math.PI / 2, 0); });
  await page.keyboard.down('z');
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) * 3.6 > 40, "la voiture préparée n'accélère pas", 30000);
  const avant = await e(() => ({ v: Math.abs(__mw.playerCar().speed) * 3.6, ry: __mw.playerCar().ry }));
  await page.keyboard.down('q');
  await attendre(1800);
  const apres = await e(() => ({ v: Math.abs(__mw.playerCar().speed) * 3.6, ry: __mw.playerCar().ry }));
  await page.keyboard.up('q');
  await page.keyboard.up('z');
  const cap = Math.abs(Math.atan2(Math.sin(apres.ry - avant.ry), Math.cos(apres.ry - avant.ry))) * 180 / Math.PI;
  verifier(apres.v > avant.v + 5 && cap > 25,
    `après préparation, on ne peut pas accélérer en braquant (${avant.v.toFixed(0)} → ${apres.v.toFixed(0)} km/h, cap ${cap.toFixed(0)}°)`);
  return `${lignes.join(' ; ')} ; en jeu : rapports ${vite.rapports.join('-')}, champ ${arret.fov.toFixed(0)}° → ${vite.vit.fov.toFixed(0)}°, ` +
    `préparée en virage ${avant.v.toFixed(0)} → ${apres.v.toFixed(0)} km/h (cap ${cap.toFixed(0)}°)`;
};
module.exports.titre = 'mécanicien (performances) : 0 à 100 et vitesse maxi réels, boîte, compteurs, son, vues, accélérer en virage préparé';
module.exports.appareil = 'bureau';
