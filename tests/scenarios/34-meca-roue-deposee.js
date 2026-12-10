'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Mode Mécanicien — amortisseurs avant : une SEULE roue déposée ne doit jamais bloquer le joueur (bug : « le jeu m'indique qu'une roue
// est déposée et je ne peux plus rien faire »). Avant le correctif, le pont pouvait être baissé avec une roue déposée (il ne le refusait
// que si les DEUX roues d'un essieu étaient déposées) ; « Reposer la roue » exigeait alors de relever le pont, et l'aide tournait en
// rond entre « Lever le pont » et « Baisser le pont ». Cas vérifiés :
//  1. baisser le pont avec une roue déposée est refusé, avec un message qui dit quoi faire ;
//  2. en suivant l'aide depuis là, le travail va au bout, et le message de blocage nomme la roue ;
//  3. état hérité d'une ancienne partie (pont baissé, une roue déposée) : l'aide ramène le joueur au bout du travail.
module.exports = async function mecaRoueDeposee(page, env) {
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && __mw.S && window.__mwj && typeof MWG !== 'undefined' && window.__mwcars, null, { timeout: 15000 });
  await attendre(300);
  const e = (f, a) => page.evaluate(f, a);
  await e(() => {
    MWC.hire('meca');
    __mw.S.min = 600; __mw.S.flags.coinVu = true; __mwj.clear(); __mw.S.jobs.next = 1e12;
    for (const k of ['entretien', 'moteur', 'freinage', 'liaison']) __mw.S.xp[k] = 900;
    for (const k in MWJ.OUTILS) __mw.S.jobs.outils[k] = 1;
    MWG.set({ aide: 'on', classic: false, zoom: false });
  });
  const nouvelleVoiture = () => e(() => {
    MWG.release(); __mwj.clear(); __mw.S.inv.length = 0;
    const c = __mwj.spawn({ travaux: ['amort'], force: true, rend: false });
    for (const id of c.ordre) __mw.S.inv.push({ k: 'neuve', id, src: 'etagere' });
    const p = __mw.zone(c.zone).ponts[c.pont], x = p.x + Math.cos(p.ry) * 1.6, z = p.z - Math.sin(p.ry) * 1.6;
    __mw.teleport(x, z, Math.atan2(p.x - x, p.z - z), .1);
    MWG.ensure(c);
    return c.mdl;
  });
  // suit l'aide (gestes exécutés tout de suite) jusqu'à ce que `fin(c)` soit vrai, que l'aide n'ait plus rien à proposer (la portière : travail terminé) ou qu'elle tourne en rond
  const suivreAide = (fin, maxi) => e(([fin, maxi]) => {
    const c = __mwj.jobs()[0], cles = [], f = new Function('c', 'return ' + fin);
    for (let n = 0; n < maxi; n++) {
      if (f(c)) return { cles, fini: !!c.done.amort };
      const h = MWG.nextHint();
      if (!h || h.key === 'door') return { cles, fini: !!c.done.amort, aide: null };
      const r = MWG.run(h.id, h.key);
      cles.push(h.key + (r ? '!' + r.slice(0, 50) : ''));
      if (cles.length > 6 && cles.slice(-6).every((k, i, t) => k === t[i % 2 ? 1 : 0] && !/!/.test(k)) && t0(cles)) return { cles, fini: false, rond: true };
      MWG.ensure(c);
    }
    return { cles, fini: !!c.done.amort, depasse: true };
    function t0(l) { const d = l.slice(-6); return d[0] !== d[1] && d[0] === d[2] && d[1] === d[3] && d[2] === d[4]; }
  }, [fin, maxi]);

  // ═══ 1 et 2 : une seule roue déposée, le pont ne se baisse pas, l'aide mène au bout ═══
  const mdl = await nouvelleVoiture();
  const r1 = await suivreAide('Object.values(c.g.w).some(w => w.o)', 120);
  verifier(!r1.fini && !r1.rond, `aucune roue n'est déposée en suivant l'aide (${r1.cles.join(' ')})`);
  const etat = await e(() => { const c = __mwj.jobs()[0]; return { w: Object.fromEntries(Object.entries(c.g.w).map(([S, v]) => [S, v.o])), levee: !!c.st.lifted }; });
  verifier(etat.levee, 'le pont devrait être levé pour déposer une roue');
  const refus = await e(() => MWG.run('lift', 'lower'));
  verifier(/Remontez d'abord la roue/.test(refus || ''), `baisser le pont avec une roue déposée n'est pas refusé clairement (${refus}) [${mdl}, ${JSON.stringify(etat.w)}]`);
  const bloc = await e(() => MWG.blocage(__mwj.jobs()[0]));
  verifier(bloc.some(b => /roue .* est déposée : levez le pont puis « Reposer la roue »/.test(b)), `le message de blocage ne dit pas quoi faire : ${bloc}`);
  const r2 = await suivreAide('false', 150);
  verifier(r2.fini && !r2.rond, `l'aide ne mène pas au bout des amortisseurs (${mdl}) : ${r2.cles.slice(-14).join(' ')}`);
  verifier(await e(() => MWG.blocage(__mwj.jobs()[0]).length === 0), 'la voiture ne peut pas être rendue à la fin du travail');

  // ═══ 3 : état hérité (pont baissé alors qu'une roue est déposée) : l'aide ramène au bout du travail ═══
  await nouvelleVoiture();
  const r3 = await suivreAide('Object.values(c.g.w).some(w => w.o)', 120);
  verifier(!r3.fini, `aucune roue déposée (${r3.cles.join(' ')})`);
  await e(() => { const c = __mwj.jobs()[0]; MWJ.L.togPont(c); });   // l'ancienne version laissait faire : pont baissé, une roue déposée
  verifier(await e(() => { const c = __mwj.jobs()[0]; return !c.st.lifted && Object.values(c.g.w).some(w => w.o); }), "l'état hérité n'a pas pu être reconstitué");
  const r4 = await suivreAide('false', 150);
  verifier(r4.fini && !r4.rond, `depuis l'état hérité, l'aide ne mène pas au bout : ${r4.cles.slice(-14).join(' ')}`);
  return `une roue déposée : pont refusé avec message, aide jusqu'au bout (${r2.cles.length} gestes), état hérité récupéré (${r4.cles.length} gestes)`;
};

module.exports.titre = 'mécanicien (amortisseurs) : une roue déposée ne bloque jamais, pont refusé et aide jusqu’au bout';
module.exports.appareil = 'bureau';
