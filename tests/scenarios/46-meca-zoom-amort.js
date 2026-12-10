'use strict';
const { attendre, verifier } = require('../outils.js');
const preparerAtelier = require('../outils-atelier.js');

// Mode Mécanicien — atelier, remontage des roues après le remplacement des amortisseurs avant, entièrement à la souris
// (bug signalé : « une roue est déposée et je ne peux plus rien faire » au moment de remonter la roue). Le démontage et le remplacement
// des amortisseurs sont faits en avance rapide ; le joueur remonte les roues, serre les écrous au sol et termine, à la souris.
module.exports = async function mecaAtelierAmortisseurs(page, env) {
  const { e, photo, accueillir, pres, quitter, travailler, avancer, nbCliques } = await preparerAtelier(page, env);

  await accueillir('amort'); await pres();
  await attendre(500);
  await avancer(h => /^wp/.test(h.key));                    // sans souris : jusqu'au premier remontage de roue
  const avant = await e(() => { const c = __mwj.jobs()[0]; return { w: Object.fromEntries(Object.entries(c.g.w).map(([S, v]) => [S, v.o])), amort: !!c.done.amort, mdl: c.mdl }; });
  verifier(avant.amort, `les amortisseurs ne sont pas remplacés avant le remontage (${JSON.stringify(avant)})`);
  verifier(Object.values(avant.w).some(o => o === 1), `aucune roue déposée au moment du remontage (${JSON.stringify(avant)})`);
  await pres();
  await attendre(500);
  // entrée directe sur la roue déposée (l'entrée avec E est couverte par les autres scénarios atelier) : la roue est au sol, hors de portée du viseur central
  verifier(await e(() => MWZ.enter(MWG.rig().tg.find(t => /^wheel:F[LR]$/.test(t.id) && MWG.actsOf(t).some(a => /^wp/.test(a.key))))), 'entrée en atelier impossible sur la roue déposée');
  await page.waitForFunction(() => MWZ.ready(), null, { timeout: 30000 });
  const cles = await travailler();
  const bil = await e(() => { const c = __mwj.jobs()[0]; return { w: Object.values(c.g.w).map(v => v.o), done: !!c.done.amort, bloc: MWG.blocage(c) }; });
  verifier(bil.w.every(o => o === 0), `une roue reste déposée après le remontage : ${JSON.stringify(bil)} ${cles.join(' ')}`);
  verifier(bil.done && bil.bloc.length === 0, `travail non terminé ou voiture bloquée : ${JSON.stringify(bil)} ${cles.join(' ')}`);
  verifier(cles.filter(k => /^wp/.test(k)).length >= 2, `les deux roues ne sont pas remontées à la souris : ${cles.join(' ')}`);
  await photo('4-amortisseurs-fin');
  await quitter();
  return `amortisseurs (${avant.mdl}) : roues remontées à la souris (${cles.length} gestes, ${nbCliques.series} série(s))`;
};

module.exports.titre = 'mécanicien (atelier) : remontage des roues après les amortisseurs, à la souris';
module.exports.appareil = 'bureau';
