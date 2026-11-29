'use strict';
const { attendre, attendreVisible, cliquer, verifier, attendreCondition } = require('../outils.js');

// Mode Mécanicien (police) : limitations par rue et panneaux, patrouilles, infraction constatée → poursuite, interpellation (dialogue, amende,
// points, avis), refus d'obtempérer qui aggrave, amende lourde, solde du permis, appels de dessin raisonnables.
module.exports = async function mecaPolice(page, env) {
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwpol && window.__mwvie, null, { timeout: 15000 });
  await attendre(1000);
  const e = (f, a) => page.evaluate(f, a);

  // 1. barème, limitations, panneaux
  const b = await e(() => {
    const P = __mwpol;
    return {
      lim: [P.limiteAt(-60, 0), P.limiteAt(-60, -150), P.limiteAt(150, -60), P.limiteAt(0, 80)],
      amendes: [P.bareme({ type: 'vitesse', exces: 12 }).montant, P.bareme({ type: 'vitesse', exces: 27 }).montant, P.bareme({ type: 'vitesse', exces: 55 }).montant,
        P.bareme({ type: 'feu' }).points, P.bareme({ type: 'fuite' }).montant],
      panneaux: __mw.scene.getObjectByName('panneaux-limite') ? __mw.scene.getObjectByName('panneaux-limite').children.length : 0,
      points: P.etat().points,
    };
  });
  verifier(b.lim.join() === '50,30,70,50', `limitations par rue inattendues : ${b.lim.join(', ')} (attendu 50, 30, 70, 50)`);
  verifier(b.amendes[0] < b.amendes[1] && b.amendes[1] < b.amendes[2] && b.amendes[4] >= 1000, `barème incohérent : ${b.amendes.join(', ')}`);
  verifier(b.panneaux >= 6, `panneaux de limitation absents (${b.panneaux} maillages)`);
  verifier(b.points === 12, `le permis ne démarre pas à 12 points (${b.points})`);

  // 2. une patrouille circule
  await attendreCondition(page, () => __mwpol.unites().length >= 1, "aucune voiture de police n'apparaît", 60000);
  const u0 = await e(() => __mwpol.unites()[0]);
  await attendre(2500);
  const u1 = await e(() => __mwpol.unites()[0]);
  verifier(u0.etat === 'patrouille' && !u0.lumieres, `la patrouille devrait rouler sans gyrophares (${JSON.stringify(u0)})`);
  verifier(Math.hypot(u1.x - u0.x, u1.z - u0.z) > 3, 'la patrouille ne bouge pas');

  // 3. le joueur monte en voiture, la patrouille se rapproche : excès de vitesse constaté
  await e(() => { __mwvie.setWant(0, 0); __mwvie.clear(); const c = __mw.playerCar(); __mw.teleport(c.x - 2.5, c.z, 0, 0); });
  await page.keyboard.press('f');
  await attendreCondition(page, () => __mw.player().inCar, 'on ne monte pas dans la voiture', 8000);
  const placerDevantLaPatrouille = () => e(() => {
    const u = __mwpol.unites()[0];
    const fx = Math.sin(u.ry), fz = Math.cos(u.ry);
    __mw.teleport(u.x - fx * 30, u.z - fz * 30, u.ry, 0);
  });
  await placerDevantLaPatrouille();
  await e(() => { __mwpol.reglages.sommation = 4; __mwpol.hasard = () => .9; });
  const argent0 = await e(() => __mw.S.money);
  const lance = await e(() => __mwpol.declencher({ type: 'vitesse', exces: 27, limite: 50 }));
  verifier(lance, "la patrouille proche ne se lance pas à la poursuite d'un excès de vitesse");
  const s1 = await e(() => ({ a: __mwpol.etat().affaire, l: __mwpol.unites().some(u => u.lumieres), hud: document.body.textContent.includes('Police') }));
  verifier(s1.a && s1.a.phase === 'sommation' && s1.l, `gyrophares et sommation attendus (${JSON.stringify(s1)})`);

  // 4. le joueur se range : la police s'arrête derrière, le policier vient, dialogue à trois choix
  await attendreVisible(page, '.mw-pn [data-mw="coop"]', "pas de dialogue d'interpellation (la police n'arrive pas ou n'interpelle pas)", 90000);
  const bouton = await e(() => ['coop', 'contest', 'excuse'].map(a => !!document.querySelector(`.mw-pn [data-mw="${a}"]`)));
  verifier(bouton.every(Boolean), `les trois choix (coopérer, contester, s'excuser) ne sont pas tous proposés : ${bouton.join()}`);
  const texte = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/Excès de vitesse de 27 km\/h/.test(texte) && /135/.test(texte), `le dialogue ne décrit pas l'infraction et le montant : ${texte.slice(0, 160)}`);
  await cliquer(page, '.mw-pn [data-mw="coop"]', 'bouton Coopérer absent');
  await attendreVisible(page, '.mw-pn [data-mw="ok"]', "pas d'avis de contravention après avoir coopéré", 8000);
  const avis = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/PV-0001/.test(avis) && /Montant/.test(avis), `avis de contravention incomplet : ${avis.slice(0, 160)}`);
  await cliquer(page, '.mw-pn [data-mw="ok"]', "bouton de l'avis absent");
  await attendreCondition(page, () => !__mwpol.etat().affaire, "la police ne repart pas après l'amende", 60000);
  const apres = await e(() => ({ argent: __mw.S.money, pts: __mwpol.etat().points, avis: __mwpol.etat().avis }));
  verifier(Math.round(argent0 - apres.argent) === 135, `amende de 135 € attendue, argent débité : ${argent0 - apres.argent}`);
  verifier(apres.pts === 10 && apres.avis === 1, `2 points retirés et un avis conservé attendus (${JSON.stringify(apres)})`);

  // 5. fuir aggrave : refus d'obtempérer, amende lourde, points
  await e(() => { __mwpol.reglages.delai = 0; __mwpol.hasard = Math.random; });
  await attendre(500);
  await attendreCondition(page, () => __mwpol.unites().some(u => u.etat === 'patrouille'), 'aucune patrouille disponible pour la poursuite', 60000);
  // le joueur roule déjà vite sur une grande ligne droite quand la police le repère
  await e(() => { __mw.teleport(-130, 3.2, Math.PI / 2, 0); });
  await page.keyboard.down('z');
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) > 6, "la voiture n'accélère pas", 30000);
  await attendreCondition(page, () => __mwpol.unites().some(u => u.etat === 'patrouille') || __mwpol.etat().affaire, 'aucune patrouille près du joueur', 40000);
  const lance2 = await e(() => __mwpol.declencher({ type: 'feu' }, { nimporte: true }) || !!__mwpol.etat().affaire);
  verifier(lance2, "la patrouille ne se lance pas à la poursuite d'un feu rouge grillé");
  await attendreCondition(page, () => { const a = __mwpol.etat().affaire; return a && a.niveau === 2 && a.infractions.includes('fuite'); },
    "ne pas s'arrêter n'aggrave pas l'affaire (refus d'obtempérer)", 60000);
  await page.keyboard.up('z');
  await page.keyboard.down('s');
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) < .8, 'la voiture ne freine pas', 30000);
  await page.keyboard.up('s');
  await attendreVisible(page, '.mw-pn [data-mw="coop"]', "pas de dialogue après la fuite", 90000);
  const argent1 = await e(() => __mw.S.money);
  await cliquer(page, '.mw-pn [data-mw="coop"]', 'bouton Coopérer absent');
  await attendreVisible(page, '.mw-pn [data-mw="ok"]', "pas d'avis après la fuite", 8000);
  await cliquer(page, '.mw-pn [data-mw="ok"]', "bouton de l'avis absent");
  const fin = await e(() => ({ argent: __mw.S.money, pts: __mwpol.etat().points }));
  verifier(argent1 - fin.argent >= 1500, `le refus d'obtempérer devrait coûter au moins 1 500 € (débité : ${argent1 - fin.argent})`);
  verifier(fin.pts <= 2, `les points du permis devraient tomber à 2 ou moins (reste ${fin.pts})`);

  // 6. appels de dessin
  const n = await e(() => new Promise(res => { __mw.teleport(-26, 9, -1.57, 0); setTimeout(() => res(__mw.renderer().info.render.calls), 900); }));
  verifier(n < 400, `trop d'appels de dessin avec la police : ${n}`);
  return `limitations 50/30/70, patrouille, poursuite, amende 135 € puis refus d'obtempérer ≥ 1 500 €, permis ${fin.pts}/12, ${n} appels de dessin`;
};
module.exports.titre = 'mécanicien (police) : limitations, patrouille, poursuite, interpellation, amende, permis, fuite';
module.exports.appareil = 'bureau';
