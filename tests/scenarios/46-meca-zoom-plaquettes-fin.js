'use strict';
const { attendre, verifier } = require('../outils.js');
const preparerAtelier = require('../outils-atelier.js');

// Mode Mécanicien — atelier, fin des plaquettes avant, entièrement à la souris : les roues et les étriers sont démontés (avance rapide),
// puis plaquettes sorties et posées, étriers et vis remis, roues reposées, écrous serrés en étoile au sol, pédale pompée.
module.exports = async function mecaAtelierPlaquettesFin(page, env) {
  const { e, photo, accueillir, pres, entrerAtelier, quitter, travailler, avancer, nbCliques } = await preparerAtelier(page, env);

  await accueillir('plaq_av'); await pres();
  await attendre(500);
  await avancer(h => /^po/.test(h.key));                   // sans souris : jusqu'aux plaquettes à sortir
  await pres();
  await attendre(500);
  await entrerAtelier('^pad:FL');
  const cles = await travailler();
  const bil = await e(() => { const c = __mwj.jobs()[0]; return { done: c.done, bloc: MWG.blocage(c) }; });
  verifier(bil.done.plaq_av === 1, `plaquettes incomplètes : ${JSON.stringify(bil.done)} ${cles.join(' ')}`);
  verifier(bil.bloc.length === 0, `la voiture ne peut pas être rendue : ${bil.bloc.join(', ')}`);
  verifier(cles.some(k => /^po/.test(k)) && cles.some(k => /^pn/.test(k)), `plaquettes non sorties ou non posées : ${cles.join(' ')}`);
  verifier(nbCliques.series >= 1, `aucune série (« tous ») utilisée (${nbCliques.series})`);
  await photo('3-plaquettes-fin');
  await quitter();
  return `atelier : plaquettes sorties, posées et remontage terminé à la souris (${cles.length} gestes, ${nbCliques.series} série(s))`;
};

module.exports.titre = 'mécanicien (atelier) : plaquettes, étriers, roues et serrage en étoile à la souris';
module.exports.appareil = 'bureau';
module.exports.delai = 6 * 60000;   // gestes réels à la souris : environ 3 à 4 minutes en rendu logiciel
