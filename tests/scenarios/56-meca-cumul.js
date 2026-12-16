'use strict';
const os = require('os');
const path = require('path');
const fs = require('fs');
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Cumul d'un emploi et d'un garage possédé (js/42 : la PROPRIÉTÉ est séparée de l'EMPLOI) et vie du patron (js/66) :
//  1. vieille sauvegarde (patron du Garage du Coin, sans le champ de propriété) : le garage reste à soi ;
//  2. patron du Garage du Coin avec un mécanicien, puis embauché chez Brivio : 30 jours simulés ; le garage tourne sans le joueur
//     (voitures rendues, loyer et salaires payés par le compte du garage), la paie de Brivio arrive sur l'argent personnel :
//     les deux revenus s'additionnent ; le tableau de bord montre ce que le garage rapporte sans le joueur ;
//  3. réputation, objectifs du patron, récapitulatif de la semaine, contrat de flotte (proposé, accepté, réglé), formation ;
//  4. panneaux sans erreur (carrière avec les deux statuts, comptoir du propriétaire, « Mon garage », suivi de gestion) ;
//  5. démission de Brivio : le garage reste ; revente du garage : le poste reste ; garage acheté (js/52) avec un emploi ailleurs.
// Hasard fixé (graine). Captures (cumul-*.png) dans BEA_CAPTURES.
module.exports = async function mecaCumul(page, env) {
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  fs.mkdirSync(dossier, { recursive: true });
  const capture = async (nom) => { await page.screenshot({ path: path.join(dossier, `cumul-${nom}.png`) }); };
  const e = (f, a) => page.evaluate(f, a);
  const clic = async (a) => { await cliquer(page, `.mw-pn [data-mw="${a}"]`, `bouton ${a} absent`); await attendre(150); };
  await page.addInitScript(() => {
    let s = 1; const f = () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
    Math.random = f; window.__graine = n => { s = n | 0; };
  });
  const ouvrir = async () => {
    await page.goto(env.url);
    await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
    await cliquer(page, '#hMeca');
    await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
    await page.waitForFunction(() => window.__mw && __mw.S && typeof MWPAT !== 'undefined' && typeof MWC !== 'undefined', null, { timeout: 20000 });
    await attendre(400);
  };
  await ouvrir();

  // 1. vieille sauvegarde : patron du Garage du Coin sans le champ « coin »
  await e(() => { MWC.hire('patron'); MWS.ensure('garage1'); delete __mw.S.career.coin; __mw.S.career.emp = 'patron'; __mw.save(); });
  await ouvrir();
  const mig = await e(() => ({ coin: MWC.state().coin, owns: MWC.owns('garage1'), emp: MWC.employer().id }));
  verifier(mig.coin === true && mig.owns && mig.emp === 'patron', `migration d'une vieille sauvegarde de patron ratée (${JSON.stringify(mig)})`);

  // 2. le garage tourne pendant que le joueur travaille chez Brivio
  const debut = await e(() => {
    window.__graine(55);
    MWEMP.cfg.ailleurs = 0; MWEMP.cfg.maladie = 0; MWGEST.cfg.garantie = 0;
    __mw.S.min = 470; __mw.S.flags.coinVu = true; __mwj.clear(); __mw.S.jobs.next = 1e12; __mw.S.rep = 40;
    MWS.deposit('garage1', 20000, 'test'); MWPAT.suivreCourantes('garage1', 1, 3); MWPAT.G('garage1').auto.budget = 800;
    const g = MWEMP.G('garage1'), cv = MWEMP.genCV('garage1', 'mecanicien', 2100, .5); g.cv.push(cv); const A = MWEMP.hire('garage1', cv.id, 2100);
    for (const k of Object.keys(A.sk)) if (k !== 'accueil') A.sk[k] = 3.5;
    MWC.hire('brivio');
    const z = __mw.zone('garage1'); __mw.teleport(z.x + 400, z.z + 400, 0);
    __mw.S.money = 1000; window.__A = A.id;
    return { emp: MWC.employer().id, owns: MWC.owns('garage1'), can: MWEMP.canManage('garage1'), solde: MWS.solde('garage1'), sem: MWC.employer().sem };
  });
  verifier(debut.emp === 'brivio' && debut.owns && debut.can, `prendre un poste chez Brivio fait perdre le garage (${JSON.stringify(debut)})`);
  const fin = await e(() => {
    let loyer = 0, paie = 0;
    const off1 = MW.on('socOp', (z, dx, m) => { if (z === 'garage1' && /^Loyer/.test(m)) loyer -= dx; });
    const m0 = __mw.S.money;
    for (let i = 0; i < 30 * 1440; i++) __mw.addMin(1);
    off1(); paie = __mw.S.money - m0;
    const b = MWGEST.bord('garage1', 'mois'), r = MWGEST.rent('garage1', __A, 'mois');
    return { emp: MWC.employer().id, owns: MWC.owns('garage1'), loyer, paie: Math.round(paie), benef: Math.round(b.benefice), sansVous: Math.round(b.sansVous),
      ca: Math.round(b.ca), joueur: b.joueur.n, n: r.n, marge: Math.round(r.marge), sal: Math.round(r.sal),
      rep: MWPAT.reputation('garage1'), obj: MWPAT.objectifs('garage1').filter(o => o.fait).map(o => o.id), recaps: (MWPAT.G('garage1').recaps || []).length };
  });
  verifier(fin.emp === 'brivio' && fin.owns, `après 30 jours, l'emploi ou le garage a changé (${JSON.stringify(fin)})`);
  verifier(fin.n >= 60 && fin.joueur === 0 && fin.loyer >= 29 * 120, `le garage ne tourne pas sans le joueur (${JSON.stringify(fin)})`);
  verifier(fin.paie >= 3 * debut.sem, `la paie de Brivio n'arrive pas sur l'argent personnel (${fin.paie} pour ${debut.sem} par semaine)`);
  verifier(fin.benef > 0 && fin.sansVous === fin.benef && fin.marge >= 1.5 * fin.sal,
    `un garage bien tenu devrait être rentable sans le joueur (${JSON.stringify(fin)})`);
  verifier(fin.rep > 30 && fin.obj.includes('premier') && fin.obj.includes('v25') && fin.recaps >= 4,
    `réputation, objectifs ou récapitulatifs absents (${JSON.stringify(fin)})`);

  // 3. contrat de flotte : proposé, accepté, réglé au bout de 7 jours
  const ct = await e(() => {
    const g = MWPAT.G('garage1'); g.contrat = null; g.rep = Math.max(g.rep || 0, 40); MWPAT.proposer('garage1');
    const prop = g.contrat && g.contrat.statut; const flux0 = MWPAT.flux('garage1'); MWPAT.accepter('garage1'); const flux1 = MWPAT.flux('garage1');
    const c = g.contrat; c.obj = 3; /* objectif raisonnable pour 7 jours avec un seul mécanicien ; une nouvelle proposition peut suivre */
    const s0 = MWS.solde('garage1'), r0 = MWPAT.reputation('garage1');
    let prime = 0; const off = MW.on('socOp', (z, dx, m) => { if (/^Contrat de flotte/.test(m)) prime += dx; });
    for (let i = 0; i < 8 * 1440; i++) __mw.addMin(1);
    off();
    return { prop, flux0, flux1, issue: c.issue, faits: c.faits, prime, attendu: c.prime, s0 };
  });
  verifier(ct.prop === 'propose' && ct.flux1 > ct.flux0, `contrat de flotte mal proposé ou sans effet sur l'affluence (${JSON.stringify(ct)})`);
  verifier(ct.issue === 'reussi' && Math.abs(ct.prime - ct.attendu) < .01, `contrat de flotte mal réglé (${JSON.stringify(ct)})`);
  // formation d'un employé : absent 2 jours, revient avec +1 dans chaque compétence d'atelier
  const fo = await e(() => {
    const A = MWEMP.staff('garage1').find(x => x.id === __A), sk0 = A.sk.freinage, s0 = MWS.solde('garage1');
    const r = MWEMP.former('garage1', A.id); const abs = A.etat;
    for (let i = 0; i < 3 * 1440; i++) __mw.addMin(1);
    return { r, abs, paye: Math.round(s0 - MWS.solde('garage1')), sk0, sk1: A.sk.freinage, etat: A.etat };
  });
  /* + 1 grâce à la formation, un peu plus avec l'expérience des voitures rendues ensuite */
  verifier(fo.r.ok && fo.abs === 'absent' && fo.sk1 >= Math.min(10, fo.sk0 + 1) && fo.sk1 < fo.sk0 + 1.6 && fo.etat !== 'absent',
    `formation d'un employé ratée (${JSON.stringify(fo)})`);

  // 4. panneaux : carrière (deux statuts), comptoir du propriétaire, « Mon garage », suivi de gestion
  await e(() => { __mw.S.min = 900; MWC.panel(); });
  const car = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/Scuderia Brivio/.test(car) && /Mes garages/.test(car) && /Patron · Garage du Coin/.test(car), 'le panneau carrière ne montre pas les deux statuts');
  verifier(/Patron : Garage du Coin/.test(await e(() => document.body.textContent)), 'le bandeau de carrière ne montre pas le garage possédé');
  await capture('carriere');
  await e(() => { __mw.closePanel(); MWC.comptoir('garage1'); });
  verifier(/Travailler dans mon garage/.test(await e(() => document.querySelector('.mw-pn').textContent)), 'le comptoir du propriétaire ne propose pas de revenir travailler');
  await capture('comptoir');
  await e(() => { __mw.closePanel(); MWPAT.panel('garage1'); });
  const mg = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/Réputation du garage/.test(mg) && /Objectifs du patron/.test(mg) && /Contrat de flotte/.test(mg), "l'onglet Garage de « Mon garage » est incomplet");
  await capture('mon-garage');
  for (const t of ['stock', 'prix', 'travaux']) await clic('tab:' + t);
  await e(() => { __mw.closePanel(); MWGEST.panel('garage1'); });
  verifier(/Ce que le garage rapporte sans vous/.test(await e(() => document.querySelector('.mw-pn').textContent)), "le tableau de bord ne montre pas ce que rapporte le garage sans le joueur");
  await capture('tableau-de-bord');
  await e(() => __mw.closePanel());

  // 5. démission de Brivio : le garage reste ; revenir travailler dans son garage ; revente : le poste reste
  await e(() => MWC.comptoir('garage4'));
  await clic('resign');
  const dem = await e(() => ({ emp: MWC.employer().id, owns: MWC.owns('garage1'), can: MWEMP.canManage('garage1') }));
  verifier(dem.emp === 'aucun' && dem.owns && dem.can, `démissionner fait perdre le garage (${JSON.stringify(dem)})`);
  await e(() => MWC.comptoir('garage1'));
  await clic('work');
  verifier(await e(() => MWC.employer().id === 'patron'), 'revenir travailler dans son garage ne marche pas');
  const vente = await e(() => { MWC.hire('brivio'); MWC.sellCoin(); return { emp: MWC.employer().id, owns: MWC.owns('garage1'), can: MWEMP.canManage('garage1') }; });
  verifier(vente.emp === 'brivio' && !vente.owns && !vente.can, `revendre le garage fait perdre le poste (${JSON.stringify(vente)})`);
  // garage acheté (js/52) avec un emploi ailleurs : il est à soi, l'équipe peut y tourner
  const achat = await e(() => { __mw.S.money = 200000; __mw.S.rep = 70; __mw.S.xp.entretien = 900;
    const ok = __mwi.buy('garage5', 'cash'); return { ok, emp: MWC.employer().id, owns: MWC.owns('garage5'), can: MWEMP.canManage('garage5'), pat: MWPAT.mine('garage5') }; });
  verifier(achat.ok && achat.emp === 'brivio' && achat.owns && achat.can && achat.pat, `un garage acheté n'est pas gérable avec un emploi ailleurs (${JSON.stringify(achat)})`);
  return `migration OK ; 30 jours chez Brivio : paie ${fin.paie} € + garage ${fin.benef} € de bénéfice sans le joueur (${fin.n} voitures, mécanicien ${fin.marge} € de marge nette), `
    + `réputation ${fin.rep}, objectifs ${fin.obj.length}, contrat de flotte ${ct.faits}/3 réussi (+${ct.prime} €), formation, démission et revente sans perte`;
};
module.exports.titre = 'mécanicien (cumul) : un emploi et un garage à soi, réputation, objectifs, contrat de flotte, formation';
module.exports.delai = 480000;
