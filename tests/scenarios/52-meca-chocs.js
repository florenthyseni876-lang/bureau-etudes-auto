'use strict';
const { attendre, attendreVisible, cliquer, verifier, attendreCondition } = require('../outils.js');

// Mode Mécanicien (chocs entre véhicules, js/40p) : les autres voitures ne sont plus des obstacles fixes.
// 1. le joueur pousse une citadine arrêtée de la circulation (js/53) : elle avance, glisse, s'arrête, puis son conducteur repart ;
// 2. il tape un utilitaire lourd : celui-ci bouge moins et la voiture du joueur est davantage freinée ;
// 3. un choc décentré fait tourner la voiture percutée ; un choc fort arrête son conducteur pour de bon ;
// 4. les voitures de police (js/62) et la voiture en panne (js/63) sont inscrites comme véhicules poussables.
const os = require('os');
const path = require('path');
const DOSSIER = process.env.BEA_CAPTURES || os.tmpdir();

module.exports = async function mecaChocs(page, env) {
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwphys && window.__mwvie, null, { timeout: 15000 });
  await attendre(800);
  const e = (f, a) => page.evaluate(f, a);

  // 1. la citadine la plus légère de la circulation, arrêtée sur sa voie ; le joueur arrive derrière elle
  await e(() => {
    if (window.__mwt) __mwt.hasard = false;
    if (window.__mwdep) __mwdep.hasard = false;
    const c = __mw.S.car;
    Object.assign(c, { x: -216, z: 3.2, ry: Math.PI / 2 });
    __mw.teleport(-216, 1.0, 0, 0);
  });
  await page.keyboard.press('f');
  await attendreCondition(page, () => __mw.player().inCar, 'on ne monte pas dans la voiture', 8000);
  const legere = await e(() => {
    __mwvie.setWant(0, 0);
    const masses = __mwvie.fleet().map((f) => MWCARS.get(f.id).mass);
    const cible = Math.min(...masses);
    for (let i = 0; i < 200; i++) {
      __mwvie.clear();
      const c = __mwvie.forceCar(0, 1, 1, -200, 0);
      if (c && c.model.mass === cible) {
        c.vmax = 0;
        window.__cible = c;
        return { id: c.model.id, m: c.model.mass, x: c.x };
      }
    }
    return null;
  });
  verifier(legere, 'impossible de poser une voiture de la circulation');
  await e(() => __mw.teleport(-207.5, 3.2, Math.PI / 2, 0));   // départ proche : petit choc (une vingtaine de km/h)
  await e(() => {
    window.__releve = { impact: null, vMax: 0 };
    window.__offReleve = __mw.on('tick', () => {
      const c = __cible;
      const v = Math.abs(__mw.playerCar().speed);
      if (!__releve.impact && c.choc) __releve.impact = { joueurAvant: __releve.vPrec, joueurApres: v, pousse: Math.hypot(c.choc.vx, c.choc.vz) };
      __releve.vPrec = v;
      __releve.vMax = Math.max(__releve.vMax, c.choc ? Math.hypot(c.choc.vx, c.choc.vz) : 0);
    });
  });
  await page.keyboard.down('z');
  await attendreCondition(page, () => !!__releve.impact, "la voiture du joueur ne touche pas la citadine (ou la traverse)", 20000);
  await attendre(900);
  await page.keyboard.up('z');
  await page.keyboard.down('s');
  await attendre(1500);
  await page.keyboard.up('s');
  await page.screenshot({ path: path.join(DOSSIER, '52-chocs-1-citadine.png') });
  const pousse = await e(() => ({
    x: __cible.x, ry: __cible.ry, choc: __cible.choc ? Object.assign({}, __cible.choc) : null, r: __releve, joueur: __mw.playerCar().x,
  }));
  verifier(pousse.x > legere.x + 0.8, `la citadine n'a pas été poussée (${legere.x.toFixed(1)} → ${pousse.x.toFixed(1)})`);
  verifier(pousse.joueur < pousse.x, 'la voiture du joueur a traversé la citadine');
  verifier(pousse.r.impact.joueurApres < pousse.r.impact.joueurAvant, `le joueur n'est pas freiné par le choc (${JSON.stringify(pousse.r.impact)})`);
  // la citadine glisse puis s'arrête ; son conducteur repart ensuite (l'écart de choc se résorbe)
  await e(() => { __cible.vmax = 8; });
  await attendreCondition(page, () => !__cible.choc || Math.hypot(__cible.choc.vx, __cible.choc.vz) < 0.05,
    'la citadine poussée ne s\'arrête pas de glisser', 15000);
  const fort = await e(() => !!(__cible.choc && __cible.choc.fort));
  verifier(!fort, `le petit choc est compté comme un choc fort (${JSON.stringify(pousse.r.impact)})`);
  await attendreCondition(page, () => __cible.v > 1, 'le conducteur de la citadine ne repart pas après un petit choc', 20000);

  // 2. même choc, mêmes vitesses, contre une citadine et contre un utilitaire : la physique répartit l'impulsion selon les masses
  const masses = await e(() => {
    const P = __mwphys;
    const spec = __mw.carSpec();
    const essai = (id, decalage) => {
      const f = MWCARS.get(id);
      const autre = { x: 0, z: spec.L / 2 + f.L / 2 - 0.05, ry: 0, L: f.L, W: f.W, m: f.mass };
      autre.x = decalage || 0;
      const fournisseur = {
        liste: () => [autre],
        decrire: (v, d) => Object.assign(d, { x: v.x, z: v.z, ry: v.ry, L: v.L, W: v.W, m: v.m, vx: 0, vz: 0, absolu: false }),
      };
      const s = P.state(0, 0, 0);
      s.u = 25 / 3.6;
      P.ajouterVehicules(fournisseur);
      P.chocsVehicules(s, spec);
      P.retirerVehicules(fournisseur);
      return { joueur: s.u, autre: autre.choc ? Math.hypot(autre.choc.vx, autre.choc.vz) : 0, rotation: autre.choc ? autre.choc.r : 0 };
    };
    return { citadine: essai('c1'), utilitaire: essai('trafic3'), decentre: essai('c1', 1.1), fort: (() => {
      const f = MWCARS.get('c1');
      const autre = { x: 0, z: spec.L / 2 + f.L / 2 - 0.05, ry: 0, L: f.L, W: f.W, m: f.mass };
      const fournisseur = {
        liste: () => [autre],
        decrire: (v, d) => Object.assign(d, { x: v.x, z: v.z, ry: 0, L: v.L, W: v.W, m: v.m, vx: 0, vz: 0, absolu: false }),
      };
      const s = P.state(0, 0, 0);
      s.u = 60 / 3.6;
      P.ajouterVehicules(fournisseur);
      P.chocsVehicules(s, spec);
      P.retirerVehicules(fournisseur);
      return !!(autre.choc && autre.choc.fort && autre.choc.arret > 10);
    })(), inscrits: P.nombreFournisseurs() };
  });
  const c = masses.citadine;
  const u = masses.utilitaire;
  verifier(u.autre < c.autre * 0.75, `l'utilitaire est poussé presque autant que la citadine (${u.autre.toFixed(1)} contre ${c.autre.toFixed(1)} m/s)`);
  verifier(u.joueur < c.joueur - 0.8, `le joueur n'est pas davantage freiné par l'utilitaire (${u.joueur.toFixed(1)} contre ${c.joueur.toFixed(1)} m/s)`);
  verifier(Math.abs(c.rotation) < 0.05 && Math.abs(masses.decentre.rotation) > 0.15,
    `rotation à l'impact : choc centré ${c.rotation.toFixed(2)} rad/s, décentré ${masses.decentre.rotation.toFixed(2)} rad/s`);
  verifier(masses.fort, 'un choc fort (60 km/h) n\'arrête pas le conducteur percuté');
  verifier(masses.inscrits >= 3, `circulation, police et voiture en panne ne sont pas toutes inscrites (${masses.inscrits} fournisseurs)`);

  // 3. dans le jeu : l'utilitaire réel (fiche trafic3) posé sur la voie, percuté à la même vitesse que la citadine
  const lourd = await e(() => {
    const f = MWCARS.get('trafic3');
    const corps = { x: -178, z: 3.2, ry: Math.PI / 2, L: f.L, W: f.W, m: f.mass };
    window.__utilitaire = corps;
    window.__fUtil = {
      liste: () => [corps],
      decrire: (v, d) => Object.assign(d, {
        x: v.x, z: v.z, ry: v.ry, L: v.L, W: v.W, m: v.m, vx: v.choc ? v.choc.vx : 0, vz: v.choc ? v.choc.vz : 0, absolu: false,
      }),
    };
    __mwphys.ajouterVehicules(__fUtil);
    window.__offUtil = __mw.on('tick', (dt) => { if (!__mw.paused) __mwphys.avancerChoc(corps, dt, false); });
    __mwvie.clear();
    __mw.teleport(-194, 3.2, Math.PI / 2, 0);
    return { x: corps.x };
  });
  await page.keyboard.down('z');
  await attendreCondition(page, () => !!__utilitaire.choc, "la voiture du joueur ne touche pas l'utilitaire", 20000);
  await page.keyboard.up('z');
  await attendre(1500);
  const finUtil = await e(() => {
    __offUtil();
    __mwphys.retirerVehicules(__fUtil);
    return { x: __utilitaire.x, joueur: __mw.playerCar().x };
  });
  verifier(finUtil.x > lourd.x && finUtil.x - lourd.x < pousse.x - legere.x + 0.5,
    `l'utilitaire devrait bouger, moins que la citadine (${(finUtil.x - lourd.x).toFixed(2)} m contre ${(pousse.x - legere.x).toFixed(2)} m)`);
  verifier(finUtil.joueur < finUtil.x, "la voiture du joueur a traversé l'utilitaire");
  return `citadine ${legere.id} (${legere.m} kg) poussée de ${(pousse.x - legere.x).toFixed(1)} m ; ` +
    `utilitaire déplacé de ${(finUtil.x - lourd.x).toFixed(1)} m ; même choc à 25 km/h : citadine lancée à ${c.autre.toFixed(1)} m/s, ` +
    `utilitaire ${u.autre.toFixed(1)} m/s ; joueur ${c.joueur.toFixed(1)} / ${u.joueur.toFixed(1)} m/s`;
};
module.exports.titre = 'mécanicien (chocs entre véhicules) : pousser une citadine, taper un utilitaire, rotation, conducteur qui repart';
module.exports.appareil = 'bureau';
