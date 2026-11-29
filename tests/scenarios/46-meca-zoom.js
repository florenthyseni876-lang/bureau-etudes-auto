'use strict';
const { attendre, attendreCondition, verifier } = require('../outils.js');
const preparerAtelier = require('../outils-atelier.js');

// Mode Mécanicien — atelier (js/46z et js/46m) : E devant un élément mécanique fait glisser la caméra, qui tourne ensuite autour de la zone
// (clic droit glissé, molette, Z Q S D, boutons de zone). Un clic sur une pièce ouvre un menu d'actions ; le geste se fait tout seul.
// Ce scénario fait une vidange COMPLÈTE (pont, bac, bouchon, filtre, capot, entonnoir, remplissage, jauge), uniquement à la souris une
// fois dans l'atelier. Les plaquettes (écrous en série, roue, étrier) sont dans 46-meca-zoom-plaquettes.js.
// Captures dans BEA_CAPTURES (sinon le dossier temporaire du système).
module.exports = async function mecaAtelier(page, env) {
  const { e, photo, accueillir, pres, entrerAtelier, quitter, travailler, nbCliques } = await preparerAtelier(page, env);

  // ═══ 1. Entrée en atelier, caméra qui tourne, zones, retour ═══
  await accueillir('vidange'); await pres();
  await attendre(500);
  await entrerAtelier('^nut:FL:0');
  const avant = await e(() => ({ x: __mw.player().x, z: __mw.player().z }));
  const q1 = await e(() => ({ st: MWZ.state(), zones: MWZ.zones().map(z => z.cle), gele: __mw.frozen, cachees: MWZ.cachees(), chev: MWZ.chevauchements() }));
  verifier(q1.st.on && q1.gele, `entrée en atelier anormale (${JSON.stringify(q1.st)})`);
  verifier(['pont', 'servante', 'baie', 'roue:FL', 'roue:FR'].every(z => q1.zones.includes(z)), `zones manquantes : ${q1.zones}`);
  verifier(q1.cachees === 0 && q1.chev === 0, `cadrage : ${q1.cachees} point(s) caché(s), ${q1.chev} pastille(s) qui se chevauchent`);
  await photo('1-roue');
  // clic droit glissé : la caméra tourne ; molette : la distance change
  const az0 = q1.st.az;
  await page.mouse.move(640, 400);
  await page.mouse.down({ button: 'right' });
  await page.mouse.move(760, 430, { steps: 6 });
  await page.mouse.up({ button: 'right' });
  await attendre(300);
  verifier(Math.abs((await e(() => MWZ.state().az)) - az0) > .3, 'le clic droit glissé ne fait pas tourner la caméra');
  verifier(await e(() => MWZ.active()), 'le clic droit glissé a fermé le mode atelier');
  const d0 = await e(() => MWZ.state().distance);
  await page.mouse.wheel(0, -400);
  await attendre(300);
  verifier((await e(() => MWZ.state().distance)) < d0 - .05, 'la molette ne rapproche pas la caméra');
  // Z Q S D : zone voisine ; Échap ferme le menu puis quitte
  const z0 = await e(() => MWZ.state().zone);
  await page.keyboard.press('z');
  await attendre(300);
  const z1 = await e(() => MWZ.state().zone);
  verifier(z1 !== z0, `Z ne passe pas à la zone voisine (reste « ${z0} »)`);
  await page.keyboard.press('Escape');
  await attendreCondition(page, () => !MWZ.active(), 'Échap ne ramène pas la vue à pied', 20000);
  verifier(await e(([x, z]) => Math.hypot(__mw.player().x - x, __mw.player().z - z) < .01, [avant.x, avant.z]), 'le joueur a bougé pendant l\'atelier');

  // ═══ 2. VIDANGE COMPLÈTE À LA SOURIS ═══
  await pres();
  await attendre(400);
  await entrerAtelier('^nut:FL:0');
  const cles1 = await travailler();
  await photo('2-vidange-fin');
  const bil = await e(() => { const c = __mwj.jobs()[0]; return { done: c.done, bloc: MWG.blocage(c), g: window.__g.slice() }; });
  verifier(bil.done.huile === 1 && bil.done.filtre_huile === 1, `vidange incomplète : ${JSON.stringify(bil.done)} ${cles1.join(' ')}`);
  verifier(bil.bloc.length === 0, `la voiture ne peut pas être rendue : ${bil.bloc.join(', ')}`);
  for (const k of ['raise', 'bacon', 'pl1', 'f1', 'fg', 'fs', 'pl2', 'bacoff', 'lower', 'hopen', 'co', 'fu', 'pour', 'dp']) {
    verifier(cles1.includes(k), `étape « ${k} » absente de la vidange à la souris : ${cles1.join(' ')}`);
  }
  verifier(!cles1.some(k => ['pl0', 'pl3', 'f0'].includes(k)), `des étapes supprimées reviennent : ${cles1.join(' ')}`);
  await quitter();
  return `atelier : vidange complète (${cles1.length} gestes) à la souris, rotation, molette, zones, retour`;
};

module.exports.titre = "mécanicien (atelier) : caméra qui tourne, zones, menu d'actions, vidange complète à la souris";
module.exports.appareil = 'bureau';
