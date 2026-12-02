'use strict';
const { attendre, attendreCondition, verifier } = require('../outils.js');
const preparerAtelier = require('../outils-atelier.js');

// Mode Mécanicien — atelier, 1re moitié des plaquettes avant, entièrement à la souris : écrous desserrés puis retirés « tous » en série,
// pont levé, roues déposées, vis et étrier basculé. La 2e moitié (plaquettes, remontage) est dans 46-meca-zoom-plaquettes-fin.js ;
// elle reprend le travail à ce point (avance rapide sans souris). Puis le réglage « vue rapprochée désactivée » : E fait le geste direct.
module.exports = async function mecaAtelierPlaquettes(page, env) {
  const { e, photo, accueillir, pres, entrerAtelier, quitter, travailler, nbCliques, attendreLevage } = await preparerAtelier(page, env);

  // ═══ 1. DÉMONTAGE DES ROUES ET DES ÉTRIERS À LA SOURIS ═══
  await accueillir('plaq_av'); await pres();
  await attendre(500);
  await entrerAtelier('^nut:FL:0');
  const cles = await travailler(h => /^po/.test(h.key));      // s'arrête avant « Sortir les plaquettes »
  const bil = await e(() => {
    const c = __mwj.jobs()[0], g = c.g;
    return { rouesDeposees: ['FL', 'FR'].map(S => g.w[S].o), etriers: ['FL', 'FR'].map(S => g.k[S].tl), ecrous: ['FL', 'FR'].map(S => g.w[S].n.every(x => x === 0)) };
  });
  verifier(bil.rouesDeposees.every(x => x === 1), `les roues avant ne sont pas déposées : ${JSON.stringify(bil)} ${cles.join(' ')}`);
  verifier(bil.etriers.every(x => x === 1), `les étriers ne sont pas basculés : ${JSON.stringify(bil)} ${cles.join(' ')}`);
  verifier(nbCliques.series >= 2, `les séries (« tous ») ne sont pas utilisées pour les écrous et les vis (${nbCliques.series})`);
  await photo('2-etriers');
  await quitter();

  // ═══ 2. RÉGLAGE : mode classique, E fait le geste sans atelier ═══
  await accueillir('vidange'); await pres();
  await attendre(400);
  await e(() => { MWG.set({ zoom: false }); MWG.run('lift', 'raise'); });
  await attendreLevage(true);
  await e(() => MWG.run('bac', 'bacon'));
  await e(() => {
    const r = MWG.rig(), t = r.tg.find(q => q.id === 'plug'), v = new THREE.Vector3();
    t.o.getWorldPosition(v);
    const p = r.p, side = new THREE.Vector3(Math.cos(p.ry), 0, -Math.sin(p.ry));
    const x = v.x + side.x * .9, z = v.z + side.z * .9, dx = v.x - x, dz = v.z - z;
    __mw.teleport(x, z, Math.atan2(dx, dz), Math.atan2(v.y - 1.7, Math.hypot(dx, dz)));
  });
  await attendreCondition(page, () => MWG.aim() && MWG.aim().t.id === 'plug', "le bouchon n'est pas visé (mode classique)", 20000);
  await e(() => { const a = MWG.acts(__mwj.jobs()[0]).find(x => x.id === 'plug' && x.key === 'pl1'); MWG.setTool('cliquet', a.sock); });
  await attendreCondition(page, () => MWG.aim() && MWG.aim().a.key === 'pl1', "l'action visée n'est pas « dévisser le bouchon »", 20000);
  await page.keyboard.down('e');
  await attendreCondition(page, () => __mwj.jobs()[0].g.o.plug === 0, 'mode classique : maintenir E ne dévisse pas le bouchon', 60000);
  await page.keyboard.up('e');
  verifier(await e(() => !MWZ.active()), "mode classique : l'atelier s'est ouvert malgré le réglage");
  return `atelier : roues et étriers démontés à la souris (${cles.length} gestes, ${nbCliques.series} série(s)), mode classique`;
};

module.exports.titre = 'mécanicien (atelier) : roues et étriers à la souris, séries « tous », mode classique';
module.exports.appareil = 'bureau';
