'use strict';
const { attendre, verifier } = require('../outils.js');
const preparerAtelier = require('../outils-atelier.js');

// Mode Mécanicien — atelier : plaquettes avant entièrement à la souris (écrous desserrés puis retirés « tous » en série, roue déposée,
// vis et étrier, plaquettes sorties et posées), puis le réglage « vue rapprochée désactivée » qui rend le geste direct avec E.
module.exports = async function mecaAtelierPlaquettes(page, env) {
  const { e, photo, accueillir, pres, entrerAtelier, quitter, travailler, nbCliques, attendreLevage } = await preparerAtelier(page, env);
  const attendreCond = (f, m, d, a) => page.waitForFunction(f, a, { timeout: d || 60000 }).catch(() => { throw new Error(m); });

  // ═══ 1. PLAQUETTES AVANT À LA SOURIS (écrous en série, roue, étrier, plaquettes) ═══
  await accueillir('plaq_av'); await pres();
  await attendre(500);
  await entrerAtelier('^nut:FL:0');
  const n0 = nbCliques.series;
  const cles2 = await travailler();
  const bil2 = await e(() => { const c = __mwj.jobs()[0]; return { done: c.done, bloc: MWG.blocage(c) }; });
  verifier(bil2.done.plaq_av === 1, `plaquettes incomplètes : ${JSON.stringify(bil2.done)} ${cles2.join(' ')}`);
  verifier(bil2.bloc.length === 0, `la voiture ne peut pas être rendue : ${bil2.bloc.join(', ')}`);
  verifier(nbCliques.series > n0, 'aucune série (« tous ») utilisée pour les écrous ou les vis');
  await photo('3-plaquettes-fin');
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
  await attendreCond(() => MWG.aim() && MWG.aim().t.id === 'plug', "le bouchon n'est pas visé (mode classique)", 20000);
  await page.keyboard.down('e');
  await attendreCond(() => __mwj.jobs()[0].g.o.plug === 0, 'mode classique : maintenir E ne dévisse pas le bouchon', 60000);
  await page.keyboard.up('e');
  verifier(await e(() => !MWZ.active()), "mode classique : l'atelier s'est ouvert malgré le réglage");
  return `atelier : plaquettes avant (${cles2.length} gestes, ${nbCliques.series} série(s)) à la souris, mode classique`;
};

module.exports.titre = 'mécanicien (atelier) : plaquettes avant à la souris, séries, mode classique';
module.exports.appareil = 'bureau';
